-- What was done at a site, its photos, and problems.

grant select on work_logs, work_log_photos, problems, files to authenticated;

-- seen by whoever can see the visit
create policy read_work on work_logs for select to authenticated
  using (exists (select 1 from site_visits v where v.id = site_visit_id));
create policy read_work_photos on work_log_photos for select to authenticated
  using (exists (select 1 from work_logs w where w.id = work_log_id));
create policy read_problems on problems for select to authenticated
  using (exists (select 1 from site_visits v where v.id = site_visit_id));
create policy read_files on files for select to authenticated
  using (uploaded_by = private.me() or private.my_role() in ('admin', 'accounts') or private.in_my_team(uploaded_by));

-- records one uploaded photo: {path, size, sha256, lat, lng}
create function private.add_site_photo(p_photo jsonb) returns uuid language sql security definer set search_path = public, extensions as $$
  select private.add_proof(p_photo ->> 'path', (p_photo ->> 'size')::integer, p_photo ->> 'sha256',
    private.point((p_photo ->> 'lat')::double precision, (p_photo ->> 'lng')::double precision))
$$;

-- the caller's own visit, while still at the site
create function private.check_open_visit(p_visit uuid) returns void language plpgsql security definer set search_path = public as $$
begin
  perform 1 from site_visits where id = p_visit and user_id = private.me() and left_at is null for update;
  if not found then raise exception 'You are not at this site'; end if;
end $$;

create function save_work(p_visit uuid, p_work_type uuid, p_description text, p_quantity numeric, p_status work_status, p_photos jsonb)
returns void language plpgsql security definer set search_path = public as $$
declare v_log uuid;
declare v_photo jsonb;
begin
  perform private.check_open_visit(p_visit);
  if coalesce(trim(p_description), '') = '' then raise exception 'Write what was done'; end if;
  if coalesce(jsonb_array_length(p_photos), 0) = 0 then raise exception 'Add at least one photo'; end if;
  insert into work_logs(site_visit_id, work_type_id, description, quantity, unit, work_status)
  select p_visit, id, trim(p_description), p_quantity, default_unit, p_status from work_types where id = p_work_type
  returning id into v_log;
  if v_log is null then raise exception 'Choose the type of work'; end if;
  for v_photo in select * from jsonb_array_elements(p_photos) loop
    insert into work_log_photos(work_log_id, file_id) values (v_log, private.add_site_photo(v_photo));
  end loop;
end $$;

create function report_problem(p_visit uuid, p_category text, p_description text, p_stops_work boolean, p_photo jsonb)
returns void language plpgsql security definer set search_path = public as $$
begin
  perform private.check_open_visit(p_visit);
  if coalesce(trim(p_description), '') = '' then raise exception 'Write what happened'; end if;
  insert into problems(site_visit_id, category, description, stops_work, photo_file_id)
  values (p_visit, p_category, trim(p_description), p_stops_work,
    case when p_photo is not null then private.add_site_photo(p_photo) end);
end $$;

-- a site worker cannot call a site finished without saying what was done
create function t_finished_needs_work() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if exists (select 1 from profiles where id = new.user_id and role = 'worker')
     and not exists (select 1 from work_logs where site_visit_id = new.id) then
    raise exception 'Add the work done first';
  end if;
  return new;
end $$;
create trigger finished_needs_work before update on site_visits for each row
  when (old.status = 'open' and new.status = 'finished') execute function t_finished_needs_work();

revoke execute on function private.add_site_photo, private.check_open_visit from public, anon, authenticated;
revoke execute on function save_work, report_problem from public, anon;
grant execute on function save_work, report_problem to authenticated;
