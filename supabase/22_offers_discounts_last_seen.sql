-- ============================================================
--  مسار (Masar) — الملف 22 :
--   1) آخر ظهور للمستخدمين (last_seen_at)
--   2) تخفيضات أسعار المنتجات (discount_price)
--   3) جدول العروض والتخفيضات (offers)
--   4) صلاحية قراءة العميل لفواتيره (PDF)
--  يُنفَّذ في Supabase → SQL Editor
-- ============================================================

-- 1) آخر ظهور للمستخدمين
alter table public.profiles
  add column if not exists last_seen_at timestamptz;

create or replace function public.update_my_last_seen()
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
     set last_seen_at = now()
   where id = auth.uid();
end;
$$;

grant execute on function public.update_my_last_seen() to authenticated;

-- 2) تخفيض سعر المنتج
alter table public.products
  add column if not exists discount_price numeric(12, 2);

-- 3) جدول العروض والتخفيضات
create table if not exists public.offers (
  id          uuid primary key default gen_random_uuid(),
  title       text not null,
  description text,
  image_url   text not null,
  product_id  uuid references public.products(id) on delete set null,
  is_active   boolean not null default true,
  created_by  uuid references public.profiles(id) on delete set null default auth.uid(),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

drop trigger if exists trg_offers_updated_at on public.offers;
create trigger trg_offers_updated_at
before update on public.offers
for each row execute function public.set_updated_at();

alter table public.offers enable row level security;

drop policy if exists p_offers_select on public.offers;
create policy p_offers_select on public.offers
for select to authenticated
using (is_active = true or public.is_admin());

drop policy if exists p_offers_admin_all on public.offers;
create policy p_offers_admin_all on public.offers
for all to authenticated
using (public.is_admin())
with check (public.is_admin());

grant select on public.offers to authenticated;
grant insert, update, delete on public.offers to authenticated;

-- 4) السماح للعميل بقراءة فواتير محله لطباعة وسحب الـ PDF
drop policy if exists p_invoices_customer_select on public.invoices;
create policy p_invoices_customer_select on public.invoices
for select to authenticated
using (
  exists (
    select 1 from public.profiles p
     where p.id = auth.uid()
       and p.role = 'customer'
       and p.shop_id = invoices.shop_id
  )
);

drop policy if exists p_invoice_items_customer_select on public.invoice_items;
create policy p_invoice_items_customer_select on public.invoice_items
for select to authenticated
using (
  exists (
    select 1
      from public.invoices i
      join public.profiles p on p.id = auth.uid()
     where i.id = invoice_items.invoice_id
       and p.role = 'customer'
       and p.shop_id = i.shop_id
  )
);

-- ============================================================
--  ملاحظة إشعارات الخلفية (FCM):
--  تأكد من تفعيل Database Webhook في لوحة Supabase:
--  Table: public.notifications | Event: INSERT
--  Type: Supabase Edge Function -> send-push-notification
-- ============================================================
