-- ============================================================
--  مسار (Masar) — الملف 31 : قسم الجوالات (للإدارة وعرض العميل)
--  يُنفَّذ في Supabase → SQL Editor
-- ============================================================

create table if not exists public.phones (
  id          uuid primary key default gen_random_uuid(),
  brand       text not null,
  model_name  text not null,
  price       numeric not null default 0 check (price >= 0),
  ram         text not null,
  storage     text not null,
  is_active   boolean not null default true,
  created_by  uuid references public.profiles(id) on delete set null default auth.uid(),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create index if not exists idx_phones_brand on public.phones (brand);
create index if not exists idx_phones_active on public.phones (is_active);

drop trigger if exists trg_phones_updated_at on public.phones;
create trigger trg_phones_updated_at
before update on public.phones
for each row execute function public.set_updated_at();

alter table public.phones enable row level security;

drop policy if exists p_phones_select on public.phones;
create policy p_phones_select on public.phones
for select to authenticated
using (true);

drop policy if exists p_phones_admin_all on public.phones;
create policy p_phones_admin_all on public.phones
for all to authenticated
using (public.is_admin())
with check (public.is_admin());

grant select, insert, update, delete on public.phones to authenticated;
