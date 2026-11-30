-- ============================================================
--  مسار (Masar) — الملف 28 : حفظ ملخص الرحلة الكامل (المسافة، المبيعات، عدد الفواتير، المصاريف)
--  يُنفَّذ في Supabase → SQL Editor
-- ============================================================

alter table public.routes
  add column if not exists invoices_count  integer not null default 0,
  add column if not exists total_sales     numeric(14, 2) not null default 0,
  add column if not exists total_collected numeric(14, 2) not null default 0,
  add column if not exists total_expenses  numeric(14, 2) not null default 0;

-- دالة إعادة احتساب ملخص رحلة محددة
create or replace function public.recompute_route_summary(p_route_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_inv_count  integer := 0;
  v_sales      numeric(14, 2) := 0;
  v_collected  numeric(14, 2) := 0;
  v_expenses   numeric(14, 2) := 0;
begin
  if p_route_id is null then
    return;
  end if;

  select count(*)::integer,
         coalesce(sum(total), 0),
         coalesce(sum(paid_amount), 0)
    into v_inv_count, v_sales, v_collected
    from public.invoices
   where route_id = p_route_id
     and status not in ('draft', 'cancelled');

  select coalesce(sum(amount), 0)
    into v_expenses
    from public.expenses
   where route_id = p_route_id;

  update public.routes
     set invoices_count  = v_inv_count,
         total_sales     = v_sales,
         total_collected = v_collected,
         total_expenses  = v_expenses
   where id = p_route_id;
end;
$$;

-- Trigger على الفواتير لتحديث ملخص الرحلة تلقائياً
create or replace function public.trg_sync_route_summary_from_invoices()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if tg_op in ('UPDATE', 'DELETE') and old.route_id is not null then
    perform public.recompute_route_summary(old.route_id);
  end if;
  if tg_op in ('INSERT', 'UPDATE') and new.route_id is not null then
    perform public.recompute_route_summary(new.route_id);
  end if;
  return coalesce(new, old);
end;
$$;

drop trigger if exists trg_invoices_sync_route_summary on public.invoices;
create trigger trg_invoices_sync_route_summary
after insert or update or delete
on public.invoices
for each row
execute function public.trg_sync_route_summary_from_invoices();

-- Trigger على المصاريف لتحديث ملخص الرحلة تلقائياً
create or replace function public.trg_sync_route_summary_from_expenses()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if tg_op in ('UPDATE', 'DELETE') and old.route_id is not null then
    perform public.recompute_route_summary(old.route_id);
  end if;
  if tg_op in ('INSERT', 'UPDATE') and new.route_id is not null then
    perform public.recompute_route_summary(new.route_id);
  end if;
  return coalesce(new, old);
end;
$$;

drop trigger if exists trg_expenses_sync_route_summary on public.expenses;
create trigger trg_expenses_sync_route_summary
after insert or update or delete
on public.expenses
for each row
execute function public.trg_sync_route_summary_from_expenses();

-- تحديث ملخص جميع الرحلات السابقة
do $$
declare
  v_r record;
begin
  for v_r in select id from public.routes loop
    perform public.recompute_route_summary(v_r.id);
  end loop;
end;
$$;
