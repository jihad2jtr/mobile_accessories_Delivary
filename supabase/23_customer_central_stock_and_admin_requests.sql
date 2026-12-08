-- ============================================================
--  مسار (Masar) — الملف 23 :
--   1) عرض المخزون العام للعميل عند عدم وجود رحلة نشطة
--   2) توجيه طلبات الفواتير للإدارة تلقائياً عند عدم وجود رحلة نشطة
--   3) اعتماد طلبات العملاء من المخزن العام بواسطة الإدارة
--  يُنفَّذ في Supabase → SQL Editor
-- ============================================================

-- 1) تحديث سياق العميل: مخزون السيارة عند وجود رحلة، والمخزون العام عند عدم وجود رحلة
create or replace function public.customer_get_my_line_context()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_profile public.profiles;
  v_shop    public.shops;
  v_line    public.distribution_lines;
  v_vehicle public.vehicles;
  v_dist    public.profiles;
  v_stock   jsonb := '[]'::jsonb;
begin
  select * into v_profile from public.profiles where id = auth.uid();
  if v_profile.id is null or v_profile.shop_id is null then
    return jsonb_build_object('profile', to_jsonb(v_profile), 'stock', '[]'::jsonb);
  end if;

  select * into v_shop from public.shops where id = v_profile.shop_id;
  if v_shop.line_id is not null then
    select * into v_line from public.distribution_lines where id = v_shop.line_id;
  end if;

  if v_line.id is not null and v_line.is_active and v_line.vehicle_id is not null then
    select * into v_vehicle from public.vehicles where id = v_line.vehicle_id;

    select p.* into v_dist
    from public.vehicle_assignments a
    join public.profiles p on p.id = a.distributor_id
    where a.vehicle_id = v_line.vehicle_id
      and a.status = 'active'
    limit 1;

    select coalesce(jsonb_agg(
      jsonb_build_object(
        'id', vs.id,
        'vehicle_id', vs.vehicle_id,
        'product_id', vs.product_id,
        'quantity', vs.quantity,
        'products', to_jsonb(pr)
      ) order by pr.name
    ), '[]'::jsonb)
    into v_stock
    from public.vehicle_stock vs
    join public.products pr on pr.id = vs.product_id
    where vs.vehicle_id = v_line.vehicle_id
      and vs.quantity > 0
      and pr.is_active = true;
  else
    -- لا توجد رحلة نشطة: نعرض المخزون العام للعميل
    select coalesce(jsonb_agg(
      jsonb_build_object(
        'id', cs.product_id,
        'vehicle_id', '',
        'product_id', cs.product_id,
        'quantity', cs.quantity,
        'products', to_jsonb(pr)
      ) order by pr.name
    ), '[]'::jsonb)
    into v_stock
    from public.central_stock cs
    join public.products pr on pr.id = cs.product_id
    where cs.quantity > 0
      and pr.is_active = true;
  end if;

  return jsonb_build_object(
    'profile', to_jsonb(v_profile),
    'shop', to_jsonb(v_shop),
    'line', to_jsonb(v_line),
    'vehicle', to_jsonb(v_vehicle),
    'distributor', to_jsonb(v_dist),
    'stock', v_stock
  );
end;
$$;

