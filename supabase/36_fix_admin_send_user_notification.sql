-- ==========================================================
-- 36_fix_admin_send_user_notification.sql
-- إصلاح دالة إرسال إشعار خاص للمستخدم:
-- 1) تعيين target_role تلقائياً حسب دور المستلم (customer/distributor/admin)
--    بدلاً من أخذ القيمة الافتراضية 'admin'
-- 2) تصحيح الإشعارات الخاصة القديمة التي أُرسلت بقيمة target_role = 'admin'
-- ==========================================================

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
  v_row         public.notifications;
  v_target_role text;
begin
  if not public.is_admin() then
    raise exception 'غير مصرح: هذه العملية للإدارة فقط';
  end if;

  if p_recipient_id is null then
    raise exception 'يرجى تحديد المستلم';
  end if;

  if trim(coalesce(p_title, '')) = '' or trim(coalesce(p_body, '')) = '' then
    raise exception 'يرجى إدخال عنوان ونص الإشعار';
  end if;

  select role
    into v_target_role
    from public.profiles
   where id = p_recipient_id;

  if v_target_role is null then
    raise exception 'لم يتم العثور على المستخدم المستهدف';
  end if;

  insert into public.notifications (
    target_role,
    recipient_id,
    type,
    title,
    body,
    data
  )
  values (
    v_target_role,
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

-- تصحيح الإشعارات الخاصة القديمة المخزّنة بالخطأ كـ admin
update public.notifications n
   set target_role = p.role
  from public.profiles p
 where n.recipient_id = p.id
   and n.type = 'admin_message'
   and n.target_role <> p.role;
