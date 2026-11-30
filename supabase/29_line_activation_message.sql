-- ============================================================
--  مسار (Masar) — الملف 29 : تحديث نص إشعار تفعيل الخط للمحلات
--  يُنفَّذ في Supabase → SQL Editor
-- ============================================================

create or replace function public.admin_activate_line(
  p_line_id   uuid,
  p_is_active boolean
)
returns public.distribution_lines
language plpgsql
security definer
set search_path = public
as $$
declare
  v_line public.distribution_lines;
  v_cust record;
begin
  if not public.is_admin() then
    raise exception 'غير مصرح: تفعيل الخطوط للإدارة حصراً';
  end if;

  update public.distribution_lines
     set is_active    = p_is_active,
         activated_at = case when p_is_active then now() else activated_at end,
         activated_by = case when p_is_active then auth.uid() else activated_by end
   where id = p_line_id
  returning * into v_line;

  if v_line.id is null then
    raise exception 'الخط غير موجود';
  end if;

  if p_is_active then
    for v_cust in
      select p.id as customer_id, s.name as shop_name
      from public.profiles p
      join public.shops s on s.id = p.shop_id
      where p.role = 'customer'
        and p.is_active = true
        and s.line_id = p_line_id
    loop
      insert into public.notifications (
        target_role, recipient_id, type, title, body, data
      ) values (
        'customer',
        v_cust.customer_id,
        'line_activated',
        'توجد رحلة باتجاهكم اليوم',
        'الخط «' || v_line.name || '» نشط الآن، يمكنكم تصفح مخزون السيارة وطلب الفاتورة.',
        jsonb_build_object(
          'line_id', v_line.id,
          'line_name', v_line.name,
          'vehicle_id', v_line.vehicle_id
        )
      );
    end loop;
  end if;

  return v_line;
end;
$$;
