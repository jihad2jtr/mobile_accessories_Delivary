-- ============================================================
-- مسار (Masar) — الملف 09 : إرجاع بضاعة من السيارة إلى المخزن العام
-- وحذف المنتج من مخزون السيارة تلقائياً عند وصول رصيده إلى 0
-- ============================================================

create or replace function public.admin_return_from_vehicle(
  p_vehicle_id uuid,
  p_product_id uuid,
  p_quantity   integer,
  p_note       text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_prod         public.products;
  v_vehicle_qty  integer;
  v_new_vehicle  integer;
  v_central_qty  integer;
  v_new_central  integer;
begin
  -- الصلاحية: الإدارة أو المندوب المسند له السيارة حالياً
  if not (
    public.is_admin() or
    exists (
      select 1 from public.vehicle_assignments
      where vehicle_id = p_vehicle_id
        and distributor_id = auth.uid()
        and status = 'active'
    )
  ) then
    raise exception 'غير مصرح: إرجاع البضاعة من صلاحية الإدارة أو مندوب السيارة فقط';
  end if;

  if p_quantity is null or p_quantity <= 0 then
    raise exception 'الكمية يجب أن تكون أكبر من صفر';
  end if;

  if not exists (select 1 from public.vehicles where id = p_vehicle_id) then
    raise exception 'السيارة غير موجودة';
  end if;

  select * into v_prod from public.products where id = p_product_id;
  if not found then
    raise exception 'المنتج غير موجود';
  end if;

  -- قفل صف مخزون السيارة للتأكد من الكمية ومنع التسابق
  select quantity into v_vehicle_qty
  from public.vehicle_stock
  where vehicle_id = p_vehicle_id and product_id = p_product_id
  for update;

  if v_vehicle_qty is null or v_vehicle_qty < p_quantity then
    raise exception 'الكمية غير متوفرة في مخزون السيارة (المتوفر: %، المطلوب إرجاعه: %)', coalesce(v_vehicle_qty, 0), p_quantity;
  end if;

  v_new_vehicle := v_vehicle_qty - p_quantity;

  -- إذا نفذت الكمية في السيارة (أصبحت 0 أو أقل)، يُحذف الصف تلقائياً من مخزون السيارة
  if v_new_vehicle <= 0 then
    delete from public.vehicle_stock
     where vehicle_id = p_vehicle_id and product_id = p_product_id;
    v_new_vehicle := 0;
  else
    update public.vehicle_stock
       set quantity = v_new_vehicle, updated_at = now()
     where vehicle_id = p_vehicle_id and product_id = p_product_id;
  end if;

  -- التأكد من وجود صف في المخزن العام وقفل الصف
  insert into public.central_stock (product_id, quantity)
  values (p_product_id, 0)
  on conflict (product_id) do nothing;

  select quantity into v_central_qty
  from public.central_stock
  where product_id = p_product_id
  for update;

  v_new_central := coalesce(v_central_qty, 0) + p_quantity;

  update public.central_stock
     set quantity = v_new_central, updated_at = now()
   where product_id = p_product_id;

  -- تسجيل حركة المخزون بنوع 'return'
  insert into public.stock_movements
    (movement_type, product_id, product_name, quantity, vehicle_id,
     central_stock_after, vehicle_stock_after, note, created_by)
  values
    ('return', p_product_id, v_prod.name, p_quantity, p_vehicle_id,
     v_new_central, v_new_vehicle, coalesce(p_note, 'إرجاع من السيارة إلى المخزن العام'), auth.uid());

  return jsonb_build_object(
    'ok', true,
    'central_stock', v_new_central,
    'vehicle_stock', v_new_vehicle
  );
end;
$$;

grant execute on function public.admin_return_from_vehicle(uuid, uuid, integer, text) to authenticated;

-- تنظيف أي سجلات قديمة في مخزون السيارات رصيدها صفر أو أقل
delete from public.vehicle_stock where quantity <= 0;

-- دالة وزناد (Trigger) لضمان حذف أي صف من vehicle_stock فور وصول كميته إلى 0
create or replace function public.trg_clean_zero_vehicle_stock()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.quantity <= 0 then
    delete from public.vehicle_stock where id = new.id;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_vehicle_stock_delete_zero on public.vehicle_stock;
create trigger trg_vehicle_stock_delete_zero
after update on public.vehicle_stock
for each row
when (new.quantity <= 0)
execute function public.trg_clean_zero_vehicle_stock();
