-- ============================================================
-- مسار (Masar) — الملف 12 : دالة حذف المستخدم من الإدارة
-- ============================================================

create or replace function public.admin_delete_user(p_user_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_invoices_count int;
  v_open_routes int;
begin
  if not public.is_admin() then
    raise exception 'فقط الإدارة يمكنها حذف المستخدمين';
  end if;

  if p_user_id = auth.uid() then
    raise exception 'لا يمكنك حذف حسابك الحالي أثناء تسجيل الدخول';
  end if;

  if not exists (select 1 from public.profiles where id = p_user_id) then
    raise exception 'المستخدم المطلوب حذفه غير موجود';
  end if;

  -- فحص ما إذا كان للمستخدم رحلة توزيع مفتوحة حالياً
  select count(*) into v_open_routes
  from public.routes
  where distributor_id = p_user_id and status = 'open';

  if v_open_routes > 0 then
    raise exception 'لا يمكن حذف المستخدم لوجود رحلة توزيع مفتوحة حالياً. يرجى إغلاقها أولاً.';
  end if;

  -- فحص ما إذا كان للمستخدم فواتير مسجلة (للحفاظ على السجل المالي)
  select count(*) into v_invoices_count
  from public.invoices
  where distributor_id = p_user_id;

  if v_invoices_count > 0 then
    raise exception 'لا يمكن حذف المستخدم لوجود % فواتير مسجلة باسمه. يمكنك تعطيل الحساب بدلاً من حذفه.', v_invoices_count;
  end if;

  -- فك ارتباط الحقول المرجعية الاختيارية قبل الحذف
  update public.products set created_by = null where created_by = p_user_id;
  update public.vehicles set created_by = null where created_by = p_user_id;
  update public.vehicle_assignments set created_by = null where created_by = p_user_id;
  update public.routes set created_by = null where created_by = p_user_id;
  update public.shops set created_by = null where created_by = p_user_id;
  update public.invoices set reviewed_by = null where reviewed_by = p_user_id;
  update public.invoices set cancelled_by = null where cancelled_by = p_user_id;
  update public.stock_movements set created_by = null where created_by = p_user_id;

  if exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'expenses' and column_name = 'verified_by'
  ) then
    execute 'update public.expenses set verified_by = null where verified_by = $1' using p_user_id;
  end if;

  -- حذف المستخدم من auth.users (ويُحذف تلقائياً من public.profiles عبر on delete cascade)
  delete from auth.users where id = p_user_id;

  return jsonb_build_object('success', true, 'user_id', p_user_id);
end;
$$;

grant execute on function public.admin_delete_user(uuid) to authenticated;
