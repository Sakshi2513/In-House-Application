-- Sign-in: nothing opens until the temporary password is changed, and the server records who did what.

create or replace function private.me() returns uuid language sql stable security definer set search_path = '' as $$
  select id from public.profiles where id = auth.uid() and is_active and not must_change_password
$$;
create or replace function private.my_role() returns public.user_role language sql stable security definer set search_path = '' as $$
  select role from public.profiles where id = auth.uid() and is_active and not must_change_password
$$;
-- the one thing visible before that: your own record
create policy read_own on profiles for select to authenticated using (id = auth.uid() and is_active);

-- the audit log names the person even when the server makes the change for them
create or replace function t_audit() returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into audit_log(actor_id, table_name, row_id, action, old_data, new_data)
  values (coalesce(auth.uid(), nullif(current_setting('app.actor', true), '')::uuid), tg_table_name, coalesce(new.id, old.id), tg_op,
    case when tg_op <> 'INSERT' then to_jsonb(old) end, case when tg_op <> 'DELETE' then to_jsonb(new) end);
  return null;
end $$;

-- used only by the server functions
create function private.act_as_admin(actor uuid) returns void language plpgsql set search_path = '' as $$
begin
  if not exists (select 1 from public.profiles where id = actor and role = 'admin' and is_active) then
    raise exception 'Only Admin can do this';
  end if;
  perform set_config('app.actor', actor::text, true);
end $$;

create function add_person(p_actor uuid, p_id uuid, p_code text, p_name text, p_mobile text, p_role user_role,
  p_supervisor uuid, p_joined date, p_expires timestamptz) returns void language plpgsql security definer set search_path = public as $$
begin
  perform private.act_as_admin(p_actor);
  if p_role = 'worker' and not exists (select 1 from profiles where id = p_supervisor and role = 'supervisor' and is_active) then
    raise exception 'Choose an active supervisor';
  end if;
  if exists (select 1 from profiles where mobile_number = p_mobile) then raise exception 'This mobile number is already in use'; end if;
  if exists (select 1 from profiles where employee_code = p_code) then raise exception 'This employee ID is already in use'; end if;
  insert into profiles (id, employee_code, full_name, mobile_number, role, supervisor_id, joined_on, temp_password_expires_at)
  values (p_id, p_code, p_name, p_mobile, p_role, p_supervisor, p_joined, p_expires);
end $$;

create function set_temporary_password(p_actor uuid, p_id uuid, p_expires timestamptz) returns void language plpgsql security definer set search_path = public as $$
begin
  perform private.act_as_admin(p_actor);
  update profiles set must_change_password = true, temp_password_expires_at = p_expires, failed_login_count = 0, locked_until = null
  where id = p_id and is_active;
  if not found then raise exception 'This person''s login is off'; end if;
end $$;

create function unlock_person(p_actor uuid, p_id uuid) returns void language plpgsql security definer set search_path = public as $$
begin
  perform private.act_as_admin(p_actor);
  update profiles set failed_login_count = 0, locked_until = null where id = p_id and is_active;
  if not found then raise exception 'This person''s login is off'; end if;
end $$;

create function set_login(p_actor uuid, p_id uuid, p_on boolean, p_reason text) returns void language plpgsql security definer set search_path = public as $$
begin
  perform private.act_as_admin(p_actor);
  if p_actor = p_id then raise exception 'You cannot turn your own login off or on'; end if;
  update profiles set is_active = p_on,
    deactivated_at = case when p_on then null else now() end,
    deactivated_by = case when p_on then null else p_actor end,
    deactivated_reason = case when p_on then null else nullif(p_reason, '') end
  where id = p_id;
  if not found then raise exception 'No such person'; end if;
end $$;

-- true when this wrong try locked the sign-in
create function failed_sign_in(p_user uuid) returns boolean language sql security definer set search_path = public as $$
  update profiles set
    failed_login_count = case when failed_login_count >= 4 then 0 else failed_login_count + 1 end,
    locked_until = case when failed_login_count >= 4 then now() + interval '15 minutes' else locked_until end
  where id = p_user
  returning coalesce(locked_until > now(), false)
$$;

create function signed_in(p_user uuid) returns void language sql security definer set search_path = public as $$
  update profiles set failed_login_count = 0, locked_until = null where id = p_user and (failed_login_count > 0 or locked_until is not null)
$$;

create function password_changed(p_user uuid) returns void language plpgsql security definer set search_path = public as $$
begin
  perform set_config('app.actor', p_user::text, true);
  update profiles set must_change_password = false, temp_password_expires_at = null where id = p_user;
end $$;

revoke execute on function add_person, set_temporary_password, unlock_person, set_login, failed_sign_in, signed_in, password_changed
  from public, anon, authenticated;
grant execute on function add_person, set_temporary_password, unlock_person, set_login, failed_sign_in, signed_in, password_changed
  to service_role;
