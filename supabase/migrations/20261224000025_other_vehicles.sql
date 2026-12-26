-- Company vehicle (fuel only), hired ride (fare only) and "travelled with".

grant select, insert, update on vehicles to authenticated;
create policy read_all on vehicles for select to authenticated using (private.me() is not null);
create policy admin_add on vehicles for insert to authenticated with check (private.my_role() = 'admin');
create policy admin_change on vehicles for update to authenticated using (private.my_role() = 'admin');

grant select on journey_companions, fuel_entries to authenticated;
create policy read_companions on journey_companions for select to authenticated
  using (exists (select 1 from journeys j where j.id = journey_id));
create policy read_fuel on fuel_entries for select to authenticated
  using (user_id = private.me() or private.my_role() in ('admin', 'accounts') or private.in_my_team(user_id));

-- the total follows from the vehicle: km x rate (own vehicle only) + toll + fare (hired only)
create function t_journey_total() returns trigger language plpgsql set search_path = public as $$
begin
  if new.ended_at is not null and new.closed_by is null then
    new.amount := case when new.vehicle_type in ('own_scooter', 'own_bike') and new.distance_km is null then null
      else round(coalesce(new.distance_km, 0) * coalesce(new.ta_rate, 0), 2) + new.toll_amount + coalesce(new.fare_amount, 0) end;
  end if;
  return new;
end $$;
-- the name sorts after "guard" and "steps", so their checks see the row as it was asked for
create trigger total before update of ended_at, distance_km, toll_amount, fare_amount on journeys
  for each row execute function t_journey_total();

-- while a claim waits for a decision the toll and fare, and so the total, may still change
create or replace function t_journey() returns trigger language plpgsql security definer set search_path = public as $$
declare may text[] := '{claim_status,reject_reason,approved_amount,payroll_line_id,updated_at}';
begin
  if tg_op = 'DELETE' then perform fail('journeys cannot be deleted'); end if;
  if old.ended_at is null then return new; end if;
  if old.claim_status = 'paid' then perform fail('paid journeys cannot be changed'); end if;
  if old.claim_status = 'submitted' then may := may || '{toll_amount,fare_amount,fare_file_id,amount}'::text[]; end if;
  if old.distance_km is null then may := may || '{distance_km,distance_error,distance_filled_by,amount}'::text[]; end if;
  if to_jsonb(new) - may <> to_jsonb(old) - may then perform fail('a finished journey cannot be changed'); end if;
  return new;
end $$;

drop function start_journey(uuid, vehicle_type, text, text, text, integer, text, double precision, double precision, numeric, text, boolean, timestamptz);
create function start_journey(p_job uuid, p_vehicle vehicle_type, p_from text, p_to text, p_path text, p_size integer, p_sha256 text,
  p_lat double precision, p_lng double precision, p_accuracy numeric, p_place text, p_mocked boolean, p_device_time timestamptz,
  p_vehicle_id uuid default null, p_with_name text default null, p_with_phone text default null)
returns void language plpgsql security definer set search_path = public, extensions set timezone = 'Asia/Kolkata' as $$
declare v_at geography := private.point(p_lat, p_lng);
declare v_id uuid;
begin
  if p_vehicle is null then raise exception 'Choose the vehicle'; end if;
  if p_vehicle = 'company' and not exists (select 1 from vehicles where id = p_vehicle_id and ownership = 'company' and is_active) then
    raise exception 'Choose the company vehicle';
  end if;
  if coalesce(trim(p_from), '') = '' or coalesce(trim(p_to), '') = '' then raise exception 'Say where from and where to'; end if;
  if p_job is not null and not private.on_job(p_job) then raise exception 'This job is not given to you'; end if;
  if p_mocked then raise exception 'Turn off fake location and try again'; end if;
  if exists (select 1 from journeys where user_id = auth.uid() and ended_at is null) then raise exception 'End the open journey first'; end if;
  insert into journeys(user_id, job_id, journey_date, vehicle_type, vehicle_id, from_label, to_label, start_device_time,
    start_location, start_accuracy_m, start_place, start_photo_file_id)
  values (auth.uid(), p_job, current_date, p_vehicle, case when p_vehicle = 'company' then p_vehicle_id end, trim(p_from), trim(p_to),
    p_device_time, v_at, coalesce(round(p_accuracy), 9999), p_place, private.add_proof(p_path, p_size, p_sha256, v_at))
  returning id into v_id;
  if coalesce(trim(p_with_name), '') <> '' then
    insert into journey_companions(journey_id, name, contact_number) values (v_id, trim(p_with_name), nullif(trim(p_with_phone), ''));
  end if;
