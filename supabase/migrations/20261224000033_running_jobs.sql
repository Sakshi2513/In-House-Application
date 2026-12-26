-- Finishing, holding, re-opening and handing over a job, and extra work found on site.

grant select on job_extras, job_handovers to authenticated;
create policy read_extras on job_extras for select to authenticated
  using (private.my_role() in ('admin', 'accounts') or private.supervises_job(job_id));
create policy read_handovers on job_handovers for select to authenticated
  using (private.my_role() = 'admin' or from_supervisor_id = private.me() or to_supervisor_id = private.me());

-- the history line now keeps the reason given for the change
create or replace function t_job_history() returns trigger language plpgsql security definer set search_path = public as $$
declare actor uuid := coalesce(auth.uid(), new.created_by);
begin
  if actor is not null and (tg_op = 'INSERT' or new.status <> old.status) then
    insert into job_status_events(job_id, from_status, to_status, reason, changed_by)
    values (new.id, case when tg_op = 'UPDATE' then old.status end, new.status, nullif(current_setting('app.job_reason', true), ''), actor);
  end if;
  return null;
end $$;

-- no new work can be started at a job that is not open
create function t_visit_job() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if exists (select 1 from jobs where id = new.job_id and status not in ('new', 'running')) then perform fail('This job is not open for work'); end if;
  return new;
end $$;
create trigger job_open before insert on site_visits for each row execute function t_visit_job();

-- finish, hold and resume by the job's supervisor or Admin; cancel by Admin only
create function set_job_status(p_job uuid, p_status job_status, p_reason text)
returns void language plpgsql security definer set search_path = public set timezone = 'Asia/Kolkata' as $$
declare j jobs;
declare v_reason text := nullif(trim(p_reason), '');
begin
  select * into j from jobs where id = p_job for update;
  if j.id is null or not coalesce(private.my_role() = 'admin' or private.supervises_job(p_job), false) then perform fail('This is not your job'); end if;
  if p_status = 'cancelled' and private.my_role() <> 'admin' then perform fail('Only Admin cancels a job'); end if;
  if not coalesce((j.status in ('new', 'running') and p_status in ('finished', 'on_hold', 'cancelled'))
    or (j.status = 'on_hold' and p_status in ('running', 'cancelled')), false) then perform fail('This cannot be done now'); end if;
  if p_status in ('on_hold', 'cancelled') and v_reason is null then perform fail('Give a reason'); end if;
  if p_status <> 'running' and exists (select 1 from site_visits where job_id = p_job and left_at is null) then
    perform fail('Someone is still at this site');
  end if;
  if p_status = 'finished' and j.job_value is null then perform fail('Admin has to enter the job value first'); end if;
  perform set_config('app.job_reason', coalesce(v_reason, ''), true);
  update jobs set status = p_status,
    finished_at = case when p_status = 'finished' then now() end, finished_by = case when p_status = 'finished' then auth.uid() end,
    final_note = case when p_status = 'finished' then v_reason end,
    warranty_until = case when p_status = 'finished' then current_date + interval '12 months' end
  where id = p_job;
end $$;

-- a finished job is not changed: the repeat work or complaint becomes a linked job with its own cost
create function reopen_job(p_job uuid, p_why reopen_reason, p_note text)
returns void language plpgsql security definer set search_path = public as $$
declare j jobs;
begin
  select * into j from jobs where id = p_job for update;
  if j.id is null or not coalesce(private.my_role() = 'admin' or private.supervises_job(p_job), false) then perform fail('This is not your job'); end if;
  if j.status <> 'finished' then perform fail('Only a finished job is re-opened'); end if;
  if p_why is null or coalesce(trim(p_note), '') = '' then perform fail('Say why and what needs doing'); end if;
  if exists (select 1 from jobs where parent_job_id = p_job and status not in ('finished', 'cancelled')) then perform fail('It is already re-opened'); end if;
  insert into jobs(client_id, site_id, work_type_id, supervisor_id, source, description, job_value, parent_job_id)
  values (j.client_id, j.site_id, j.work_type_id, j.supervisor_id, 'admin', trim(p_note), 0, p_job);
  insert into job_status_events(job_id, from_status, to_status, reason, reopen_reason, changed_by)
  values (p_job, 'finished', 'finished', trim(p_note), p_why, auth.uid());
