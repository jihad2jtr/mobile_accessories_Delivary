-- ============================================================
--  مسار (Masar) — الملف 16 : تعديل البريد وكلمة المرور وبيانات المستخدم من الإدارة
--  يُنفَّذ في Supabase → SQL Editor
-- ============================================================

create extension if not exists pgcrypto;

create or replace function public.admin_get_user_email(
  p_user_id uuid
)
returns text
language plpgsql
stable
security definer
set search_path = public, auth
as $$
declare
  v_email text;
begin
  if not public.is_admin() then
    raise exception 'غير مصرح: هذه العملية للإدارة فقط';
  end if;

  select u.email into v_email
  from auth.users u
  where u.id = p_user_id;

  return v_email;
end;
$$;

create or replace function public.admin_update_user_credentials(
  p_user_id   uuid,
  p_email     text default null,
  p_password  text default null,
  p_full_name text default null,
  p_phone     text default null
)
returns public.profiles
language plpgsql
security definer
set search_path = public, auth, extensions
as $$
declare
  v_email   text := nullif(lower(trim(coalesce(p_email, ''))), '');
  v_pass    text := nullif(coalesce(p_password, ''), '');
  v_name    text := nullif(trim(coalesce(p_full_name, '')), '');
  v_phone   text := nullif(trim(coalesce(p_phone, '')), '');
  v_profile public.profiles;
begin
  if not public.is_admin() then
    raise exception 'غير مصرح: تعديل بيانات الدخول للإدارة فقط';
  end if;

  if not exists (select 1 from auth.users where id = p_user_id) then
    raise exception 'المستخدم غير موجود';
  end if;

  if v_email is not null then
    if position('@' in v_email) = 0 then
      raise exception 'أدخل بريداً إلكترونياً صحيحاً';
    end if;

    if exists (
      select 1 from auth.users u
      where u.id <> p_user_id
        and lower(u.email) = v_email
    ) then
      raise exception 'البريد الإلكتروني مستخدم لحساب آخر';
    end if;

    update auth.users
       set email = v_email,
           email_confirmed_at = now(),
           updated_at = now()
     where id = p_user_id;

    update auth.identities
       set identity_data = jsonb_set(identity_data, '{email}', to_jsonb(v_email)),
           updated_at = now()
     where user_id = p_user_id
       and provider = 'email';
  end if;

  if v_pass is not null then
    if length(v_pass) < 6 then
      raise exception 'كلمة المرور يجب أن تكون 6 أحرف على الأقل';
    end if;

    update auth.users
       set encrypted_password = crypt(v_pass, gen_salt('bf')),
           updated_at = now()
     where id = p_user_id;
  end if;

  update public.profiles
     set full_name = coalesce(v_name, full_name),
         phone     = case when p_phone is not null then v_phone else phone end
   where id = p_user_id
  returning * into v_profile;

  return v_profile;
end;
$$;

grant execute on function public.admin_get_user_email(uuid) to authenticated;
grant execute on function public.admin_update_user_credentials(uuid, text, text, text, text) to authenticated;
