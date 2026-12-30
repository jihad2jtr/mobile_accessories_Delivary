-- ============================================================
--  مسار (Masar) — الملف 45 :
--    تقوية الأمان والأداء (Security & Performance Hardening)
--    1) سد ثغرات IDOR في الشات (send_chat_message / forward_chat_message / get_or_create_customer_conversation)
--    2) حماية get_shop_account ومنع تعديل ديون/حسومات المحل عبر RLS المباشر
--    3) منع تعديل الإشعارات العامة عبر p_notifications_update وحصر إدخال tracking_events
--    4) توحيد منطق عروض الكميات في compute_effective_unit_price مع Dart + حماية خصوصية المحل
--    5) دالة سريعة get_my_unread_chat_count() بدلاً من جلب كل المحادثات
--    6) تثبيت search_path للـ 4 دوال المتبقية وسحب صلاحية anon من دوال SECURITY DEFINER
-- ============================================================

-- 1) تثبيت search_path للدوال الأربع المتبقية أياً كانت معاملاتها
do $$
declare
  fn record;
begin
  for fn in
    select p.oid::regprocedure as sig
      from pg_proc p
      join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public'
       and p.proname in (
         'set_updated_at',
         'guard_invoice_items_write',
         'guard_invoice_financial_update',
         'compute_route_distance_km'
       )
  loop
    execute format('alter function %s set search_path = public', fn.sig);
  end loop;
end;
$$;

-- 2) حماية get_shop_account (مصادقة + ملكية/صلاحية)
create or replace function public.get_shop_account(
  p_shop_id uuid
)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_uid  uuid := auth.uid();
  v_role text;
  v_res  jsonb;
begin
  if v_uid is null then
    raise exception 'يجب تسجيل الدخول';
  end if;

  v_role := public.current_profile_role();
  if v_role not in ('admin', 'distributor') and p_shop_id is distinct from public.my_shop_id() then
    raise exception 'غير مصرح بعرض حساب هذا المحل';
  end if;

  select jsonb_build_object(
    'shop_id',              s.id,
    'shop_name',            s.name,
    'previous_debt',        s.previous_debt,
    'debt_note',            s.debt_note,
    'invoices_total',       coalesce((select sum(total) from public.invoices i
                                       where i.shop_id = s.id
                                         and i.status in ('approved','printed','sent_to_admin','reviewed','partially_returned')), 0),
    'paid_total',           coalesce((select sum(paid_amount) from public.invoices i
                                       where i.shop_id = s.id
                                         and i.status in ('approved','printed','sent_to_admin','reviewed','partially_returned')), 0),
    'unpaid_total',         coalesce((select sum(remaining_amount) from public.invoices i
                                       where i.shop_id = s.id
                                         and i.status in ('approved','printed','sent_to_admin','reviewed','partially_returned')), 0),
    'invoices_count',       coalesce((select count(*) from public.invoices i where i.shop_id = s.id), 0),
    'current_debt',         s.previous_debt
                            + coalesce((select sum(remaining_amount) from public.invoices i
                                         where i.shop_id = s.id
                                           and i.status in ('approved','printed','sent_to_admin','reviewed','partially_returned')), 0)
  )
  into v_res
  from public.shops s
  where s.id = p_shop_id;

  return v_res;
end;
$$;

-- 3) تقييد إنشاء المحلات ومنع تعديل الحقول المالية/الحسومات لغير الإدارة
drop policy if exists p_shops_insert on public.shops;
create policy p_shops_insert on public.shops
for insert to authenticated
with check (
  public.is_admin() or public.current_profile_role() = 'distributor'
);

