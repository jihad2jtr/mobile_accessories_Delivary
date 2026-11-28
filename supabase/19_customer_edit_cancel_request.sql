-- ============================================================
--  مسار (Masar) — الملف 19 : تعديل وإلغاء طلب الفاتورة من العميل (قبل القبول)
--  يُنفَّذ في Supabase → SQL Editor
-- ============================================================

create or replace function public.customer_cancel_invoice_request(
  p_request_id uuid
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_req public.invoice_requests;
begin
  select * into v_req from public.invoice_requests where id = p_request_id;
  if v_req.id is null then
    raise exception 'الطلب غير موجود';
  end if;

  if v_req.customer_id <> auth.uid() then
    raise exception 'غير مصرح';
  end if;

  if v_req.status <> 'pending' then
    raise exception 'لا يمكن إلغاء الطلب بعد قبوله أو معالجته';
  end if;

  delete from public.invoice_requests where id = p_request_id;
end;
$$;

create or replace function public.customer_update_invoice_request(
  p_request_id uuid,
  p_items      jsonb,
  p_notes      text default null
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_req     public.invoice_requests;
  v_item    jsonb;
  v_qty     integer;
  v_product public.products;
begin
  select * into v_req from public.invoice_requests where id = p_request_id;
  if v_req.id is null then
    raise exception 'الطلب غير موجود';
  end if;

  if v_req.customer_id <> auth.uid() then
    raise exception 'غير مصرح';
  end if;

  if v_req.status <> 'pending' then
    raise exception 'لا يمكن تعديل الطلب بعد قبوله أو معالجته';
  end if;

  if p_items is null or jsonb_array_length(p_items) = 0 then
    raise exception 'يجب أن يحتوي الطلب على صنف واحد على الأقل';
  end if;

  update public.invoice_requests
     set notes = nullif(trim(coalesce(p_notes, '')), ''),
         updated_at = now()
   where id = p_request_id;

  delete from public.invoice_request_items where request_id = p_request_id;

  for v_item in select * from jsonb_array_elements(p_items) loop
    v_qty := coalesce((v_item->>'quantity')::integer, 0);
    if v_qty <= 0 then
      raise exception 'الكمية يجب أن تكون أكبر من صفر';
    end if;

    select * into v_product from public.products where id = (v_item->>'product_id')::uuid;
    if v_product.id is null then
      raise exception 'أحد الأصناف غير موجود';
    end if;

    insert into public.invoice_request_items (
      request_id, product_id, product_name, quantity, unit_price
    ) values (
      p_request_id, v_product.id, v_product.name, v_qty, v_product.default_price
    );
  end loop;
end;
$$;

grant execute on function public.customer_cancel_invoice_request(uuid) to authenticated;
grant execute on function public.customer_update_invoice_request(uuid, jsonb, text) to authenticated;
