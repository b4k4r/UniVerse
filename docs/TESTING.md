# Testing

## Backend (schema + security)
```bash
supabase/tests/run.sh
```
Spins up a throwaway Postgres 16 container, applies minimal Supabase stand-ins
(`tests/supabase_stubs.sql`) plus all migrations, then runs `tests/rls_test.sql`, which asserts:
own-row isolation, spoofed inserts rejected, privileged profile columns locked, feed scoped by
university, blocked authors hidden, storage folder isolation, shared-file visibility, quota
enforcement, disabled accounts read-only, admin access. Prints `ALL RLS TESTS PASSED`.

Note: the stubs are not the real Supabase services; the real stack is verified with
`supabase start` (local) before pushing migrations.

## App
```bash
cd app
flutter analyze
flutter test                 # unit + widget tests
```
Each feature module has tests under `app/test/features/<module>/`. After each module the
screens are also exercised on the Android emulator and compared with `legacy/dist/`.
