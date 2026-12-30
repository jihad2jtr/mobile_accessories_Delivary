-- ============================================================
--  مسار (Masar) — الملف 44 :
--    1) تثبيت search_path للدالة tracking_stage_label (تحذير Supabase Advisor)
--    2) إزالة المفتاح المحجوز message_type من بيانات إشعارات الشات في FCM
--    3) تفعيل Push تلقائي عبر pg_net لإشعارات الـ RPC التي لا تستدعي Edge من التطبيق
--       (مثل nearby_distributor و route_started و route_ended و invoice_approved
--        و invoice_cancelled و expense_created و expense_verified والرسائل الموجّهة)
--       بدون تكرار الإشعارات التي يستدعي التطبيق لها send-push-notification مباشرة.
-- ============================================================

-- 1) تثبيت search_path على tracking_stage_label
alter function public.tracking_stage_label(text) set search_path = public;

-- 2) تحديث send_chat_message لاستبدال message_type بـ chat_message_type
create or replace function public.send_chat_message(
  p_conversation_id     uuid,
  p_message_type        text default 'text',
  p_body                text default null,
  p_image_url           text default null,
  p_invoice_id          uuid default null,
  p_invoice_request_id  uuid default null,
  p_reply_to_message_id uuid default null
)
returns public.chat_messages
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid        uuid := auth.uid();
  v_actor      public.profiles;
  v_conv       public.chat_conversations;
  v_type       text := lower(coalesce(nullif(trim(p_message_type), ''), 'text'));
  v_body       text := nullif(trim(coalesce(p_body, '')), '');
  v_img        text := nullif(trim(coalesce(p_image_url, '')), '');
  v_snapshot   jsonb := null;
  v_inv        record;
  v_req        record;
  v_items_cnt  integer := 0;
  v_msg        public.chat_messages;
  v_preview    text;
  v_notify_role text;
  v_notify_uid  uuid;
