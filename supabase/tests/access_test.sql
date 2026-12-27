\set ON_ERROR_STOP on
\pset footer off
-- Runs after rules_test.sql and uses its people: 1 admin, 2 accounts, 3 and 6 supervisors, 4 and 5 workers of 3.

-- everyone here has already set their own password
update profiles set must_change_password = false;

-- a second supervisor's job, so that "not mine" can be checked
insert into clients(id, name, phone) values (u(210), 'Mrs. Joshi', '9800000001');
insert into client_sites(id, client_id, name, address) values (u(211), u(210), 'Joshi Flat', 'Baner');
insert into jobs(id, job_code, sales_order_no, client_id, site_id, work_type_id, supervisor_id, source, job_value)
 values (u(213), 'J-105', 'SO-23105', u(210), u(211), u(202), u(6), 'inspection_app', 1000);

create table access_results(n serial, attempt text, expected text, got text);
-- runs one statement as a person (0 = not signed in) and records its first value, or "refused"
create function expect(p_what text, p_who int, p_sql text, p_want text) returns void language plpgsql as $$
declare v text;
begin
  perform set_config('app.uid', case when p_who = 0 then '' else u(p_who)::text end, true);
  execute 'set local role ' || case when p_who = 0 then 'anon' else 'authenticated' end;
  begin
    execute p_sql into v;
  exception when insufficient_privilege or check_violation or raise_exception then
    v := 'refused';
  end;
  reset role;
  insert into access_results(attempt, expected, got) values (p_what, p_want, v);
end $$;

select from (values
 (expect('Admin sees everyone', 1, 'select count(*) from profiles', '6')),
 (expect('Accounts sees everyone', 2, 'select count(*) from profiles', '6')),
 (expect('supervisor sees self and team', 3, 'select count(*) from profiles', '3')),
 (expect('worker sees self and supervisor', 4, 'select count(*) from profiles', '2')),
 (expect('other supervisor sees only self', 6, 'select count(*) from profiles', '1')),
 (expect('worker changes own language', 4, $q$with x as (update profiles set language = 'mr' where id = u(4) returning 1) select count(*) from x$q$, '1')),
 (expect('worker makes self Admin', 4, $q$with x as (update profiles set role = 'admin' where id = u(4) returning 1) select count(*) from x$q$, 'refused')),
 (expect('worker renames a colleague', 4, $q$with x as (update profiles set full_name = 'x' where id = u(5) returning 1) select count(*) from x$q$, '0')),
 (expect('a mobile number must be real', 1, $q$with x as (update profiles set mobile_number = 'SAKSHI' where id = u(4) returning 1) select count(*) from x$q$, 'refused')),
 (expect('Admin renames a worker', 1, $q$with x as (update profiles set full_name = 'Ravi P' where id = u(4) returning 1) select count(*) from x$q$, '1')),
 (expect('assigned worker sees the job', 4, 'select count(*) from jobs', '1')),
 (expect('unassigned worker sees no job', 5, 'select count(*) from jobs', '0')),
 (expect('supervisor sees own job only', 3, 'select count(*) from jobs', '1')),
 (expect('Accounts sees all jobs', 2, 'select count(*) from jobs', '2')),
 (expect('worker sees no client record', 4, 'select count(*) from clients', '0')),
 (expect('worker sees the site of the job', 4, 'select count(*) from client_sites', '1')),
 (expect('supervisor sees own client', 3, 'select count(*) from clients', '1')),
 (expect('Accounts adds a work type', 2, $q$with x as (insert into work_types(name, default_unit) values ('a', 'nos') returning 1) select count(*) from x$q$, 'refused')),
 (expect('Admin adds a work type', 1, $q$with x as (insert into work_types(name, default_unit) values ('b', 'nos') returning 1) select count(*) from x$q$, '1')),
 (expect('worker reads the audit log', 4, 'select count(*) from audit_log', '0')),
 (expect('Admin reads the audit log', 1, 'select (count(*) > 0)::text from audit_log', 'true')),
 (expect('a later-stage table is closed', 3, 'select count(*) from office_cash_entries', 'refused')),
 (expect('supervisor assigns on another''s job', 6, $q$with x as (insert into job_assignments(job_id, worker_id, assigned_by, assigned_at) values (u(203), u(5), u(6), now()) returning 1) select count(*) from x$q$, 'refused')),
 (expect('worker asks for own change', 4, $q$with x as (insert into change_requests(user_id, field, new_value) values (u(4), (enum_range(null::change_field))[1], '"x"') returning 1) select count(*) from x$q$, '1')),
 (expect('worker asks for another person', 4, $q$with x as (insert into change_requests(user_id, field, new_value) values (u(5), (enum_range(null::change_field))[1], '"x"') returning 1) select count(*) from x$q$, 'refused')),
 (expect('not signed in sees nothing', 0, 'select count(*) from company', 'refused'))
) v(x);

-- creating clients and jobs
select from (values
 (expect('a worker cannot add a client', 4, $q$select add_client('x', '1', 'x', 'x')$q$, 'refused')),
 (expect('Admin adds a client and site together', 1, $q$select coalesce(add_client('Mr. Shah', '9800000002', 'Shah House', 'Aundh')::text, '')$q$, '')),
 (expect('the site was saved with the client', 1, $q$select count(*) from client_sites where name = 'Shah House'$q$, '1')),
 (expect('Admin creates a job; it gets a number', 1, $q$insert into jobs(sales_order_no, client_id, site_id, work_type_id, supervisor_id, source, job_value) values ('SO-9', u(200), u(201), u(202), u(3), 'admin', 10) returning job_code$q$, 'J-1001'))
) v(x);
insert into access_results(attempt, expected, got)
 select 'the new job has its history line', u(1)::text, e.changed_by::text from job_status_events e join jobs j on j.id = e.job_id where j.sales_order_no = 'SO-9';
do $$
begin
  begin
    insert into jobs(client_id, site_id, work_type_id, supervisor_id, source) values (u(200), u(211), u(202), u(3), 'admin');
    insert into access_results(attempt, expected, got) values ('a site of another client', 'refused', 'saved');
  exception when raise_exception then insert into access_results(attempt, expected, got) values ('a site of another client', 'refused', 'refused');
  end;
  begin
    insert into jobs(client_id, site_id, work_type_id, supervisor_id, source) values (u(200), u(201), u(202), u(4), 'admin');
    insert into access_results(attempt, expected, got) values ('a worker as supervisor', 'refused', 'saved');
  exception when raise_exception then insert into access_results(attempt, expected, got) values ('a worker as supervisor', 'refused', 'refused');
  end;
