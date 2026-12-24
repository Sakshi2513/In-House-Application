-- Jobs get their own number, a history of status changes, and checks on supervisor and site.

create sequence job_code_seq start 1001;
alter table jobs alter column job_code set default 'J-' || nextval('job_code_seq');
grant usage on sequence job_code_seq to authenticated;

create function t_job_check() returns trigger language plpgsql set search_path = public as $$
begin
  if tg_op = 'INSERT' then new.created_by := coalesce(new.created_by, auth.uid()); end if;
  if new.supervisor_id is not null and (tg_op = 'INSERT' or new.supervisor_id is distinct from old.supervisor_id)
     and not exists (select 1 from profiles where id = new.supervisor_id and role = 'supervisor' and is_active) then
    raise exception 'Choose an active supervisor';
  end if;
  if not exists (select 1 from client_sites where id = new.site_id and client_id = new.client_id) then
    raise exception 'This site belongs to another client';
  end if;
  return new;
end $$;
create trigger job_check before insert or update on jobs for each row execute function t_job_check();

-- jobs that arrive with no person behind them leave no history line
create function t_job_history() returns trigger language plpgsql security definer set search_path = public as $$
declare actor uuid := coalesce(auth.uid(), new.created_by);
begin
  if actor is not null and (tg_op = 'INSERT' or new.status <> old.status) then
    insert into job_status_events(job_id, from_status, to_status, changed_by)
    values (new.id, case when tg_op = 'UPDATE' then old.status end, new.status, actor);
  end if;
  return null;
end $$;
create trigger job_history after insert or update on jobs for each row execute function t_job_history();

-- a client and the first site are saved together, under the caller's own access rules
create function add_client(p_name text, p_phone text, p_site_name text, p_address text) returns void language sql set search_path = public as $$
  with c as (insert into clients(name, phone) values (p_name, p_phone) returning id)
  insert into client_sites(client_id, name, address) select id, p_site_name, p_address from c
$$;
revoke execute on function add_client from public, anon;
grant execute on function add_client to authenticated, service_role;
