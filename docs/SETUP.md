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
```bash
npx supabase login
npx supabase projects create UniVerse --org-id <org> --region ap-south-1 --db-password "$(cat supabase/.temp/db-password)"
npx supabase link --project-ref <ref>
npx supabase db push         # apply migrations
npx supabase projects api-keys --project-ref <ref>
```
Then create `app/env/dev.json` from `app/env/dev.example.json` with the
project URL and the **publishable/anon** key. Never put the service_role
key in the app.

Dashboard settings to apply on the cloud project:
- Authentication → Providers → Email: enabled; minimum password length 8.
- Authentication → Email: confirm email ON for production. The built-in
  sender is rate-limited (a few emails/hour) — configure custom SMTP
  (e.g. Brevo/Resend free tiers) before real users sign up.
- Authentication → URL configuration: set the site URL used in reset emails.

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
