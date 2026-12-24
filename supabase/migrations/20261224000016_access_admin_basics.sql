-- Who can see and change what: people, company set-up, clients and jobs.
-- Every other table stays closed until its stage adds rules. The server key is not limited by these.

-- nothing is open unless granted below
revoke all on all tables in schema public from anon, authenticated;
alter default privileges in schema public revoke all on tables from anon, authenticated;
revoke execute on function fail(text) from public, anon, authenticated;

-- helpers, kept out of the public API
create schema private;
grant usage on schema private to authenticated;

-- the signed-in person; null when switched off, so they see nothing
create function private.me() returns uuid language sql stable security definer set search_path = '' as $$
  select id from public.profiles where id = auth.uid() and is_active
$$;
create function private.my_role() returns public.user_role language sql stable security definer set search_path = '' as $$
  select role from public.profiles where id = auth.uid() and is_active
$$;
create function private.my_supervisor() returns uuid language sql stable security definer set search_path = '' as $$
  select supervisor_id from public.profiles where id = private.me()
$$;
-- true for the supervisor, and for whoever covers for them today
create function private.acts_as(supervisor uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select coalesce(supervisor = private.me(), false) or exists (select 1 from public.supervisor_cover c
    where c.supervisor_id = supervisor and c.cover_id = private.me() and current_date between c.from_date and c.to_date)
$$;
create function private.in_my_team(person uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.profiles p where p.id = person and private.acts_as(p.supervisor_id))
$$;
create function private.supervises_job(job uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.jobs j where j.id = job and private.acts_as(j.supervisor_id))
$$;
create function private.on_job(job uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select private.supervises_job(job) or exists (select 1 from public.job_assignments a
    where a.job_id = job and a.worker_id = private.me() and a.removed_at is null)
$$;

-- people other than Admin may change only the columns named
create function private.t_own_columns() returns trigger language plpgsql set search_path = '' as $$
begin
  if auth.uid() is not null and private.my_role() is distinct from 'admin' and to_jsonb(new) - tg_argv[0]::text[] <> to_jsonb(old) - tg_argv[0]::text[]
  then raise exception 'only Admin can change that' using errcode = 'insufficient_privilege'; end if;
  return new;
end $$;
create trigger own_columns before update on profiles for each row execute function private.t_own_columns('{language,notifications_on,updated_at}');
create trigger own_columns before update on devices for each row execute function private.t_own_columns('{platform,app_version,push_token,last_seen_at,last_synced_at,pending_count,updated_at}');
create trigger own_columns before update on notifications for each row execute function private.t_own_columns('{read_at,updated_at}');
create trigger steps before update on change_requests for each row execute function t_steps('status', 'pending>approved', 'pending>rejected');

-- everyone signed in reads these; only Admin changes them
do $$
declare t text;
begin
  foreach t in array array['company', 'offices', 'regions', 'app_settings', 'holidays', 'work_types', 'tracking_policies'] loop
    execute format('grant select, insert, update on %I to authenticated', t);
    execute format('create policy read_all on %I for select to authenticated using (private.me() is not null)', t);
    execute format('create policy admin_add on %I for insert to authenticated with check (private.my_role() = ''admin'')', t);
    execute format('create policy admin_change on %I for update to authenticated using (private.my_role() = ''admin'')', t);
  end loop;
end $$;

grant select on app_releases, number_series, audit_log, bank_accounts to authenticated;
create policy read_all on app_releases for select to authenticated using (private.me() is not null);
create policy office_read on number_series for select to authenticated using (private.my_role() in ('admin', 'accounts'));
create policy admin_read on audit_log for select to authenticated using (private.my_role() = 'admin');
-- bank accounts change only through the server, after an approved request
create policy read_own_or_office on bank_accounts for select to authenticated
  using (user_id = private.me() or private.my_role() in ('admin', 'accounts'));

grant select, insert, update on import_batches to authenticated;
create policy admin_only on import_batches for all to authenticated using (private.my_role() = 'admin') with check (private.my_role() = 'admin');

-- people
grant select, insert, update on profiles, change_requests, devices, supervisor_cover to authenticated;
grant select, insert on consents, supervisor_moves to authenticated;

create policy read_people on profiles for select to authenticated using (id = private.me() or private.my_role() in ('admin', 'accounts')
  or private.acts_as(supervisor_id) or id = private.my_supervisor());
create policy admin_add on profiles for insert to authenticated with check (private.my_role() = 'admin');
create policy change_own_or_admin on profiles for update to authenticated using (id = private.me() or private.my_role() = 'admin');

create policy read_own_or_admin on change_requests for select to authenticated using (user_id = private.me() or private.my_role() = 'admin');
create policy add_own on change_requests for insert to authenticated
  with check (user_id = private.me() and status = 'pending' and decided_by is null);
create policy admin_decides on change_requests for update to authenticated
  using (private.my_role() = 'admin') with check (decided_by = private.me());

create policy read_devices on devices for select to authenticated
  using (user_id = private.me() or private.my_role() = 'admin' or private.in_my_team(user_id));
create policy add_own on devices for insert to authenticated with check (user_id = private.me() and revoked_at is null);
create policy change_own_or_admin on devices for update to authenticated using (user_id = private.me() or private.my_role() = 'admin');

create policy read_own_or_admin on consents for select to authenticated using (user_id = private.me() or private.my_role() = 'admin');
create policy add_own on consents for insert to authenticated with check (user_id = private.me());

create policy read_involved on supervisor_moves for select to authenticated
  using (private.me() in (worker_id, old_supervisor_id, new_supervisor_id) or private.my_role() = 'admin');
create policy admin_add on supervisor_moves for insert to authenticated with check (private.my_role() = 'admin');

create policy read_involved on supervisor_cover for select to authenticated
  using (private.me() in (supervisor_id, cover_id) or private.my_role() = 'admin');
create policy admin_add on supervisor_cover for insert to authenticated with check (private.my_role() = 'admin');
create policy admin_change on supervisor_cover for update to authenticated using (private.my_role() = 'admin');

-- clients and jobs
grant select, insert, update on clients, client_sites, jobs, job_assignments to authenticated;
grant select on job_status_events to authenticated;

create policy read_clients on clients for select to authenticated using (private.my_role() in ('admin', 'accounts')
  or exists (select 1 from jobs j where j.client_id = clients.id and private.acts_as(j.supervisor_id)));
create policy admin_add on clients for insert to authenticated with check (private.my_role() = 'admin');
create policy admin_change on clients for update to authenticated using (private.my_role() = 'admin');

create policy read_sites on client_sites for select to authenticated using (private.my_role() in ('admin', 'accounts')
  or exists (select 1 from jobs j where j.site_id = client_sites.id and private.on_job(j.id)));
create policy admin_add on client_sites for insert to authenticated with check (private.my_role() = 'admin');
create policy admin_change on client_sites for update to authenticated using (private.my_role() = 'admin');

create policy read_jobs on jobs for select to authenticated using (private.my_role() in ('admin', 'accounts') or private.on_job(id));
create policy admin_add on jobs for insert to authenticated with check (private.my_role() = 'admin');
create policy admin_change on jobs for update to authenticated using (private.my_role() = 'admin');

create policy read_history on job_status_events for select to authenticated using (private.my_role() = 'admin' or private.on_job(job_id));

create policy read_assignments on job_assignments for select to authenticated
  using (worker_id = private.me() or private.my_role() = 'admin' or private.supervises_job(job_id));
create policy assign on job_assignments for insert to authenticated
  with check (assigned_by = private.me() and (private.my_role() = 'admin' or private.supervises_job(job_id)));
create policy change_assignment on job_assignments for update to authenticated
  using (private.my_role() = 'admin' or private.supervises_job(job_id));

-- own notices and own uploads
grant select, update on notifications to authenticated;
create policy read_own on notifications for select to authenticated using (user_id = private.me());
create policy mark_own on notifications for update to authenticated using (user_id = private.me());

grant select, insert on files to authenticated;
create policy read_own_or_admin on files for select to authenticated using (uploaded_by = private.me() or private.my_role() = 'admin');
create policy add_own on files for insert to authenticated with check (uploaded_by = private.me());
