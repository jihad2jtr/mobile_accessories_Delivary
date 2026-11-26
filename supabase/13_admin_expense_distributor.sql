-- ============================================================
-- مسار (Masar) — الملف 13 : إلزام الإدارة بتحديد المندوب عند تسجيل المصروف
-- ============================================================

create or replace function public.create_expense(
  p_title          text,
  p_amount         numeric,
  p_category       text default 'other',
  p_notes          text default null,
  p_vehicle_id     uuid default null,
  p_route_id       uuid default null,
  p_expense_date   date default current_date,
  p_distributor_id uuid default null
)
returns public.expenses
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid            uuid := auth.uid();
  v_target_dist_id uuid;
  v_expense        public.expenses;
  v_dist_name      text;
begin
  if v_uid is null then
    raise exception 'يجب تسجيل الدخول';
  end if;

  if p_amount is null or p_amount <= 0 then
    raise exception 'مبلغ المصروف يجب أن يكون أكبر من صفر';
  end if;

  if trim(p_title) = '' then
    raise exception 'يجب كتابة بيان المصروف';
  end if;

  if public.is_admin() then
    if p_distributor_id is null then
      raise exception 'يجب تحديد المندوب لتسجيل المصروف';
    end if;
    if not exists (select 1 from public.profiles where id = p_distributor_id) then
      raise exception 'المندوب المحدد غير موجود';
    end if;
    v_target_dist_id := p_distributor_id;
  else
    v_target_dist_id := v_uid;
  end if;

  insert into public.expenses
    (distributor_id, vehicle_id, route_id, category, title, amount, notes, expense_date)
  values
    (v_target_dist_id, p_vehicle_id, p_route_id, coalesce(p_category, 'other'), trim(p_title), p_amount, trim(p_notes), coalesce(p_expense_date, current_date))
  returning * into v_expense;

  -- إشعار الإدارة فور تسجيل أي مصروف من قبل المندوب
  if not public.is_admin() then
    select full_name into v_dist_name from public.profiles where id = v_uid;
    insert into public.notifications (target_role, recipient_id, type, title, body, data)
    values (
      'admin',
      null,
      'expense_created',
      'مصروف جديد من المندوب',
      'سجل المندوب «' || coalesce(v_dist_name, 'المندوب') || '» مصاريف بقيمة ' || p_amount::text || ' (' || trim(p_title) || ')',
      jsonb_build_object(
        'expense_id', v_expense.id,
        'distributor_id', v_uid,
        'amount', p_amount,
        'category', p_category,
        'title', trim(p_title)
      )
    );
  end if;

  return v_expense;
end;
$$;

grant execute on function public.create_expense(text, numeric, text, text, uuid, uuid, date, uuid) to authenticated;
