-- ============================================================
--  مسار (Masar) — الملف 32 : تحكم الإدارة بالعملاء + إشعار خاص + إعدادات التحديث
--  يُنفَّذ في Supabase → SQL Editor
-- ============================================================

alter table public.profiles
  add column if not exists block_orders boolean not null default false,
  add column if not exists block_phones boolean not null default false,
  add column if not exists is_banned    boolean not null default false;

-- دالة تعديل قيود وحظر المستخدم (للإدارة فقط)
create or replace function public.admin_set_user_restrictions(
  p_user_id      uuid,
  p_block_orders boolean default null,
  p_block_phones boolean default null,
  p_is_banned    boolean default null
)
returns public.profiles
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row public.profiles;
begin
  if not public.is_admin() then
    raise exception 'غير مصرح: هذه العملية للإدارة فقط';
  end if;

  update public.profiles
     set block_orders = coalesce(p_block_orders, block_orders),
         block_phones = coalesce(p_block_phones, block_phones),
         is_banned    = coalesce(p_is_banned, is_banned),
         is_active    = case
                          when p_is_banned is true then false
                          when p_is_banned is false then true
                          else is_active
                        end,
         updated_at   = now()
   where id = p_user_id
   returning * into v_row;

  if v_row.id is null then
    raise exception 'المستخدم غير موجود';
  end if;

  return v_row;
end;
$$;

grant execute on function public.admin_set_user_restrictions(uuid, boolean, boolean, boolean) to authenticated;

-- دالة إرسال إشعار خاص من الإدارة لمستخدم/عميل محدد
create or replace function public.admin_send_user_notification(
  p_recipient_id uuid,
  p_title        text,
  p_body         text
)
returns public.notifications
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row public.notifications;
begin
  if not public.is_admin() then
    raise exception 'غير مصرح: هذه العملية للإدارة فقط';
  end if;

  if trim(coalesce(p_title, '')) = '' or trim(coalesce(p_body, '')) = '' then
    raise exception 'يرجى إدخال عنوان ونص الإشعار';
  end if;

  insert into public.notifications (recipient_id, type, title, body, data)
  values (
    p_recipient_id,
    'admin_message',
    trim(p_title),
    trim(p_body),
    jsonb_build_object('kind', 'private_admin_message')
  )
  returning * into v_row;

  return v_row;
end;
$$;

grant execute on function public.admin_send_user_notification(uuid, text, text) to authenticated;
