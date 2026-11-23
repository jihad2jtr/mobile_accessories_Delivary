-- ============================================================
--  مسار (Masar) — الملف 06 : جدول المصروفات (Expenses)
--  لإدارة مصروفات المندوبين وتكاليف السيارات ومتابعتها من الإدارة
-- ============================================================

-- 1) جدول المصروفات
create table if not exists public.expenses (
  id             uuid primary key default gen_random_uuid(),
  distributor_id uuid not null references public.profiles(id) on delete cascade,
  vehicle_id     uuid references public.vehicles(id) on delete set null,
  route_id       uuid references public.routes(id) on delete set null,
  category       text not null default 'other' check (category in ('fuel', 'maintenance', 'food', 'wash', 'other')),
  title          text not null,
  amount         numeric(14,2) not null check (amount > 0),
  notes          text,
  expense_date   date not null default current_date,
  created_at     timestamptz not null default now()
);

-- 2) الفهارس لتحسين سرعة الاستعلام
create index if not exists idx_expenses_distributor on public.expenses(distributor_id, expense_date desc);
create index if not exists idx_expenses_date on public.expenses(expense_date desc);
create index if not exists idx_expenses_vehicle on public.expenses(vehicle_id);
create index if not exists idx_expenses_route on public.expenses(route_id);

-- 3) تفعيل سياسات الأمان على مستوى الصف (RLS)
alter table public.expenses enable row level security;

-- القراءة: المندوب يقرأ مصروفاته، والأدمن يقرأ كل المصروفات
drop policy if exists p_expenses_select on public.expenses;
create policy p_expenses_select on public.expenses
for select to authenticated
using (public.is_admin() or distributor_id = auth.uid());

-- الإضافة: المندوب يضيف مصروفه، والأدمن يمكنه الإضافة لأي مندوب
drop policy if exists p_expenses_insert on public.expenses;
create policy p_expenses_insert on public.expenses
for insert to authenticated
with check (public.is_admin() or distributor_id = auth.uid());

-- التعديل: المندوب يعدل مصروفاته المسجلة لنفس اليوم فقط، والأدمن في أي وقت
drop policy if exists p_expenses_update on public.expenses;
create policy p_expenses_update on public.expenses
for update to authenticated
using (public.is_admin() or (distributor_id = auth.uid() and expense_date = current_date))
with check (public.is_admin() or (distributor_id = auth.uid() and expense_date = current_date));

-- الحذف: المندوب يحذف مصروفه لنفس اليوم فقط، والأدمن في أي وقت
drop policy if exists p_expenses_delete on public.expenses;
create policy p_expenses_delete on public.expenses
for delete to authenticated
using (public.is_admin() or (distributor_id = auth.uid() and expense_date = current_date));

-- 4) دالة إضافة مصروف مع إشعار تلقائي للإدارة
create or replace function public.create_expense(
  p_title        text,
  p_amount       numeric,
  p_category     text default 'other',
  p_notes        text default null,
  p_vehicle_id   uuid default null,
  p_route_id     uuid default null,
  p_expense_date date default current_date
)
returns public.expenses
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid       uuid := auth.uid();
  v_expense   public.expenses;
  v_dist_name text;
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

  insert into public.expenses
    (distributor_id, vehicle_id, route_id, category, title, amount, notes, expense_date)
  values
    (v_uid, p_vehicle_id, p_route_id, coalesce(p_category, 'other'), trim(p_title), p_amount, trim(p_notes), coalesce(p_expense_date, current_date))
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

grant select, insert, update, delete on public.expenses to authenticated;
grant execute on function public.create_expense(text, numeric, text, text, uuid, uuid, date) to authenticated;

-- 5) إضافة الجدول للتحديث اللحظي (Realtime)
alter table public.expenses replica identity full;

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
     where pubname = 'supabase_realtime'
       and schemaname = 'public'
       and tablename = 'expenses'
  ) then
    execute 'alter publication supabase_realtime add table public.expenses';
  end if;
end;
$$;