-- 2) تحديث طلب الفاتورة: يذهب للموزع أثناء الرحلة، وللإدارة عند عدم وجود رحلة
create or replace function public.customer_request_invoice(
  p_items jsonb,
  p_notes text default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_profile    public.profiles;
  v_shop       public.shops;
  v_line       public.distribution_lines;
  v_has_trip   boolean := false;
  v_dist_id    uuid;
  v_request_id uuid;
  v_item       jsonb;
  v_product    public.products;
  v_qty        integer;
  v_unit_price numeric(12, 2);
  v_count      integer := 0;
begin
  select * into v_profile from public.profiles where id = auth.uid();
  if v_profile.id is null or v_profile.role <> 'customer' then
    raise exception 'غير مصرح: هذه العملية للعملاء فقط';
  end if;
  if v_profile.shop_id is null then
    raise exception 'حسابك غير مرتبط بمحل بعد — تواصل مع الإدارة';
  end if;

  select * into v_shop from public.shops where id = v_profile.shop_id;
  if v_shop.line_id is not null then
    select * into v_line from public.distribution_lines where id = v_shop.line_id;
  end if;

  if v_line.id is not null and v_line.is_active and v_line.vehicle_id is not null then
    v_has_trip := true;
    select a.distributor_id into v_dist_id
    from public.vehicle_assignments a
    where a.vehicle_id = v_line.vehicle_id
      and a.status = 'active'
    limit 1;
  end if;

  if p_items is null or jsonb_array_length(p_items) = 0 then
    raise exception 'اختر صنفاً واحداً على الأقل';
  end if;

  insert into public.invoice_requests (
    shop_id,
    customer_id,
    line_id,
    vehicle_id,
    distributor_id,
    status,
    notes
  ) values (
    v_shop.id,
    auth.uid(),
    case when v_has_trip then v_line.id else null end,
    case when v_has_trip then v_line.vehicle_id else null end,
    case when v_has_trip then v_dist_id else null end,
    'pending',
    nullif(trim(p_notes), '')
  )
  returning id into v_request_id;

  for v_item in select * from jsonb_array_elements(p_items) loop
    v_qty := coalesce((v_item->>'quantity')::integer, 0);
    if v_qty <= 0 then
      raise exception 'الكمية يجب أن تكون أكبر من صفر';
    end if;

    select * into v_product from public.products where id = (v_item->>'product_id')::uuid;
    if v_product.id is null then
      raise exception 'أحد الأصناف غير موجود';
    end if;

    v_unit_price := case
      when v_product.discount_price is not null
       and v_product.discount_price > 0
       and v_product.discount_price < v_product.default_price
      then v_product.discount_price
      else v_product.default_price
    end;

    insert into public.invoice_request_items (
      request_id, product_id, product_name, quantity, unit_price
    ) values (
      v_request_id, v_product.id, v_product.name, v_qty, v_unit_price
    );
    v_count := v_count + 1;
  end loop;

  if v_has_trip and v_dist_id is not null then
    insert into public.notifications (
      target_role, recipient_id, type, title, body, data
    ) values (
      'distributor',
      v_dist_id,
      'invoice_request',
      'طلب فاتورة جديد من ' || v_shop.name,
      'طلب العميل إنشاء فاتورة تحتوي على ' || v_count || ' أصناف',
      jsonb_build_object(
        'request_id', v_request_id,
        'shop_id', v_shop.id,
        'shop_name', v_shop.name,
        'line_id', v_line.id
      )
    );
  else
    insert into public.notifications (
      target_role, recipient_id, type, title, body, data
    ) values (
      'admin',
      null,
      'invoice_request',
      'طلب فاتورة جديد للإدارة من ' || v_shop.name,
      'طلب العميل إنشاء فاتورة من المخزون العام (' || v_count || ' أصناف)',
      jsonb_build_object(
        'request_id', v_request_id,
        'shop_id', v_shop.id,
        'shop_name', v_shop.name
      )
    );
  end if;

  return v_request_id;
end;
$$;

-- 3) اعتماد طلب العميل من المخزون العام بواسطة الإدارة
create or replace function public.admin_convert_invoice_request(
  p_request_id uuid
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_req        public.invoice_requests;
  v_item       public.invoice_request_items;
  v_cs_qty     integer;
  v_subtotal   numeric(14, 2) := 0;
  v_invoice_id uuid;
begin
  if not public.is_admin() then
    raise exception 'غير مصرح: هذه العملية للإدارة فقط';
  end if;

  select * into v_req from public.invoice_requests where id = p_request_id for update;
  if v_req.id is null then
    raise exception 'الطلب غير موجود';
  end if;
  if v_req.status <> 'pending' then
    raise exception 'تمت معالجة هذا الطلب مسبقاً';
  end if;

  for v_item in
    select * from public.invoice_request_items where request_id = v_req.id
  loop
    select quantity into v_cs_qty
      from public.central_stock
     where product_id = v_item.product_id
     for update;

    if coalesce(v_cs_qty, 0) < v_item.quantity then
      raise exception 'الكمية غير كافية في المخزون العام للصنف: %', v_item.product_name;
    end if;

    v_subtotal := v_subtotal + (v_item.quantity * v_item.unit_price);
  end loop;

  insert into public.invoices (
    shop_id,
    distributor_id,
    status,
    subtotal,
    discount,
    total,
    payment_status,
    paid_amount,
    notes
  ) values (
    v_req.shop_id,
    auth.uid(),
    'draft',
    v_subtotal,
    0,
    v_subtotal,
    'unpaid',
    0,
    v_req.notes
  )
  returning id into v_invoice_id;

  for v_item in
    select * from public.invoice_request_items where request_id = v_req.id
  loop
    insert into public.invoice_items (
      invoice_id, product_id, product_name, quantity, unit_price
    ) values (
      v_invoice_id,
      v_item.product_id,
      v_item.product_name,
      v_item.quantity,
      v_item.unit_price
    );

    update public.central_stock
       set quantity = quantity - v_item.quantity,
           updated_at = now()
     where product_id = v_item.product_id
    returning quantity into v_cs_qty;

    insert into public.stock_movements (
      movement_type, product_id, quantity, invoice_id, central_stock_after, note, created_by
    ) values (
      'sale', v_item.product_id, -v_item.quantity, v_invoice_id, v_cs_qty,
      'اعتماد طلب عميل من المخزون العام', auth.uid()
    );
  end loop;

  update public.invoices
     set status = 'approved',
         approved_at = now(),
         updated_at = now()
   where id = v_invoice_id;

  update public.invoice_requests
     set status = 'converted',
         invoice_id = v_invoice_id,
         updated_at = now()
   where id = v_req.id;

  insert into public.notifications (
    target_role, recipient_id, type, title, body, data
  ) values (
    'customer',
    v_req.customer_id,
    'invoice_request_converted',
    'تم اعتماد فاتورتك من الإدارة',
    'تم تجهيز الفاتورة من المخزون العام ويمكنك الآن سحبها أو طباعتها بصيغة PDF.',
    jsonb_build_object(
      'request_id', v_req.id,
      'invoice_id', v_invoice_id
    )
  );

  return v_invoice_id;
end;
$$;

grant execute on function public.admin_convert_invoice_request(uuid) to authenticated;
