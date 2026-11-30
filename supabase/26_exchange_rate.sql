-- ============================================================
--  مسار (Masar) — الملف 26 : سعر صرف الدولار (USD/SYP)
--  يُنفَّذ في Supabase → SQL Editor
-- ============================================================

insert into public.app_settings (key, value)
values ('usd_syp_rate', '159')
on conflict (key) do nothing;
