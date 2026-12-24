# Pune In-house

Android app (Site worker, Supervisor, Admin) and web app (Accounts) on Supabase.

## Folders
```
docs/                 technical document
mobile/               Android app (Expo)
supabase/functions/   server actions: sign-in, people and journey distance
supabase/migrations/  database: tables, rules, totals, access
supabase/tests/       checks for the database and the sign-in rules
```
`mobile/` is the Android app. `web/` (Accounts web app) is added when its work starts.

- Never edit a migration file that has been applied to Supabase; add a new one.
- The tests add sample data. Run them only on a throwaway database, never on the live one.

## Running the app
Copy `mobile/.env.example` to `mobile/.env` and fill it in. Then, with Expo Go on an Android phone on the same Wi-Fi:
```powershell
Set-Location mobile; npm install; npx expo start
```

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
