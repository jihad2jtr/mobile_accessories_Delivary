-- ============================================================
-- مسار (Masar) — الملف 10 : إلغاء فاتورة (مرتجع)
-- • إرجاع البضاعة إلى مخزون السيارة وتسجيل حركة stock_movements بنوع 'return'
-- • إلغاء الدين المترتب على المحل (لأن حساب المحل يستثني الفواتير الملغاة)
-- • حفظ تفاصيل الإلغاء (cancelled_at, cancelled_by, cancel_reason)
-- ============================================================

alter table public.invoices
  add column if not exists cancelled_by uuid references public.profiles(id),
  add column if not exists cancel_reason text;

create or replace function public.cancel_invoice(
  p_invoice_id uuid,
  p_reason     text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_inv            public.invoices;
  v_item           record;
  v_new_stock      integer;
  v_returned_items integer := 0;
  v_returned_qty   integer := 0;
  v_clean_reason   text := nullif(trim(p_reason), '');
  v_note           text;
begin
  if auth.uid() is null then
    raise exception 'يجب تسجيل الدخول';
  end if;

  select * into v_inv from public.invoices where id = p_invoice_id for update;
  if not found then
    raise exception 'الفاتورة غير موجودة';
  end if;
  if v_inv.status = 'cancelled' then
    raise exception 'الفاتورة ملغاة مسبقاً';
  end if;

  if not public.is_admin() then
    if v_inv.distributor_id <> auth.uid() then
      raise exception 'غير مصرح: هذه الفاتورة لا تخصك';
    end if;
    if v_inv.status <> 'draft' then
      raise exception 'لا يمكن إلغاء فاتورة معتمدة — راجع الإدارة';
    end if;
  else
    -- إرجاع الكميات إلى مخزون السيارة عند إلغاء فاتورة غير مسودة (معتمدة/مطبوعة/مرسلة/مراجعة)
    if v_inv.status <> 'draft' then
      if v_inv.vehicle_id is null then
        raise exception 'لا توجد سيارة مرتبطة بهذه الفاتورة لإرجاع البضاعة إليها';
      end if;

      v_note := 'إلغاء فاتورة (مرتجع) #' || coalesce(v_inv.invoice_number::text, '-')
                || case when v_clean_reason is not null then ' — ' || v_clean_reason else '' end;

      for v_item in
        select ii.product_id, ii.product_name, ii.quantity
          from public.invoice_items ii
         where ii.invoice_id = p_invoice_id and ii.product_id is not null
      loop
        insert into public.vehicle_stock (vehicle_id, product_id, quantity)
        values (v_inv.vehicle_id, v_item.product_id, v_item.quantity)
        on conflict (vehicle_id, product_id)
        do update set quantity = public.vehicle_stock.quantity + excluded.quantity,
                      updated_at = now()
        returning quantity into v_new_stock;

        insert into public.stock_movements
          (movement_type, product_id, product_name, quantity, vehicle_id,
           route_id, invoice_id, vehicle_stock_after, note, created_by)
        values
          ('return', v_item.product_id, v_item.product_name, v_item.quantity, v_inv.vehicle_id,
           v_inv.route_id, v_inv.id, v_new_stock, v_note, auth.uid());

        v_returned_items := v_returned_items + 1;
        v_returned_qty   := v_returned_qty + v_item.quantity;
      end loop;
    end if;
  end if;

  update public.invoices
     set status        = 'cancelled',
         cancelled_at  = now(),
         cancelled_by  = auth.uid(),
         cancel_reason = v_clean_reason
   where id = p_invoice_id;

  insert into public.notifications (target_role, recipient_id, type, title, body, data)
  values (
    case when public.is_admin() then 'distributor' else 'admin' end,
    case when public.is_admin() then v_inv.distributor_id else null end,
    'invoice_cancelled',
    case when v_inv.status <> 'draft' then 'تم إلغاء فاتورة (مرتجع)' else 'تم إلغاء مسودة فاتورة' end,
    'أُلغيت الفاتورة رقم ' || coalesce(v_inv.invoice_number::text, '-')
      || case when v_inv.status <> 'draft'
           then ' — أُرجعت البضاعة لمخزون السيارة وأُلغي الدين'
           else ''
         end
      || case when v_clean_reason is not null then ' (' || v_clean_reason || ')' else '' end,
    jsonb_build_object(
      'invoice_id', v_inv.id,
      'reason', v_clean_reason,
      'returned_items', v_returned_items,
      'returned_qty', v_returned_qty,
      'cancelled_debt', v_inv.remaining_amount
    )
  );

  return jsonb_build_object(
    'ok', true,
    'status', 'cancelled',
    'returned_items', v_returned_items,
    'returned_qty', v_returned_qty,
    'cancelled_total', v_inv.total,
    'cancelled_debt', v_inv.remaining_amount
  );
end;
$$;

grant execute on function public.cancel_invoice(uuid, text) to authenticated;
