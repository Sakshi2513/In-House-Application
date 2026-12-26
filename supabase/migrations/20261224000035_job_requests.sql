-- A worker asks to work on a job that is not theirs; that job's supervisor or Admin decides.

grant select on job_requests to authenticated;
create policy read_job_requests on job_requests for select to authenticated
  using (worker_id = private.me() or private.my_role() = 'admin' or private.supervises_job(job_id));

-- open jobs the caller is not on, with just enough to choose one
create function other_jobs() returns table (id uuid, job_code text, site text, work_type text)
language sql stable security definer set search_path = public as $$
  select j.id, j.job_code, s.name, w.name from jobs j join client_sites s on s.id = j.site_id join work_types w on w.id = j.work_type_id
  where private.my_role() = 'worker' and j.status in ('new', 'running') and not private.on_job(j.id) order by j.job_code
$$;

create function ask_job(p_job uuid, p_reason text) returns void language plpgsql security definer set search_path = public as $$
begin
  if private.my_role() is distinct from 'worker' then perform fail('Only site workers ask for another job'); end if;
  if not exists (select 1 from jobs where id = p_job and status in ('new', 'running')) or private.on_job(p_job) then perform fail('Choose another job'); end if;
  if coalesce(trim(p_reason), '') = '' then perform fail('Write the reason'); end if;
  if exists (select 1 from job_requests where job_id = p_job and worker_id = auth.uid() and status = 'pending') then perform fail('You already asked for this job'); end if;
  insert into job_requests(job_id, worker_id, reason) values (p_job, auth.uid(), trim(p_reason));
end $$;

-- requests for my jobs, with the worker's name, who may be in another team
create function waiting_job_requests()
returns table (id uuid, full_name text, job_code text, site text, reason text, created_at timestamptz)
language sql stable security definer set search_path = public as $$
  select r.id, p.full_name, j.job_code, s.name, r.reason, r.created_at
  from job_requests r join profiles p on p.id = r.worker_id join jobs j on j.id = r.job_id join client_sites s on s.id = j.site_id
  where r.status = 'pending' and j.status in ('new', 'running') and (private.my_role() = 'admin' or private.supervises_job(r.job_id))
  order by r.created_at
$$;

-- accepting adds the worker to the job's team
create function decide_job_request(p_id uuid, p_accept boolean, p_reason text)
returns void language plpgsql security definer set search_path = public as $$
declare r job_requests;
begin
  select * into r from job_requests where id = p_id and status = 'pending' for update;
  if r.id is null or not coalesce(private.my_role() = 'admin' or private.supervises_job(r.job_id), false) then perform fail('You cannot decide on this request'); end if;
  if not p_accept and coalesce(trim(p_reason), '') = '' then perform fail('Give a reason'); end if;
  update job_requests set status = case when p_accept then 'approved' else 'rejected' end::request_status,
    decided_by = auth.uid(), decided_at = now(), reject_reason = case when not p_accept then trim(p_reason) end where id = p_id;
  if p_accept and not exists (select 1 from job_assignments where job_id = r.job_id and worker_id = r.worker_id and removed_at is null) then
    insert into job_assignments(job_id, worker_id, assigned_by, assigned_at) values (r.job_id, r.worker_id, auth.uid(), now());
  end if;
end $$;

-- the worker's own requests; the job itself stays closed to them until accepted
create function my_job_requests()
returns table (id uuid, job_code text, site text, status request_status, reject_reason text, created_at timestamptz)
language sql stable security definer set search_path = public as $$
  select r.id, j.job_code, s.name, r.status, r.reject_reason, r.created_at
  from job_requests r join jobs j on j.id = r.job_id join client_sites s on s.id = j.site_id
  where r.worker_id = private.me() order by r.created_at desc limit 10
$$;

revoke execute on function other_jobs, ask_job, waiting_job_requests, decide_job_request, my_job_requests from public, anon;
grant execute on function other_jobs, ask_job, waiting_job_requests, decide_job_request, my_job_requests to authenticated;
