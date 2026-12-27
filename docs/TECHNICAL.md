# Pune In-house: Technical Document

Prepared by Sakshi Sheogekar. Updated at the end of every stage.

## 1. What is being built
| App | Users | Screens designed |
|---|---|---|
| Android app | Site worker | 87 |
| Android app | Supervisor | 94 |
| Android app | Admin | 97 |
| Web app | Accounts | 67 |

Expected users: 25 to 100. Screen designs are in the Figma file "Pune In-house App".

## 2. Technology
| Part | Technology |
|---|---|
| Android app | React Native with Expo, TypeScript |
| Accounts web app | React with Vite, TypeScript, hosted on Cloudflare |
| Database, sign-in, files | Supabase (PostgreSQL 17 with PostGIS), Mumbai region |
| Server logic | Supabase Edge Functions and database functions |
| Road distance | Ola Maps |
| Notifications | Firebase Cloud Messaging |
| Code | Git and GitHub |

Only free plans are used for now. Before real use, the free Supabase limits (space, no automatic backups, pausing when unused) must be reviewed.

## 3. Stages
Each stage follows the same order: access rules, server logic, screens, tests, this document, approval.

| Stage | Scope | Status |
|---|---|---|
| 0 | Project set-up, database review, database in a test Supabase project | Complete |
| 1 | Sign-in and Admin basics | In progress |
| 2 | Site worker | In progress |
| 3 | Supervisor | Complete, except handing float to another supervisor and claims (with Accounts) |
| 4 | Rest of Admin | In progress |
| 5 | Accounts web app | Not started |
| 6 | Inspection app link and old data | Not started |
| 7 | Testing and security | Not started |
| 8 | Go live | Not started |

## 4. Database
The files in `supabase/migrations` are the source of truth. They create 105 tables, 45 choice lists and 13 totals (views).

| Group | Tables |
|---|---|
| People and sign-in | 9 |
| Company set-up | 9 |
| Clients and jobs | 14 |
| Attendance and site work | 10 |
| Material and tools | 8 |
| Travel and vehicles | 5 |
| Float, cash and expenses | 11 |
| Outsourced labour | 4 |
| Salary | 8 |
| Billing and suppliers | 11 |
| Files, approvals and records | 7 |
| Operations | 9 |

### Operations tables (migrations 26 and 27)
- Record checks, send queue, repeated-send log, daily and monthly totals, stock balances, background runs, app errors and keep-for rules. They are empty; each is filled when its feature is built.
- The app is for Pune only. Migration 27 removed the branches added in 26.

### Enforced by the database now
- Every table has row level security on, so nothing can be read until an access rule allows it.
- Money is stored as exact decimals, and times with their time zone.
- Money records are add-only; mistakes are fixed by a reversal entry.
- A locked month refuses new entries, deletes and changes to dates or amounts.
- Issued invoices and approved bills, expenses, purchases, advances and salary figures cannot be changed.
- Dates and month ends follow India time.
- Changes to money, attendance and pay rates are written to an audit log.
- Statuses move only along allowed steps, and nobody approves their own request.
- Invoice and credit note numbers have no gaps or repeats.

### Journeys
Same logic as the route verification project:
- Location and a live camera photo at the start and at the end only. The route in between is not recorded.
- The server sets the time and takes the road distance from Ola Maps; nobody types kilometres.
- The toll is an amount. One journey can be open per person, and journeys are never deleted.
- After the end only the decision, a missing distance and payment can be filled in. A journey of 0 km cannot be approved.
- `journey_flags` warns about weak GPS, wrong phone clock, almost no movement, impossible speed or jump, left open over 12 hours, and night starts.

The database part is written. The server actions and screens are built in the worker and supervisor stages.

### Access rules (Stage 1)
| Who | Can see | Can change |
|---|---|---|
| Admin | People, company set-up, clients, jobs, audit log | All of these |
| Accounts | People, bank accounts, clients, jobs | Nothing in these |
| Supervisor | Own team, own jobs and their clients; also those of a supervisor they cover | Who is assigned to own jobs |
| Worker | Own record, own supervisor, assigned jobs and sites | Own language and notification setting, own change requests |

A switched-off person sees nothing. Tables of later stages are closed. Server actions use the server key and are not limited by these rules.