end $$;

-- only your own vehicle earns money per km
create or replace function end_journey(p_path text, p_size integer, p_sha256 text, p_lat double precision, p_lng double precision,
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
    end_photo_file_id = private.add_proof(p_path, p_size, p_sha256, v_at),
    ta_rate = case when vehicle_type in ('own_scooter', 'own_bike') then private.ta_rate() else 0 end
  where id = v_id;
  return v_id;
end $$;

create function set_fare(p_id uuid, p_amount numeric, p_photo jsonb) returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_amount is null or p_amount <= 0 or p_amount > 20000 then raise exception 'Enter the fare you paid'; end if;
  if p_photo is null then raise exception 'Add a photo of the receipt or payment'; end if;
  perform 1 from journeys where id = p_id and user_id = private.me() and vehicle_type = 'hired'
    and ended_at is not null and closed_by is null and claim_status = 'submitted' for update;
  if not found then raise exception 'A fare can only be added to your hired ride while it waits for approval'; end if;
  update journeys set fare_amount = round(p_amount, 2), fare_file_id = private.add_site_photo(p_photo) where id = p_id;
end $$;

create function add_fuel(p_journey uuid, p_litres numeric, p_amount numeric, p_odometer numeric, p_pay_mode pay_mode, p_photo jsonb)
returns void language plpgsql security definer set search_path = public set timezone = 'Asia/Kolkata' as $$
declare v_vehicle uuid;
declare v_last numeric;
begin
  select vehicle_id into v_vehicle from journeys where id = p_journey and user_id = private.me() and vehicle_type = 'company'
    and closed_by is null and claim_status = 'submitted';
  if v_vehicle is null then raise exception 'Fuel can only be added to your company vehicle journey while it waits for approval'; end if;
  if coalesce(p_litres, 0) <= 0 or coalesce(p_amount, 0) <= 0 or coalesce(p_odometer, 0) <= 0 or p_pay_mode is null then
    raise exception 'Fill in litres, amount, odometer and how it was paid';
  end if;
  if p_photo is null then raise exception 'Add a photo of the fuel bill'; end if;
  select max(odometer_km) into v_last from fuel_entries where vehicle_id = v_vehicle and entry_date <= current_date;
  if p_odometer < v_last then raise exception 'The odometer cannot be less than the last reading, % km', v_last; end if;
  insert into fuel_entries(vehicle_id, user_id, journey_id, entry_date, litres, amount, odometer_km, pay_mode, bill_file_id)
  values (v_vehicle, auth.uid(), p_journey, current_date, p_litres, p_amount, p_odometer, p_pay_mode, private.add_site_photo(p_photo));
end $$;

-- as before, except that a hired ride needs its fare instead of a distance
create or replace function review_journey(p_id uuid, p_approve boolean, p_reason text)
returns void language plpgsql security definer set search_path = public as $$
declare j journeys;
begin
  select * into j from journeys where id = p_id and ended_at is not null and closed_by is null and claim_status <> 'paid' for update;
  if j.id is null or not coalesce(private.may_review(j.user_id), false) then raise exception 'You cannot decide on this journey'; end if;
  if not p_approve and coalesce(trim(p_reason), '') = '' then raise exception 'Give a reason for rejecting'; end if;
  if p_approve and j.vehicle_type = 'hired' and j.fare_amount is null then raise exception 'The fare and receipt are not added yet'; end if;
  if p_approve and j.vehicle_type <> 'hired' and coalesce(j.distance_km, 0) = 0 then
    raise exception 'There is no distance, so it cannot be approved';
  end if;
  update journeys set claim_status = case when p_approve then 'approved' else 'rejected' end::claim_status,
    approved_amount = case when p_approve then amount end, reject_reason = case when not p_approve then trim(p_reason) end
  where id = p_id;
  insert into approvals(journey_id, step, decision, approved_amount, reason, decided_by)
  values (p_id, 'journey', case when p_approve then 'approved' else 'sent_back' end::review_status,
    case when p_approve then j.amount end, nullif(trim(p_reason), ''), auth.uid());
end $$;

revoke execute on function start_journey, set_fare, add_fuel from public, anon;
grant execute on function start_journey, set_fare, add_fuel to authenticated;
