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
| `test/features/feed_alerts_test.dart` | campus alert rules: legacy titles, own posts skipped, settings honoured |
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

### Password reset deep link (manual, local stack)
1. Run the app built with `env/local.json` and tap **Forgot password?**, so
   the PKCE verifier stays on the device.
2. Fetch the email from Mailpit (`http://127.0.0.1:54324/api/v1/messages`).
3. `curl` the verify link to get the `com.universeapp.student://auth-callback?code=…`
   redirect.
4. Run `adb shell am start -a android.intent.action.VIEW -d "<redirect>" com.universeapp.student`.

The app shows **Set a new password**. After saving, only the new password
works. Verified 2026-12-26.

### Notifications with the app closed (manual, verified 2026-12-26)
- **Reminders:** a task due today was added on the server and pulled by sync.
  The app was sent home and its process killed (`am kill`). One minute later
  Android restarted the process for the alarm and showed "UniVerse reminder ·
  Due today: …". Relaunching, which re-plans, did not repeat it.
- **Campus updates:** with the app killed, another student at the same
  university posted. The periodic job ran on schedule (forced runs can't
  bypass the period) and showed "UniVerse · New notes · <title>". Reopening the
  app afterwards kept the session (no refresh-token errors).
- Useful commands:
  - `adb shell dumpsys jobscheduler | grep universeapp`
  - `adb shell dumpsys alarm | grep universeapp`
  - `adb shell dumpsys notification --noredact`

### Visual parity with the legacy web app
```bash
node tools/parity/legacy_shots.mjs /tmp/parity/legacy        # headless Chrome, legacy demo data
cd app && SHOTS_DIR=/tmp/parity/app flutter drive --driver=test_driver/integration_test.dart \
  --target=integration_test/parity_shots_test.dart --dart-define-from-file=env/local.json -d emulator-5554
```
Both capture all 27 pages at the Pixel 7 AVD viewport (411×914 dp, dpr 2.625)
with legacy `seed()` data, for side-by-side review. Expected differences:
- Android's status bar.
- Symbol glyphs (▤ ▦ ◷ ⌂) come from each platform's fallback font.
- Device-only demo text in legacy ("Sample data is editable", the install card,
  "Personal edition").

Fixed through this review:
- Inter is now bundled, and Material's default letter-spacing is reset.
- The bottom nav sat mid-screen on short pages.
- Nav pill width.
- Row tint (legacy CSS order makes `.item` white).
- `.mini` buttons are plain outside rows.
- Emoji `✳` replaced by a drawn mark.
- Empty calculator result line removed.

Widget tests use `MemoryLocalDb` (SQLite I/O cannot complete inside the test
framework's fake-async zone); data-layer tests use real SQLite via sqflite_common_ffi.
After each module the screens are also exercised on the Android emulator against
the local Supabase stack and compared with `legacy/dist/`.
