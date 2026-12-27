-- Holidays, each person's weekly off and yearly leave, and the leave that is left.

-- only a holiday that has not passed can be removed
grant delete on holidays to authenticated;
create policy admin_remove on holidays for delete to authenticated
  using (private.my_role() = 'admin' and holiday_date >= (now() at time zone 'Asia/Kolkata')::date);

-- a day that becomes a holiday is no longer counted as leave
create function t_holiday_not_leave() returns trigger language plpgsql security definer set search_path = public as $$
begin
  delete from day_records where work_date = new.holiday_date and day_type in ('leave', 'comp_off');
  return new;
end $$;
create trigger holiday_not_leave after insert on holidays for each row execute function t_holiday_not_leave();

grant select on leave_balances to authenticated;
create policy read_leave_balances on leave_balances for select to authenticated
  using (user_id = private.me() or private.my_role() in ('admin', 'accounts') or private.in_my_team(user_id));

-- what is left is counted from the days recorded, so weekly offs and holidays are never taken off
create or replace view v_leave_balance with (security_invoker = true) as
select b.user_id, b.year, b.allowed_days - x.leave as leave_left, b.comp_off_earned - x.comp as comp_off_left
from leave_balances b cross join lateral (select
  coalesce(sum(portion) filter (where day_type = 'leave'), 0) as leave,
  coalesce(sum(portion) filter (where day_type = 'comp_off'), 0) as comp
  from day_records where user_id = b.user_id and extract(year from work_date) = b.year) x;
grant select on v_leave_balance to authenticated;

create function set_leave_setup(p_user uuid, p_weekly_off int, p_year int, p_days numeric, p_comp_off numeric)
returns void language plpgsql security definer set search_path = public as $$
begin
  if private.my_role() is distinct from 'admin' then perform fail('Only Admin sets leave'); end if;
  if p_weekly_off is null or p_weekly_off not between 0 and 6 then perform fail('Choose the weekly off'); end if;
  if p_days is null or p_days not between 0 and 366 or p_comp_off is null or p_comp_off not between 0 and 366 then perform fail('Check the number of days'); end if;
  update profiles set weekly_off = p_weekly_off where id = p_user and role in ('worker', 'supervisor');
  if not found then perform fail('Choose the person'); end if;
  insert into leave_balances(user_id, year, allowed_days, comp_off_earned) values (p_user, p_year, p_days, p_comp_off)
  on conflict (user_id, year) do update set allowed_days = excluded.allowed_days, comp_off_earned = excluded.comp_off_earned;
end $$;

revoke execute on function set_leave_setup from public, anon;
grant execute on function set_leave_setup to authenticated;
