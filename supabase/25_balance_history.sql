-- ============================================================
--  مسار (Masar) — الملف 25 : سجل تغييرات رصيد العميل
--  يُنفَّذ في Supabase → SQL Editor
-- ============================================================

create table if not exists public.customer_balance_logs (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null references public.profiles(id) on delete cascade,
  amount_delta  numeric(14, 2) not null,
  balance_after numeric(14, 2) not null,
  source        text not null default 'manual', -- manual | invoice | reset
  invoice_id    uuid references public.invoices(id) on delete set null,
  note          text,
  created_by    uuid references public.profiles(id) on delete set null default auth.uid(),
  created_at    timestamptz not null default now()
);

create index if not exists idx_customer_balance_logs_user_date
  on public.customer_balance_logs (user_id, created_at desc);

alter table public.customer_balance_logs enable row level security;

drop policy if exists p_balance_logs_select on public.customer_balance_logs;
create policy p_balance_logs_select on public.customer_balance_logs
for select to authenticated
using (public.is_admin() or user_id = auth.uid());

drop policy if exists p_balance_logs_admin_insert on public.customer_balance_logs;
create policy p_balance_logs_admin_insert on public.customer_balance_logs
for insert to authenticated
with check (public.is_admin());

grant select, insert on public.customer_balance_logs to authenticated;

-- إزالة النسخة القديمة ذات المعاملين لتجنب تعارض التحميل الزائد في PostgREST
drop function if exists public.admin_set_user_balance(uuid, numeric);

-- تحديث دالة تعديل الرصيد لتسجيل حركة في سجل الرصيد
create or replace function public.admin_set_user_balance(
  p_user_id uuid,
  p_balance numeric,
  p_note    text default null
)
returns public.profiles
language plpgsql
security definer
set search_path = public
as $$
declare
  v_old_balance numeric(14, 2) := 0;
  v_new_balance numeric(14, 2) := coalesce(p_balance, 0);
  v_row         public.profiles;
begin
  if not public.is_admin() then
    raise exception 'غير مصرح: تعديل الرصيد للإدارة فقط';
  end if;

  select coalesce(customer_balance, 0)
    into v_old_balance
    from public.profiles
   where id = p_user_id;

  if not found then
    raise exception 'المستخدم غير موجود';
  end if;

  update public.profiles
     set customer_balance = v_new_balance,
         updated_at = now()
   where id = p_user_id
  returning * into v_row;

  insert into public.customer_balance_logs (
    user_id, amount_delta, balance_after, source, note, created_by
  ) values (
    p_user_id,
    v_new_balance - v_old_balance,
    v_new_balance,
    case when v_new_balance = 0 then 'reset' else 'manual' end,
    coalesce(nullif(trim(p_note), ''), case when v_new_balance = 0 then 'تصفير الرصيد من الإدارة' else 'تعديل يدوي من الإدارة' end),
    auth.uid()
  );

  return v_row;
end;
$$;

revoke all on function public.admin_set_user_balance(uuid, numeric, text) from public, anon;
grant execute on function public.admin_set_user_balance(uuid, numeric, text) to authenticated;

-- تحديث Trigger الفواتير ليسجل أيضاً في سجل الرصيد عند تغير دين الفاتورة
create or replace function public.sync_invoice_debt_to_customer_balance()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_prev_applied numeric(14, 2) := 0;
  v_target_debt  numeric(14, 2) := 0;
  v_delta        numeric(14, 2) := 0;
  v_cust         record;
  v_new_bal      numeric(14, 2);
begin
  if tg_op = 'UPDATE' then
    v_prev_applied := coalesce(old.balance_applied_debt, 0);
  else
    v_prev_applied := 0;
  end if;

  if new.status not in ('draft', 'cancelled') then
    v_target_debt := greatest(coalesce(new.remaining_amount, 0), 0);
  else
    v_target_debt := 0;
  end if;

  v_delta := v_target_debt - v_prev_applied;

  if v_delta <> 0 and new.shop_id is not null then
    for v_cust in
      select id, coalesce(customer_balance, 0) as bal
        from public.profiles
       where shop_id = new.shop_id
         and role = 'customer'
    loop
      v_new_bal := v_cust.bal - v_delta;
      update public.profiles
         set customer_balance = v_new_bal,
             updated_at = now()
       where id = v_cust.id;

      insert into public.customer_balance_logs (
        user_id, amount_delta, balance_after, source, invoice_id, note, created_by
      ) values (
        v_cust.id,
        -v_delta,
        v_new_bal,
        'invoice',
        new.id,
        'فاتورة #' || coalesce(new.invoice_number::text, left(new.id::text, 8)),
        auth.uid()
      );
    end loop;
  end if;

  new.balance_applied_debt := v_target_debt;
  return new;
end;
$$;

-- تحديث كاش PostgREST فوراً
notify pgrst, 'reload schema';
