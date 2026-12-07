-- ============================================================
--  مسار (Masar) — الملف 15 : إنشاء الحسابات من الإدارة فقط + ربط المحل
--  يُنفَّذ في Supabase → SQL Editor
-- ============================================================

create extension if not exists pgcrypto;

create or replace function public.admin_create_user(
  p_email     text,
  p_password  text,
  p_full_name text,
  p_phone     text default null,
  p_role      text default 'distributor',
  p_shop_id   uuid default null
)
returns public.profiles
language plpgsql
security definer
set search_path = public, auth, extensions
as $$
declare
  v_email   text := lower(trim(coalesce(p_email, '')));
  v_name    text := trim(coalesce(p_full_name, ''));
  v_phone   text := nullif(trim(coalesce(p_phone, '')), '');
  v_user_id uuid;
  v_profile public.profiles;
begin
  if not public.is_admin() then
    raise exception 'غير مصرح: إنشاء الحسابات للإدارة فقط';
  end if;

  if v_email = '' or position('@' in v_email) = 0 then
    raise exception 'أدخل بريداً إلكترونياً صحيحاً';
  end if;

  if coalesce(length(p_password), 0) < 6 then
    raise exception 'كلمة المرور يجب أن تكون 6 أحرف على الأقل';
  end if;

  if v_name = '' then
    raise exception 'الاسم الكامل مطلوب';
  end if;

  if p_role not in ('admin', 'distributor', 'customer') then
    raise exception 'دور غير صالح: %', p_role;
  end if;

  if exists (select 1 from auth.users u where lower(u.email) = v_email) then
    raise exception 'البريد الإلكتروني مسجل مسبقاً';
  end if;

  v_user_id := gen_random_uuid();

  insert into auth.users (
    instance_id,
    id,
    aud,
    role,
    email,
    encrypted_password,
    email_confirmed_at,
    raw_app_meta_data,
    raw_user_meta_data,
    created_at,
    updated_at,
    confirmation_token,
    email_change,
    email_change_token_new,
    email_change_token_current,
    recovery_token,
    reauthentication_token,
    phone_change,
    phone_change_token,
    is_sso_user,
    email_change_confirm_status
  ) values (
    '00000000-0000-0000-0000-000000000000',
    v_user_id,
    'authenticated',
    'authenticated',
    v_email,
    crypt(p_password, gen_salt('bf', 10)),
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    jsonb_build_object('full_name', v_name, 'phone', v_phone),
    now(),
    now(),
    '',
    '',
    '',
    '',
    '',
    '',
    '',
    '',
    false,
    0
  );

  insert into auth.identities (
    id,
    user_id,
    identity_data,
    provider,
    provider_id,
    last_sign_in_at,
    created_at,
    updated_at
  ) values (
    gen_random_uuid(),
    v_user_id,
    jsonb_build_object(
      'sub', v_user_id::text,
      'email', v_email,
      'email_verified', true,
      'phone_verified', false
    ),
    'email',
    v_user_id::text,
    now(),
    now(),
    now()
  );

  update public.profiles
     set full_name = v_name,
         phone     = v_phone,
         role      = p_role,
         shop_id   = case when p_role = 'customer' then p_shop_id else null end,
         is_active = true
   where id = v_user_id
  returning * into v_profile;

  return v_profile;
end;
$$;

grant execute on function public.admin_create_user(text, text, text, text, text, uuid) to authenticated;
