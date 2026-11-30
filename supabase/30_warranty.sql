-- ============================================================
--  مسار (Masar) — الملف 30 : قسم الضمان (للإدارة وفحص الشيفرة للمستخدم)
--  يُنفَّذ في Supabase → SQL Editor
-- ============================================================

create table if not exists public.product_warranties (
  id                  uuid primary key default gen_random_uuid(),
  product_id          uuid not null unique references public.products(id) on delete cascade,
  warranty_expires_at date not null,
  note                text,
  is_active           boolean not null default true,
  created_by          uuid references public.profiles(id) on delete set null default auth.uid(),
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now()
);

drop trigger if exists trg_product_warranties_updated_at on public.product_warranties;
create trigger trg_product_warranties_updated_at
before update on public.product_warranties
for each row execute function public.set_updated_at();

alter table public.product_warranties enable row level security;

drop policy if exists p_product_warranties_select on public.product_warranties;
create policy p_product_warranties_select on public.product_warranties
for select to authenticated
using (true);

drop policy if exists p_product_warranties_admin_all on public.product_warranties;
create policy p_product_warranties_admin_all on public.product_warranties
for all to authenticated
using (public.is_admin())
with check (public.is_admin());

grant select on public.product_warranties to authenticated;
grant insert, update, delete on public.product_warranties to authenticated;

-- دالة فحص حالة الضمان عبر الباركود أو رمز المنتج (SKU)
create or replace function public.check_product_warranty_by_code(
  p_code text
)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_clean    text := lower(trim(coalesce(p_code, '')));
  v_product  public.products;
  v_warranty public.product_warranties;
  v_is_valid boolean := false;
begin
  if v_clean = '' then
    return jsonb_build_object('found', false);
  end if;

  select * into v_product
    from public.products
   where lower(trim(coalesce(barcode, ''))) = v_clean
      or lower(trim(coalesce(sku, ''))) = v_clean
      or lower(coalesce(notes, '')) like '%[barcode:' || v_clean || ']%'
   limit 1;

  if v_product.id is null then
    return jsonb_build_object('found', false);
  end if;

  select * into v_warranty
    from public.product_warranties
   where product_id = v_product.id
   limit 1;

  if v_warranty.id is null then
    return jsonb_build_object(
      'found', true,
      'has_warranty', false,
      'product_id', v_product.id,
      'product_name', v_product.name,
      'barcode', v_product.barcode,
      'sku', v_product.sku,
      'image_url', v_product.image_url
    );
  end if;

  v_is_valid := v_warranty.is_active and v_warranty.warranty_expires_at >= current_date;

  return jsonb_build_object(
    'found', true,
    'has_warranty', true,
    'is_valid', v_is_valid,
    'is_active', v_warranty.is_active,
    'warranty_expires_at', v_warranty.warranty_expires_at,
    'note', v_warranty.note,
    'product_id', v_product.id,
    'product_name', v_product.name,
    'barcode', v_product.barcode,
    'sku', v_product.sku,
    'image_url', v_product.image_url
  );
end;
$$;

grant execute on function public.check_product_warranty_by_code(text) to authenticated;
