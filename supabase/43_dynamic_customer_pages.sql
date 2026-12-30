-- ============================================================
--  مسار (Masar) — الملف 43 :
--    صفحات المتجر الديناميكية للعميل (إضافة صفحات وتخصيص التصنيفات والمنتجات)
--  يُنفَّذ في Supabase → SQL Editor
-- ============================================================

create table if not exists public.customer_store_pages (
  id                    uuid primary key default gen_random_uuid(),
  slug                  text unique,
  title                 text not null,
  subtitle              text,
  icon_name             text not null default 'category',
  page_type             text not null default 'custom'
                        check (page_type in ('custom', 'stock', 'phones')),
  categories            jsonb not null default '[]'::jsonb,
  excluded_categories   jsonb not null default '[]'::jsonb,
  product_ids           jsonb not null default '[]'::jsonb,
  allow_unlimited_order boolean not null default true,
  sort_order            integer not null default 0,
  is_visible            boolean not null default true,
  is_system             boolean not null default false,
  created_by            uuid references public.profiles(id) on delete set null default auth.uid(),
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now()
);

drop trigger if exists trg_customer_store_pages_updated_at on public.customer_store_pages;
create trigger trg_customer_store_pages_updated_at
before update on public.customer_store_pages
for each row execute function public.set_updated_at();

create index if not exists idx_customer_store_pages_order
  on public.customer_store_pages (is_visible, sort_order, created_at);

alter table public.customer_store_pages enable row level security;

drop policy if exists p_customer_store_pages_select on public.customer_store_pages;
create policy p_customer_store_pages_select on public.customer_store_pages
for select to authenticated
using (is_visible = true or public.is_admin());

drop policy if exists p_customer_store_pages_admin_all on public.customer_store_pages;
create policy p_customer_store_pages_admin_all on public.customer_store_pages
for all to authenticated
using (public.is_admin())
with check (public.is_admin());

grant select, insert, update, delete on public.customer_store_pages to authenticated;

-- بذور افتراضية مطابقة للصفحات الأربع الحالية (يمكن تعديلها أو إضافة صفحات جديدة بجانبها)
insert into public.customer_store_pages (
  slug, title, subtitle, icon_name, page_type,
  categories, excluded_categories, product_ids,
  allow_unlimited_order, sort_order, is_visible, is_system
)
values
  (
    'all_products',
    'اكسسوارات الهواتف',
    'عرض جميع الإكسسوارات مع إمكانية الطلب بأي كمية',
    'inventory_2',
    'custom',
    '[]'::jsonb,
    '["كاميرا","راوتر","باور نت","لاقظ نت","لاقط نت","كبل نت","معدات نت","معدات اخرى"]'::jsonb,
    '[]'::jsonb,
    true,
    10,
    true,
    false
  ),
  (
    'other_products',
    'منتجات أخرى',
    'كاميرات وراوترات ومعدات الشبكة والأجهزة الأخرى',
    'devices_other',
    'custom',
    '["كاميرا","راوتر","باور نت","لاقظ نت","لاقط نت","كبل نت","معدات نت","معدات اخرى"]'::jsonb,
    '[]'::jsonb,
    '[]'::jsonb,
    true,
    20,
    true,
    false
  ),
  (
    'accessories',
    'المتوفر حالياً',
    'الأصناف المتوفرة في مخزون السيارة أو المخزن الرئيسي',
    'headphones',
    'stock',
    '[]'::jsonb,
    '[]'::jsonb,
    '[]'::jsonb,
    false,
    30,
    true,
    false
  ),
  (
    'phones',
    'أسعار الجوالات',
    'نشرة أسعار الجوالات والمواصفات اليومية',
    'smartphone',
    'phones',
    '[]'::jsonb,
    '[]'::jsonb,
    '[]'::jsonb,
    false,
    40,
    true,
    true
  )
on conflict (slug) do nothing;
