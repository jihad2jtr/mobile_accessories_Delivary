-- ============================================================
--  مسار (Masar) — الملف 24 : رصيد العميل (من صفحة المستخدمين + دين الفواتير)
--  يُنفَّذ في Supabase → SQL Editor
-- ============================================================

-- 1) إضافة عمود الرصيد اليدوي في profiles (موجب = له في ذمتنا، سالب = عليه دين)
alter table public.profiles
  add column if not exists customer_balance numeric(14, 2) not null default 0;

-- 2) دالة تعديل رصيد المستخدم من صفحة المستخدمين (للإدارة فقط)
create or replace function public.admin_set_user_balance(
  p_user_id uuid,
  p_balance numeric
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
    raise exception 'غير مصرح: تعديل الرصيد للإدارة فقط';
  end if;

  update public.profiles
     set customer_balance = coalesce(p_balance, 0),
         updated_at = now()
   where id = p_user_id
  returning * into v_row;

  if v_row.id is null then
    raise exception 'المستخدم غير موجود';
  end if;

  return v_row;
end;
$$;

grant execute on function public.admin_set_user_balance(uuid, numeric) to authenticated;

-- 3) تحديث customer_get_my_line_context لإرجاع ملخص الرصيد (الرصيد اليدوي - متبقي الفواتير)
create or replace function public.customer_get_my_line_context()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_profile        public.profiles;
  v_shop           public.shops;
  v_line           public.distribution_lines;
  v_vehicle        public.vehicles;
  v_dist           public.profiles;
  v_stock          jsonb := '[]'::jsonb;
  v_manual_balance numeric(14, 2) := 0;
  v_invoices_debt  numeric(14, 2) := 0;
  v_net_balance    numeric(14, 2) := 0;
begin
  select * into v_profile from public.profiles where id = auth.uid();
  if v_profile.id is null then
    return jsonb_build_object('stock', '[]'::jsonb);
  end if;

  v_manual_balance := coalesce(v_profile.customer_balance, 0);

  if v_profile.shop_id is null then
    return jsonb_build_object(
      'profile', to_jsonb(v_profile),
      'stock', '[]'::jsonb,
      'manual_balance', v_manual_balance,
      'invoices_debt', 0,
      'net_balance', v_manual_balance
    );
  end if;

  -- حساب المتبقي من الفواتير غير المسددة للمحل (باستثناء الملغاة والمسودات)
  select coalesce(sum(i.remaining_amount), 0)
    into v_invoices_debt
    from public.invoices i
   where i.shop_id = v_profile.shop_id
     and i.status not in ('cancelled', 'draft')
     and i.remaining_amount > 0;

  v_net_balance := v_manual_balance - v_invoices_debt;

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
    'stock', v_stock,
    'manual_balance', v_manual_balance,
    'invoices_debt', v_invoices_debt,
    'net_balance', v_net_balance
  );
end;
$$;
