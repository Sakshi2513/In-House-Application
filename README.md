# Pune In-house

Android app (Site worker, Supervisor, Admin) and web app (Accounts) on Supabase.

## Folders
```
docs/                 technical document
supabase/migrations/  database: tables, rules, totals, access
supabase/tests/       database checks
```
Added only when their work starts, so no folder is ever empty: `supabase/functions/` (server actions), `mobile/` (Android app), `web/` (Accounts web app).

- Never edit a migration file that has been applied to Supabase; add a new one.
- The tests add sample data. Run them only on a throwaway database, never on the live one.

## Testing the database
Needs Docker Desktop. This builds a temporary database, runs the checks and removes it.
```powershell
docker desktop start
& "C:\Program Files\Git\bin\bash.exe" supabase/tests/run.sh
docker desktop stop
```

## Status
Stage 0. Database tables are in the test Supabase project; every table is locked (row level security on, no access rules yet).
The mobile and web apps are not started.

## Saving work
```powershell
git add .
git commit -m "Say what changed"
```

Passwords and keys go in `.env` files, which Git ignores.
