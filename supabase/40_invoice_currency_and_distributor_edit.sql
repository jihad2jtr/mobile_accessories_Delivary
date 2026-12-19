-- ============================================================
--  مسار (Masar) — الملف 40 :
--    1) تعيين عملة الفاتورة (دولار USD أو ليرة سورية SYP) مع حفظ سعر الصرف
--    2) تمكين المندوب والأدمن من تعديل الفاتورة (بما فيها المعتمدة/المطبوعة/المرسلة)
--  يُنفَّذ في Supabase → SQL Editor
-- ============================================================

-- 1) إضافة عمودي العملة وسعر الصرف في جدول الفواتير
alter table public.invoices
  add column if not exists currency text not null default 'USD';

alter table public.invoices
  add column if not exists exchange_rate numeric(14,4);

do $$
begin
  if not exists (
    select 1
      from pg_constraint
     where conname = 'invoices_currency_check'
       and conrelid = 'public.invoices'::regclass
  ) then
    alter table public.invoices
      add constraint invoices_currency_check
      check (currency in ('USD', 'SYP'));
  end if;
end $$;

-- 2) تحديث دالة save_invoice لدعم:
--    • حفظ عملة الفاتورة (p_currency: USD | SYP) وسعر الصرف (p_exchange_rate)
--    • تمكين الأدمن من تعديل أي فاتورة غير ملغاة أو مرتجعة جزئياً (بما فيها المخزون العام)
--    • تمكين المندوب من تعديل فواتيره (المسودات، المعتمدة، المطبوعة، المرسلة، المراجعة)
--      مع تسوية مخزون السيارة وحركات المخزون ذرياً والحفاظ على حالة الفاتورة
drop function if exists public.save_invoice(uuid, uuid, uuid, numeric, text, numeric, text, jsonb, text);
drop function if exists public.save_invoice(uuid, uuid, uuid, numeric, text, numeric, text, jsonb, text, text, numeric);

