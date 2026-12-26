-- Asking for leave, deciding on it, and naming days that were not worked.

grant select on leave_requests, day_records to authenticated;
create policy read_leave on leave_requests for select to authenticated
  using (user_id = private.me() or private.my_role() in ('admin', 'accounts') or private.in_my_team(user_id));
create policy read_day_records on day_records for select to authenticated
  using (user_id = private.me() or private.my_role() in ('admin', 'accounts') or private.in_my_team(user_id));

create function ask_leave(p_type day_type, p_from date, p_to date, p_half boolean, p_reason text)
returns void language plpgsql security definer set search_path = public set timezone = 'Asia/Kolkata' as $$
begin
  if private.my_role() is null or private.my_role() not in ('worker', 'supervisor') then perform fail('Only site workers and supervisors ask for leave'); end if;
  if p_type is null or p_type not in ('leave', 'comp_off') then perform fail('Choose leave or comp off'); end if;
  if p_from is null or p_to is null or p_to < p_from or p_to - p_from > 60 then perform fail('Check the dates'); end if;
  if p_half and p_to <> p_from then perform fail('A half day is for one date'); end if;
  if coalesce(trim(p_reason), '') = '' then perform fail('Write the reason'); end if;
  if exists (select 1 from leave_requests where user_id = auth.uid() and status <> 'rejected' and from_date <= p_to and to_date >= p_from) then
    perform fail('You already asked for these dates');
  end if;
  insert into leave_requests(user_id, leave_type, from_date, to_date, half_day, reason)
  values (auth.uid(), p_type, p_from, p_to, p_half, trim(p_reason));
end $$;

-- approving also names those days, leaving out the weekly off and company holidays
create function decide_leave(p_id uuid, p_approve boolean)
returns void language plpgsql security definer set search_path = public set timezone = 'Asia/Kolkata' as $$
declare l leave_requests;
begin
  select * into l from leave_requests where id = p_id and status = 'pending' for update;
  if l.id is null or not coalesce(private.may_review(l.user_id), false) then perform fail('You cannot decide on this leave'); end if;
  update leave_requests set status = case when p_approve then 'approved' else 'rejected' end::request_status, decided_by = auth.uid(), decided_at = now()
  where id = p_id;
  if p_approve then
    insert into day_records(user_id, work_date, day_type, portion, reason, entered_by)
    select l.user_id, d::date, l.leave_type, case when l.half_day then 0.5 else 1 end, l.reason, auth.uid()
    from generate_series(l.from_date, l.to_date, interval '1 day') d
    where extract(dow from d) <> (select weekly_off from profiles where id = l.user_id)
      and not exists (select 1 from holidays h where h.holiday_date = d::date)
    on conflict (user_id, work_date) do nothing;
  end if;
end $$;

-- the supervisor or Admin names a day for one or more people; naming it again replaces it
create function record_day(p_users uuid[], p_date date, p_type day_type, p_half boolean, p_reason text)
returns void language plpgsql security definer set search_path = public set timezone = 'Asia/Kolkata' as $$
declare v_user uuid;
begin
  if coalesce(cardinality(p_users), 0) = 0 then perform fail('Choose the person'); end if;
  if p_date is null then perform fail('Enter the date'); end if;
  if p_type is null or p_type = 'present' then perform fail('Choose the type of day'); end if;
  if coalesce(trim(p_reason), '') = '' then perform fail('Write the reason'); end if;
  foreach v_user in array p_users loop
    if not coalesce(private.may_review(v_user), false) then perform fail('This person is not in your team'); end if;
    if not p_half and exists (select 1 from attendance where user_id = v_user and work_date = p_date and start_at is not null) then
      perform fail(format('%s started work on that day', (select full_name from profiles where id = v_user)));
    end if;
    insert into day_records(user_id, work_date, day_type, portion, reason, entered_by)
    values (v_user, p_date, p_type, case when p_half then 0.5 else 1 end, trim(p_reason), auth.uid())
    on conflict (user_id, work_date) do update set day_type = excluded.day_type, portion = excluded.portion, reason = excluded.reason, entered_by = excluded.entered_by;
  end loop;
end $$;

revoke execute on function ask_leave, decide_leave, record_day from public, anon;
grant execute on function ask_leave, decide_leave, record_day to authenticated;