create or replace function public.trg_guard_shops_sensitive_cols()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  -- يُسمح للإدارة أو استدعاءات داخلية من دوال الإدارة فقط بتغيير الديون والحسومات وخط التوزيع
  if auth.uid() is not null and not public.is_admin() then
    if new.previous_debt is distinct from old.previous_debt
       or new.debt_note is distinct from old.debt_note
       or new.discount_type is distinct from old.discount_type
       or new.discount_value is distinct from old.discount_value
       or new.discount_note is distinct from old.discount_note
       or new.line_id is distinct from old.line_id then
      raise exception 'غير مصرح: تعديل الديون أو الحسومات أو الخط للإدارة فقط';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_shops_guard_sensitive on public.shops;
create trigger trg_shops_guard_sensitive
before update on public.shops
for each row execute function public.trg_guard_shops_sensitive_cols();

-- 4) سد ثغرة تعديل الإشعارات العامة عبر p_notifications_update
drop policy if exists p_notifications_update on public.notifications;
create policy p_notifications_update on public.notifications
for update to authenticated
using (public.is_admin())
with check (public.is_admin());

-- 5) حصر إدخال invoice_tracking_events المباشر على الإدارة (المندوب يدخل عبر update_order_tracking_stage)
drop policy if exists p_tracking_events_insert on public.invoice_tracking_events;
create policy p_tracking_events_insert on public.invoice_tracking_events
for insert to authenticated
with check (public.is_admin());

-- 6) توحيد منطق عروض الكميات في compute_effective_unit_price + حماية خصوصية أسعار المحل
create or replace function public.compute_effective_unit_price(
  p_product_id uuid,
  p_shop_id    uuid,
  p_qty        integer
)
returns numeric
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_prod      public.products;
  v_base      numeric(14, 2);
  v_best      numeric(14, 2);
  v_qty_offer record;
  v_shop_disc public.shop_product_discounts;
  v_candidate numeric(14, 2);
  v_eff_qty   integer := greatest(coalesce(p_qty, 1), 1);
begin
  if auth.uid() is not null
     and public.current_profile_role() = 'customer'
     and p_shop_id is not null
     and p_shop_id is distinct from public.my_shop_id() then
    raise exception 'غير مصرح بالاستعلام عن أسعار محل آخر';
  end if;

  select * into v_prod from public.products where id = p_product_id;
  if v_prod.id is null then
    return 0;
  end if;

  v_base := case
    when v_prod.discount_price is not null
     and v_prod.discount_price > 0
     and v_prod.discount_price < v_prod.default_price
    then v_prod.discount_price
    else v_prod.default_price
  end;
  v_best := v_base;

  -- تقييم كل شرائح الكميات المحققة واختيار أفضل سعر نهائي (متطابق مع PricingEngine في التطبيق)
  for v_qty_offer in
    select discount_type, discount_value
      from public.product_quantity_offers
     where product_id = p_product_id
       and is_active = true
       and min_quantity <= v_eff_qty
  loop
    v_candidate := case v_qty_offer.discount_type
      when 'fixed_price'  then greatest(v_qty_offer.discount_value, 0)
      when 'percent'      then round(v_base * (1 - least(v_qty_offer.discount_value, 100) / 100.0), 2)
      when 'fixed_amount' then greatest(v_base - v_qty_offer.discount_value, 0)
      else v_base
    end;
    if v_candidate < v_best then
      v_best := v_candidate;
    end if;
  end loop;

  -- سعر أو حسم مخصص لهذا المحل على هذا المنتج
  if p_shop_id is not null then
    select * into v_shop_disc
      from public.shop_product_discounts
     where shop_id = p_shop_id
       and product_id = p_product_id
       and is_active = true
     limit 1;

    if v_shop_disc.id is not null then
      v_candidate := case v_shop_disc.discount_type
        when 'fixed_price'  then greatest(v_shop_disc.discount_value, 0)
        when 'percent'      then round(v_best * (1 - least(v_shop_disc.discount_value, 100) / 100.0), 2)
        when 'fixed_amount' then greatest(v_best - v_shop_disc.discount_value, 0)
        else v_best
      end;
      if v_candidate < v_best then
        v_best := v_candidate;
      end if;
    end if;
  end if;

  return greatest(round(v_best, 2), 0);