create or replace function public.save_invoice(
  p_invoice_id     uuid,
  p_shop_id        uuid,
  p_route_id       uuid,
  p_discount       numeric,
  p_payment_status text,
  p_paid_amount    numeric,
  p_notes          text,
  p_items          jsonb,
  p_admin_note     text default null,
  p_currency       text default 'USD',
  p_exchange_rate  numeric default null
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid           uuid := auth.uid();
  v_is_admin      boolean := public.is_admin();
  v_route         public.routes;
  v_inv           public.invoices;
  v_orig_status   text := 'draft';
  v_was_approved  boolean := false;
  v_is_central    boolean := false;
  v_subtotal      numeric(14,2) := 0;
  v_total         numeric(14,2) := 0;
  v_paid          numeric(14,2) := coalesce(p_paid_amount, 0);
  v_discount      numeric(14,2) := coalesce(p_discount, 0);
  v_status        text;
  v_currency      text := upper(coalesce(nullif(trim(p_currency), ''), 'USD'));
  v_exchange_rate numeric(14,4) := p_exchange_rate;
  v_rate_setting  text;
  v_item          jsonb;
  v_old_item      record;
  v_pid           uuid;
  v_qty           integer;
  v_price         numeric(14,2);
  v_prod          public.products;
  v_avail_qty     integer;
  v_new_stock     integer;
  v_count         integer := 0;
  v_new_id        uuid;
  v_shop_name     text;
  v_admin_note    text := nullif(trim(coalesce(p_admin_note, '')), '');
begin
  if v_uid is null then
    raise exception 'يجب تسجيل الدخول';
  end if;
  if v_currency not in ('USD', 'SYP') then
    raise exception 'العملة غير صالحة (يجب أن تكون USD أو SYP)';
  end if;
  if p_shop_id is null then
    raise exception 'يجب اختيار المحل';
  end if;
  if not exists (select 1 from public.shops where id = p_shop_id) then
    raise exception 'المحل غير موجود';
  end if;

  -- إذا لم يُمرَّر سعر الصرف وكانت العملة SYP نجلبه من الإعدادات
  if v_exchange_rate is null or v_exchange_rate <= 0 then
    select value into v_rate_setting
      from public.app_settings
     where key = 'usd_syp_rate';
    if v_rate_setting is not null and trim(v_rate_setting) <> '' then
      begin
        v_exchange_rate := nullif(trim(v_rate_setting), '')::numeric(14,4);
      exception when others then
        v_exchange_rate := null;
      end;
    end if;
  end if;

  -- التحقق من الرحلة عند الإنشاء أو جلب الفاتورة عند التعديل
  if p_invoice_id is null then
    if p_route_id is null then
      raise exception 'الرحلة غير موجودة';
    end if;
    select * into v_route from public.routes where id = p_route_id;
    if not found then
      raise exception 'الرحلة غير موجودة';
    end if;
    if v_route.status <> 'open' then
      raise exception 'لا يمكن إنشاء فاتورة على رحلة مغلقة';
    end if;
    if not v_is_admin and v_route.distributor_id <> v_uid then
      raise exception 'هذه الرحلة لا تخصك';
    end if;

    insert into public.invoices
      (route_id, vehicle_id, distributor_id, shop_id, status, currency, exchange_rate)
    values
      (p_route_id, v_route.vehicle_id, v_route.distributor_id, p_shop_id, 'draft', v_currency, v_exchange_rate)
    returning * into v_inv;
  else
    select * into v_inv from public.invoices where id = p_invoice_id for update;
    if not found then
      raise exception 'الفاتورة غير موجودة';
    end if;

    if v_inv.status in ('cancelled', 'partially_returned') then
      raise exception 'لا يمكن تعديل فاتورة بحالة «%»', v_inv.status;
    end if;

    if not v_is_admin and v_inv.distributor_id <> v_uid then
      raise exception 'هذه الفاتورة لا تخصك';
    end if;

    if v_inv.route_id is not null then
      if v_inv.route_id is distinct from p_route_id then
        raise exception 'لا يمكن تغيير رحلة الفاتورة بعد إنشائها';
      end if;
      select * into v_route from public.routes where id = v_inv.route_id;
      if not found then
        raise exception 'الرحلة غير موجودة';
      end if;
    elsif not v_is_admin then
      raise exception 'لا يمكن تعديل فواتير المخزون العام إلا بواسطة الإدارة';
    end if;

    v_orig_status  := v_inv.status;
    v_was_approved := (v_orig_status <> 'draft');
    v_is_central   := (v_inv.vehicle_id is null);

    if v_was_approved then
      -- إرجاع الكميات السابقة إلى المخزون (السيارة أو المخزون العام) مؤقتاً قبل إعادة الحساب
      for v_old_item in
        select ii.product_id, ii.product_name, ii.quantity
          from public.invoice_items ii
         where ii.invoice_id = v_inv.id
         order by ii.product_id
      loop
        if v_old_item.product_id is not null and v_old_item.quantity > 0 then
          if v_is_central then
            update public.central_stock
               set quantity = quantity + v_old_item.quantity,
                   updated_at = now()
             where product_id = v_old_item.product_id
            returning quantity into v_new_stock;

            if not found then
              insert into public.central_stock (product_id, quantity)
              values (v_old_item.product_id, v_old_item.quantity)
              returning quantity into v_new_stock;
            end if;

            insert into public.stock_movements
              (movement_type, product_id, product_name, quantity,
               invoice_id, central_stock_after, note, created_by)
            values
              ('return', v_old_item.product_id, v_old_item.product_name, v_old_item.quantity,
               v_inv.id, v_new_stock, 'تعديل فاتورة مخزون عام — إرجاع مؤقت', v_uid);
          else
            update public.vehicle_stock
               set quantity = quantity + v_old_item.quantity,
                   updated_at = now()
             where vehicle_id = v_inv.vehicle_id
               and product_id = v_old_item.product_id
            returning quantity into v_new_stock;

            if not found then
              insert into public.vehicle_stock (vehicle_id, product_id, quantity)
              values (v_inv.vehicle_id, v_old_item.product_id, v_old_item.quantity)
              returning quantity into v_new_stock;
            end if;

            insert into public.stock_movements
              (movement_type, product_id, product_name, quantity, vehicle_id,
               route_id, invoice_id, vehicle_stock_after, note, created_by)
            values
              ('return', v_old_item.product_id, v_old_item.product_name, v_old_item.quantity,
               v_inv.vehicle_id, v_inv.route_id, v_inv.id, v_new_stock,
               'تعديل فاتورة معتمدة — إرجاع مؤقت', v_uid);
          end if;
        end if;
      end loop;

      -- تحويل الفاتورة مؤقتاً إلى draft داخل المعاملة للسماح بإعادة بناء الأصناف
      update public.invoices
         set status = 'draft'
       where id = v_inv.id;
    end if;
  end if;

  -- إعادة بناء الأصناف
  delete from public.invoice_items where invoice_id = v_inv.id;

  for v_item in select * from jsonb_array_elements(coalesce(p_items, '[]'::jsonb)) loop
    v_pid   := (v_item->>'product_id')::uuid;
    v_qty   := coalesce((v_item->>'quantity')::integer, 0);
    v_price := coalesce((v_item->>'unit_price')::numeric, 0);

    if v_pid is null then
      raise exception 'منتج غير صالح في الأصناف';
    end if;
    if v_qty <= 0 then
      raise exception 'الكمية يجب أن تكون أكبر من صفر';
    end if;
    if v_price < 0 then
      raise exception 'سعر الوحدة لا يمكن أن يكون سالباً';
    end if;

    select * into v_prod from public.products where id = v_pid;
    if not found then
      raise exception 'المنتج غير موجود';
    end if;

    -- التحقق من توفر الكمية في المخزون (السيارة أو المخزون العام)
    if v_is_central then
      select quantity into v_avail_qty
        from public.central_stock
       where product_id = v_pid
       for update;
      v_avail_qty := coalesce(v_avail_qty, 0);
      if v_avail_qty < v_qty then
        raise exception 'الكمية المطلوبة من «%» غير متوفرة في المخزون العام (المتوفر: %، المطلوب: %)',
          v_prod.name, v_avail_qty, v_qty;
      end if;
    else
      select quantity into v_avail_qty
        from public.vehicle_stock
       where vehicle_id = v_inv.vehicle_id and product_id = v_pid
       for update;
      v_avail_qty := coalesce(v_avail_qty, 0);
      if v_avail_qty < v_qty then
        raise exception 'الكمية المطلوبة من «%» غير متوفرة في السيارة (المتوفر: %، المطلوب: %)',
          v_prod.name, v_avail_qty, v_qty;
      end if;
    end if;

    insert into public.invoice_items
      (invoice_id, product_id, product_name, sku, quantity, unit_price)
    values
      (v_inv.id, v_pid, v_prod.name, v_prod.sku, v_qty, v_price);

    if v_was_approved then
      if v_is_central then
        update public.central_stock
           set quantity = quantity - v_qty,
               updated_at = now()
         where product_id = v_pid
        returning quantity into v_new_stock;

        insert into public.stock_movements
          (movement_type, product_id, product_name, quantity,
           invoice_id, central_stock_after, note, created_by)
        values
          ('sale', v_pid, v_prod.name, -v_qty, v_inv.id, v_new_stock,
           'بيع بعد تعديل فاتورة مخزون عام', v_uid);
      else
        update public.vehicle_stock
           set quantity = quantity - v_qty,
               updated_at = now()
         where vehicle_id = v_inv.vehicle_id
           and product_id = v_pid
        returning quantity into v_new_stock;

        insert into public.stock_movements
          (movement_type, product_id, product_name, quantity, vehicle_id,
           route_id, invoice_id, vehicle_stock_after, note, created_by)
        values
          ('sale', v_pid, v_prod.name, -v_qty, v_inv.vehicle_id,
           v_inv.route_id, v_inv.id, v_new_stock, 'بيع بعد تعديل فاتورة معتمدة', v_uid);
      end if;
    end if;

    v_subtotal := v_subtotal + round(v_qty * v_price, 2);
    v_count := v_count + 1;
  end loop;

  if v_count = 0 then
    raise exception 'أضف منتجاً واحداً على الأقل';
  end if;
  if v_discount < 0 then
    raise exception 'الخصم لا يمكن أن يكون سالباً';
  end if;
  if v_discount > v_subtotal then
    raise exception 'الخصم (%) أكبر من المجموع الفرعي (%)', v_discount, v_subtotal;
  end if;

  v_total := round(v_subtotal - v_discount, 2);

  -- اشتقاق حالة الدفع
  if v_total = 0 then
    v_status := case when p_payment_status = 'paid' then 'paid' else 'unpaid' end;
    v_paid := 0;
  elsif v_paid < 0 then
    raise exception 'المبلغ المدفوع لا يمكن أن يكون سالباً';
  elsif v_paid > v_total then
    raise exception 'المبلغ المدفوع (%) أكبر من الإجمالي (%)', v_paid, v_total;
  elsif v_paid = 0 then
    v_status := 'unpaid';
  elsif v_paid >= v_total then
    v_status := 'paid';
    v_paid := v_total;
  else
    v_status := 'partial';
  end if;

  update public.invoices
     set shop_id        = p_shop_id,
         subtotal       = v_subtotal,
         discount       = v_discount,
         total          = v_total,
         payment_status = v_status,
         paid_amount    = v_paid,
         notes          = p_notes,
         admin_note     = v_admin_note,
         currency       = v_currency,
         exchange_rate  = coalesce(v_exchange_rate, exchange_rate),
         status         = case when v_was_approved then v_orig_status else 'draft' end,
         updated_at     = now()
   where id = v_inv.id
  returning id into v_new_id;

  if v_was_approved then
    select name into v_shop_name from public.shops where id = p_shop_id;
    insert into public.notifications (target_role, recipient_id, type, title, body, data)
    values (
      'admin',
      null,
      'invoice_approved',
      'تم تعديل فاتورة معتمدة',
      'تم تعديل الفاتورة للمحل «' || coalesce(v_shop_name, '-') || '» لتصبح بقيمة ' || v_total::text,
      jsonb_build_object(
        'invoice_id', v_inv.id,
        'invoice_number', v_inv.invoice_number,
        'shop_id', p_shop_id,
        'distributor_id', v_inv.distributor_id,
        'total', v_total,
        'currency', v_currency
      )
    );
  end if;

  return v_new_id;
end;
$$;

grant execute on function public.save_invoice(uuid, uuid, uuid, numeric, text, numeric, text, jsonb, text, text, numeric) to authenticated;

-- 3) دالة سريعة لتبديل عملة الفاتورة من صفحة التفاصيل (للإدارة أو المندوب صاحب الفاتورة)
create or replace function public.set_invoice_currency(
  p_invoice_id    uuid,
  p_currency      text,
  p_exchange_rate numeric default null
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid           uuid := auth.uid();
  v_is_admin      boolean := public.is_admin();
  v_inv           public.invoices;
  v_currency      text := upper(coalesce(nullif(trim(p_currency), ''), 'USD'));
  v_exchange_rate numeric(14,4) := p_exchange_rate;
  v_rate_setting  text;
begin
  if v_uid is null then
    raise exception 'يجب تسجيل الدخول';
  end if;
  if v_currency not in ('USD', 'SYP') then
    raise exception 'العملة غير صالحة';
  end if;

  select * into v_inv from public.invoices where id = p_invoice_id for update;
  if not found then
    raise exception 'الفاتورة غير موجودة';
  end if;
  if not v_is_admin and v_inv.distributor_id <> v_uid then
    raise exception 'هذه الفاتورة لا تخصك';
  end if;

  if v_exchange_rate is null or v_exchange_rate <= 0 then
    select value into v_rate_setting
      from public.app_settings
     where key = 'usd_syp_rate';
    if v_rate_setting is not null and trim(v_rate_setting) <> '' then
      begin
        v_exchange_rate := nullif(trim(v_rate_setting), '')::numeric(14,4);
      exception when others then
        v_exchange_rate := null;
      end;
    end if;
  end if;

  update public.invoices
     set currency      = v_currency,
         exchange_rate = coalesce(v_exchange_rate, exchange_rate),
         updated_at    = now()
   where id = p_invoice_id;
end;
$$;

grant execute on function public.set_invoice_currency(uuid, text, numeric) to authenticated;