begin
  if v_uid is null then
    raise exception 'يجب تسجيل الدخول';
  end if;

  select * into v_actor from public.profiles where id = v_uid;
  select * into v_conv from public.chat_conversations where id = p_conversation_id for update;
  if v_conv.id is null then
    raise exception 'المحادثة غير موجودة';
  end if;

  if not (
    v_actor.role = 'admin'
    or v_conv.customer_id = v_uid
    or v_conv.assigned_distributor_id = v_uid
  ) then
    raise exception 'غير مصرح لك بالإرسال في هذه المحادثة';
  end if;

  if v_type not in ('text', 'image', 'invoice', 'invoice_request', 'system') then
    raise exception 'نوع الرسالة غير صالح';
  end if;

  if p_invoice_id is not null then
    select i.*, s.name as shop_name
      into v_inv
      from public.invoices i
      left join public.shops s on s.id = i.shop_id
     where i.id = p_invoice_id;
    if v_inv.id is null then
      raise exception 'الفاتورة غير موجودة';
    end if;
    select count(*)::integer into v_items_cnt
      from public.invoice_items
     where invoice_id = p_invoice_id;

    v_snapshot := jsonb_build_object(
      'kind', 'invoice',
      'invoice_id', v_inv.id,
      'invoice_number', v_inv.invoice_number,
      'shop_name', coalesce(v_inv.shop_name, ''),
      'total', v_inv.total,
      'subtotal', v_inv.subtotal,
      'discount', v_inv.discount,
      'currency', coalesce(v_inv.currency, 'USD'),
      'status', v_inv.status,
      'payment_status', v_inv.payment_status,
      'tracking_stage', coalesce(v_inv.tracking_stage, 'confirmed'),
      'items_count', v_items_cnt,
      'created_at', v_inv.created_at
    );
    v_type := 'invoice';
  elsif p_invoice_request_id is not null then
    select r.*, s.name as shop_name,
           coalesce((select sum(ri.quantity * ri.unit_price) from public.invoice_request_items ri where ri.request_id = r.id), 0) as est_total
      into v_req
      from public.invoice_requests r
      left join public.shops s on s.id = r.shop_id
     where r.id = p_invoice_request_id;
    if v_req.id is null then
      raise exception 'الطلب غير موجود';
    end if;
    select count(*)::integer into v_items_cnt
      from public.invoice_request_items
     where request_id = p_invoice_request_id;

    v_snapshot := jsonb_build_object(
      'kind', 'invoice_request',
      'request_id', v_req.id,
      'invoice_id', v_req.invoice_id,
      'shop_name', coalesce(v_req.shop_name, ''),
      'total', greatest(coalesce(v_req.est_total, 0) - coalesce(v_req.discount_amount, 0), 0),
      'discount', coalesce(v_req.discount_amount, 0),
      'status', v_req.status,
      'tracking_stage', coalesce(v_req.tracking_stage, 'received'),
      'items_count', v_items_cnt,
      'created_at', v_req.created_at
    );
    v_type := 'invoice_request';
  end if;

  if v_type = 'text' and v_body is null then
    raise exception 'لا يمكن إرسال رسالة فارغة';
  end if;
  if v_type = 'image' and v_img is null then
    raise exception 'يرجى اختيار صورة للإرسال';
  end if;

  insert into public.chat_messages (
    conversation_id,
    sender_id,
    sender_role,
    sender_name,
    message_type,
    body,
    image_url,
    invoice_id,
    invoice_request_id,
    invoice_snapshot,
    reply_to_message_id
  ) values (
    p_conversation_id,
    v_uid,
    v_actor.role,
    coalesce(nullif(trim(v_actor.full_name), ''), v_actor.role),
    v_type,
    v_body,
    v_img,
    p_invoice_id,
    p_invoice_request_id,
    v_snapshot,
    p_reply_to_message_id
  )
  returning * into v_msg;

  v_preview := case v_type
    when 'image'           then coalesce(v_body, 'صورة')
    when 'invoice'         then 'فاتورة #' || coalesce((v_snapshot->>'invoice_number'), '') || coalesce(' — ' || v_body, '')
    when 'invoice_request' then 'طلب فاتورة' || coalesce(' — ' || v_body, '')
    else coalesce(v_body, '')
  end;

  if v_actor.role = 'customer' then
    update public.chat_conversations
       set last_message_text  = v_preview,
           last_message_type  = v_type,
           last_message_at    = v_msg.created_at,
           admin_unread_count = admin_unread_count + 1,
           updated_at         = now()
     where id = p_conversation_id;

    v_notify_role := 'admin';
    v_notify_uid := null;
  else
    update public.chat_conversations
       set last_message_text     = v_preview,
           last_message_type     = v_type,
           last_message_at       = v_msg.created_at,
           customer_unread_count = customer_unread_count + 1,
           updated_at            = now()
     where id = p_conversation_id;

    v_notify_role := 'customer';
    v_notify_uid := v_conv.customer_id;
  end if;

  insert into public.notifications (
    target_role,
    recipient_id,
    type,
    title,
    body,
    image_url,
    data
  ) values (
    v_notify_role,
    v_notify_uid,
    'chat',
    'رسالة جديدة من ' || v_msg.sender_name,
    v_preview,
    v_img,
    jsonb_build_object(
      'conversation_id', p_conversation_id,
      'message_id', v_msg.id,
      'chat_message_type', v_type
    )
  );

  return v_msg;
end;
$$;

-- 3) تحديث forward_chat_message لاستبدال message_type وإضافة علامة forwarded = true
create or replace function public.forward_chat_message(
  p_message_id          uuid,
  p_target_customer_ids uuid[],
  p_extra_note          text default null
)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid        uuid := auth.uid();
  v_actor      public.profiles;
  v_src        public.chat_messages;
  v_cust_id    uuid;
  v_conv       public.chat_conversations;
  v_sent_count integer := 0;
  v_body       text;
  v_preview    text;
  v_new_msg    public.chat_messages;
