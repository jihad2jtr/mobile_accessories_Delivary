-- ============================================================
--  مسار (Masar) — الملف 07 : تحديث المنتجات (الباركود وصور المنتجات)
--  إضافة دعم الباركود المستقل عن رمز المنتج (SKU) وصور المنتجات
--  ومنع التكرار في قاعدة البيانات
-- ============================================================

-- 1) إضافة عمودي الباركود ورابط الصورة في جدول المنتجات
alter table public.products add column if not exists barcode text;
alter table public.products add column if not exists image_url text;

-- 2) إنشاء فهارس فريدة لمنع تكرار الباركود ورمز المنتج
create unique index if not exists idx_products_barcode_unique 
on public.products(barcode) 
where barcode is not null and barcode <> '';

create unique index if not exists idx_products_sku_unique 
on public.products(sku) 
where sku is not null and sku <> '';

-- 3) إنشاء وعاء تخزين صور المنتجات في Supabase Storage
insert into storage.buckets (id, name, public)
values ('product-images', 'product-images', true)
on conflict (id) do update set public = true;

-- 4) سياسات أمان تخزين صور المنتجات (Storage Policies)
drop policy if exists "Public read product images" on storage.objects;
create policy "Public read product images"
on storage.objects for select to public
using (bucket_id = 'product-images');

drop policy if exists "Authenticated insert product images" on storage.objects;
create policy "Authenticated insert product images"
on storage.objects for insert to authenticated
with check (bucket_id = 'product-images');

drop policy if exists "Authenticated update product images" on storage.objects;
create policy "Authenticated update product images"
on storage.objects for update to authenticated
using (bucket_id = 'product-images');

drop policy if exists "Authenticated delete product images" on storage.objects;
create policy "Authenticated delete product images"
on storage.objects for delete to authenticated
using (bucket_id = 'product-images');
