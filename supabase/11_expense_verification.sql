-- ============================================================
--  مسار (Masar) — الملف 11 : توثيق المصروفات من قبل الإدارة
--  • إضافة حقول التوثيق (is_verified, verified_at, verified_by, verify_note)
--  • منع المندوب من تعديل أو حذف المصروف بعد توثيقه
--  • دالة admin_verify_expense لتوثيق المصروف وإشعار المندوب
-- ============================================================

alter table public.expenses
  add column if not exists is_verified  boolean not null default false,
  add column if not exists verified_at  timestamptz,
  add column if not exists verified_by  uuid references public.profiles(id),
  add column if not exists verify_note  text;

create index if not exists idx_expenses_verified
  on public.expenses(is_verified, expense_date desc);

-- تحديث سياسات التعديل والحذف: المندوب لا يعدّل ولا يحذف مصروفاً تم توثيقه
drop policy if exists p_expenses_update on public.expenses;
create policy p_expenses_update on public.expenses
for update to authenticated
using (
  public.is_admin()
  or (distributor_id = auth.uid() and expense_date = current_date and not is_verified)
)
with check (
  public.is_admin()
  or (distributor_id = auth.uid() and expense_date = current_date and not is_verified)
);

drop policy if exists p_expenses_delete on public.expenses;
create policy p_expenses_delete on public.expenses
for delete to authenticated
using (
  public.is_admin()
  or (distributor_id = auth.uid() and expense_date = current_date and not is_verified)
);

-- دالة توثيق المصروف من الإدارة
create or replace function public.admin_verify_expense(
  p_expense_id uuid,
  p_note       text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_exp        public.expenses;
  v_clean_note text := nullif(trim(p_note), '');
begin
  if auth.uid() is null then
    raise exception 'يجب تسجيل الدخول';
  end if;

  if not public.is_admin() then
    raise exception 'غير مصرح: توثيق المصروفات من صلاحية الإدارة فقط';
  end if;

  select * into v_exp from public.expenses where id = p_expense_id for update;
  if not found then
    raise exception 'المصروف غير موجود';
  end if;

  if v_exp.is_verified then
    raise exception 'المصروف موثّق مسبقاً';
  end if;

  update public.expenses
     set is_verified = true,
         verified_at = now(),
         verified_by = auth.uid(),
         verify_note = v_clean_note
   where id = p_expense_id;

  -- إشعار المندوب بتوثيق المصروف
  if v_exp.distributor_id <> auth.uid() then
    insert into public.notifications (target_role, recipient_id, type, title, body, data)
    values (
      'distributor',
      v_exp.distributor_id,
      'expense_verified',
      'تم توثيق المصروف',
      'تم توثيق مصروف «' || v_exp.title || '» بقيمة ' || v_exp.amount::text
        || case when v_clean_note is not null then ' (' || v_clean_note || ')' else '' end,
      jsonb_build_object(
        'expense_id', v_exp.id,
        'amount', v_exp.amount,
        'title', v_exp.title,
        'note', v_clean_note
      )
    );
  end if;

  return jsonb_build_object(
    'ok', true,
    'is_verified', true,
    'verified_at', now()
  );
end;
$$;

grant execute on function public.admin_verify_expense(uuid, text) to authenticated;
