// netlify/functions/driver-heartbeat.js
//
// Delivery network Stage 8 — a driver's own client (logistics.html) calls
// this repeatedly while a rep has the delivery panel open, to report
// online/offline status and (while online) their current position. This is
// also how a rep's account *becomes* a driver in the first place: the first
// call for a given auth.uid() with no existing `drivers` row self-registers
// one, matching this repo's convention of not needing separate manual
// seeding (see toggle-favourite.js's identical anonymous/first-touch pattern
// for a different table).
//
// Never trusts a client-supplied driverId/userId -- the caller's identity is
// always resolved from their own auth token first.
const { createClient } = require('@supabase/supabase-js');
const { sweepWaitingDeliveries } = require('./lib/batch-dispatch');
const { transitionDelivery } = require('./lib/delivery-state');
const { notify } = require('./lib/notify');

const headers = {
  'Content-Type': 'application/json',
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Authorization'
};

const DRIVER_SELECT_COLUMNS = 'id, user_id, is_online, last_seen_at, last_location_at, heading, speed, vehicle_description, can_do_scheduled_collections, can_do_live_delivery, eligibility_status';

function toFiniteNumber(v) {
  const n = typeof v === 'string' ? parseFloat(v) : v;
  return typeof n === 'number' && Number.isFinite(n) ? n : null;
}