end $$;

-- start and end of day; the sample data locks this month, so open it first
delete from period_locks;
select from (values
 (expect('photo into another person''s folder', 4, $q$with x as (insert into storage.objects values ('proofs', u(5) || '/a.jpg') returning 1) select count(*) from x$q$, 'refused')),
 (expect('start a day with no photo', 4, $q$select start_day(u(4) || '/none.jpg', 100, 'x', 18.5, 73.8, 10, 'Baner', false)$q$, 'refused')),
 (expect('worker uploads own photo', 4, $q$with x as (insert into storage.objects values ('proofs', u(4) || '/a.jpg') returning 1) select count(*) from x$q$, '1')),
 (expect('Admin does not mark a day', 1, $q$select start_day(u(4) || '/a.jpg', 100, 'x', 18.5, 73.8, 10, 'Baner', false)$q$, 'refused')),
 (expect('end a day that was not started', 4, $q$select end_day(u(4) || '/a.jpg', 100, 'x', 18.5, 73.8, 'Baner', false)$q$, 'refused')),
 (expect('worker starts the day', 4, $q$select coalesce(start_day(u(4) || '/a.jpg', 100, 'x', 18.5, 73.8, 10, 'Baner', false)::text, '')$q$, '')),
 (expect('the day cannot start twice', 4, $q$select start_day(u(4) || '/a.jpg', 100, 'x', 18.5, 73.8, 10, 'Baner', false)$q$, 'refused')),
 (expect('the supervisor sees the team''s day', 3, 'select count(*) from attendance where work_date = current_date', '1')),
 (expect('another supervisor does not', 6, 'select count(*) from attendance where work_date = current_date', '0')),
 (expect('another worker does not', 5, 'select count(*) from attendance where work_date = current_date', '0')),
 (expect('an app cannot write attendance itself', 4, $q$with x as (update attendance set hours_worked = 12 returning 1) select count(*) from x$q$, 'refused'))
) v(x);
select from (values
 (expect('supervisor adds a worker of the team', 3, $q$with x as (insert into job_assignments(job_id, worker_id, assigned_by, assigned_at) values (u(203), u(5), u(3), now()) returning 1) select count(*) from x$q$, '1')),
 (expect('a supervisor cannot join a team as worker', 1, $q$with x as (insert into job_assignments(job_id, worker_id, assigned_by, assigned_at) values (u(203), u(6), u(1), now()) returning 1) select count(*) from x$q$, 'refused')),
 (expect('arrive on a job not given', 4, $q$select arrive(u(213), 18.5, 73.8, null, false)$q$, 'refused')),
 (expect('arrive with a fake location', 4, $q$select arrive(u(203), 18.5, 73.8, null, true)$q$, 'refused')),
 (expect('arrive before the site has a place', 4, $q$select coalesce(arrive(u(203), 18.5, 73.8, null, false)::text, '')$q$, '')),
 (expect('cannot be at two sites', 4, $q$select arrive(u(203), 18.5, 73.8, null, false)$q$, 'refused')),
 (expect('worker uploads another photo', 4, $q$with x as (insert into storage.objects values ('proofs', u(4) || '/c.jpg') returning 1) select count(*) from x$q$, '1')),
 (expect('cannot end the day while at a site', 4, $q$select end_day(u(4) || '/c.jpg', 100, 'x', 18.5, 73.8, 'Baner', false)$q$, 'refused')),
 (expect('worker leaves the site', 4, $q$select coalesce(leave_site((select id from site_visits where left_at is null and user_id = u(4) and arrived_at > now() - interval '1 hour'), false)::text, '')$q$, '')),
 (expect('a worker cannot set the site place', 4, $q$select set_site_location(u(203), 18.5, 73.8)$q$, 'refused')),
 (expect('supervisor sets the site place', 3, $q$select coalesce(set_site_location(u(203), 18.5, 73.8)::text, '')$q$, '')),
 (expect('far away asks for a reason', 4, $q$select (arrive(u(203), 18.6, 73.9, '', false) > 500)::text$q$, 'true')),
 (expect('far away with a reason is saved', 4, $q$select coalesce(arrive(u(203), 18.6, 73.9, 'Collecting material', false)::text, '')$q$, '')),
 (expect('the supervisor sees it is far', 3, $q$select count(*) from site_visits where is_far and user_id = u(4)$q$, '1')),
 (expect('another supervisor sees no visits', 6, $q$select count(*) from site_visits$q$, '0')),
 (expect('finishing needs the work done', 4, $q$select leave_site((select id from site_visits where left_at is null and user_id = u(4) and is_far), true)$q$, 'refused')),
 (expect('work needs a photo', 4, $q$select save_work((select id from site_visits where left_at is null and user_id = u(4) and is_far), u(202), 'Tiled', 60, 'finished', '[]')$q$, 'refused')),
 (expect('worker uploads a work photo', 4, $q$with x as (insert into storage.objects values ('proofs', u(4) || '/d.jpg') returning 1) select count(*) from x$q$, '1')),
 (expect('another worker cannot add work to the visit', 5, $q$select save_work((select id from site_visits where left_at is null and user_id = u(4) and is_far), u(202), 'Tiled', 60, 'finished', jsonb_build_array(jsonb_build_object('path', u(4) || '/d.jpg', 'size', 100, 'sha256', 'x', 'lat', 18.6, 'lng', 73.9)))$q$, 'refused')),
 (expect('worker saves the work done', 4, $q$select coalesce(save_work((select id from site_visits where left_at is null and user_id = u(4) and is_far), u(202), 'Tiled', 60, 'finished', jsonb_build_array(jsonb_build_object('path', u(4) || '/d.jpg', 'size', 100, 'sha256', 'x', 'lat', 18.6, 'lng', 73.9)))::text, '')$q$, '')),
 (expect('the supervisor sees the work', 3, $q$select count(*) from work_logs where description = 'Tiled'$q$, '1')),
 (expect('the supervisor sees its photo', 3, $q$select count(*) from work_log_photos p join files f on f.id = p.file_id where f.path like '%/d.jpg'$q$, '1')),
 (expect('another supervisor sees no work', 6, $q$select count(*) from work_logs$q$, '0')),
 (expect('an app cannot write work itself', 4, $q$with x as (insert into work_logs(site_visit_id, work_type_id, description, quantity, unit, work_status) select site_visit_id, work_type_id, 'y', 1, unit, work_status from work_logs limit 1 returning 1) select count(*) from x$q$, 'refused')),
 (expect('worker reports a problem', 4, $q$select coalesce(report_problem((select id from site_visits where left_at is null and user_id = u(4) and is_far), 'Customer', 'Not at home', true, null)::text, '')$q$, '')),
 (expect('the supervisor sees the problem', 3, $q$select count(*) from problems where stops_work$q$, '1')),
 (expect('worker leaves again', 4, $q$select coalesce(leave_site((select id from site_visits where left_at is null and user_id = u(4) and is_far), true)::text, '')$q$, ''))
) v(x);
select from (values
 (expect('worker uploads the evening photo', 4, $q$with x as (insert into storage.objects values ('proofs', u(4) || '/b.jpg') returning 1) select count(*) from x$q$, '1')),
 (expect('worker ends the day', 4, $q$select coalesce(end_day(u(4) || '/b.jpg', 100, 'x', 18.5, 73.8, 'Baner', false)::text, '')$q$, '')),
 (expect('the day is ended and goes to the supervisor', 4, $q$select status || ' ' || (approving_supervisor_id = u(3))::text from attendance where work_date = current_date$q$, 'ended true'))
) v(x);

