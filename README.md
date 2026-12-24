# Pune In-house

Android app (Site worker, Supervisor, Admin) and web app (Accounts) on Supabase.

## Folders
- `supabase/migrations` - the database, applied in file name order. Never edit a file that has been applied to Supabase; add a new one.
- `supabase/tests` - checks for the database rules. They add sample data, so run them only on a throwaway PostgreSQL database with PostGIS, never on the live one.

The mobile and web app folders are added when their work starts.

## Status
Stage 0. Database written; every table is locked (row level security on, no access rules yet).
The mobile and web apps are not started.

## Saving work
```powershell
git add .
git commit -m "Say what changed"
```

Passwords and keys go in `.env` files, which Git ignores.
