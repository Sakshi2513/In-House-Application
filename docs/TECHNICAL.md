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
| 0 | Project set-up, database review, database in a test Supabase project | In progress |
| 1 | Sign-in and Admin basics | Not started |
| 2 | Site worker | Not started |
| 3 | Supervisor | Not started |
| 4 | Rest of Admin | Not started |
| 5 | Accounts web app | Not started |
| 6 | Inspection app link and old data | Not started |
| 7 | Testing and security | Not started |
| 8 | Go live | Not started |

## 4. Database
The files in `supabase/migrations` are the source of truth. They create 99 tables, 46 choice lists and 13 totals (views).

| Group | Tables |
|---|---|
| People and sign-in | 9 |
| Company set-up | 9 |
| Clients and jobs | 14 |
| Attendance and site work | 10 |
| Material and tools | 8 |
| Travel and vehicles | 8 |
| Float, cash and expenses | 11 |
| Outsourced labour | 4 |
| Salary | 8 |
| Billing and suppliers | 11 |
| Files, approvals and records | 7 |

### Enforced by the database now
- Every table has row level security on, so nothing can be read until an access rule allows it.
- Money is stored as exact decimals, and times with their time zone.
- Money records are add-only; mistakes are fixed by a reversal entry.
- A locked month refuses new entries, deletes and changes to dates or amounts.
- Changes to money, attendance and pay rates are written to an audit log.
- Statuses move only along allowed steps, and nobody approves their own request.
- Invoice and credit note numbers have no gaps or repeats.

### Designed but not built
- Access rules for each role.
- Encryption of bank account numbers and PAN.
- Private file storage with links that expire.
- Server functions for payroll, approvals and money actions.

### Testing
The rule tests in `supabase/tests` passed on a throwaway PostgreSQL 17 database: totals matched sample figures, 34 attempts to break the rules were refused, and simultaneous entries behaved correctly. They have not been run on Supabase.

## 5. Open points
| Point | Detail |
|---|---|
| Journey design | The built route verification logic checks only the start and end of a journey. The database and screens still record the whole route. Change awaiting approval. |
| Accounts rules | Salary and tax rules need confirmation from the Accounts team. |
| Inspection app | Its API document is needed. |
| Sign-up and passwords | `supabase/config.jsonc` has the default sign-up and password settings; tighten them in Stage 1. |