-- journeys
select from (values
 (expect('traveller uploads j1.jpg', 4, $q$with x as (insert into storage.objects values ('proofs', u(4) || '/j1.jpg') returning 1) select count(*) from x$q$, '1')),
 (expect('traveller uploads j2.jpg', 4, $q$with x as (insert into storage.objects values ('proofs', u(4) || '/j2.jpg') returning 1) select count(*) from x$q$, '1')),
 (expect('a company vehicle must be picked', 4, $q$select start_journey(null, 'company', 'T1', 'Site', u(4) || '/j1.jpg', 100, 'x', 18.5, 73.8, 10, 'Baner', false, now())$q$, 'refused')),
 (expect('worker starts a journey', 4, $q$select coalesce((select start_journey(null, 'own_bike', 'T1', 'Site', u(4) || '/j1.jpg', 100, 'x', 18.5, 73.8, 10, 'Baner', false, now()))::text, '')$q$, '')),
 (expect('only one open journey', 4, $q$select start_journey(null, 'own_bike', 'T1', 'Site', u(4) || '/j2.jpg', 100, 'x', 18.5, 73.8, 10, 'Baner', false, now())$q$, 'refused')),
 (expect('an app cannot write journeys itself', 4, $q$with x as (update journeys set distance_km = 500 returning 1) select count(*) from x$q$, 'refused')),
 (expect('an app cannot set the distance', 4, $q$select set_journey_distance((select id from journeys where from_label = 'T1' and user_id = u(4)), 500, null)$q$, 'refused')),
 (expect('worker ends the journey', 4, $q$select (end_journey(u(4) || '/j2.jpg', 100, 'x', 18.6, 73.9, 10, 'Kothrud', false, now()) is not null)::text$q$, 'true')),
 (expect('the supervisor sees the journey', 3, $q$select count(*) from journeys where from_label = 'T1'$q$, '1')),
 (expect('another supervisor does not see it', 6, $q$select count(*) from journeys where from_label = 'T1'$q$, '0')),
 (expect('the ends are given for the distance', 4, $q$select count(*) from journey_ends((select id from journeys where from_label = 'T1' and user_id = u(4)))$q$, '1')),
 (expect('another worker gets no ends', 5, $q$select count(*) from journey_ends((select id from journeys where from_label = 'T1' and user_id = u(4)))$q$, '0'))
) v(x);
-- the server function writes the distance
select from (select set_journey_distance(id, 10, null) from journeys where from_label = 'T1') s;
select from (values
 (expect('fare is distance by rate', 4, $q$select amount from journeys where id = (select id from journeys where from_label = 'T1' and user_id = u(4))$q$, '32.50')),
 (expect('worker adds a toll', 4, $q$select coalesce(set_toll((select id from journeys where from_label = 'T1' and user_id = u(4)), 40)::text, '')$q$, '')),
 (expect('the total includes the toll', 4, $q$select amount from journeys where id = (select id from journeys where from_label = 'T1' and user_id = u(4))$q$, '72.50')),
 (expect('nobody approves their own journey', 4, $q$select review_journey((select id from journeys where from_label = 'T1' and user_id = u(4)), true, null)$q$, 'refused')),
 (expect('another supervisor cannot approve', 6, $q$select review_journey((select id from journeys where from_label = 'T1' and user_id = u(4)), true, null)$q$, 'refused')),
 (expect('rejecting needs a reason', 3, $q$select review_journey((select id from journeys where from_label = 'T1' and user_id = u(4)), false, ' ')$q$, 'refused')),
 (expect('supervisor approves', 3, $q$select coalesce(review_journey((select id from journeys where from_label = 'T1' and user_id = u(4)), true, null)::text, '')$q$, '')),
 (expect('approved for the total', 4, $q$select claim_status || ' ' || approved_amount from journeys where from_label = 'T1'$q$, 'approved 72.50')),
 (expect('no toll after approval', 4, $q$select set_toll((select id from journeys where from_label = 'T1' and user_id = u(4)), 0)$q$, 'refused')),
 (expect('traveller uploads j1.jpg', 3, $q$with x as (insert into storage.objects values ('proofs', u(3) || '/j1.jpg') returning 1) select count(*) from x$q$, '1')),
 (expect('traveller uploads j2.jpg', 3, $q$with x as (insert into storage.objects values ('proofs', u(3) || '/j2.jpg') returning 1) select count(*) from x$q$, '1')),
 (expect('supervisor starts a journey', 3, $q$select coalesce((select start_journey(null, 'own_bike', 'T1', 'Site', u(3) || '/j1.jpg', 100, 'x', 18.5, 73.8, 10, 'Baner', false, now()))::text, '')$q$, '')),
 (expect('supervisor ends it', 3, $q$select (end_journey(u(3) || '/j2.jpg', 100, 'x', 18.6, 73.9, 10, 'Kothrud', false, now()) is not null)::text$q$, 'true'))
) v(x);
-- the server function writes the distance
select from (select set_journey_distance(id, 10, null) from journeys where from_label = 'T1') s;
select from (values
 (expect('supervisor cannot approve own journey', 3, $q$select review_journey((select id from journeys where from_label = 'T1' and user_id = u(3)), true, null)$q$, 'refused')),
 (expect('Admin approves the supervisors journey', 1, $q$select coalesce(review_journey((select id from journeys where from_label = 'T1' and user_id = u(3)), true, null)::text, '')$q$, '')),
 (expect('traveller uploads j3.jpg', 4, $q$with x as (insert into storage.objects values ('proofs', u(4) || '/j3.jpg') returning 1) select count(*) from x$q$, '1')),
 (expect('worker starts another', 4, $q$select coalesce((select start_journey(null, 'own_bike', 'T1', 'Site', u(4) || '/j3.jpg', 100, 'x', 18.5, 73.8, 10, 'Baner', false, now()))::text, '')$q$, '')),
 (expect('supervisor closes a forgotten journey', 3, $q$select coalesce(close_journey((select id from journeys where user_id = u(4) and ended_at is null), 'Forgotten')::text, '')$q$, '')),
 (expect('a closed journey pays nothing', 4, $q$select count(*) from journeys where close_reason = 'Forgotten' and claim_status = 'rejected' and amount is null$q$, '1'))
) v(x);

