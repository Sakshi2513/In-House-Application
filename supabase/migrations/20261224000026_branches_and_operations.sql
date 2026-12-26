-- Branches, and the tables that keep the app working as it grows.

-- Read: everyone signed in. Write: Admin.
create table branches (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  address text not null default '',
  admin_id uuid references profiles(id),
  gst_number text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index on branches (admin_id);
insert into branches(name) values ('Pune');

-- the oldest open branch, used until a screen chooses one
create function private.main_branch() returns uuid language sql stable security definer set search_path = '' as $$
  select id from public.branches where is_active order by created_at, id limit 1
$$;
grant usage on schema private to service_role;
grant execute on function private.main_branch() to authenticated, service_role;

-- adding a column with a default fills old rows without firing their change rules
do $$
declare t text;
begin
  foreach t in array array['profiles', 'jobs', 'vehicles', 'stock_movements', 'invoices']
  loop
    execute format('alter table %I add column branch_id uuid not null default private.main_branch() references branches(id)', t);
    execute format('create index on %I (branch_id)', t);
  end loop;
end $$;

-- what the app checked on a record, shown to the person who approves it
create table record_checks (
  id uuid primary key default gen_random_uuid(),
  record_type text not null check (record_type in ('day', 'journey', 'claim', 'sheet')),
  record_id uuid not null,
  check_name text not null,
  passed boolean not null,
  detail text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (record_type, record_id, check_name)
);

-- notifications waiting to reach a phone
create table notification_outbox (
  id uuid primary key default gen_random_uuid(),
  notification_id uuid not null unique references notifications(id) on delete cascade,
  status text not null default 'waiting' check (status in ('waiting', 'sent', 'failed')),
  attempts integer not null default 0 check (attempts >= 0),
  send_after timestamptz not null default now(),
  last_error text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index on notification_outbox (status, send_after);

-- one row per request from a phone, so a repeated send is saved only once
create table sync_requests (
  id uuid primary key default gen_random_uuid(),
  request_key uuid not null unique,
  user_id uuid not null references profiles(id),
  action text not null,
  received_at timestamptz not null default now(),
  result jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index on sync_requests (user_id);

-- ready-made totals, so reports stay fast
create table daily_summaries (
  id uuid primary key default gen_random_uuid(),
  day date not null,
  branch_id uuid not null references branches(id),
  user_id uuid not null references profiles(id),
  job_id uuid references jobs(id),
  hours numeric(5,2) not null default 0 check (hours >= 0),
  travel numeric(12,2) not null default 0,
  spend numeric(12,2) not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique nulls not distinct (day, user_id, job_id)
);
create index on daily_summaries (branch_id, day);
create index on daily_summaries (user_id);
create index on daily_summaries (job_id);

create table monthly_summaries (
  id uuid primary key default gen_random_uuid(),
  month date not null check (extract(day from month) = 1),
  branch_id uuid not null references branches(id),
  head text not null,
  amount numeric(14,2) not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (month, branch_id, head)
);
create index on monthly_summaries (branch_id);

create table stock_balances (
  id uuid primary key default gen_random_uuid(),
  item_id uuid not null references items(id),
  branch_id uuid not null references branches(id),
  on_hand numeric(12,2) not null default 0 check (on_hand >= 0),
  reserved numeric(12,2) not null default 0 check (reserved >= 0),
  reorder_level numeric(12,2) check (reorder_level >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (item_id, branch_id)
);
create index on stock_balances (branch_id);

create table job_runs (
  id uuid primary key default gen_random_uuid(),
  job_name text not null,
  started_at timestamptz not null default now(),
  finished_at timestamptz,
  ok boolean,
  detail text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index on job_runs (job_name, started_at desc);

create table error_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references profiles(id),
  app_version text not null,
  screen text not null check (length(screen) <= 200),
  message text not null check (length(message) <= 2000),
  stack text check (length(stack) <= 10000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index on error_logs (user_id);
create index on error_logs (created_at);

-- how long each kind of record is kept; filled once the office decides
create table retention_rules (
  id uuid primary key default gen_random_uuid(),
  record_type text not null unique,
  keep_months integer not null check (keep_months > 0),
  last_run_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- locked, timestamped and, where it matters, audited
do $$
declare t text;
begin
  foreach t in array array['branches', 'record_checks', 'notification_outbox', 'sync_requests', 'daily_summaries',
    'monthly_summaries', 'stock_balances', 'job_runs', 'error_logs', 'retention_rules']
  loop
    execute format('alter table %I enable row level security', t);
    execute format('create trigger touch before update on %I for each row execute function t_touch()', t);
  end loop;
  foreach t in array array['branches', 'retention_rules']
  loop execute format('create trigger audit after insert or update or delete on %I for each row execute function t_audit()', t); end loop;
end $$;

-- who can do what; a table with nothing here is for the server only
grant select, insert, update on branches, retention_rules to authenticated;
create policy read_all on branches for select to authenticated using (private.me() is not null);
create policy admin_add on branches for insert to authenticated with check (private.my_role() = 'admin');
create policy admin_change on branches for update to authenticated using (private.my_role() = 'admin');
create policy admin_only on retention_rules for all to authenticated
  using (private.my_role() = 'admin') with check (private.my_role() = 'admin');

grant select on record_checks, daily_summaries, monthly_summaries, stock_balances, job_runs to authenticated;
create policy office_read on record_checks for select to authenticated using (private.my_role() in ('admin', 'accounts'));
create policy office_read on daily_summaries for select to authenticated using (private.my_role() in ('admin', 'accounts'));
create policy office_read on monthly_summaries for select to authenticated using (private.my_role() in ('admin', 'accounts'));
create policy stock_read on stock_balances for select to authenticated using (private.my_role() in ('admin', 'accounts', 'supervisor'));
create policy admin_read on job_runs for select to authenticated using (private.my_role() = 'admin');

grant select, insert on error_logs to authenticated;
create policy read_own_or_admin on error_logs for select to authenticated using (user_id = private.me() or private.my_role() = 'admin');
create policy add_own on error_logs for insert to authenticated with check (user_id = private.me());