### Sign-in
- People sign in with mobile number and password. Behind the scenes the number becomes `number@login.example.com`; no SMS or email is sent.
- Admin adds a person and gets a temporary password, valid for 7 days. Until it is changed, the person sees only their own record.
- Five wrong tries lock the sign-in for 15 minutes. Admin can unlock, reset the password, or turn the login off.
- The functions use Supabase's publishable and secret keys, not the old-style ones.
- The server key is given table access explicitly (migration 18); Supabase does not do this for new tables.
- Server functions: `sign-in` and `people` (add, reset_password, unlock, set_login, change_password).
- Limit on the free plan: tries sent straight to Supabase, not through `sign-in`, are not counted; only Supabase's own request limit applies to them.

### Android app (`mobile/`)
- Expo SDK 58, React Native, TypeScript. `App.tsx` picks the screen; `src/screens/` holds them; `src/account.ts` talks to the server; `src/ui.tsx` holds colours and shared parts.
- Built: sign in, set password, home, and for Admin: people (list, add, reset, unlock, login off and on), jobs (list, create, view), clients and sites, work types. Checked on a phone with Expo Go; type check: `npm run typecheck`.
- The session is kept on the phone, so the person stays signed in.
- Screens reached from Home are listed in `src/routes.ts` (React Navigation); Admin screens are in `src/screens/admin/`.
- Jobs made by Admin get a number like `J-1001` and a status history line. A supervisor and a matching site are checked by the database.
- Still to do: hold, cancel and hand over a job, separate locked and login-off screens, pay rate (salary stage), moving a worker, the other Admin screens.

### Start and end of day
- A selfie and the location are taken at both; the time is the server's. Photos are in the private `proofs` storage bucket, one folder per person.
- The app writes nothing directly: `start_day` and `end_day` in the database do it. A fake (mocked) location flags the day.
- Not built yet: working without internet, closing a forgotten day after 12 hours, the consent record.

### Team and sites
- A supervisor (or Admin) adds active site workers to a job; removing keeps the record.
- Today's sites are the person's open jobs. Arriving is checked against the site's map location: more than 500 m needs a reason. A fake location is refused.
- A job has no map location until its supervisor or Admin stands there and sets it.
- One site at a time; the day cannot end while a site is open.
- Not built yet: asking to join another job, day share, material at a site, moving a worker.

### Work and problems at a site
- While at a site: work done (type, note, quantity, status, at least one photo) and problems (kind, note, stops work, optional photo). Written through `save_work` and `report_problem`.
- A site worker cannot leave a site as finished without a work entry.
- The job screen shows them with photos; photo links work for one hour.
- Not built yet: editing an entry, approving work, telling the supervisor by notification.

### Journeys
- Same logic as the route verification project: a photo and place at start and at end only, the server's time, no tracking in between.
- The `distance` server function asks Ola Maps for the road distance (secret `IN HOUSE APP ROUTE VERIFICATION OLA API KEY`). The app never sends kilometres. If it fails, the journey is still saved and the distance can be asked for again.
- Fare = km x rate (setting `ta_rate`, else 3.25), frozen when the journey ends, plus toll (amount only).
- A supervisor approves workers' journeys, Admin also the supervisor's own; rejecting needs a reason; warnings come from `journey_flags`. A forgotten open journey can be closed with a reason.
- Days are counted in Indian time.
- Company vehicle (Admin keeps the list): no per km money; fuel entries with litres, amount, odometer, how paid and a bill photo. The odometer cannot go back.
- Hired ride: the fare only, with a photo of the receipt or payment; approval needs it.
- "Travelled with": a name and number; only the traveller is paid.
- Not built yet: paying (Accounts), a screen to change the rate, removing a vehicle.

### Godown stock

- Every signed-in person sees the items and their quantities through `stock_list()`. The stock movements stay closed.
- Only Admin adds items and stock (`add_stock`). The database gives each item its code, and the same name and brand cannot be added twice.
- The quantity is always the total of the movements, and it cannot go below zero.

### Material on a site

- While at a site, a person takes material from the godown (`take_material`). Stock goes down at once, and nobody can take more than the godown has.
- Returned and leftover material goes back into stock (`return_material`). Damaged material stays used up and needs a reason.
- Only the person who took it can return it, while they are at the same job. The supervisor sees it under the job.

### Buying on site

- While at a site, a person records what was bought, with a bill photo or a reason for having no bill (`add_purchase`), and who paid.
- The supervisor confirms a worker's purchase and Admin anyone's (`review_purchase`). The approved amount can be lower than the bill. Sending back needs a reason.
- A purchase with the same shop, bill number and amount as an earlier one is marked for the person confirming.
- Not built yet: paying the money back (Accounts), and the supervisor's money in hand.