end;
$$;

-- حماية compute_order_level_discount من استعلام عميل عن محل غير محله
create or replace function public.compute_order_level_discount(
  p_shop_id  uuid,
  p_subtotal numeric
)
returns table (
  discount_amount  numeric,
  discount_summary text
)
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_sub         numeric(14, 2) := greatest(coalesce(p_subtotal, 0), 0);
  v_inv_offer   public.invoice_threshold_offers;
  v_shop        public.shops;
  v_inv_disc    numeric(14, 2) := 0;
  v_shop_disc   numeric(14, 2) := 0;
  v_total_disc  numeric(14, 2) := 0;
  v_parts       text[] := array[]::text[];
begin
  if auth.uid() is not null
     and public.current_profile_role() = 'customer'
     and p_shop_id is not null
     and p_shop_id is distinct from public.my_shop_id() then
    raise exception 'غير مصرح بالاستعلام عن حسومات محل آخر';
  end if;

  if v_sub <= 0 then
    return query select 0::numeric(14,2), null::text;
    return;
  end if;

  select * into v_inv_offer
    from public.invoice_threshold_offers
   where is_active = true
     and min_invoice_total <= v_sub
   order by min_invoice_total desc
   limit 1;

  if v_inv_offer.id is not null then
    v_inv_disc := case v_inv_offer.discount_type
      when 'percent'      then round(v_sub * least(v_inv_offer.discount_value, 100) / 100.0, 2)
      when 'fixed_amount' then least(v_inv_offer.discount_value, v_sub)
      else 0
    end;
    if v_inv_disc > 0 then
      v_parts := array_append(v_parts, v_inv_offer.title || ': -' || v_inv_disc::text);
    end if;
  end if;

  if p_shop_id is not null then
    select * into v_shop from public.shops where id = p_shop_id;
    if v_shop.id is not null and v_shop.discount_type <> 'none' and v_shop.discount_value > 0 then
      v_shop_disc := case v_shop.discount_type
        when 'percent' then round(greatest(v_sub - v_inv_disc, 0) * least(v_shop.discount_value, 100) / 100.0, 2)
        when 'fixed'   then least(v_shop.discount_value, greatest(v_sub - v_inv_disc, 0))
        else 0
      end;
      if v_shop_disc > 0 then
        v_parts := array_append(
          v_parts,
          'حسم مخصص للمحل' ||
            case when v_shop.discount_type = 'percent' then ' (' || v_shop.discount_value::text || '%)' else '' end ||
            ': -' || v_shop_disc::text
        );
      end if;
    end if;
  end if;

  v_total_disc := least(round(v_inv_disc + v_shop_disc, 2), v_sub);

  return query select
    v_total_disc,
    case when array_length(v_parts, 1) > 0 then array_to_string(v_parts, ' · ') else null end;
end;
$$;

-- 7) تقوية دوال الشات ضد IDOR والحسابات المحظورة
create or replace function public.get_or_create_customer_conversation(
  p_customer_id uuid default null
)
returns public.chat_conversations
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid     uuid := auth.uid();
  v_actor   public.profiles;
  v_target  uuid;
  v_cust    public.profiles;
  v_conv    public.chat_conversations;
