-- ============================================================
--  مسار (Masar) — الملف 38 :
--   إسناد طلب فاتورة العميل (المباشر للإدارة) إلى مندوب معيّن
--   ليقوم المندوب باعتمادها وتحويلها إلى فاتورة من مخزون سيارته
--  يُنفَّذ في Supabase → SQL Editor
-- ============================================================

create or replace function public.admin_assign_invoice_request(
  p_request_id     uuid,
  p_distributor_id uuid
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_req        public.invoice_requests;
  v_dist       public.profiles;
  v_vehicle_id uuid;
  v_shop_name  text;
begin
  if not public.is_admin() then
    raise exception 'غير مصرح: هذه العملية للإدارة فقط';
  end if;

  select * into v_req
  from public.invoice_requests
  where id = p_request_id
  for update;

  if v_req.id is null then
    raise exception 'الطلب غير موجود';
  end if;

  if v_req.status <> 'pending' then
    raise exception 'تمت معالجة هذا الطلب مسبقاً';
  end if;

  select * into v_dist
  from public.profiles
  where id = p_distributor_id;

  if v_dist.id is null or v_dist.role <> 'distributor' or not v_dist.is_active then
    raise exception 'المندوب غير موجود أو غير نشط';
  end if;

  -- البحث عن السيارة النشطة للمندوب إن وُجدت
  select a.vehicle_id into v_vehicle_id
  from public.vehicle_assignments a
  where a.distributor_id = p_distributor_id
    and a.status = 'active'
  order by a.assigned_at desc
  limit 1;

  update public.invoice_requests
     set distributor_id = p_distributor_id,
         vehicle_id     = v_vehicle_id,
         updated_at     = now()
   where id = p_request_id;

  select name into v_shop_name
  from public.shops
  where id = v_req.shop_id;

  insert into public.notifications (
    target_role,
    recipient_id,
    type,
    title,
    body,
    data
  ) values (
    'distributor',
    p_distributor_id,
    'invoice_request',
    'تم إسناد طلب فاتورة لك' || coalesce(' من ' || v_shop_name, ''),
    'أسندت الإدارة طلب فاتورة عميل إليك لاعتماده من مخزونك.',
    jsonb_build_object(
      'request_id', v_req.id,
      'shop_id', v_req.shop_id,
      'shop_name', coalesce(v_shop_name, '')
    )
  );
end;
$$;

grant execute on function public.admin_assign_invoice_request(uuid, uuid) to authenticated;