-- hired rides and company vehicles
select from (values
 (expect('a worker cannot add a vehicle', 4, $q$with x as (insert into vehicles(reg_number, name, ownership) values ('MH 14 ZZ 1', 'x', 'company') returning 1) select count(*) from x$q$, 'refused')),
 (expect('traveller uploads h1.jpg', 4, $q$with x as (insert into storage.objects values ('proofs', u(4) || '/h1.jpg') returning 1) select count(*) from x$q$, '1')),
 (expect('traveller uploads h2.jpg', 4, $q$with x as (insert into storage.objects values ('proofs', u(4) || '/h2.jpg') returning 1) select count(*) from x$q$, '1')),
 (expect('traveller uploads h3.jpg', 4, $q$with x as (insert into storage.objects values ('proofs', u(4) || '/h3.jpg') returning 1) select count(*) from x$q$, '1')),
 (expect('worker starts a hired ride with someone', 4, $q$select coalesce((select start_journey(null, 'hired', 'T2', 'Site', u(4) || '/h1.jpg', 100, 'x', 18.5, 73.8, 10, 'Baner', false, now(), null, 'Kiran', '9000000009'))::text, '')$q$, '')),
 (expect('worker ends the hired ride', 4, $q$select (end_journey(u(4) || '/h2.jpg', 100, 'x', 18.6, 73.9, 10, 'Kothrud', false, now()) is not null)::text$q$, 'true')),
 (expect('the supervisor sees who travelled with them', 3, $q$select name from journey_companions where journey_id = (select id from journeys where from_label = 'T2')$q$, 'Kiran')),
 (expect('another supervisor sees no companion', 6, $q$select count(*) from journey_companions$q$, '0')),
 (expect('no approval before the fare', 3, $q$select review_journey((select id from journeys where from_label = 'T2'), true, null)$q$, 'refused')),
 (expect('worker adds the fare', 4, $q$select coalesce(set_fare((select id from journeys where from_label = 'T2'), 120, jsonb_build_object('path', u(4) || '/h3.jpg', 'size', 100, 'sha256', 'x', 'lat', 18.6, 'lng', 73.9))::text, '')$q$, '')),
 (expect('a hired ride pays the fare only', 4, $q$select amount from journeys where id = (select id from journeys where from_label = 'T2')$q$, '120.00')),
 (expect('supervisor approves the hired ride', 3, $q$select coalesce(review_journey((select id from journeys where from_label = 'T2'), true, null)::text, '')$q$, '')),
 (expect('traveller uploads c1.jpg', 4, $q$with x as (insert into storage.objects values ('proofs', u(4) || '/c1.jpg') returning 1) select count(*) from x$q$, '1')),
 (expect('traveller uploads c2.jpg', 4, $q$with x as (insert into storage.objects values ('proofs', u(4) || '/c2.jpg') returning 1) select count(*) from x$q$, '1')),
 (expect('traveller uploads c3.jpg', 4, $q$with x as (insert into storage.objects values ('proofs', u(4) || '/c3.jpg') returning 1) select count(*) from x$q$, '1')),
 (expect('a company vehicle must be chosen', 4, $q$select coalesce((select start_journey(null, 'company', 'T3', 'Site', u(4) || '/c1.jpg', 100, 'x', 18.5, 73.8, 10, 'Baner', false, now()))::text, '')$q$, 'refused')),
 (expect('worker starts in a company vehicle', 4, $q$select coalesce((select start_journey(null, 'company', 'T3', 'Site', u(4) || '/c1.jpg', 100, 'x', 18.5, 73.8, 10, 'Baner', false, now(), (select id from vehicles where reg_number = 'MH 12 AB 4521')))::text, '')$q$, '')),
 (expect('worker ends it', 4, $q$select (end_journey(u(4) || '/c2.jpg', 100, 'x', 18.6, 73.9, 10, 'Kothrud', false, now()) is not null)::text$q$, 'true')),
 (expect('the odometer cannot go back', 4, $q$select add_fuel((select id from journeys where from_label = 'T3'), 10, 900, 100, 'cash', jsonb_build_object('path', u(4) || '/c3.jpg', 'size', 100, 'sha256', 'x', 'lat', 18.6, 'lng', 73.9))$q$, 'refused')),
 (expect('worker adds fuel', 4, $q$select coalesce(add_fuel((select id from journeys where from_label = 'T3'), 10, 900, 42500, 'cash', jsonb_build_object('path', u(4) || '/c3.jpg', 'size', 100, 'sha256', 'x', 'lat', 18.6, 'lng', 73.9))::text, '')$q$, '')),
 (expect('the supervisor sees the fuel', 3, $q$select amount from fuel_entries where journey_id = (select id from journeys where from_label = 'T3')$q$, '900.00')),
 (expect('fuel cannot go on an own-vehicle journey', 4, $q$select add_fuel((select id from journeys where from_label = 'T1' and user_id = u(4) and claim_status = 'approved'), 10, 900, 42600, 'cash', jsonb_build_object('path', u(4) || '/c3.jpg', 'size', 100, 'sha256', 'x', 'lat', 18.6, 'lng', 73.9))$q$, 'refused'))
) v(x);
select from (select set_journey_distance(id, 10, null) from journeys where from_label = 'T3') s;
select from (values
 (expect('a company vehicle pays nothing per km', 4, $q$select amount from journeys where id = (select id from journeys where from_label = 'T3')$q$, '0.00'))
) v(x);

