-- 41_finance_cash_founder.sql (2026-11-28) — founder's Finances asks:
--  1. Founder rider pay: profit is shown WITH it ("Profit") and then without it ("Profit after
--     founder pay"). Founder pay = rider pay on deliveries by drivers.founder_rider for orders paid
--     from finance.rider_split_from (before that founders were not paid per delivery).
--  2. PayFast charges a flat payout fee (finance.payfast_payout_fee, R10) every time money is paid
--     to the bank (every finance.payfast_payout_every_days). Counted in the profit as an estimate
--     unless "PayFast payout fee" expenses are typed for the period (then those are used).
--  3. totals.cash = money moved in the period (PayFast in → fees → payout fees → to the bank; cash
--     in hand; paid to stores and riders).
--  4. fin_cash_position(p_orders_per_day) = what is waiting in PayFast now and the cash reserve
--     needed (stores are paid at once; PayFast money takes payout-every + finance.payfast_bank_days
--     (worst case 5: fees released after 2 days, payout takes 2, +1) to reach the bank).

create or replace function public.fin__founder_delivery(p_delivery uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from deliveries d join routes r on r.id = d.route_id join drivers dr on dr.id = r.driver_id
                  where d.id = p_delivery and dr.founder_rider)
$$;
revoke all on function public.fin__founder_delivery(uuid) from public, anon, authenticated;

do $patch$
declare f text; g text; a text; b text;
begin
  f := pg_get_functiondef('public.fin_summary(date, date, boolean)'::regprocedure);
  a := $a$  t := t || jsonb_build_object('other_income', v_other_total, 'other_income_detail', v_other,
                               'expenses', v_exp_total, 'expenses_detail', v_exp,
                               'net_profit', round(v_gp + v_other_total - v_exp_total, 2));$a$;
  b := $b$  -- founder pay (kept in "Profit", removed in "Profit after founder pay")
  select coalesce(round(sum((e->'delivery'->>'rider_pay')::numeric), 2), 0) into v_founder
    from jsonb_array_elements(v_inc) e
   where cfg ? 'rider_split_from' and (e->'delivery'->>'delivery_id') is not null
     and (e->>'when')::timestamptz >= (cfg->>'rider_split_from')::timestamptz
     and public.fin__founder_delivery((e->'delivery'->>'delivery_id')::uuid);
  -- PayFast payout fees: typed "PayFast payout fee" expenses win, else estimated
  select coalesce(sum((c->>'amount')::numeric), 0) into v_pt
    from jsonb_array_elements(v_exp->'by_category') c where lower(c->>'category') = 'payfast payout fee';
  select coalesce(round(sum((e->'payment'->>'gross')::numeric), 2), 0), coalesce(round(sum((e->'payment'->>'fee')::numeric), 2), 0)
    into v_pf_gross, v_pf_fees from jsonb_array_elements(v_inc) e where e->>'source' = 'payfast';
  v_pdays := least(p_to, (now() at time zone 'Africa/Johannesburg')::date) - p_from + 1;
  v_payouts := case when v_pf_gross > 0 and v_pdays > 0 then ceil(v_pdays::numeric / greatest(1, coalesce((cfg->>'payfast_payout_every_days')::numeric, 7)))::int else 0 end;
  v_pfee := case when v_pt > 0 then 0 else round(v_payouts * coalesce((cfg->>'payfast_payout_fee')::numeric, 10), 2) end;

  t := t || jsonb_build_object('other_income', v_other_total, 'other_income_detail', v_other,
                               'expenses', v_exp_total, 'expenses_detail', v_exp,
                               'payout_fees', v_pfee, 'payout_fees_typed', v_pt, 'payouts_estimated', case when v_pt > 0 then 0 else v_payouts end,
                               'net_profit', round(v_gp + v_other_total - v_exp_total - v_pfee, 2),
                               'founder_pay', v_founder,
                               'net_after_founder', round(v_gp + v_other_total - v_exp_total - v_pfee - v_founder, 2),
                               'cash', jsonb_build_object(
                                 'payfast_gross', v_pf_gross, 'payfast_fees', v_pf_fees, 'payfast_net', round(v_pf_gross - v_pf_fees, 2),
                                 'payout_fees', round(v_pfee + v_pt, 2), 'payouts', case when v_pt > 0 then null else v_payouts end,
                                 'to_bank', round(v_pf_gross - v_pf_fees - v_pfee - v_pt, 2),
                                 'cash_in_hand', round((t->>'gross')::numeric - v_pf_gross, 2),
                                 'paid_to_stores', (t->>'owed_to_stores')::numeric,
                                 'paid_to_riders', (t->>'rider_pay')::numeric,
                                 'founder_pay', v_founder,
                                 'own_stock', (t->>'house_cogs')::numeric,
                                 'refunds', (t->>'refunds')::numeric));$b$;
  if strpos(f, a) = 0 then raise exception 'fin_summary net block not found'; end if;
  g := replace(f, a, b);
  g := replace(g, '  r record;' || chr(10) || 'begin',
                  '  r record;' || chr(10) || '  v_founder numeric := 0; v_pt numeric := 0; v_pf_gross numeric := 0; v_pf_fees numeric := 0; v_pdays int; v_payouts int := 0; v_pfee numeric := 0;' || chr(10) || 'begin');
  -- the "profit" insight + rider insight use the new figures / wording
  g := replace(g, 'if round(v_gp + v_other_total - v_exp_total, 2) > 0 then', 'if round(v_gp + v_other_total - v_exp_total - v_pfee, 2) > 0 then');
  g := replace(g, $q$'title', 'Profit of R' || round(v_gp + v_other_total - v_exp_total, 2),$q$, $q$'title', 'Profit of R' || round(v_gp + v_other_total - v_exp_total - v_pfee, 2),$q$);
  g := replace(g, $q$'amount', round(v_gp + v_other_total - v_exp_total, 2));$q$, $q$'amount', round(v_gp + v_other_total - v_exp_total - v_pfee, 2));$q$);
  g := replace(g, $q$'Riders are staff — record their wages and fuel under Expenses. Switch \"Count rider pay as a cost\" on when riders become contractors.'$q$,
                  $q$'Founder riders and orders paid while "External riders" was off. Founder pay is shown separately under the profit.'$q$);
  g := replace(g, $q$'Riders are staff — record their wages and fuel under Expenses. Switch "Count rider pay as a cost" on when riders become contractors.'$q$,
                  $q$'Founder riders and orders paid while "External riders" was off. Founder pay is shown separately under the profit.'$q$);
  if strpos(g, 'v_founder numeric') = 0 then raise exception 'fin_summary declare patch did not apply'; end if;
  execute g;
