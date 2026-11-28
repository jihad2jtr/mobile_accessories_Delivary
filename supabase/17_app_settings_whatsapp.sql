-- ============================================================
--  مسار (Masar) — الملف 17 : إعدادات التطبيق (رقم واتساب لطلب إنشاء الحساب)
--  يُنفَّذ في Supabase → SQL Editor
-- ============================================================

create table if not exists public.app_settings (
  key        text primary key,
  value      text not null default '',
  updated_by uuid references public.profiles(id) on delete set null,
  updated_at timestamptz not null default now()
);

drop trigger if exists trg_app_settings_updated_at on public.app_settings;
create trigger trg_app_settings_updated_at
before update on public.app_settings
for each row execute function public.set_updated_at();

insert into public.app_settings (key, value)
values ('whatsapp_signup_phone', '')
on conflict (key) do nothing;

alter table public.app_settings enable row level security;

-- القراءة متاحة للجميع (بما في ذلك شاشة تسجيل الدخول قبل الدخول)
drop policy if exists p_app_settings_select on public.app_settings;
create policy p_app_settings_select on public.app_settings
for select to anon, authenticated
using (true);

-- التعديل للإدارة فقط
drop policy if exists p_app_settings_admin_all on public.app_settings;
create policy p_app_settings_admin_all on public.app_settings
for all to authenticated
using (public.is_admin())
with check (public.is_admin());

grant select on public.app_settings to anon, authenticated;
grant insert, update on public.app_settings to authenticated;

create or replace function public.admin_set_app_setting(
  p_key   text,
  p_value text
)
returns public.app_settings
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row public.app_settings;
begin
  if not public.is_admin() then
    raise exception 'غير مصرح: تعديل الإعدادات للإدارة فقط';
  end if;

  insert into public.app_settings (key, value, updated_by)
  values (trim(p_key), trim(coalesce(p_value, '')), auth.uid())
  on conflict (key) do update
    set value = excluded.value,
        updated_by = auth.uid(),
        updated_at = now()
  returning * into v_row;

  return v_row;
end;
$$;

grant execute on function public.admin_set_app_setting(text, text) to authenticated;