begin
  if v_uid is null then
    raise exception 'يجب تسجيل الدخول';
  end if;

  select * into v_actor from public.profiles where id = v_uid;
  if v_actor.id is null or not v_actor.is_active or coalesce(v_actor.is_banned, false) then
    raise exception 'الحساب غير مفعّل أو محظور';
  end if;

  if v_actor.role = 'customer' then
    v_target := v_uid;
  elsif v_actor.role in ('admin', 'distributor') then
    v_target := p_customer_id;
  else
    raise exception 'غير مصرح';
  end if;

  if v_target is null then
    raise exception 'يرجى تحديد العميل';
  end if;

  select * into v_cust
    from public.profiles
   where id = v_target
     and role = 'customer';
  if v_cust.id is null then
    raise exception 'العميل غير موجود';
  end if;

  select * into v_conv
    from public.chat_conversations
   where customer_id = v_target;

  -- تحقق صلاحية المندوب قبل أي عملية إنشاء أو تعديل
  if v_actor.role = 'distributor' then
    if v_conv.id is null or v_conv.assigned_distributor_id is distinct from v_uid then
      raise exception 'غير مصرح لك بفتح هذه المحادثة — يجب توجيهها إليك من الإدارة أولاً';
    end if;
    return v_conv;
  end if;

  if v_conv.id is null then
    insert into public.chat_conversations (customer_id, shop_id)
    values (v_target, v_cust.shop_id)
    on conflict (customer_id) do update
      set shop_id = coalesce(excluded.shop_id, chat_conversations.shop_id)
    returning * into v_conv;
  elsif v_conv.shop_id is null and v_cust.shop_id is not null then
    update public.chat_conversations
       set shop_id = v_cust.shop_id
     where id = v_conv.id
     returning * into v_conv;
  end if;

  return v_conv;
end;
$$;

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
  v_uid         uuid := auth.uid();
  v_actor       public.profiles;
  v_conv        public.chat_conversations;
  v_type        text := lower(coalesce(nullif(trim(p_message_type), ''), 'text'));
  v_body        text := nullif(trim(coalesce(p_body, '')), '');
  v_img         text := nullif(trim(coalesce(p_image_url, '')), '');
  v_snapshot    jsonb := null;
  v_inv         record;
  v_req         record;
  v_items_cnt   integer := 0;
  v_msg         public.chat_messages;
  v_preview     text;
  v_notify_role text;
  v_notify_uid  uuid;
begin
  if v_uid is null then
    raise exception 'يجب تسجيل الدخول';
  end if;

  select * into v_actor from public.profiles where id = v_uid;
  if v_actor.id is null or not v_actor.is_active or coalesce(v_actor.is_banned, false) then
    raise exception 'الحساب غير مفعّل أو محظور';
  end if;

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

  -- التحقق أن الرسالة المردود عليها تنتمي لنفس المحادثة
  if p_reply_to_message_id is not null then
    if not exists (
      select 1 from public.chat_messages m
       where m.id = p_reply_to_message_id
         and m.conversation_id = p_conversation_id
    ) then
      raise exception 'الرسالة المحددة للرد لا تنتمي لهذه المحادثة';
    end if;
  end if;

  -- بناء لقطة الفاتورة مع التحقق من ملكيتها لنفس المحل (سد ثغرة IDOR)
  if p_invoice_id is not null then
    select i.*, s.name as shop_name
      into v_inv
      from public.invoices i
      left join public.shops s on s.id = i.shop_id
     where i.id = p_invoice_id;
    if v_inv.id is null then
      raise exception 'الفاتورة غير موجودة';
    end if;
    if v_actor.role <> 'admin' and v_inv.shop_id is distinct from v_conv.shop_id then
      raise exception 'غير مصرح بإرفاق فاتورة لا تخص هذه المحادثة';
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
    if v_actor.role <> 'admin'
       and v_req.shop_id is distinct from v_conv.shop_id
       and v_req.customer_id is distinct from v_conv.customer_id then
      raise exception 'غير مصرح بإرفاق طلب لا يخص هذه المحادثة';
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
  if v_actor.id is null or not v_actor.is_active or coalesce(v_actor.is_banned, false) then
    raise exception 'الحساب غير مفعّل أو محظور';
  end if;
  if v_actor.role not in ('admin', 'distributor') then
    raise exception 'غير مصرح: توجيه الرسائل للإدارة والمندوبين فقط';
  end if;

  select * into v_src from public.chat_messages where id = p_message_id;
  if v_src.id is null then
    raise exception 'الرسالة غير موجودة';
  end if;

  -- تحقق أن المندوب لديه صلاحية قراءة المحادثة المصدر (سد ثغرة IDOR)
  if v_actor.role = 'distributor' then
    if not exists (
      select 1 from public.chat_conversations c
       where c.id = v_src.conversation_id
         and c.assigned_distributor_id = v_uid
    ) then
      raise exception 'غير مصرح بتوجيه رسالة من محادثة غير مسندة إليك';
    end if;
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