-- material on a site: worker 4 is still at the job of visit 301 and had taken 2 bags there
select from (values
 (expect('cannot take more than the godown has', 4, $q$select coalesce((select take_material(u(301), u(400), 500))::text, '')$q$, 'refused')),
 (expect('another worker cannot take on this visit', 5, $q$select coalesce((select take_material(u(301), u(400), 1))::text, '')$q$, 'refused')),
 (expect('worker takes material', 4, $q$select coalesce((select take_material(u(301), u(400), 3))::text, '')$q$, '')),
 (expect('cannot return more than was taken', 4, $q$select coalesce((select return_material(u(301), u(401), 'return', 3, null))::text, '')$q$, 'refused')),
 (expect('worker returns one bag', 4, $q$select coalesce((select return_material(u(301), u(401), 'return', 1, null))::text, '')$q$, '')),
 (expect('damaged needs a reason', 4, $q$select coalesce((select return_material(u(301), u(401), 'damaged', 1, ' '))::text, '')$q$, 'refused')),
 (expect('worker records a damaged bag', 4, $q$select coalesce((select return_material(u(301), u(401), 'damaged', 1, 'Torn'))::text, '')$q$, ''))
) v(x);
select from (values
 (expect('only the returned bag is back in stock', 4, $q$select quantity from stock_list() where name = 'Tile adhesive'$q$, '47.000')),
 (expect('the supervisor sees the material', 3, 'select count(*) from material_issues', '2')),
 (expect('another supervisor sees none', 6, 'select count(*) from material_issues', '0'))
) v(x);

-- buying on site
select from (values
 (expect('traveller uploads bill.jpg', 4, $q$with x as (insert into storage.objects values ('proofs', u(4) || '/bill.jpg') returning 1) select count(*) from x$q$, '1')),
 (expect('a purchase needs a bill or a reason', 4, $q$select coalesce((select add_purchase(u(301), 'Sealant', 1, 'nos', 'Baner Hardware', '1182', 220, 'own_money', null, null))::text, '')$q$, 'refused')),
 (expect('worker adds a purchase with the bill', 4, $q$select coalesce((select add_purchase(u(301), 'Sealant', 1, 'nos', 'Baner Hardware', '1182', 220, 'own_money', null, jsonb_build_object('path', u(4) || '/bill.jpg', 'size', 100, 'sha256', 'x', 'lat', 18.5, 'lng', 73.8)))::text, '')$q$, '')),
 (expect('the same bill again is still saved', 4, $q$select coalesce((select add_purchase(u(301), 'Sealant', 1, 'nos', 'Baner Hardware', '1182', 220, 'own_money', 'Lost it', null))::text, '')$q$, '')),
 (expect('and is marked as sent before', 3, 'select count(*) from purchases where duplicate_of_id is not null', '1')),
 (expect('worker cannot confirm own purchase', 4, $q$select coalesce((select review_purchase((select id from purchases where duplicate_of_id is null), true, null, null))::text, '')$q$, 'refused')),
 (expect('cannot approve more than the bill', 3, $q$select coalesce((select review_purchase((select id from purchases where duplicate_of_id is null), true, 500, null))::text, '')$q$, 'refused')),
 (expect('supervisor approves a smaller amount', 3, $q$select coalesce((select review_purchase((select id from purchases where duplicate_of_id is null), true, 200, null))::text, '')$q$, '')),
 (expect('sending back needs a reason', 3, $q$select coalesce((select review_purchase((select id from purchases where duplicate_of_id is not null), false, null, ' '))::text, '')$q$, 'refused')),
 (expect('supervisor sends the second one back', 3, $q$select coalesce((select review_purchase((select id from purchases where duplicate_of_id is not null), false, null, 'Same bill'))::text, '')$q$, ''))
) v(x);
select from (values
 (expect('the worker sees the reason', 4, 'select reason from approvals where reason is not null', 'Same bill')),
 (expect('the approved amount is saved', 4, $q$select approved_amount from purchases where status = 'approved'$q$, '200.00')),
 (expect('another worker sees no purchase', 5, 'select count(*) from purchases', '0')),
 (expect('another supervisor sees no purchase', 6, 'select count(*) from purchases', '0'))
) v(x);

-- job details and temporary people
select from (values
 (expect('a worker on the job gets its details', 4, $q$select (job_details(u(203)) ->> 'customer' is not null)::text$q$, 'true')),
 (expect('but not of a job not given', 4, $q$select coalesce(job_details(u(213)) ->> 'customer', 'nothing')$q$, 'nothing')),
 (expect('worker adds a temporary person', 4, $q$select coalesce((select add_outsourced(u(301), 'Raju', '', 'Mason', 800))::text, '')$q$, '')),
 (expect('a wage is needed', 4, $q$select coalesce((select add_outsourced(u(301), 'Imran', '', 'Helper', 0))::text, '')$q$, 'refused')),
 (expect('worker marks a half day', 4, $q$select coalesce((select mark_outsourced(u(301), (select id from outsourced_people where full_name = 'Raju'), 'half', null, 'Tiling'))::text, '')$q$, '')),
 (expect('half day pays half', 4, $q$select wage_amount from outsourced_today(u(301)) where full_name = 'Raju'$q$, '400.00')),
 (expect('the mark can be corrected', 4, $q$select coalesce((select mark_outsourced(u(301), (select id from outsourced_people where full_name = 'Raju'), 'hours', 6, 'Tiling'))::text, '')$q$, '')),
 (expect('six hours pay six eighths', 3, 'select wage_amount from outsourced_attendance', '600.00')),
 (expect('more than 8 hours is refused', 4, $q$select coalesce((select mark_outsourced(u(301), (select id from outsourced_people where full_name = 'Raju'), 'hours', 9, 'Tiling'))::text, '')$q$, 'refused')),
 (expect('another worker cannot mark on this visit', 5, $q$select coalesce((select mark_outsourced(u(301), (select id from outsourced_people where full_name = 'Raju'), 'full', null, 'Tiling'))::text, '')$q$, 'refused')),
 (expect('another supervisor sees no temporary people', 6, 'select count(*) from outsourced_people', '0'))
) v(x);

