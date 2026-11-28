-- 40_founder_riders.sql (2026-11-28) — replaces the "staff paid by salary" idea from 39.
-- Founder: staff who deliver are paid like any rider from now on. Each delivery shows what they
-- earn ("To be paid" on /rider) and an admin presses "Mark paid" (admin → Riders) — nothing is
-- auto-marked paid any more. Founder riders (drivers.founder_rider, admin → Riders) are the
-- co-founders: their pay is still Umzila's money (they may reinvest it), so Finances never counts
-- it as a cost, even while "External riders" is on.
-- Pay amount: the 90 % split (+R7 priority) now applies to EVERY order paid from
-- finance.rider_split_from (set here to now), not only inside "External riders" periods. Orders
-- paid before keep the old band, so no past figure moves.

-- 1. Stop auto-marking payouts paid.
drop trigger if exists driver_payouts_staff_paid on public.driver_payouts;
drop function if exists public.driver_payouts_staff_paid();
drop function if exists public.admin_rider_set_staff_paid(uuid, boolean);

-- 2. staff_paid → founder_rider (same column, new meaning; only riders-admin.js used it).
alter table public.drivers rename column staff_paid to founder_rider;
update public.drivers set founder_rider = true
 where id in ('05dbe8c8-b4f9-4dec-bd1c-066107437489', '19f7cef0-218d-4601-a00c-914ca16dc270');

create or replace function public.admin_rider_set_founder(p_driver uuid, p_on boolean)
returns void language plpgsql security definer set search_path = public as $$
begin
  perform public.fin__assert_admin();
  update drivers set founder_rider = coalesce(p_on, false) where id = p_driver;
end $$;
revoke all on function public.admin_rider_set_founder(uuid, boolean) from public, anon;
grant execute on function public.admin_rider_set_founder(uuid, boolean) to authenticated;

do $patch$
declare f text; g text;
begin
  f := pg_get_functiondef('public.admin_riders()'::regprocedure);
  g := replace(f, '''staff_paid'', d.staff_paid,', '''founder'', d.founder_rider,');
  if g = f then raise exception 'admin_riders patch did not apply'; end if;
  execute g;
end $patch$;

-- 3. Is this delivery's rider pay a cost? Only inside an "External riders" period and not a founder.
create or replace function public.fin__rider_pay_is_cost(p_delivery uuid, p_ts timestamptz)
returns boolean language sql stable security definer set search_path = public as $$
  select public.fin__rider_cost_at(p_ts)
     and not exists (select 1 from deliveries d join routes r on r.id = d.route_id
                       join drivers dr on dr.id = r.driver_id
                      where d.id = p_delivery and dr.founder_rider)
$$;
revoke all on function public.fin__rider_pay_is_cost(uuid, timestamptz) from public, anon, authenticated;

do $patch$
declare f text; g text;
begin
  f := pg_get_functiondef('public.fin__order_lines(date, date, boolean)'::regprocedure);
  g := replace(f, 'case when public.fin__rider_cost_at(c.when_ts) then c.rider_pay else 0 end as rider_cost',
                  'case when public.fin__rider_pay_is_cost(c.delivery_id, c.when_ts) then c.rider_pay else 0 end as rider_cost');
  g := replace(g, '''rider_pay_counted'', public.fin__rider_cost_at(f.when_ts)',
                  '''rider_pay_counted'', public.fin__rider_pay_is_cost(f.delivery_id, f.when_ts)');
  g := replace(g, '''rider_pay'', f.rider_est and public.fin__rider_cost_at(f.when_ts)',
                  '''rider_pay'', f.rider_est and public.fin__rider_pay_is_cost(f.delivery_id, f.when_ts)');
  if g = f or strpos(g, 'fin__rider_cost_at') > 0 then raise exception 'fin__order_lines patch did not fully apply'; end if;
  execute g;
end $patch$;

-- 4. Pay amount: the split for every order paid from rider_split_from (or inside an External period).
do $patch$
declare f text; g text;
begin
  f := pg_get_functiondef('public.rider_pay_for_delivery(uuid)'::regprocedure);
  g := replace(f, 'if not public.fin__rider_cost_at(r.paid_ts) then return v_band; end if;',
    'if not (public.fin__rider_cost_at(r.paid_ts)
          or (cfg ? ''rider_split_from'' and r.paid_ts >= (cfg->>''rider_split_from'')::timestamptz)) then return v_band; end if;');
  if g = f then raise exception 'rider_pay_for_delivery patch did not apply'; end if;
  execute g;
end $patch$;

update site_settings set value = value || jsonb_build_object('rider_split_from', to_jsonb(now()))
 where key = 'finance' and not (value ? 'rider_split_from');

-- Saving Finances must never move or drop rider_split_from (server-kept, like store_prices).
do $patch$
declare f text; g text;
begin
  f := pg_get_functiondef('public.fin_settings_save(jsonb)'::regprocedure);
  g := replace(f, '(p_value - ''store_prices'') || jsonb_build_object(''store_prices'', coalesce(v_cur->''store_prices'', ''{}''::jsonb))',
                  '(p_value - ''store_prices'' - ''rider_split_from'') || jsonb_build_object(''store_prices'', coalesce(v_cur->''store_prices'', ''{}''::jsonb))'
                  || ' || case when v_cur ? ''rider_split_from'' then jsonb_build_object(''rider_split_from'', v_cur->''rider_split_from'') else ''{}''::jsonb end');
  if g = f then raise exception 'fin_settings_save patch did not apply'; end if;
  execute g;
end $patch$;
