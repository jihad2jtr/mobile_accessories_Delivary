-- ============================================================
--  مسار (Masar) — الملف 04 : التحديث اللحظي (Realtime)
--  يُنفَّذ بعد 03_functions.sql
-- ============================================================
--  الجداول المُفعَّلة للتحديث اللحظي:
--   • notifications           → شارات وعدّاد الإشعارات
--   • vehicle_live_locations  → موقع السيارة على خريطة الإدارة
--   • invoices                → تحديث قائمة الفواتير لحظياً
--   • vehicle_stock           → تحديث مخزون السيارة لدى المندوب
--   • routes                  → حالة الرحلات
-- ============================================================

-- إعادة هوية النسخ الكاملة حتى يصل الصف كاملاً عند التحديث
alter table public.vehicle_live_locations replica identity full;
alter table public.invoices              replica identity full;
alter table public.vehicle_stock         replica identity full;
alter table public.expenses              replica identity full;

do $$
declare
  t text;
  v_tables text[] := array[
    'notifications',
    'vehicle_live_locations',
    'invoices',
    'vehicle_stock',
    'routes',
    'vehicle_assignments',
    'shops',
    'expenses'
  ];
begin
  foreach t in array v_tables loop
    if not exists (
      select 1 from pg_publication_tables
       where pubname = 'supabase_realtime'
         and schemaname = 'public'
         and tablename = t
    ) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end;
$$;

-- ============================================================
--  نهاية الملف 04
-- ============================================================