-- approving a day: worker 4 started and ended today
select from (values
 (expect('the worker cannot approve own day', 4, $q$select coalesce((select review_day((select id from attendance where user_id = u(4) and work_date = current_date), true, null))::text, '')$q$, 'refused')),
 (expect('another supervisor cannot approve it', 6, $q$select coalesce((select review_day((select id from attendance where user_id = u(4) and work_date = current_date), true, null))::text, '')$q$, 'refused')),
 (expect('sending a day back needs a reason', 3, $q$select coalesce((select review_day((select id from attendance where user_id = u(4) and work_date = current_date), false, ' '))::text, '')$q$, 'refused')),
 (expect('supervisor sends the day back', 3, $q$select coalesce((select review_day((select id from attendance where user_id = u(4) and work_date = current_date), false, 'Hours look wrong'))::text, '')$q$, '')),
 (expect('the worker sees why', 4, $q$select reason from approvals where attendance_id is not null and decision = 'sent_back'$q$, 'Hours look wrong')),
 (expect('a correction needs a reason', 3, $q$select coalesce((select correct_day((select id from attendance where user_id = u(4) and work_date = current_date), 8, ''))::text, '')$q$, 'refused')),
 (expect('supervisor corrects the hours', 3, $q$select coalesce((select correct_day((select id from attendance where user_id = u(4) and work_date = current_date), 8, 'Forgot to end'))::text, '')$q$, '')),
 (expect('the worker sees the change', 4, 'select new_value from attendance_edits', '8.00')),
 (expect('supervisor approves with shares', 3, $q$select coalesce((select review_day((select id from attendance where user_id = u(4) and work_date = current_date), true, null, (select jsonb_object_agg(id, 'quarter') from (select id from site_visits where attendance_id = (select id from attendance where user_id = u(4) and work_date = current_date) order by arrived_at limit 2) x)))::text, '')$q$, '')),
 (expect('the day is approved with the new hours', 4, $q$select approval_status || ' ' || hours_worked from attendance where work_date = current_date and user_id = u(4)$q$, 'approved 8.00')),
 (expect('a correction after approval is marked', 3, $q$select coalesce((select correct_day((select id from attendance where user_id = u(4) and work_date = current_date), 7.5, 'Left early'))::text, '')$q$, '')),
 (expect('marked as after approval', 1, 'select count(*) from attendance_edits where after_approval', '1')),
 (expect('an ended day cannot be closed again', 3, $q$select coalesce((select close_day((select id from attendance where user_id = u(4) and work_date = current_date), 8, 'x'))::text, '')$q$, 'refused'))
) v(x);

-- leave and day types: 1 March 2027 is a Monday
select from (values
 (expect('worker asks for leave', 4, $q$select coalesce((select ask_leave('leave', '2027-03-01', '2027-03-02', false, 'Family function'))::text, '')$q$, '')),
 (expect('not twice for the same dates', 4, $q$select coalesce((select ask_leave('leave', '2027-03-01', '2027-03-02', false, 'Family function'))::text, '')$q$, 'refused')),
 (expect('a half day is one date', 4, $q$select coalesce((select ask_leave('leave', '2027-03-08', '2027-03-09', true, 'x'))::text, '')$q$, 'refused')),
 (expect('the worker cannot approve it', 4, $q$select coalesce((select decide_leave((select id from leave_requests where from_date = '2027-03-01'), true))::text, '')$q$, 'refused')),
 (expect('another worker sees no leave', 5, $q$select count(*) from leave_requests where from_date = '2027-03-01'$q$, '0')),
 (expect('supervisor approves the leave', 3, $q$select coalesce((select decide_leave((select id from leave_requests where from_date = '2027-03-01'), true))::text, '')$q$, '')),
 (expect('the days are named', 4, $q$select count(*) from day_records where day_type = 'leave' and work_date between '2027-03-01' and '2027-03-02'$q$, '2')),
 (expect('a worker cannot name a day', 4, $q$select coalesce((select record_day(array[u(4)], '2027-03-03', 'godown', false, 'x'))::text, '')$q$, 'refused')),
 (expect('a day needs a reason', 3, $q$select coalesce((select record_day(array[u(4)], '2027-03-03', 'godown', false, ' '))::text, '')$q$, 'refused')),
 (expect('supervisor names a godown day', 3, $q$select coalesce((select record_day(array[u(4)], '2027-03-03', 'godown', false, 'Sorting stock'))::text, '')$q$, '')),
 (expect('naming it again replaces it', 3, $q$select coalesce((select record_day(array[u(4)], '2027-03-03', 'office', true, 'Office work'))::text, '')$q$, '')),
 (expect('one record for the day', 4, $q$select day_type || ' ' || portion from day_records where work_date = '2027-03-03'$q$, 'office 0.50')),
 (expect('a worked day cannot become a full absent', 3, $q$select coalesce((select record_day(array[u(4)], current_date, 'absent', false, 'x'))::text, '')$q$, 'refused'))
) v(x);

-- asking to work on another job
select from (values
 (expect('the job is offered to the worker', 4, $q$select count(*) from other_jobs() where id = u(213)$q$, '1')),
 (expect('asking needs a reason', 4, $q$select coalesce((select ask_job(u(213), ' '))::text, '')$q$, 'refused')),
 (expect('worker asks for another job', 4, $q$select coalesce((select ask_job(u(213), 'Help needed there'))::text, '')$q$, '')),
 (expect('not twice', 4, $q$select coalesce((select ask_job(u(213), 'x'))::text, '')$q$, 'refused')),
 (expect('their own supervisor cannot decide', 3, $q$select coalesce((select decide_job_request((select id from job_requests), true, null))::text, '')$q$, 'refused')),
 (expect('the job supervisor sees who asked', 6, 'select count(*) from waiting_job_requests()', '1')),
 (expect('rejecting needs a reason', 6, $q$select coalesce((select decide_job_request((select id from job_requests where job_id = u(213)), false, ''))::text, '')$q$, 'refused')),
 (expect('the job supervisor accepts', 6, $q$select coalesce((select decide_job_request((select id from job_requests where job_id = u(213)), true, null))::text, '')$q$, '')),
 (expect('the worker is now on the job', 4, $q$select count(*) from jobs where id = u(213)$q$, '1'))
) v(x);

