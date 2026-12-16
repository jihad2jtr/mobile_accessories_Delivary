-- ==========================================================
-- 37_grant_service_role_profiles_select.sql
-- إصلاح خطأ 403 داخل Edge Function `send-push-notification`:
-- كان الدور service_role يفتقد صلاحية SELECT على public.profiles
-- مما يمنع قراءة fcm_token عند إرسال أي إشعار خاص (recipient_id).
-- ==========================================================

grant select on table public.profiles to service_role;
