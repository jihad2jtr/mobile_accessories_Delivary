-- ============================================================
--  مسار (Masar) — الملف 18 : إسناد عدة محلات للخط دفعة واحدة
--  يُنفَّذ في Supabase → SQL Editor
-- ============================================================

create or replace function public.admin_set_line_shops(
  p_line_id  uuid,
  p_shop_ids uuid[]
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_admin() then
    raise exception 'غير مصرح: تعديل محلات الخط للإدارة فقط';
  end if;

  if not exists (select 1 from public.distribution_lines where id = p_line_id) then
    raise exception 'الخط غير موجود';
  end if;

  -- فك ارتباط المحلات التي أُزيلت من هذا الخط
  update public.shops
     set line_id = null
   where line_id = p_line_id
     and id <> all(coalesce(p_shop_ids, array[]::uuid[]));

  -- ربط كل المحلات المحددة بهذا الخط
  if coalesce(array_length(p_shop_ids, 1), 0) > 0 then
    update public.shops
       set line_id = p_line_id
     where id = any(p_shop_ids);
  end if;
end;
$$;

grant execute on function public.admin_set_line_shops(uuid, uuid[]) to authenticated;