### Job details, own details and outsourced labour

- `job_details` gives a person on a job the customer's name and phone, the address, the supervisor and the team. The client table itself stays closed to workers.
- Each person sees their own details and last 31 days with selfies and site visits, and can change their password.
- A person at a site adds temporary people and marks them for the day (`add_outsourced`, `mark_outsourced`). Full day pays the daily wage, half day half of it, and hours pay the share of an 8 hour day. A day cannot be changed once checked.
- Not built yet: the supervisor's check of these days and paying them, and changing own photo, contact or bank details.

### Approving days

- The day's supervisor or Admin approves or sends back an ended day (`review_day`) and gives each site visit its share of the day (full, half or quarter, never more than one day together). Nobody decides their own day.
- Hours can be corrected, also after approval, with a reason; the old value is kept and the person sees it (`correct_day`).
- A day left open for 12 hours is closed by the supervisor with the hours actually worked (`close_day`).
- A supervisor confirms visits to their own job made by another supervisor's people (`confirm_visit`).
- Not built yet: approving all clear days together, and a worker questioning a day.

### Running a job

- The job's supervisor or Admin finishes, holds or resumes a job; only Admin cancels it (`set_job_status`). Nothing changes while someone is at the site, and no one can arrive at a job that is not open.
- A finished job is never edited. Re-opening creates a linked job with its own cost and a value of zero (`reopen_job`).
- The supervisor reports extra work; Admin approves or declines it, and an approved amount is added to the job value.
- The supervisor asks to hand a job over; Admin confirms.
- Not built yet: the client's signature and the completion report.

### Leave and day types

- A site worker or supervisor asks for leave or comp off (`ask_leave`); the supervisor, or Admin for a supervisor, approves or rejects it (`decide_leave`). Approval records each day, leaving out the weekly off and company holidays.
- The supervisor or Admin names a day that was not worked for one person or the whole team (`record_day`), with a reason. A day that was worked cannot be named as a full day.

### Working on another job

- A site worker asks to work on an open job that is not theirs (`ask_job`). Only the job's code, place and work type are shown until accepted.
- That job's supervisor or Admin accepts or refuses (`decide_job_request`). Accepting adds the worker to the job's team until removed.

### Supervisor float and outsourced pay

The app records the money; it is handed over outside the app.

- Admin sets each supervisor's limit (`set_float_limit`). A supervisor asks (`request_float`), Admin approves or rejects (`decide_float_request`), Admin records the money as given (`give_float`), and it is counted only after the supervisor confirms it (`confirm_float`).
- The supervisor records spending with a bill photo or a reason (`spend_float`) and money returned to the office (`return_float`). A purchase marked as paid by the supervisor comes out of their float when it is approved (trigger `from_float`).
- The supervisor corrects a day's wage (`set_wage`), pays one person's unpaid days on a job in cash (`pay_outsourced`) and can undo a payment with a reason (`undo_payment`).
- Not built yet: handing float over to another supervisor, and claiming own money back (with Accounts).

### Holidays and leave allowance

- Admin adds holidays and can remove one that has not passed. A date that becomes a holiday is no longer counted as leave.
- Admin sets each person's weekly off, and their leave and comp off days for a year (`set_leave_setup`). Days left are those figures less the days recorded as leave or comp off (`v_leave_balance`); asking for more than is left is not blocked.

### Designed but not built
- Access rules for attendance, material, journeys, money, salary and billing (added in their stages).
- Encryption of bank account numbers and PAN.
- Private file storage with links that expire.
- Server functions for company set-up, clients and jobs.
- Server functions for payroll, approvals and money actions.

### Testing
`supabase/tests/run.sh` builds the database on a throwaway PostgreSQL 17 and runs the rule tests. On 2026-12-26 the rule tests, the access and sign-in checks and the simultaneous-entry test passed with all 37 migration files. All of them are applied to the Supabase project (Mumbai, free plan). Change the database only with new migration files, using `npx supabase db push --remote`.

## 5. Open points
| Point | Detail |
|---|---|
| Journey screens | The Figma screens and flow still say the whole route is recorded. They, and the schema PDF, need updating. |
| Accounts rules | Salary and tax rules need confirmation from the Accounts team. |
| Inspection app | Its API document is needed. |
| Sign-up and passwords | `supabase/config.jsonc` has the default sign-up and password settings; tighten them in Stage 1. |