end $$;

create function add_extra_work(p_job uuid, p_description text, p_amount numeric, p_photo jsonb default null)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not coalesce(private.supervises_job(p_job), false) then perform fail('This is not your job'); end if;
  if not exists (select 1 from jobs where id = p_job and status in ('new', 'running')) then perform fail('This job is not open for work'); end if;
  if coalesce(trim(p_description), '') = '' then perform fail('Write what was found'); end if;
  if p_amount is null or p_amount <= 0 then perform fail('Enter the estimated amount'); end if;
  insert into job_extras(job_id, description, amount, photo_file_id, reported_by)
  values (p_job, trim(p_description), p_amount, case when p_photo is not null then private.add_site_photo(p_photo) end, auth.uid());
end $$;

-- approved extra work is added to the job value
create function decide_extra_work(p_id uuid, p_approve boolean, p_note text)
returns void language plpgsql security definer set search_path = public as $$
declare e job_extras;
begin
  if private.my_role() is distinct from 'admin' then perform fail('Only Admin decides extra work'); end if;
  select * into e from job_extras where id = p_id and status = 'sent_to_admin' for update;
  if e.id is null then perform fail('This is already decided'); end if;
  if not p_approve and coalesce(trim(p_note), '') = '' then perform fail('Give a reason for declining'); end if;
  update job_extras set status = case when p_approve then 'approved' else 'declined' end::extra_status,
    decided_by = auth.uid(), decided_at = now(), decision_note = nullif(trim(p_note), '') where id = p_id;
  if p_approve then update jobs set job_value = coalesce(job_value, 0) + e.amount where id = e.job_id; end if;
end $$;

create function supervisors() returns table (id uuid, full_name text)
language sql stable security definer set search_path = public as $$
  select id, full_name from profiles
  where role = 'supervisor' and is_active and private.my_role() in ('admin', 'supervisor') order by full_name
$$;

create function request_handover(p_job uuid, p_to uuid, p_reason text)
returns void language plpgsql security definer set search_path = public as $$
declare v_from uuid;
begin
  select supervisor_id into v_from from jobs where id = p_job and status in ('new', 'running', 'on_hold') for update;
  if v_from is null or not coalesce(private.supervises_job(p_job), false) then perform fail('This is not your open job'); end if;
  if not exists (select 1 from profiles where id = p_to and role = 'supervisor' and is_active and id <> v_from) then perform fail('Choose the new supervisor'); end if;
  if coalesce(trim(p_reason), '') = '' then perform fail('Give a reason'); end if;
  if exists (select 1 from job_handovers where job_id = p_job and status = 'pending') then perform fail('Already waiting for Admin'); end if;
  insert into job_handovers(job_id, from_supervisor_id, to_supervisor_id, reason) values (p_job, v_from, p_to, trim(p_reason));
end $$;

create function decide_handover(p_id uuid, p_approve boolean)
returns void language plpgsql security definer set search_path = public as $$
declare h job_handovers;
begin
  if private.my_role() is distinct from 'admin' then perform fail('Only Admin confirms a handover'); end if;
  select * into h from job_handovers where id = p_id and status = 'pending' for update;
  if h.id is null then perform fail('This is already decided'); end if;
  update job_handovers set status = case when p_approve then 'confirmed' else 'declined' end::handover_status,
    decided_by = auth.uid(), decided_at = now() where id = p_id;
  if p_approve then update jobs set supervisor_id = h.to_supervisor_id where id = h.job_id; end if;
end $$;

revoke execute on function set_job_status, reopen_job, add_extra_work, decide_extra_work, supervisors, request_handover, decide_handover from public, anon;
grant execute on function set_job_status, reopen_job, add_extra_work, decide_extra_work, supervisors, request_handover, decide_handover to authenticated;