exports.handler = async function (event) {
  if (event.httpMethod === 'OPTIONS') return { statusCode: 204, headers, body: '' };
  if (event.httpMethod !== 'POST') {
    return { statusCode: 405, headers, body: JSON.stringify({ error: 'Method Not Allowed' }) };
  }

  const SUPABASE_URL = process.env.SUPABASE_URL || '';
  const SERVICE_KEY = process.env.SUPABASE_SERVICE_ROLE_KEY || '';
  if (!SUPABASE_URL || !SERVICE_KEY) {
    return { statusCode: 500, headers, body: JSON.stringify({ error: 'Server configuration error' }) };
  }

  const authHeader = event.headers['authorization'] || event.headers['Authorization'] || '';
  const token = authHeader.startsWith('Bearer ') ? authHeader.slice(7).trim() : '';
  if (!token) return { statusCode: 401, headers, body: JSON.stringify({ error: 'Unauthorized' }) };

  const admin = createClient(SUPABASE_URL, SERVICE_KEY, {
    auth: { autoRefreshToken: false, persistSession: false }
  });

  const { data: { user }, error: authErr } = await admin.auth.getUser(token);
  if (authErr || !user) return { statusCode: 401, headers, body: JSON.stringify({ error: 'Invalid session' }) };

  let body;
  try { body = JSON.parse(event.body || '{}'); } catch {
    return { statusCode: 400, headers, body: JSON.stringify({ error: 'Invalid JSON' }) };
  }

  if (typeof body.isOnline !== 'boolean') {
    return { statusCode: 400, headers, body: JSON.stringify({ error: 'isOnline (boolean) required' }) };
  }
  const isOnline = body.isOnline;

  // A location update only happens when BOTH lat and lon are valid finite
  // numbers in range -- going offline (or a heartbeat with no fix yet)
  // should never be blocked on having a location to send.
  const lat = toFiniteNumber(body.lat);
  const lon = toFiniteNumber(body.lon);
  const hasLocation = lat !== null && lon !== null && lat >= -90 && lat <= 90 && lon >= -180 && lon <= 180;
  const heading = toFiniteNumber(body.heading);
  const speed = toFiniteNumber(body.speed);

  const nowIso = new Date().toISOString();

  const { data: existing, error: lookupError } = await admin
    .from('drivers')
    .select('id, eligibility_status')
    .eq('user_id', user.id)
    .maybeSingle();
  if (lookupError) {
    console.error('driver-heartbeat: lookup failed', lookupError.message);
    return { statusCode: 500, headers, body: JSON.stringify({ error: 'Failed to look up driver record' }) };
  }

  // Riders (2026-11-28, /rider): a rider row is created by applying on /rider (pending) or by an
  // admin (admin → Riders) — never by a heartbeat from an ordinary account, or anyone could make
  // themselves an eligible rider and see customer addresses. Staff (logistics/admin) still
  // self-register as before. Only approved riders can go online; going offline always works.
  if (!existing) {
    const [{ data: adm }, { data: roles }] = await Promise.all([
      admin.from('admins').select('user_id').eq('user_id', user.id).maybeSingle(),
      admin.from('user_roles').select('role').eq('user_id', user.id).eq('is_active', true)
    ]);
    const staff = !!adm || (roles || []).some(r => ['logistics', 'admin'].includes(String(r.role || '').toLowerCase()));
    if (!staff) return { statusCode: 403, headers, body: JSON.stringify({ error: 'Apply as a rider first.', code: 'NOT_RIDER' }) };
  } else if (isOnline && existing.eligibility_status !== 'eligible') {
    const pending = existing.eligibility_status === 'pending';
    return { statusCode: 403, headers, body: JSON.stringify({ error: pending ? 'Your rider account is waiting for approval.' : 'Your rider account is paused — contact Umzila.', code: pending ? 'RIDER_PENDING' : 'RIDER_SUSPENDED' }) };
  }

  let driverRow;
  if (!existing) {
    // First-ever heartbeat for this user -- self-register as a driver
    // (this is intentionally how a rep's account becomes a driver; no
    // separate onboarding/seeding step exists or is needed for the pilot).
    const insertPayload = { user_id: user.id, is_online: isOnline, last_seen_at: nowIso, eligibility_status: 'eligible' }; // staff only (checked above); the column default is 'pending'
    if (hasLocation) {
      insertPayload.last_location = `SRID=4326;POINT(${lon} ${lat})`;
      insertPayload.last_location_at = nowIso;
      if (heading !== null) insertPayload.heading = heading;
      if (speed !== null) insertPayload.speed = speed;
    }
    const { data: inserted, error: insertError } = await admin
      .from('drivers')
      .insert(insertPayload)
      .select(DRIVER_SELECT_COLUMNS)
      .single();
    if (insertError) {
      console.error('driver-heartbeat: self-registration failed', insertError.message);
      return { statusCode: 500, headers, body: JSON.stringify({ error: 'Failed to register driver' }) };
    }
    driverRow = inserted;
  } else {
    const patch = { is_online: isOnline, last_seen_at: nowIso };
    if (hasLocation) {
      patch.last_location = `SRID=4326;POINT(${lon} ${lat})`;
      patch.last_location_at = nowIso;
      if (heading !== null) patch.heading = heading;
      if (speed !== null) patch.speed = speed;
    }
    const { data: updated, error: updateError } = await admin
      .from('drivers')
      .update(patch)
      .eq('id', existing.id)
      .select(DRIVER_SELECT_COLUMNS)
      .single();
    if (updateError) {
      console.error('driver-heartbeat: update failed', updateError.message);
      return { statusCode: 500, headers, body: JSON.stringify({ error: 'Failed to update driver record' }) };
    }
    driverRow = updated;
  }

  // "Almost there" email (2026-11-27): once the rider is within the admin's distance of the
  // customer they're heading to (near_drop_deliveries reads site_settings 'delivery_emails'),
  // send it (notification_log NEARBY, once). The "I've arrived" tap then sends "your rider is
  // outside" (ARRIVING). Best-effort: never fails the heartbeat.
  if (isOnline && hasLocation && driverRow) {
    try {
      const { data: near, error: nearErr } = await admin.rpc('near_drop_deliveries', { p_driver: driverRow.id, p_lat: lat, p_lon: lon });
      if (nearErr) console.warn('driver-heartbeat: near_drop_deliveries failed', nearErr.message);
      for (const id of near || []) await notify(admin, id, 'NEARBY');
    } catch (e) {
      console.warn('driver-heartbeat: almost-there email failed', e && e.message);
    }
  }

  // Keep orders moving (2026-10-04 — they used to stall forever):
  //  1. an offer nobody answered within its window is expired and its
  //     delivery goes back to READY_FOR_DISPATCH;
  //  2. while any eligible rider is online, waiting deliveries are offered
  //     onto a trip that fits them, or to a free rider (an order that became ready while nobody was online,
  //     or whose offer was declined/expired). dispatchDelivery() picks the
  //     nearest eligible online rider and never double-offers.
  // Best-effort: never fails the heartbeat itself.
  if (isOnline && driverRow && driverRow.eligibility_status === 'eligible' && driverRow.can_do_live_delivery) {
    try {
      const { data: stale } = await admin.from('driver_offers').select('id, delivery_id')
        .eq('status', 'pending').lt('expires_at', nowIso).limit(10);
      for (const o of stale || []) {
        const { data: exp } = await admin.from('driver_offers').update({ status: 'expired' })
          .eq('id', o.id).eq('status', 'pending').select('id');
        if (exp && exp.length) {
          await transitionDelivery(admin, o.delivery_id, 'READY_FOR_DISPATCH', { type: 'system', id: null }, { eventType: 'OFFER_EXPIRED' })
            .catch(() => {});
        }
      }
      // Waiting orders: onto a rider's trip if they fit (multi-drop), else
      // to the nearest free rider.
      await sweepWaitingDeliveries(admin, { limit: 3 });
    } catch (e) {
      console.warn('driver-heartbeat: redispatch sweep failed', e && e.message);
    }
  }

  return { statusCode: 200, headers, body: JSON.stringify({ ok: true, driver: driverRow }) };
};
