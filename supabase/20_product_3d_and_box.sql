-- ============================================================
--  مسار (Masar) — الملف 20 : رابط مجسم 3D (.glb) للمنتجات
--  يُنفَّذ في Supabase → SQL Editor
-- ============================================================

alter table public.products
  add column if not exists model_3d_url text;
