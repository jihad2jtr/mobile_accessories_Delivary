-- ============================================================
--  مسار (Masar) — الملف 21 : حفظ رمز FCM لكل مستخدم
--  يُنفَّذ في Supabase → SQL Editor
-- ============================================================

alter table public.profiles
  add column if not exists fcm_token text;

create index if not exists idx_profiles_fcm_token
  on public.profiles (id)
  where fcm_token is not null;

create or replace function public.update_my_fcm_token(
  p_token text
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
     set fcm_token = nullif(trim(coalesce(p_token, '')), '')
   where id = auth.uid();
end;
$$;

grant execute on function public.update_my_fcm_token(text) to authenticated;
