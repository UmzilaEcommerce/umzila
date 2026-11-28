-- 39_staff_riders_paid.sql (2026-11-28)
-- 1. Security: the old RLS policies drivers_insert_own / drivers_update_own let ANY signed-in
--    account create its own drivers row (default eligibility 'eligible') or change its own
--    eligibility_status — a way round /rider approval. No page writes drivers directly (riders use
--    rider_apply / rider_set_vehicle; servers use the service role), so both are dropped and the
--    default becomes 'pending'. driver-heartbeat.js sets 'eligible' explicitly for staff.
-- 2. Staff riders (drivers.staff_paid, admin → Riders): paid by salary, so every payout for them
--    is marked paid the moment a trip finishes ("Paid" on /rider, nothing owed in admin).
drop policy if exists drivers_insert_own on public.drivers;
drop policy if exists drivers_update_own on public.drivers;
alter table public.drivers alter column eligibility_status set default 'pending';

alter table public.drivers add column if not exists staff_paid boolean not null default false;

create or replace function public.driver_payouts_staff_paid()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if exists (select 1 from drivers where id = new.driver_id and staff_paid) then
    new.status := 'paid';
    new.paid_at := coalesce(new.paid_at, now());
    new.paid_reference := coalesce(new.paid_reference, 'Staff rider — paid by salary');
  end if;
  return new;
end $$;
drop trigger if exists driver_payouts_staff_paid on public.driver_payouts;
create trigger driver_payouts_staff_paid before insert on public.driver_payouts
  for each row execute function public.driver_payouts_staff_paid();

create or replace function public.admin_rider_set_staff_paid(p_driver uuid, p_on boolean)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_n int := 0; v_amt numeric := 0;
begin
  perform public.fin__assert_admin();
  update drivers set staff_paid = coalesce(p_on, false) where id = p_driver;
  if p_on then  -- anything still owed is settled the same way
    with u as (update driver_payouts set status = 'paid', paid_at = now(), paid_reference = 'Staff rider — paid by salary', paid_by = auth.uid()
                where driver_id = p_driver and status = 'pending' returning amount)
    select count(*), coalesce(sum(amount), 0) into v_n, v_amt from u;
  end if;
  return jsonb_build_object('payouts', v_n, 'amount', v_amt);
end $$;
revoke all on function public.admin_rider_set_staff_paid(uuid, boolean) from public, anon;
grant execute on function public.admin_rider_set_staff_paid(uuid, boolean) to authenticated;

-- admin_riders(): + staff_paid
do $patch$
declare f text; g text;
begin
  f := pg_get_functiondef('public.admin_riders()'::regprocedure);
  g := replace(f, '''status'', d.eligibility_status,', '''status'', d.eligibility_status, ''staff_paid'', d.staff_paid,');
  if g = f then raise exception 'admin_riders patch did not apply'; end if;
  execute g;
end $patch$;

-- The two staff riders today (ntandob38 + Siphamandla): everything owed → paid.
update drivers set staff_paid = true where id in ('05dbe8c8-b4f9-4dec-bd1c-066107437489', '19f7cef0-218d-4601-a00c-914ca16dc270');
update driver_payouts set status = 'paid', paid_at = now(), paid_reference = 'Staff rider — paid by salary'
 where driver_id in ('05dbe8c8-b4f9-4dec-bd1c-066107437489', '19f7cef0-218d-4601-a00c-914ca16dc270') and status = 'pending';
