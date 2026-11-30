-- ============================================================
--  مسار (Masar) — الملف 27 : تخزين المسافة المقطوعة في بيانات الرحلة
--  يُنفَّذ في Supabase → SQL Editor
-- ============================================================

alter table public.routes
  add column if not exists distance_km integer;

create or replace function public.compute_route_distance_km()
returns trigger
language plpgsql
as $$
begin
  if new.start_odometer is not null and new.end_odometer is not null then
    new.distance_km := greatest(new.end_odometer - new.start_odometer, 0);
  else
    new.distance_km := null;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_compute_route_distance_km on public.routes;
create trigger trg_compute_route_distance_km
before insert or update of start_odometer, end_odometer
on public.routes
for each row
execute function public.compute_route_distance_km();

-- تحديث الرحلات السابقة إن وجدت
update public.routes
   set distance_km = greatest(end_odometer - start_odometer, 0)
 where start_odometer is not null
   and end_odometer is not null
   and distance_km is null;
