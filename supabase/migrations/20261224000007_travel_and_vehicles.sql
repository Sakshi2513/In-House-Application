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
  from_label text not null,
  to_label text not null,
  -- start: server time, phone time, position and a live camera photo
  started_at timestamptz not null default now(),
  start_device_time timestamptz not null,
  start_location extensions.geography(Point,4326) not null,
  start_accuracy_m integer not null,
  start_place text,
  start_photo_file_id uuid not null,
  -- end: the same again
  ended_at timestamptz,
  end_device_time timestamptz,
  end_location extensions.geography(Point,4326),
  end_accuracy_m integer,
  end_place text,
  end_photo_file_id uuid,
  -- road distance from start to end, set by the server
  distance_km numeric(8,2),
  distance_error text,
  distance_filled_by uuid,
  ta_rate numeric(6,2),
  fare_amount numeric(10,2),
  fare_file_id uuid,
  toll_amount numeric(10,2) not null default 0,
  amount numeric(10,2),
  approved_amount numeric(10,2),
  claim_status claim_status not null default 'submitted',
  reject_reason text,
  closed_by uuid,
  close_reason text,
  payroll_line_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table journeys enable row level security;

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

