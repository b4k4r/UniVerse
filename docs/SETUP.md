# Setup

## Toolchain (Linux, no sudo)
Installed under `~/development` on the dev machine:

| Tool | Location |
|---|---|
| Flutter (stable) | `~/development/flutter` |
| JDK 21 (Temurin) | `~/development/jdk21` |
| Android SDK | `~/Android/Sdk` |
| Supabase CLI | `npx supabase` (no global install) |

```bash
source tools/env.sh        # puts flutter, java, adb, emulator on PATH
flutter doctor
```

## Backend

### Local (development)
Runs the real Supabase stack in Docker and applies `supabase/migrations/`:
```bash
npx supabase start -x realtime,edge-runtime,logflare,vector,supavisor,imgproxy
npx supabase status          # URLs; Studio at http://127.0.0.1:54323
npx supabase db reset        # re-apply migrations from scratch
```
`app/env/local.json` points the app at it (`http://10.0.2.2:54321` = the host
machine as seen from the Android emulator). Debug builds allow plain HTTP only
to `10.0.2.2`/`localhost` (`android/app/src/debug/res/xml/network_security_config.xml`).
Email confirmation is off locally; emails land in Mailpit (`npx supabase status`).

### Cloud (Supabase Free)
Live project: ref `imbvrljeqnmuhrashixm` (`https://imbvrljeqnmuhrashixm.supabase.co`).
It is connected to Claude Code through the Supabase MCP server in `.mcp.json`.
All four migrations in `supabase/migrations/` are applied there, and the local
file names match the cloud migration versions. Add new migrations as new
files and apply them via the MCP (`apply_migration`). Alternatively, use the
CLI (`npx supabase link --project-ref imbvrljeqnmuhrashixm && npx supabase db push`)
once the CLI is logged in to the account that owns the project.

RLS tests against the cloud DB run inside a transaction that ends with a
deliberate exception, so nothing is kept (see docs/TESTING.md).

`app/env/dev.json` (gitignored) holds the project URL and the **publishable**
key. Never put the service_role key in the app.

Dashboard settings for the cloud project. The MCP server cannot set these.
- Authentication → Providers → Email: minimum password length 8 (the app
  enforces 8 already).
- Authentication → URL Configuration → Redirect URLs: add
  `com.universeapp.student://auth-callback`. Confirmation and reset-password
  links then open the app, which shows "Set a new password" after a reset.
- Authentication → Emails → SMTP: the built-in sender only delivers to
  members of your Supabase org and a few emails an hour. Until custom SMTP
  is configured (Brevo free: 300/day), either turn **Confirm email** off
  (Providers → Email) or real students will never receive the confirmation
  or reset emails.

`app_config.feed_file_ttl_days` is reserved and **not enforced**. The legacy
app had no expiry, and deleting shared files would also delete students' own
notes. Whether shared posts should expire is a product decision.

### Make yourself admin
```sql
update auth.users set raw_app_meta_data = raw_app_meta_data || '{"role":"admin"}'
where email = 'you@example.com';
```
Admins can read all profiles/suggestions, hide feed posts and edit `app_config`
(e.g. `user_quota_bytes`).

### Backups (Free tier has none)
```bash
npx supabase db dump --linked -f backup.sql          # schema
npx supabase db dump --linked --data-only -f data.sql
```
Store dumps encrypted and outside the repo.

## App
```bash
cd app
flutter pub get
flutter run --dart-define-from-file=env/local.json   # local stack, emulator
flutter run --dart-define-from-file=env/dev.json     # cloud project
flutter build apk --release --dart-define-from-file=env/dev.json
```

### Emulator
```bash
emulator -avd universe_api36 -memory 3072 &     # Pixel 7, Android 16
```
Gradle is capped at 2 GB heap (`android/gradle.properties`) so a build, the
emulator and the local Supabase stack fit in 16 GB RAM together.
