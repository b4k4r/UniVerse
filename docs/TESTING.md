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

The same assertions run against the real local Supabase stack (inside a
rolled-back transaction):
```bash
npx supabase start
supabase/tests/run_local.sh
```

On the cloud project, the assertions from `rls_test.sql` (without the psql
`\set` line) were run through the Supabase MCP `execute_sql` inside
`begin; … ` ending in `raise exception 'ALL RLS TESTS PASSED (rolled back)'`.
That error means success, and the exception guarantees nothing is committed.
Afterwards, check that `auth.users` holds no `@test.pk` rows. Run the
Supabase advisors (`get_advisors` security and performance) after every
migration. The only remaining warnings are intentional:
`delete_my_account`, `is_active` and `my_university` are callable by
signed-in users, and `rls_auto_enable` is created by Supabase itself.

## App
```bash
cd app
flutter analyze
flutter test                 # unit + widget tests
```
| Suite | Covers |
|---|---|
| `test/core/format_test.dart` | dates, times, money, greeting — identical to legacy output |
| `test/data/store_test.dart` | local store, soft deletes, legacy helpers (`upcoming`, `remaining`, budgets) |
| `test/data/sync_test.dart` | push/pull, offline queueing, last-write-wins conflicts, profile column filtering, ops queue, push order |
| `test/data/universities_test.dart` | app university list == database seed |
| `test/features/pages_smoke_test.dart` | every page and game renders (empty and with data) on a phone screen, no overflow; navigation |
| `test/features/editor_flow_test.dart` | add/validate/toggle/delete through the real dialogs; calculator UI |
| `test/features/sign_in_test.dart` | sign-in / create-account / reset modes, validation, "Set a new password" after a reset link |
| `test/features/logic_test.dart` | calculator parser, games, focus timer, upload rules, reminder planning |

### On-device (emulator + local Supabase)
```bash
npx supabase start
source tools/env.sh && emulator -avd universe_api36 -no-window -memory 3072 &
cd app && flutter test integration_test --dart-define-from-file=env/local.json -d emulator-5554
```
`integration_test/app_flow_test.dart` runs the real app, with real SQLite, HTTP
and Storage, against the local stack:
- **Two students:** student A signs up, completes the profile, adds a subject
  and a note with a file, and publishes it. Rows and file bytes are checked on
  the server, and logout wipes the device. Student B (same university) sees the
  post in Campus and can download its file, but not A's private rows. Both
  accounts then delete themselves, and A's data is restored on a fresh sign-in
  first.
- **Offline:** a sync against an unreachable server, with a real Android
  socket error, keeps the change queued. The real sync then delivers it.

The test refuses to run unless `SUPABASE_URL` is the local stack (it creates
throw-away accounts).

Widget tests use `MemoryLocalDb` (SQLite I/O cannot complete inside the test
framework's fake-async zone); data-layer tests use real SQLite via sqflite_common_ffi.
After each module the screens are also exercised on the Android emulator against
the local Supabase stack and compared with `legacy/dist/`.
