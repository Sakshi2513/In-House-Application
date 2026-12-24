-- Start and end of day: a private place for photos, and functions that use the server's time.

insert into storage.buckets(id, name, public, file_size_limit, allowed_mime_types)
values ('proofs', 'proofs', false, 10485760, array['image/jpeg']);

-- each person's photos sit in a folder named after them; nothing can be changed or deleted
create policy proofs_add_own on storage.objects for insert to authenticated
  with check (bucket_id = 'proofs' and (storage.foldername(name))[1] = private.me()::text);
create policy proofs_read on storage.objects for select to authenticated
  using (bucket_id = 'proofs' and ((storage.foldername(name))[1] = private.me()::text
    or private.my_role() in ('admin', 'accounts') or private.in_my_team(((storage.foldername(name))[1])::uuid)));

grant select on attendance to authenticated;
create policy read_days on attendance for select to authenticated
  using (user_id = private.me() or private.my_role() in ('admin', 'accounts') or private.acts_as(approving_supervisor_id));

-- records an uploaded photo of the caller and returns its id
create function private.add_proof(p_path text, p_size integer, p_sha256 text, p_location extensions.geography) returns uuid
language plpgsql security definer set search_path = public as $$
declare v_id uuid;
begin
  if private.my_role() is null or private.my_role() not in ('worker', 'supervisor') then raise exception 'Only site workers and supervisors mark a day'; end if;
  if split_part(p_path, '/', 1) <> auth.uid()::text
     or not exists (select 1 from storage.objects where bucket_id = 'proofs' and name = p_path) then
    raise exception 'The photo did not reach the server. Try again.';
  end if;
  insert into files(bucket, path, mime_type, size_bytes, sha256, location, taken_at, uploaded_by)
  values ('proofs', p_path, 'image/jpeg', p_size, p_sha256, p_location, now(), auth.uid()) returning id into v_id;
  return v_id;
end $$;

create function private.point(p_lat double precision, p_lng double precision) returns extensions.geography
language sql immutable set search_path = public, extensions as $$
  select st_setsrid(st_makepoint(p_lng, p_lat), 4326)::geography
$$;

create function start_day(p_path text, p_size integer, p_sha256 text, p_lat double precision, p_lng double precision,
  p_accuracy numeric, p_place text, p_mocked boolean) returns void language plpgsql security definer set search_path = public, extensions as $$
declare v_at geography := private.point(p_lat, p_lng);
declare v_file uuid;
begin
  if exists (select 1 from attendance where user_id = auth.uid() and work_date = current_date and start_at is not null) then
    raise exception 'You already started today';
  end if;
  v_file := private.add_proof(p_path, p_size, p_sha256, v_at);
  insert into attendance(user_id, work_date, status, start_at, start_file_id, start_location, start_accuracy_m, start_place,
    location_mocked, is_flagged, approving_supervisor_id)
  values (auth.uid(), current_date, 'working', now(), v_file, v_at, p_accuracy, p_place, p_mocked, p_mocked, private.my_supervisor())
  on conflict (user_id, work_date) do update set status = 'working', start_at = now(), start_file_id = v_file,
    start_location = v_at, start_accuracy_m = p_accuracy, start_place = excluded.start_place,
    location_mocked = p_mocked, is_flagged = p_mocked, approving_supervisor_id = private.my_supervisor();
end $$;

-- ends the day that is still open, also one that began before midnight
create function end_day(p_path text, p_size integer, p_sha256 text, p_lat double precision, p_lng double precision,
  p_place text, p_mocked boolean) returns void language plpgsql security definer set search_path = public, extensions as $$
declare v_at geography := private.point(p_lat, p_lng);
declare v_day uuid;
declare v_file uuid;
begin
  select id into v_day from attendance where user_id = auth.uid() and status = 'working' and start_at > now() - interval '24 hours'
  order by start_at desc limit 1 for update;
  if v_day is null then raise exception 'Start your day first'; end if;
  v_file := private.add_proof(p_path, p_size, p_sha256, v_at);
  update attendance set status = 'ended', end_at = now(), end_file_id = v_file, end_location = v_at, end_place = p_place,
    location_mocked = location_mocked or p_mocked, is_flagged = is_flagged or p_mocked,
    hours_worked = least(round(extract(epoch from now() - start_at) / 3600, 2), 24), sent_at = now()
  where id = v_day;
end $$;

revoke execute on function start_day, end_day, private.add_proof, private.point from public, anon;
revoke execute on function private.add_proof from authenticated;
grant execute on function start_day, end_day to authenticated;