end $patch$;

-- Cash position now: PayFast money not in the bank yet + the reserve to keep.
create or replace function public.fin_cash_position(p_orders_per_day numeric default null)
returns jsonb language plpgsql stable security definer set search_path = public, extensions as $$
declare
  cfg jsonb := public.fin__settings();
  v_today date := (now() at time zone 'Africa/Johannesburg')::date;
  v_every numeric := greatest(1, coalesce((cfg->>'payfast_payout_every_days')::numeric, 7));
  v_bank numeric := greatest(0, coalesce((cfg->>'payfast_bank_days')::numeric, 5));
  v_fee numeric := coalesce((cfg->>'payfast_payout_fee')::numeric, 10);
  v_wait numeric; l jsonb; w jsonb;
  n int; pf int; v_gross numeric; v_store numeric; v_rider numeric; v_net numeric; v_wait_net numeric; v_wait_n int;
  v_opd numeric; v_pf_share numeric; per_store numeric; per_rider numeric; per_net numeric; d_store numeric; d_rider numeric;
begin
  perform public.fin__assert_admin();
  v_wait := v_every + v_bank;
  l := public.fin__order_lines(v_today - 13, v_today, false);   -- pace: last 14 days
  select count(*), count(*) filter (where e->>'source' = 'payfast'),
         coalesce(sum((e->'payment'->>'gross')::numeric) filter (where e->>'source' = 'payfast'), 0),
         coalesce(sum((e->'umzila'->>'owed_to_stores')::numeric) filter (where e->>'source' = 'payfast'), 0),
         coalesce(sum((e->'delivery'->>'rider_pay')::numeric) filter (where e->>'source' = 'payfast'), 0),
         coalesce(sum((e->'payment'->>'net')::numeric) filter (where e->>'source' = 'payfast'), 0)
    into n, pf, v_gross, v_store, v_rider, v_net from jsonb_array_elements(l) e;
  -- waiting in PayFast / on the way: PayFast orders of the last (every + bank days) days, worst case
  w := public.fin__order_lines(v_today - (ceil(v_wait)::int - 1), v_today, false);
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
    'settings', jsonb_build_object('payout_every_days', v_every, 'bank_days', v_bank, 'payout_fee', v_fee, 'wait_days', v_wait),
    'pace', jsonb_build_object('days', 14, 'orders', n, 'payfast_orders', pf, 'orders_per_day', round(n / 14.0, 1),
                               'payfast_share', round(v_pf_share, 3), 'avg_payfast_order', case when pf > 0 then round(v_gross / pf, 2) else 0 end,
                               'store_per_order', round(per_store, 2), 'rider_per_order', round(per_rider, 2), 'net_per_order', round(per_net, 2)),
    'waiting', jsonb_build_object('amount', v_wait_net, 'orders', v_wait_n, 'since', v_today - (ceil(v_wait)::int - 1)),
    'plan', jsonb_build_object('orders_per_day', v_opd,
      'stores_per_day', round(d_store, 2), 'riders_per_day', round(d_rider, 2),
      'reserve_riders_instant', round((d_store + d_rider) * v_wait + v_fee, 2),
      'reserve_riders_weekly', round(d_store * v_wait + d_rider * greatest(0, v_wait - 7) + v_fee, 2),
      'payout_fees_month', round(v_fee * ceil(30 / v_every), 2)));
end $$;
revoke all on function public.fin_cash_position(numeric) from public, anon;
grant execute on function public.fin_cash_position(numeric) to authenticated;

update site_settings set value = value || jsonb_build_object(
    'payfast_payout_fee', coalesce((value->>'payfast_payout_fee')::numeric, 10),
    'payfast_payout_every_days', coalesce((value->>'payfast_payout_every_days')::numeric, 7),
    'payfast_bank_days', coalesce((value->>'payfast_bank_days')::numeric, 5))
 where key = 'finance';