begin
  if v_uid is null then
    raise exception 'يجب تسجيل الدخول';
  end if;

  select * into v_actor from public.profiles where id = v_uid;
  if v_actor.role not in ('admin', 'distributor') then
    raise exception 'غير مصرح: توجيه الرسائل للإدارة والمندوبين فقط';
  end if;

  select * into v_src from public.chat_messages where id = p_message_id;
  if v_src.id is null then
    raise exception 'الرسالة غير موجودة';
  end if;

  v_body := coalesce(nullif(trim(coalesce(p_extra_note, '')), ''), v_src.body);

  foreach v_cust_id in array coalesce(p_target_customer_ids, array[]::uuid[]) loop
    select * into v_conv from public.get_or_create_customer_conversation(v_cust_id);

    insert into public.chat_messages (
      conversation_id,
      sender_id,
      sender_role,
      sender_name,
      message_type,
      body,
      image_url,
      invoice_id,
      invoice_request_id,
      invoice_snapshot,
      forwarded_from_id
    ) values (
      v_conv.id,
      v_uid,
      v_actor.role,
      coalesce(nullif(trim(v_actor.full_name), ''), 'الإدارة'),
      v_src.message_type,
      v_body,
      v_src.image_url,
      v_src.invoice_id,
      v_src.invoice_request_id,
      v_src.invoice_snapshot,
      v_src.id
    )
    returning * into v_new_msg;

    v_preview := 'موجّهة: ' || case v_src.message_type
      when 'image'           then coalesce(v_body, 'صورة')
      when 'invoice'         then 'فاتورة #' || coalesce((v_src.invoice_snapshot->>'invoice_number'), '')
      when 'invoice_request' then 'طلب فاتورة'
      else coalesce(v_body, '')
    end;

    update public.chat_conversations
       set last_message_text     = v_preview,
           last_message_type     = v_src.message_type,
           last_message_at       = v_new_msg.created_at,
           customer_unread_count = customer_unread_count + 1,
           updated_at            = now()
     where id = v_conv.id;

    insert into public.notifications (
      target_role, recipient_id, type, title, body, image_url, data
    ) values (
      'customer',
      v_cust_id,
      'chat',
      'رسالة جديدة من ' || v_new_msg.sender_name,
      v_preview,
      v_src.image_url,
      jsonb_build_object(
        'conversation_id', v_conv.id,
        'message_id', v_new_msg.id,
        'chat_message_type', v_src.message_type,
        'forwarded', true
      )
    );

    v_sent_count := v_sent_count + 1;
  end loop;

  return v_sent_count;
end;
$$;

-- 4) Trigger لإرسال Push تلقائي عبر pg_net للإشعارات التي تُنشأ في قاعدة البيانات فقط
create or replace function public.trg_push_server_notifications()
returns trigger
language plpgsql
security definer
set search_path = public, net, vault
as $$
declare
  v_should_push boolean := false;
  v_project_url text;
  v_secret      text;
  v_headers     jsonb;
  v_payload     jsonb;
begin
  -- فقط الأنواع التي لا يستدعي لها تطبيق Flutter دالة send-push-notification مباشرة
  if new.type in (
    'nearby_distributor',
    'invoice_approved',
    'invoice_cancelled',
    'route_opened',
    'route_started',
    'route_ended',
    'expense_created',
    'expense_verified'
  ) then
    v_should_push := true;
  elsif new.type = 'chat' and coalesce(new.data->>'forwarded', 'false') = 'true' then
    v_should_push := true;
  end if;

  if not v_should_push then
    return new;
  end if;

  select decrypted_secret into v_project_url
    from vault.decrypted_secrets
   where name = 'supabase_project_url'
   limit 1;

  select decrypted_secret into v_secret
    from vault.decrypted_secrets
   where name = 'push_webhook_secret'
   limit 1;

  if v_project_url is null or v_secret is null then
    return new;
  end if;

  v_headers := jsonb_build_object(
    'Content-Type', 'application/json',
    'x-push-webhook-secret', v_secret
  );

  v_payload := jsonb_build_object(
    'record', jsonb_build_object(
      'id', new.id,
      'target_role', new.target_role,
      'recipient_id', new.recipient_id,
      'type', new.type,
      'title', new.title,
      'body', new.body,
      'image_url', new.image_url,
      'data', coalesce(new.data, '{}'::jsonb)
    )
  );

  perform net.http_post(
    url     := rtrim(v_project_url, '/') || '/functions/v1/send-push-notification',
    headers := v_headers,
    body    := v_payload
  );

  return new;
exception when others then
  -- لا تُفشل العملية الأساسية في قاعدة البيانات إذا تعذّر طلب pg_net
  return new;
end;
$$;

drop trigger if exists trg_notifications_server_push on public.notifications;
create trigger trg_notifications_server_push
after insert on public.notifications
for each row execute function public.trg_push_server_notifications();
