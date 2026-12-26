-- Approving a worker's day, correcting it, and confirming time at a job.

grant select on attendance_edits to authenticated;
create policy read_day_edits on attendance_edits for select to authenticated
  using (exists (select 1 from attendance a where a.id = attendance_id));
create policy read_day_decisions on approvals for select to authenticated
  using (exists (select 1 from attendance a where a.id = attendance_id));

-- the person's supervisor also sees their visits to other supervisors' jobs
drop policy read_visits on site_visits;
create policy read_visits on site_visits for select to authenticated
  using (user_id = private.me() or private.my_role() in ('admin', 'accounts') or private.supervises_job(job_id) or private.in_my_team(user_id));

-- the day's approving supervisor or Admin; never the person themselves
create function private.check_day(p_day uuid) returns attendance language plpgsql security definer set search_path = public as $$
declare d attendance;
begin
  select * into d from attendance where id = p_day for update;
  if d.id is null or d.user_id = auth.uid()
     or not coalesce(private.my_role() = 'admin' or (private.my_role() = 'supervisor' and private.acts_as(d.approving_supervisor_id)), false)
  then perform fail('You cannot decide on this day'); end if;
  return d;
end $$;

-- p_shares gives each visit's share of the day: {"visit id": "full" | "half" | "quarter"}
create function review_day(p_day uuid, p_approve boolean, p_reason text, p_shares jsonb default '{}')
returns void language plpgsql security definer set search_path = public set timezone = 'Asia/Kolkata' as $$
declare d attendance := private.check_day(p_day);
declare v_share record;
begin
  if d.status <> 'ended' then perform fail('The day has not ended'); end if;
  if not p_approve and coalesce(trim(p_reason), '') = '' then perform fail('Give a reason for sending it back'); end if;
  if p_approve then
    -- cleared first, so that the total is never over one day while they are being set
    update site_visits set day_share = null where attendance_id = p_day;
    for v_share in select key, value from jsonb_each_text(coalesce(p_shares, '{}')) loop
      update site_visits set day_share = v_share.value::day_share where id = v_share.key::uuid and attendance_id = p_day;
    end loop;
    update site_visits set confirmed_by = auth.uid(), confirmed_at = now()
    where attendance_id = p_day and (private.my_role() = 'admin' or private.supervises_job(job_id));
  end if;
  update attendance set approval_status = case when p_approve then 'approved' else 'sent_back' end::review_status where id = p_day;
  insert into approvals(attendance_id, step, decision, reason, decided_by)
  values (p_day, 'day', case when p_approve then 'approved' else 'sent_back' end::review_status, nullif(trim(p_reason), ''), auth.uid());
end $$;

-- the hours can be corrected, also after approval; the old value is kept
create function correct_day(p_day uuid, p_hours numeric, p_reason text)
returns void language plpgsql security definer set search_path = public set timezone = 'Asia/Kolkata' as $$
declare d attendance := private.check_day(p_day);
begin
  if d.status <> 'ended' then perform fail('The day has not ended'); end if;
  if p_hours is null or p_hours < 0 or p_hours > 24 then perform fail('Enter the hours'); end if;
  if coalesce(trim(p_reason), '') = '' then perform fail('Give a reason for the change'); end if;
  insert into attendance_edits(attendance_id, field, old_value, new_value, reason, edited_by, after_approval)
  values (p_day, 'hours_worked', d.hours_worked::text, round(p_hours, 2)::text, trim(p_reason), auth.uid(), d.approval_status = 'approved');
  update attendance set hours_worked = p_hours where id = p_day;
end $$;

-- a day that was never ended is closed with the hours actually worked, after 12 hours
create function close_day(p_day uuid, p_hours numeric, p_reason text)
returns void language plpgsql security definer set search_path = public set timezone = 'Asia/Kolkata' as $$
declare d attendance := private.check_day(p_day);
declare v_end timestamptz;
begin
  if d.status <> 'working' or d.start_at > now() - interval '12 hours' then perform fail('A day can be closed 12 hours after it started'); end if;
  if p_hours is null or p_hours <= 0 or p_hours > 12 then perform fail('Enter the hours, up to 12'); end if;
  if coalesce(trim(p_reason), '') = '' then perform fail('Give a reason for closing it'); end if;
  v_end := d.start_at + make_interval(secs => p_hours * 3600);
  update site_visits set left_at = greatest(arrived_at, v_end), status = 'continues_tomorrow' where attendance_id = p_day and left_at is null;
  insert into attendance_edits(attendance_id, field, old_value, new_value, reason, edited_by)
  values (p_day, 'closed', null, round(p_hours, 2)::text, trim(p_reason), auth.uid());
  update attendance set status = 'ended', end_at = v_end, hours_worked = p_hours, auto_closed_at = now() where id = p_day;
end $$;

-- visits to my jobs by people whose day someone else approves
create function visits_to_confirm()
returns table (id uuid, full_name text, job_code text, arrived_at timestamptz, left_at timestamptz, is_far boolean)
language sql stable security definer set search_path = public as $$
  select v.id, p.full_name, j.job_code, v.arrived_at, v.left_at, v.is_far
  from site_visits v join jobs j on j.id = v.job_id join profiles p on p.id = v.user_id join attendance a on a.id = v.attendance_id
  where v.confirmed_at is null and v.left_at is not null and v.user_id <> private.me() and private.my_role() = 'supervisor'
    and private.acts_as(j.supervisor_id) and not private.acts_as(a.approving_supervisor_id)
  order by v.arrived_at
$$;

create function confirm_visit(p_visit uuid) returns void language plpgsql security definer set search_path = public set timezone = 'Asia/Kolkata' as $$
begin
  update site_visits set confirmed_by = auth.uid(), confirmed_at = now()
  where id = p_visit and confirmed_at is null and left_at is not null and user_id <> auth.uid() and private.supervises_job(job_id);
  if not found then perform fail('You cannot confirm this visit'); end if;
end $$;

revoke execute on function private.check_day from public, anon, authenticated;
revoke execute on function review_day, correct_day, close_day, visits_to_confirm, confirm_visit from public, anon;
grant execute on function review_day, correct_day, close_day, visits_to_confirm, confirm_visit to authenticated;