-- 8) دالة خفيفة لعدد رسائل الشات غير المقروءة (بدلاً من جلب كل المحادثات مع 3 JOINs)
create or replace function public.get_my_unread_chat_count()
returns integer
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_uid  uuid := auth.uid();
  v_role text;
  v_sum  integer := 0;
begin
  if v_uid is null then
    return 0;
  end if;

  v_role := public.current_profile_role();
  if v_role = 'customer' then
    select coalesce(sum(customer_unread_count), 0)::integer into v_sum
      from public.chat_conversations
     where customer_id = v_uid;
  elsif v_role = 'admin' then
    select coalesce(sum(admin_unread_count), 0)::integer into v_sum
      from public.chat_conversations;
  elsif v_role = 'distributor' then
    select coalesce(sum(admin_unread_count), 0)::integer into v_sum
      from public.chat_conversations
     where assigned_distributor_id = v_uid;
  end if;

  return coalesce(v_sum, 0);
end;
$$;

revoke all on function public.get_my_unread_chat_count() from public;
grant execute on function public.get_my_unread_chat_count() to authenticated;

-- 9) حماية check_product_warranty_by_code بتطلب تسجيل الدخول
create or replace function public.check_product_warranty_by_code(
  p_code text
)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_clean    text := lower(trim(coalesce(p_code, '')));
  v_product  public.products;
  v_warranty public.product_warranties;
  v_is_valid boolean := false;
begin
  if auth.uid() is null then
    raise exception 'يجب تسجيل الدخول';
  end if;

  if v_clean = '' then
    return jsonb_build_object('found', false);
  end if;

  select * into v_product
    from public.products
   where lower(trim(coalesce(barcode, ''))) = v_clean
      or lower(trim(coalesce(sku, ''))) = v_clean
      or lower(coalesce(notes, '')) like '%[barcode:' || v_clean || ']%'
   limit 1;

  if v_product.id is null then
    return jsonb_build_object('found', false);
  end if;

  select * into v_warranty
    from public.product_warranties
   where product_id = v_product.id
   limit 1;

  if v_warranty.id is null then
    return jsonb_build_object(
      'found', true,
      'has_warranty', false,
      'product_id', v_product.id,
      'product_name', v_product.name,
      'barcode', v_product.barcode,
      'sku', v_product.sku,
      'image_url', v_product.image_url
    );
  end if;

  v_is_valid := v_warranty.is_active and v_warranty.warranty_expires_at >= current_date;

  return jsonb_build_object(
    'found', true,
    'has_warranty', true,
    'is_valid', v_is_valid,
    'is_active', v_warranty.is_active,
    'warranty_expires_at', v_warranty.warranty_expires_at,
    'note', v_warranty.note,
    'product_id', v_product.id,
    'product_name', v_product.name,
    'barcode', v_product.barcode,
    'sku', v_product.sku,
    'image_url', v_product.image_url
  );
end;
$$;

-- 10) سحب صلاحية EXECUTE من anon و PUBLIC عن جميع دوال SECURITY DEFINER في public
--     مع إبقاء authenticated مفعّلة للدوال غير التريغرية
do $$
declare
  fn record;
begin
  for fn in
    select p.oid::regprocedure as sig,
           pg_get_function_result(p.oid) as ret_type
      from pg_proc p
      join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public'
       and p.prosecdef = true
  loop
    execute format('revoke execute on function %s from public, anon', fn.sig);
    if fn.ret_type <> 'trigger' then
      execute format('grant execute on function %s to authenticated', fn.sig);
    else
      execute format('revoke execute on function %s from authenticated', fn.sig);
    end if;
  end loop;
end;
$$;
