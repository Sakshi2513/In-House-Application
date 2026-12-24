-- 6. Travel and vehicles (links are added later; every table starts locked)

-- Read: everyone. Write: Accounts, Admin.
create table vehicles (
  id uuid primary key default gen_random_uuid(),
  reg_number text not null unique,
  name text not null,
  ownership vehicle_owner not null,
  owner_user_id uuid,
  next_service_km numeric(9,1),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table vehicles enable row level security;

-- Read: own, supervisor, Admin, Accounts. Write: own until checked; supervisor and Admin approve.
create table journeys (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  job_id uuid,
  journey_date date not null,
  vehicle_type vehicle_type not null,
  vehicle_id uuid,
  entry_mode entry_mode not null default 'tracked',
  from_label text not null,
  to_label text not null,
  started_at timestamptz not null,
  start_location extensions.geography(Point,4326),
  ended_at timestamptz,
  end_location extensions.geography(Point,4326),
  auto_ended_at timestamptz,
  distance_km numeric(8,2),
  map_distance_km numeric(8,2),
  route_polyline text,
  ta_rate numeric(6,2),
  fare_amount numeric(10,2),
  fare_file_id uuid,
  amount numeric(10,2),
  approved_amount numeric(10,2),
  claim_status claim_status not null default 'submitted',
  reject_reason text,
  payroll_line_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table journeys enable row level security;

-- Read: own, supervisor, Admin. Write: own phone adds; never changed.
create table journey_points (
  id uuid primary key default gen_random_uuid(),
  journey_id uuid not null,
  location extensions.geography(Point,4326) not null,
  accuracy_m numeric(8,1),
  is_mocked boolean not null default false,
  recorded_at timestamptz not null,
  created_at timestamptz not null default now()
);
alter table journey_points enable row level security;

-- Read: same as the journey. Write: own.
create table journey_companions (
  id uuid primary key default gen_random_uuid(),
  journey_id uuid not null,
  name text not null,
  contact_number text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table journey_companions enable row level security;

-- Read: same as the journey. Write: own.
create table journey_tolls (
  id uuid primary key default gen_random_uuid(),
  journey_id uuid not null,
  amount numeric(10,2) not null,
  receipt_file_id uuid not null,
  paid_at timestamptz not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table journey_tolls enable row level security;

-- Read: same as the journey. Write: own adds; supervisor decides.
create table journey_issues (
  id uuid primary key default gen_random_uuid(),
  journey_id uuid not null unique,
  reason text not null,
  note text,
  claimed_distance_km numeric(8,2) not null,
  status request_status not null default 'pending',
  decided_by uuid,
  decided_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table journey_issues enable row level security;

-- Read: own, Accounts, Admin. Write: field staff and Accounts add.
create table fuel_entries (
  id uuid primary key default gen_random_uuid(),
  vehicle_id uuid not null,
  user_id uuid not null,
  journey_id uuid,
  entry_date date not null,
  litres numeric(8,2) not null,
  amount numeric(10,2) not null,
  odometer_km numeric(9,1) not null,
  pay_mode pay_mode not null,
  card_transaction_id uuid,
  bill_file_id uuid not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table fuel_entries enable row level security;

-- Read: Accounts, Admin. Write: Accounts.
create table vehicle_services (
  id uuid primary key default gen_random_uuid(),
  vehicle_id uuid not null,
  service_date date not null,
  work_done text not null,
  cost numeric(10,2) not null,
  next_due_km numeric(9,1),
  bill_file_id uuid,
  entered_by uuid not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table vehicle_services enable row level security;

