# Pune In-house

Android app (Site worker, Supervisor, Admin) and web app (Accounts) on Supabase.

## Folders
```
docs/                 technical document
supabase/functions/   server actions: sign-in and people
supabase/migrations/  database: tables, rules, totals, access
supabase/tests/       checks for the database and the sign-in rules
```
Added only when their work starts, so no folder is ever empty: `mobile/` (Android app), `web/` (Accounts web app).

- Never edit a migration file that has been applied to Supabase; add a new one.
- The tests add sample data. Run them only on a throwaway database, never on the live one.

## Testing the database
Needs Docker Desktop. This builds a temporary database, runs the checks and removes it.
```powershell
docker desktop start
& "C:\Program Files\Git\bin\bash.exe" supabase/tests/run.sh
docker desktop stop
```
Sign-in rules (needs Node 24, no Docker):
```powershell
node --test "supabase/tests/*.test.ts"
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
