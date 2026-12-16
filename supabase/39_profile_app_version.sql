-- ============================================================
--  مسار (Masar) — الملف 39 :
--   تسجيل إصدار التطبيق الحالي لكل مستخدم في جدول profiles
--   ليظهر في صفحة المستخدمين لدى الإدارة
--  يُنفَّذ في Supabase → SQL Editor
-- ============================================================

alter table public.profiles
  add column if not exists app_version text;

drop function if exists public.update_my_last_seen();

create or replace function public.update_my_last_seen(
  p_app_version text default null
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    return;
  end if;

  update public.profiles
     set last_seen_at = now(),
         app_version  = coalesce(nullif(trim(p_app_version), ''), app_version)
   where id = auth.uid();
end;
$$;

grant execute on function public.update_my_last_seen(text) to authenticated;