-- float and outsourced pay: supervisor 3 holds 8900 with a limit of 10000, one request already waits
select from (values
 (expect('supervisor sees own float', 3, $q$select balance from float_summary() where supervisor_id = u(3)$q$, '8900.00')),
 (expect('a worker sees no float', 4, 'select count(*) from float_transactions', '0')),
 (expect('only one request waits at a time', 3, $q$select coalesce((select request_float(100, null, 'x'))::text, '')$q$, 'refused')),
 (expect('a supervisor cannot approve float', 3, $q$select coalesce((select decide_float_request(u(504), true))::text, '')$q$, 'refused')),
 (expect('Admin rejects the waiting request', 1, $q$select coalesce((select decide_float_request(u(504), false))::text, '')$q$, '')),
 (expect('not over the limit', 3, $q$select coalesce((select request_float(7000, null, 'x'))::text, '')$q$, 'refused')),
 (expect('supervisor asks for float', 3, $q$select coalesce((select request_float(1000, u(203), 'Sealant and grout'))::text, '')$q$, '')),
 (expect('Admin approves it', 1, $q$select coalesce((select decide_float_request((select id from float_requests where reason = 'Sealant and grout'), true))::text, '')$q$, '')),
 (expect('a supervisor cannot record money given', 3, $q$select coalesce((select give_float((select id from float_requests where reason = 'Sealant and grout'), 'cash', null))::text, '')$q$, 'refused')),
 (expect('Admin records it as given', 1, $q$select coalesce((select give_float((select id from float_requests where reason = 'Sealant and grout'), 'cash', null))::text, '')$q$, '')),
 (expect('not twice', 1, $q$select coalesce((select give_float((select id from float_requests where reason = 'Sealant and grout'), 'cash', null))::text, '')$q$, 'refused')),
 (expect('not counted until confirmed', 3, $q$select balance from float_summary() where supervisor_id = u(3)$q$, '8900.00')),
 (expect('supervisor confirms it', 3, $q$select coalesce((select confirm_float((select id from float_transactions where float_request_id = (select id from float_requests where reason = 'Sealant and grout')), true))::text, '')$q$, '')),
 (expect('now it is counted', 3, $q$select balance from float_summary() where supervisor_id = u(3)$q$, '9900.00')),
 (expect('cannot spend more than held', 3, $q$select coalesce((select spend_float(u(203), 'x', 20000, 'Lost it'))::text, '')$q$, 'refused')),
 (expect('a spend needs a bill or a reason', 3, $q$select coalesce((select spend_float(u(203), 'x', 100, null))::text, '')$q$, 'refused')),
 (expect('supervisor records a spend', 3, $q$select coalesce((select spend_float(u(203), 'Sealant', 100, 'Shop gave none'))::text, '')$q$, '')),
 (expect('supervisor uploads f.jpg', 3, $q$with x as (insert into storage.objects values ('proofs', u(3) || '/f.jpg') returning 1) select count(*) from x$q$, '1')),
 (expect('supervisor returns money', 3, $q$select coalesce((select return_float(800, jsonb_build_object('path', u(3) || '/f.jpg', 'size', 100, 'sha256', 'x', 'lat', 18.5, 'lng', 73.8)))::text, '')$q$, '')),
 (expect('supervisor pays the labour', 3, $q$select coalesce((select pay_outsourced(u(203), (select id from outsourced_people where full_name = 'Raju')))::text, '')$q$, '')),
 (expect('the float went down by the wage', 3, $q$select balance from float_summary() where supervisor_id = u(3)$q$, '8400.00')),
 (expect('nothing left to pay', 3, $q$select coalesce((select pay_outsourced(u(203), (select id from outsourced_people where full_name = 'Raju')))::text, '')$q$, 'refused')),
 (expect('a paid day cannot be changed', 4, $q$select coalesce((select mark_outsourced(u(301), (select id from outsourced_people where full_name = 'Raju'), 'full', null, 'x'))::text, '')$q$, 'refused')),
 (expect('undo needs a reason', 3, $q$select coalesce((select undo_payment((select id from outsourced_payments where correction_of_id is null), ' '))::text, '')$q$, 'refused')),
 (expect('supervisor undoes the payment', 3, $q$select coalesce((select undo_payment((select id from outsourced_payments where correction_of_id is null), 'Paid by mistake'))::text, '')$q$, '')),
 (expect('the money is back', 3, $q$select balance from float_summary() where supervisor_id = u(3)$q$, '9000.00')),
 (expect('and the day can be paid again', 3, 'select count(*) from unpaid_labour()', '1'))
) v(x);

-- a purchase the supervisor paid for comes out of the float when approved
select from (values
 (expect('worker adds a purchase the supervisor paid', 4, $q$select coalesce((select add_purchase(u(301), 'Primer', 1, 'nos', 'Baner Hardware', '2001', 300, 'supervisor_float', 'Lost it', null))::text, '')$q$, '')),
 (expect('supervisor approves it', 3, $q$select coalesce((select review_purchase((select id from purchases where item_name = 'Primer'), true, null, null))::text, '')$q$, '')),
 (expect('it came out of the float', 3, $q$select balance from float_summary() where supervisor_id = u(3)$q$, '8700.00'))
) v(x);

-- holidays and leave allowance: worker 4 has two approved leave days in March 2027
select from (values
 (expect('a supervisor cannot set the allowance', 3, $q$select coalesce((select set_leave_setup(u(4), 0, 2027, 18, 0))::text, '')$q$, 'refused')),
 (expect('Admin sets weekly off and leave', 1, $q$select coalesce((select set_leave_setup(u(4), 0, 2027, 18, 2))::text, '')$q$, '')),
 (expect('the leave taken is counted', 4, $q$select leave_left from v_leave_balance where user_id = u(4) and year = 2027$q$, '16.00')),
 (expect('another worker sees no balance', 5, 'select count(*) from v_leave_balance where user_id = u(4)', '0')),
 (expect('a worker cannot add a holiday', 4, $q$with x as (insert into holidays(holiday_date, name, added_by) values ('2027-03-02', 'Holi', u(4)) returning 1) select count(*) from x$q$, 'refused')),
 (expect('Admin adds a holiday', 1, $q$with x as (insert into holidays(holiday_date, name, added_by) values ('2027-03-02', 'Holi', u(1)) returning 1) select count(*) from x$q$, '1')),
 (expect('that day is no longer leave', 4, $q$select leave_left from v_leave_balance where user_id = u(4) and year = 2027$q$, '17.00')),
 (expect('a worker cannot remove a holiday', 4, $q$with x as (delete from holidays where holiday_date = '2027-03-02' returning 1) select count(*) from x$q$, '0')),
 (expect('Admin removes a coming holiday', 1, $q$with x as (delete from holidays where holiday_date = '2027-03-02' returning 1) select count(*) from x$q$, '1'))
) v(x);

-- today supervisor 6 covers for supervisor 3; worker 5 is switched off
insert into supervisor_cover(supervisor_id, cover_id, from_date, to_date, set_by) values (u(3), u(6), current_date, current_date, u(1));
update profiles set is_active = false where id = u(5);
select from (values
 (expect('cover sees the other jobs too', 6, 'select count(*) from jobs', '3')),
 (expect('cover sees the other team too', 6, 'select count(*) from profiles', '3')),
 (expect('switched-off person sees nothing', 5, 'select count(*) from profiles', '0'))
) v(x);

