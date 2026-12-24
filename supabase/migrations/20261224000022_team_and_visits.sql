-- The team on a job, and arriving at and leaving a site.

-- a supervisor adds only workers of the own team, and afterwards can only take them off
drop policy assign on job_assignments;
create policy assign on job_assignments for insert to authenticated
  with check (assigned_by = private.me() and (private.my_role() = 'admin'
    or (private.supervises_job(job_id) and private.in_my_team(worker_id))));
create trigger own_columns before update on job_assignments for each row
  execute function private.t_own_columns('{removed_at,removed_by,removed_reason,updated_at}');

create function t_assign_worker() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from profiles where id = new.worker_id and role = 'worker' and is_active) then
    raise exception 'Only an active site worker can join a team';
  end if;
  return new;
end $$;
create trigger worker_only before insert on job_assignments for each row execute function t_assign_worker();

grant select on site_visits to authenticated;
create policy read_visits on site_visits for select to authenticated
  using (user_id = private.me() or private.my_role() in ('admin', 'accounts') or private.supervises_job(job_id));

-- the site's place on the map, set by someone standing there
create function set_site_location(p_job uuid, p_lat double precision, p_lng double precision) returns void
language plpgsql security definer set search_path = public, extensions as $$
begin
  if private.my_role() is distinct from 'admin' and not private.supervises_job(p_job) then
    raise exception 'Only the job''s supervisor or Admin can set this';
  end if;
  update client_sites set location = private.point(p_lat, p_lng) where id = (select site_id from jobs where id = p_job);
end $$;

-- Gives back the distance in metres, and saves nothing, when it is far and no reason was given.
create function arrive(p_job uuid, p_lat double precision, p_lng double precision, p_reason text, p_mocked boolean)
returns integer language plpgsql security definer set search_path = public, extensions as $$
declare v_day uuid;
declare v_far_m integer;
begin
  if private.my_role() is null or not private.on_job(p_job) then raise exception 'This job is not given to you'; end if;
  if p_mocked then raise exception 'Turn off fake location and try again'; end if;
  select id into v_day from attendance where user_id = auth.uid() and status = 'working' and start_at > now() - interval '24 hours'
  order by start_at desc limit 1 for update;
  if v_day is null then raise exception 'Start your day first'; end if;
  if exists (select 1 from site_visits where attendance_id = v_day and left_at is null) then raise exception 'Leave the other site first'; end if;

  select round(st_distance(s.location, private.point(p_lat, p_lng))) into v_far_m
  from jobs j join client_sites s on s.id = j.site_id where j.id = p_job and j.status not in ('finished', 'cancelled');
  if not found then raise exception 'This job is closed'; end if;
  if v_far_m > 500 and coalesce(trim(p_reason), '') = '' then return v_far_m; end if;

  insert into site_visits(attendance_id, job_id, user_id, arrived_at, arrive_location, distance_from_site_m, is_far, far_reason)
  values (v_day, p_job, auth.uid(), now(), private.point(p_lat, p_lng), v_far_m, coalesce(v_far_m > 500, false),
    case when v_far_m > 500 then trim(p_reason) end);
  update jobs set status = 'running' where id = p_job and status = 'new';
  return null;
end $$;

create function leave_site(p_visit uuid, p_finished boolean) returns void language plpgsql security definer set search_path = public as $$
begin
  update site_visits set left_at = now(), status = case when p_finished then 'finished' else 'continues_tomorrow' end::visit_status
  where id = p_visit and user_id = private.me() and left_at is null;
  if not found then raise exception 'You have already left this site'; end if;
end $$;

-- a day cannot end while a site is still open
create function t_day_sites() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if exists (select 1 from site_visits where attendance_id = new.id and left_at is null) then
    raise exception 'Leave the site first';
  end if;
  return new;
end $$;
create trigger sites_left before update on attendance for each row
  when (old.status = 'working' and new.status = 'ended') execute function t_day_sites();

revoke execute on function set_site_location, arrive, leave_site from public, anon;
grant execute on function set_site_location, arrive, leave_site to authenticated;
