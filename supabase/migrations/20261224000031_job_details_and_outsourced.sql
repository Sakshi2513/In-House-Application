-- What a person on a job needs to know about it, and the temporary people who work there.

-- the client table stays closed to workers; only the name and phone of this job's customer are given out
create function job_details(p_job uuid) returns jsonb language sql stable security definer set search_path = public, extensions as $$
  select jsonb_build_object(
    'customer', c.name, 'customer_phone', c.phone, 'address', s.address, 'site', s.name, 'job_code', j.job_code,
    'description', j.description, 'work_type', w.name,
    'lat', st_y(s.location::geometry), 'lng', st_x(s.location::geometry),
    'supervisor', p.full_name, 'supervisor_phone', p.mobile_number,
    'team', (select coalesce(jsonb_agg(t.full_name order by t.full_name), '[]') from job_assignments a
      join profiles t on t.id = a.worker_id where a.job_id = j.id and a.removed_at is null))
  from jobs j join clients c on c.id = j.client_id join client_sites s on s.id = j.site_id join work_types w on w.id = j.work_type_id
  left join profiles p on p.id = j.supervisor_id
  where j.id = p_job and private.on_job(j.id)
$$;

grant select on outsourced_people, outsourced_attendance to authenticated;
create policy read_marks on outsourced_attendance for select to authenticated
  using (entered_by = private.me() or private.my_role() in ('admin', 'accounts') or private.on_job(job_id));
create policy read_people on outsourced_people for select to authenticated
  using (added_by = private.me() or private.my_role() in ('admin', 'accounts')
    or exists (select 1 from outsourced_attendance a where a.person_id = outsourced_people.id));

-- the people who have worked on this job, and those the caller added, with today's mark
create function outsourced_today(p_visit uuid)
returns table (id uuid, full_name text, skill text, daily_wage numeric, mark attendance_mark, hours numeric, wage_amount numeric)
language sql stable security definer set search_path = public set timezone = 'Asia/Kolkata' as $$
  select p.id, p.full_name, p.skill, p.daily_wage, a.mark, a.hours, a.wage_amount
  from site_visits v
  join outsourced_people p on p.is_active
    and (p.added_by = v.user_id or exists (select 1 from outsourced_attendance o where o.person_id = p.id and o.job_id = v.job_id))
  left join outsourced_attendance a on a.person_id = p.id and a.job_id = v.job_id and a.work_date = current_date
  where v.id = p_visit and v.user_id = private.me() and v.left_at is null
  order by p.full_name
$$;

create function add_outsourced(p_visit uuid, p_name text, p_phone text, p_skill text, p_daily_wage numeric)
returns void language plpgsql security definer set search_path = public as $$
begin
  perform private.check_open_visit(p_visit);
  if coalesce(trim(p_name), '') = '' or coalesce(trim(p_skill), '') = '' then perform fail('Write the name and the skill'); end if;
  if p_daily_wage is null or p_daily_wage <= 0 or p_daily_wage > 10000 then perform fail('Enter the daily wage'); end if;
  insert into outsourced_people(full_name, phone, skill, daily_wage, added_by)
  values (trim(p_name), nullif(trim(p_phone), ''), trim(p_skill), p_daily_wage, auth.uid());
end $$;

-- full day pays the daily wage, half day half of it, hours pay by the share of an 8 hour day
create function mark_outsourced(p_visit uuid, p_person uuid, p_mark attendance_mark, p_hours numeric, p_work text)
returns void language plpgsql security definer set search_path = public set timezone = 'Asia/Kolkata' as $$
declare v_job uuid;
declare v_wage numeric;
declare v_hours numeric := case when p_mark = 'hours' then p_hours end;
begin
  perform private.check_open_visit(p_visit);
  select job_id into v_job from site_visits where id = p_visit;
  select daily_wage into v_wage from outsourced_people where id = p_person and is_active;
  if v_wage is null then perform fail('Choose the person'); end if;
  if p_mark is null then perform fail('Choose present or absent'); end if;
  if p_mark = 'hours' and (v_hours is null or v_hours <= 0 or v_hours > 8) then perform fail('Enter the hours, up to 8'); end if;
  insert into outsourced_attendance(person_id, job_id, work_date, mark, hours, work_done, wage_amount, entered_by)
  values (p_person, v_job, current_date, p_mark, v_hours, nullif(trim(p_work), ''),
    round(v_wage * case p_mark when 'full' then 1 when 'half' then 0.5 when 'hours' then v_hours / 8 else 0 end, 2), auth.uid())
  on conflict (person_id, job_id, work_date) do update
    set mark = excluded.mark, hours = excluded.hours, work_done = excluded.work_done, wage_amount = excluded.wage_amount, entered_by = excluded.entered_by
    where outsourced_attendance.verified_at is null;
  if not found then perform fail('The supervisor has already checked this day'); end if;
end $$;

revoke execute on function job_details, outsourced_today, add_outsourced, mark_outsourced from public, anon;
grant execute on function job_details, outsourced_today, add_outsourced, mark_outsourced to authenticated;