-- sign-in: person 7 is added by Admin and still has the temporary password
insert into auth.users values (u(7));
select add_person(u(1), u(7), '0125', 'New', '9000000007', 'worker', u(3), '2026-12-01', now() + interval '7 days');
select from (values
 (expect('temporary password: sees own record only', 7, 'select count(*) from profiles', '1')),
 (expect('temporary password: no company details', 7, 'select count(*) from work_types', '0')),
 (expect('an app cannot call server functions', 1, $q$select set_login(u(1), u(4), false, '')$q$, 'refused'))
) v(x);
insert into access_results(attempt, expected, got)
 select 'audit log names the Admin', u(1)::text, actor_id::text from audit_log where row_id = u(7) and action = 'INSERT';
insert into access_results(attempt, expected, got)
 select 'fifth wrong password locks', 'false false false false true',
  concat_ws(' ', failed_sign_in(u(7))::text, failed_sign_in(u(7))::text, failed_sign_in(u(7))::text, failed_sign_in(u(7))::text, failed_sign_in(u(7))::text);
select password_changed(u(7));
select from (values
 (expect('after changing it, access opens', 7, 'select count(*) from profiles', '2'))
) v(x);

insert into access_results(attempt, expected, got) values
 ('the server key can read people', 'true', has_table_privilege('service_role', 'profiles', 'select')::text);

-- running a job: job 203 of supervisor 3; nobody is at the site after this line
update site_visits set left_at = greatest(arrived_at, now()) where job_id = u(203) and left_at is null;
select from (values
 (expect('a worker cannot finish a job', 4, $q$select coalesce((select set_job_status(u(203), 'finished', null))::text, '')$q$, 'refused')),
 (expect('Accounts cannot hold a job', 2, $q$select coalesce((select set_job_status(u(203), 'on_hold', 'x'))::text, '')$q$, 'refused')),
 (expect('holding needs a reason', 3, $q$select coalesce((select set_job_status(u(203), 'on_hold', ' '))::text, '')$q$, 'refused')),
 (expect('a supervisor cannot cancel', 3, $q$select coalesce((select set_job_status(u(203), 'cancelled', 'x'))::text, '')$q$, 'refused')),
 (expect('supervisor puts the job on hold', 3, $q$select coalesce((select set_job_status(u(203), 'on_hold', 'Client away'))::text, '')$q$, '')),
 (expect('the history keeps the reason', 3, $q$select reason from job_status_events where to_status = 'on_hold'$q$, 'Client away')),
 (expect('supervisor resumes it', 3, $q$select coalesce((select set_job_status(u(203), 'running', null))::text, '')$q$, '')),
 (expect('supervisor reports extra work', 3, $q$select coalesce((select add_extra_work(u(203), 'Old pipe is leaking', 4000))::text, '')$q$, '')),
 (expect('a supervisor cannot approve extra work', 3, $q$select coalesce((select decide_extra_work((select id from job_extras), true, null))::text, '')$q$, 'refused')),
 (expect('declining needs a reason', 1, $q$select coalesce((select decide_extra_work((select id from job_extras), false, ''))::text, '')$q$, 'refused')),
 (expect('Admin approves the extra work', 1, $q$select coalesce((select decide_extra_work((select id from job_extras), true, null))::text, '')$q$, '')),
 (expect('the supervisor finishes the job', 3, $q$select coalesce((select set_job_status(u(203), 'finished', 'All done'))::text, '')$q$, '')),
 (expect('no arrival at a finished job', 4, $q$select arrive(u(203), 18.5, 73.8, null, false)$q$, 'refused')),
 (expect('supervisor re-opens it for a complaint', 3, $q$select coalesce((select reopen_job(u(203), 'complaint', 'Tile came loose'))::text, '')$q$, '')),
 (expect('it cannot be re-opened twice', 3, $q$select coalesce((select reopen_job(u(203), 'complaint', 'x'))::text, '')$q$, 'refused')),
 (expect('supervisor asks to hand over', 3, $q$select coalesce((select request_handover((select id from jobs where parent_job_id = u(203)), u(6), 'Too far'))::text, '')$q$, '')),
 (expect('a supervisor cannot confirm a handover', 3, $q$select coalesce((select decide_handover((select id from job_handovers), true))::text, '')$q$, 'refused')),
 (expect('Admin confirms the handover', 1, $q$select coalesce((select decide_handover((select id from job_handovers), true))::text, '')$q$, '')),
 (expect('the new supervisor has the job', 6, $q$select count(*) from jobs where parent_job_id = u(203)$q$, '1'))
) v(x);

-- the operations tables
select from (values
 (expect('a worker logs an app error', 4, $q$insert into error_logs(user_id, app_version, screen, message) values (u(4), '1', 'Home', 'x') returning screen$q$, 'Home')),
 (expect('but not in another name', 4, $q$insert into error_logs(user_id, app_version, screen, message) values (u(1), '1', 'Home', 'x') returning screen$q$, 'refused')),
 (expect('the send queue is for the server only', 1, 'select count(*) from notification_outbox', 'refused'))
) v(x);
-- godown stock
select from (values
 (expect('Admin adds an item', 1, $q$insert into items(name, unit) values ('White cement', 'kg') returning name$q$, 'White cement')),
 (expect('a worker cannot add an item', 4, $q$insert into items(name, unit) values ('Putty', 'kg') returning name$q$, 'refused')),
 (expect('a worker cannot add stock', 4, $q$select coalesce((select add_stock((select id from items where name = 'White cement'), 5))::text, '')$q$, 'refused')),
 (expect('a worker cannot read the movements', 4, 'select count(*) from stock_movements', 'refused')),
 (expect('stock cannot be zero', 1, $q$select coalesce((select add_stock((select id from items where name = 'White cement'), 0))::text, '')$q$, 'refused')),
 (expect('Admin adds stock', 1, $q$select coalesce((select add_stock((select id from items where name = 'White cement'), 25, 30))::text, '')$q$, ''))
) v(x);
select from (values
 (expect('a worker sees the quantity', 4, $q$select quantity from stock_list() where name = 'White cement'$q$, '25.000')),
 (expect('not signed in sees no stock', 0, 'select count(*) from stock_list()', 'refused'))
) v(x);

insert into access_results(attempt, expected, got)
 select 'every table is locked', '', coalesce(string_agg(tablename, ', ' order by tablename), '') from pg_tables where schemaname = 'public' and not rowsecurity and tablename not in ('access_results', 'results');

\echo '== who can see and change what'
select attempt, expected, got from access_results order by n;
select case when bool_and(expected is not distinct from got) then 'ACCESS PASSED' else 'ACCESS FAILED' end as result from access_results;
