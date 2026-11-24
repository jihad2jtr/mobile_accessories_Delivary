-- ============================================================
-- مسار (Masar) — الملف 08 : دوال وسياسات حذف المحلات والسيارات
-- ============================================================

-- 1) سياسة حذف المحلات في RLS
drop policy if exists p_shops_delete on public.shops;
create policy p_shops_delete on public.shops
for delete to authenticated
using (public.is_admin() or created_by = auth.uid());

-- 2) دالة حذف المحل مع التحقق المحكم من الفواتير والديون
create or replace function public.delete_shop(p_shop_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_invoices_count int;
  v_debt numeric;
  v_is_admin boolean;
  v_created_by uuid;
begin
  select created_by, previous_debt into v_created_by, v_debt
  from public.shops where id = p_shop_id;

  if not found then
    raise exception 'المحل المطلوب حذفه غير موجود';
  end if;

  v_is_admin := public.is_admin();

  if not (v_is_admin or v_created_by = auth.uid()) then
    raise exception 'غير مصرح لك بحذف هذا المحل';
  end if;

  -- فحص ما إذا كان هناك فواتير مسجلة للمحل
  select count(*) into v_invoices_count
  from public.invoices
  where shop_id = p_shop_id;

  if v_invoices_count > 0 then
    raise exception 'لا يمكن حذف المحل لوجود % فواتير مسجلة مرتبطة به', v_invoices_count;
  end if;

  -- فحص ما إذا كان هناك دين سابق مسجل
  if coalesce(v_debt, 0) > 0 then
    raise exception 'لا يمكن حذف المحل لوجود ذمة مالية أو ديون مسجلة عليه بقيمة %', v_debt;
  end if;

  delete from public.shops where id = p_shop_id;

  return jsonb_build_object('success', true, 'shop_id', p_shop_id);
end;
$$;

-- 3) دالة حذف السيارة مع التحقق من عدم وجود بضاعة بمخزونها
create or replace function public.delete_vehicle(p_vehicle_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_stock_count int;
  v_active_routes int;
begin
  if not public.is_admin() then
    raise exception 'فقط الإدارة يمكنها حذف سيارات التوزيع';
  end if;

  if not exists (select 1 from public.vehicles where id = p_vehicle_id) then
    raise exception 'السيارة المطلوبة غير موجودة';
  end if;

  -- فحص ما إذا كانت هناك رحلة توزيع مفتوحة للسيارة حالياً
  select count(*) into v_active_routes
  from public.routes
  where vehicle_id = p_vehicle_id and status = 'open';

  if v_active_routes > 0 then
    raise exception 'لا يمكن حذف السيارة لوجود رحلة توزيع نشطة ومفتوحة حالياً. يرجى إنهاء الرحلة أولاً.';
  end if;

  -- فحص ما إذا كان هناك بضاعة متبقية في مخزون السيارة
  select coalesce(sum(quantity), 0) into v_stock_count
  from public.vehicle_stock
  where vehicle_id = p_vehicle_id and quantity > 0;

  if v_stock_count > 0 then
    raise exception 'لا يمكن حذف السيارة لوجود بضاعة في مخزونها (% قطعة). يرجى تفريغ أو نقل المخزون أولاً', v_stock_count;
  end if;

  -- حذف سجلات مخزون السيارة الصفرية أولاً ثم حذف السيارة
  delete from public.vehicle_stock where vehicle_id = p_vehicle_id;
  delete from public.vehicles where id = p_vehicle_id;

  return jsonb_build_object('success', true, 'vehicle_id', p_vehicle_id);
end;
$$;

grant execute on function public.delete_shop(uuid) to authenticated;
grant execute on function public.delete_vehicle(uuid) to authenticated;
