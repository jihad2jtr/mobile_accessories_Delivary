-- ==========================================================
-- 35_series_products.sql
-- دعم منتجات السيريهات (منتج واحد بعدة موديلات مدعومة + حد أدنى للطلب)
-- ==========================================================

alter table public.products
  add column if not exists is_series boolean not null default false;

alter table public.products
  add column if not exists series_models jsonb not null default '[]'::jsonb;

alter table public.products
  add column if not exists min_order_qty integer not null default 1;

alter table public.products
  drop constraint if exists products_min_order_qty_check;

alter table public.products
  add constraint products_min_order_qty_check check (min_order_qty >= 1);

comment on column public.products.is_series is 'هل المنتج عبارة عن سيريه (يدعم اختيار أعداد من موديلات متعددة)';
comment on column public.products.series_models is 'قائمة أسماء الموديلات المدعومة لهذا المنتج (JSON array of strings)';
comment on column public.products.min_order_qty is 'الحد الأدنى للكمية الإجمالية للطلب من هذا المنتج';
