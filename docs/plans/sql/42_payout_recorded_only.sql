-- 42_payout_recorded_only.sql (2026-11-28) — corrects 41. Umzila can't see PayFast payouts
-- (PayFast notifies payments, not payouts) and the founder requests each payout by hand, so the
-- R10 payout fee is never guessed: only payouts recorded under Expenses → "PayFast payout fee"
-- count (Finances → Cash → "Record a payout"). Timing (founder): money is held by PayFast
-- 2–3 days (finance.payfast_hold_days, 3), then a requested payout takes up to 2 business days
-- (finance.payfast_bank_days, 2) → worst case 5 days from payment to bank.
-- finance.payfast_payout_every_days no longer exists.

do $patch$
declare f text; g text;
begin
  f := pg_get_functiondef('public.fin_summary(date, date, boolean)'::regprocedure);
  g := replace(f, $q$  v_pfee := case when v_pt > 0 then 0 else round(v_payouts * coalesce((cfg->>'payfast_payout_fee')::numeric, 10), 2) end;$q$,
                  $q$  v_payouts := 0; v_pfee := 0;  -- payouts are never guessed: only recorded "PayFast payout fee" expenses count$q$);
  if g = f then raise exception 'fin_summary payout patch did not apply'; end if;
  g := replace(g, $q$'payouts', case when v_pt > 0 then null else v_payouts end,$q$,
                  $q$'payouts_recorded', coalesce((select (c->>'entries')::int from jsonb_array_elements(v_exp->'by_category') c where lower(c->>'category') = 'payfast payout fee' limit 1), 0),$q$);
  execute g;
end $patch$;

create or replace function public.fin_cash_position(p_orders_per_day numeric default null)
returns jsonb language plpgsql stable security definer set search_path = public, extensions as $$
declare
  cfg jsonb := public.fin__settings();
  v_today date := (now() at time zone 'Africa/Johannesburg')::date;
  v_hold numeric := greatest(0, coalesce((cfg->>'payfast_hold_days')::numeric, 3));
  v_bank numeric := greatest(0, coalesce((cfg->>'payfast_bank_days')::numeric, 2));
  v_fee numeric := coalesce((cfg->>'payfast_payout_fee')::numeric, 10);
  v_wait numeric; l jsonb; w jsonb;
  n int; pf int; v_gross numeric; v_store numeric; v_rider numeric; v_net numeric; v_wait_net numeric; v_wait_n int;
  v_opd numeric; v_pf_share numeric; per_store numeric; per_rider numeric; per_net numeric; d_store numeric; d_rider numeric;
begin
  perform public.fin__assert_admin();
  v_wait := v_hold + v_bank;
  l := public.fin__order_lines(v_today - 13, v_today, false);
  select count(*), count(*) filter (where e->>'source' = 'payfast'),
         coalesce(sum((e->'payment'->>'gross')::numeric) filter (where e->>'source' = 'payfast'), 0),
         coalesce(sum((e->'umzila'->>'owed_to_stores')::numeric) filter (where e->>'source' = 'payfast'), 0),
         coalesce(sum((e->'delivery'->>'rider_pay')::numeric) filter (where e->>'source' = 'payfast'), 0),
         coalesce(sum((e->'payment'->>'net')::numeric) filter (where e->>'source' = 'payfast'), 0)
    into n, pf, v_gross, v_store, v_rider, v_net from jsonb_array_elements(l) e;
  -- still held by PayFast (paid in the last hold days)
  w := public.fin__order_lines(v_today - greatest(0, ceil(v_hold)::int - 1), v_today, false);
  select coalesce(round(sum((e->'payment'->>'net')::numeric), 2), 0), count(*) into v_wait_net, v_wait_n
    from jsonb_array_elements(w) e where e->>'source' = 'payfast';

  v_pf_share := case when n > 0 then pf::numeric / n else 1 end;
  per_store := case when pf > 0 then v_store / pf else 0 end;
  per_rider := case when pf > 0 then v_rider / pf else 0 end;
  per_net := case when pf > 0 then v_net / pf else 0 end;
  v_opd := coalesce(p_orders_per_day, round(n / 14.0, 1));
  d_store := v_opd * v_pf_share * per_store;
  d_rider := v_opd * v_pf_share * per_rider;

  return jsonb_build_object(
    'settings', jsonb_build_object('hold_days', v_hold, 'bank_days', v_bank, 'payout_fee', v_fee, 'wait_days', v_wait),
    'pace', jsonb_build_object('days', 14, 'orders', n, 'payfast_orders', pf, 'orders_per_day', round(n / 14.0, 1),
                               'payfast_share', round(v_pf_share, 3), 'avg_payfast_order', case when pf > 0 then round(v_gross / pf, 2) else 0 end,
                               'store_per_order', round(per_store, 2), 'rider_per_order', round(per_rider, 2), 'net_per_order', round(per_net, 2)),
    'held', jsonb_build_object('amount', v_wait_net, 'orders', v_wait_n, 'since', v_today - greatest(0, ceil(v_hold)::int - 1)),
    'plan', jsonb_build_object('orders_per_day', v_opd,
      'stores_per_day', round(d_store, 2), 'riders_per_day', round(d_rider, 2),
      'reserve_riders_instant', round((d_store + d_rider) * v_wait, 2),
      'reserve_riders_weekly', round(d_store * v_wait + d_rider * greatest(0, v_wait - 7), 2)));
end $$;
revoke all on function public.fin_cash_position(numeric) from public, anon;
grant execute on function public.fin_cash_position(numeric) to authenticated;

update site_settings set value = (value - 'payfast_payout_every_days') || jsonb_build_object(
    'payfast_hold_days', coalesce((value->>'payfast_hold_days')::numeric, 3),
    'payfast_bank_days', 2)
 where key = 'finance';
