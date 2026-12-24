-- Journeys, following the route verification logic: a photo and place at start and at end only,
-- the server's time, road distance from the server, and approval with a reason for rejecting.

-- a "day" is the Indian day, not the server's (UTC)
alter function start_day set timezone to 'Asia/Kolkata';
alter function private.acts_as set timezone to 'Asia/Kolkata';

grant select on journeys to authenticated;
create policy read_journeys on journeys for select to authenticated
  using (user_id = private.me() or private.my_role() in ('admin', 'accounts') or private.in_my_team(user_id));

-- rupees per km: the setting in force today, else 3.25
create function private.ta_rate() returns numeric language sql stable security definer
set search_path = public set timezone = 'Asia/Kolkata' as $$
  select coalesce((select (value #>> '{}')::numeric from app_settings where key = 'ta_rate' and applies_from <= current_date
    order by applies_from desc limit 1), 3.25)
$$;

-- while a claim waits for a decision the toll, and so the total, may still change
create or replace function t_journey() returns trigger language plpgsql security definer set search_path = public as $$
declare may text[] := '{claim_status,reject_reason,approved_amount,payroll_line_id,updated_at}';
begin
  if tg_op = 'DELETE' then perform fail('journeys cannot be deleted'); end if;
  if old.ended_at is null then return new; end if;
  if old.claim_status = 'paid' then perform fail('paid journeys cannot be changed'); end if;
  if old.claim_status = 'submitted' then may := may || '{toll_amount,amount}'::text[]; end if;
  if old.distance_km is null then may := may || '{distance_km,distance_error,distance_filled_by,amount}'::text[]; end if;
  if to_jsonb(new) - may <> to_jsonb(old) - may then perform fail('a finished journey cannot be changed'); end if;
  return new;
end $$;

create function start_journey(p_job uuid, p_vehicle vehicle_type, p_from text, p_to text, p_path text, p_size integer, p_sha256 text,
  p_lat double precision, p_lng double precision, p_accuracy numeric, p_place text, p_mocked boolean, p_device_time timestamptz)
returns void language plpgsql security definer set search_path = public, extensions set timezone = 'Asia/Kolkata' as $$
declare v_at geography := private.point(p_lat, p_lng);
begin
  if p_vehicle is null or p_vehicle not in ('own_scooter', 'own_bike') then raise exception 'Only your own scooter or bike for now'; end if;
  if coalesce(trim(p_from), '') = '' or coalesce(trim(p_to), '') = '' then raise exception 'Say where from and where to'; end if;
  if p_job is not null and not private.on_job(p_job) then raise exception 'This job is not given to you'; end if;
  if p_mocked then raise exception 'Turn off fake location and try again'; end if;
  if exists (select 1 from journeys where user_id = auth.uid() and ended_at is null) then raise exception 'End the open journey first'; end if;
  insert into journeys(user_id, job_id, journey_date, vehicle_type, from_label, to_label, start_device_time,
    start_location, start_accuracy_m, start_place, start_photo_file_id)
  values (auth.uid(), p_job, current_date, p_vehicle, trim(p_from), trim(p_to), p_device_time,
    v_at, coalesce(round(p_accuracy), 9999), p_place, private.add_proof(p_path, p_size, p_sha256, v_at));
end $$;

-- gives back the journey's id so that its distance can be asked for
create function end_journey(p_path text, p_size integer, p_sha256 text, p_lat double precision, p_lng double precision,
  p_accuracy numeric, p_place text, p_mocked boolean, p_device_time timestamptz)
returns uuid language plpgsql security definer set search_path = public, extensions as $$
declare v_at geography := private.point(p_lat, p_lng);
declare v_id uuid;
begin
  if p_mocked then raise exception 'Turn off fake location and try again'; end if;
  select id into v_id from journeys where user_id = private.me() and ended_at is null for update;
  if v_id is null then raise exception 'No journey in progress'; end if;
  update journeys set ended_at = now(), end_device_time = p_device_time, end_location = v_at,
    end_accuracy_m = coalesce(round(p_accuracy), 9999), end_place = p_place,
    end_photo_file_id = private.add_proof(p_path, p_size, p_sha256, v_at), ta_rate = private.ta_rate()
  where id = v_id;
  return v_id;
end $$;

-- where a journey that still needs its distance began and ended; the access rules decide who may ask
create function journey_ends(p_id uuid)
returns table (from_lat double precision, from_lng double precision, to_lat double precision, to_lng double precision)
language sql stable security invoker set search_path = public, extensions as $$
  select st_y(start_location::geometry), st_x(start_location::geometry), st_y(end_location::geometry), st_x(end_location::geometry)
  from journeys where id = p_id and ended_at is not null and closed_by is null and distance_km is null
$$;

-- only the server function writes the distance
create function set_journey_distance(p_id uuid, p_km numeric, p_error text)
returns void language sql security definer set search_path = public as $$
  update journeys set distance_km = p_km, distance_error = case when p_km is null then p_error end,
    amount = round(p_km * ta_rate, 2) + toll_amount
  where id = p_id and ended_at is not null and closed_by is null and distance_km is null
$$;

create function set_toll(p_id uuid, p_amount numeric) returns void language plpgsql security definer set search_path = public as $$
begin
  if p_amount is null or p_amount < 0 or p_amount > 5000 then raise exception 'Toll must be between 0 and 5000'; end if;
  update journeys set toll_amount = round(p_amount, 2), amount = round(distance_km * ta_rate, 2) + round(p_amount, 2)
  where id = p_id and user_id = private.me() and ended_at is not null and closed_by is null and claim_status = 'submitted';
  if not found then raise exception 'A toll can only be changed while the journey is waiting for approval'; end if;
end $$;

-- who decides: Admin for a supervisor's own journeys, otherwise the supervisor or Admin; never the traveller
create function private.may_review(p_owner uuid) returns boolean language sql stable security definer set search_path = public as $$
  select p_owner <> private.me() and (private.my_role() = 'admin' or (private.my_role() = 'supervisor'
    and exists (select 1 from profiles where id = p_owner and role = 'worker' and private.acts_as(supervisor_id))))
$$;

-- drops an open journey; it stays on record and pays nothing
create function private.close_open_journey(p_id uuid, p_reason text) returns void language sql security definer set search_path = public as $$
  update journeys set ended_at = now(), closed_by = private.me(), close_reason = p_reason, claim_status = 'rejected', reject_reason = p_reason
  where id = p_id and ended_at is null
$$;

create function cancel_journey() returns void language plpgsql security definer set search_path = public as $$
declare v_id uuid;
begin
  select id into v_id from journeys where user_id = private.me() and ended_at is null for update;
  if v_id is null then raise exception 'No journey in progress'; end if;
  perform private.close_open_journey(v_id, 'Cancelled by the traveller');
end $$;

create function close_journey(p_id uuid, p_reason text) returns void language plpgsql security definer set search_path = public as $$
declare v_owner uuid;
begin
  if coalesce(trim(p_reason), '') = '' then raise exception 'Give a reason for closing the journey'; end if;
  select user_id into v_owner from journeys where id = p_id and ended_at is null for update;
  if v_owner is null or not coalesce(private.may_review(v_owner), false) then raise exception 'You cannot close this journey'; end if;
  perform private.close_open_journey(p_id, trim(p_reason));
end $$;

-- a decision can be changed until the money is paid; every decision is kept
create function review_journey(p_id uuid, p_approve boolean, p_reason text)
returns void language plpgsql security definer set search_path = public as $$
declare j journeys;
begin
  select * into j from journeys where id = p_id and ended_at is not null and closed_by is null and claim_status <> 'paid' for update;
  if j.id is null or not coalesce(private.may_review(j.user_id), false) then raise exception 'You cannot decide on this journey'; end if;
  if not p_approve and coalesce(trim(p_reason), '') = '' then raise exception 'Give a reason for rejecting'; end if;
  if p_approve and coalesce(j.distance_km, 0) = 0 then raise exception 'There is no distance, so it cannot be approved'; end if;
  update journeys set claim_status = case when p_approve then 'approved' else 'rejected' end::claim_status,
    approved_amount = case when p_approve then amount end, reject_reason = case when not p_approve then trim(p_reason) end
  where id = p_id;
  insert into approvals(journey_id, step, decision, approved_amount, reason, decided_by)
  values (p_id, 'journey', case when p_approve then 'approved' else 'sent_back' end::review_status,
    case when p_approve then j.amount end, nullif(trim(p_reason), ''), auth.uid());
end $$;

revoke execute on function private.ta_rate, private.may_review, private.close_open_journey from public, anon, authenticated;
revoke execute on function start_journey, end_journey, journey_ends, set_journey_distance, set_toll, cancel_journey, close_journey, review_journey
  from public, anon, authenticated;
grant execute on function start_journey, end_journey, journey_ends, set_toll, cancel_journey, close_journey, review_journey to authenticated;
grant execute on function set_journey_distance to service_role;
