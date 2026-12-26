# Architecture

## Overview
```
Flutter UI ──▶ Repositories ──▶ Local SQLite (Drift)  ◀── source of truth for the UI
                                   │  outbox (pending changes)
                                   ▼
                              Sync engine ⇄ Supabase (Postgres + RLS, Auth, Storage)
```
- **Offline-first.** Every read comes from the local database; every write goes to the
  local database first and is queued in an outbox. The sync engine pushes the outbox
  and pulls remote changes when online.
- **Per-row sync, last write wins.** Each row has a client-generated UUID, a server-set
  `updated_at` (the pull cursor) and a `deleted_at` soft-delete marker. This replaces the
  legacy backend's single JSON blob per user, which caused whole-account conflicts (HTTP 409)
  whenever two devices edited.
- **Files** (notes, PDFs, images) live in the Supabase Storage bucket `user-files` at
  `<user_id>/<file_id>`. Metadata is in the `files` table. Downloads are cached on device.
  Images are compressed to WebP on device before upload, with the same targets as the
  legacy app (profile ≈180 KB, lost & found ≈500 KB, memories ≈900 KB, note images ≤8 MB;
  PDF/text ≤12 MB unchanged).

## Backend (Supabase)
Schema: [`supabase/migrations/`](../supabase/migrations/).

| Concern | How |
|---|---|
| Auth | Supabase email + password. Profile row auto-created by trigger on signup. |
| Authorization | Row-level security on every table: a student reads/writes only their own rows. |
| Disabled accounts | `profiles.is_disabled` — writes rejected by `is_active()` in every insert/update policy. |
| Privileged columns | Students can update only profile fields they own (column grants); not `is_disabled`/`email`. |
| Admin | `app_metadata.role = 'admin'` in the JWT (set server-side only). |
| Universities | Closed list in `universities` (read-only for students). Feed is scoped by `university_id`. |
| Campus feed | `feed_posts`; visible only to the same university, hides hidden posts and blocked authors. |
| Shared files | Readable by others only while referenced by a visible feed post of their university. |
| Quota | Storage insert policy compares `user_storage_bytes()` to `app_config.user_quota_bytes` (default 25 MB). |
| File types | Bucket allows PDF, text, JPEG, PNG, WebP; 12 MB per file. |
| Moderation | `reports`, `blocks` tables exist; not exposed in the UI yet (UI parity with legacy). Needed for Play Store UGC policy before public release. |

### Changes vs. the legacy backend
| Legacy problem | Fix |
|---|---|
| One JSON blob per account, rewritten on every save; 409 conflicts across devices | Normalized tables, per-row sync |
| Free-text university (typos split feeds, anyone joins any feed) | Closed university list |
| Files on a self-hosted disk, manual backups | Supabase Storage + Postgres |
| Google OAuth + cookie sessions | Supabase Auth (email/password), JWT + RLS |
| Hard deletes lost on other devices | Soft deletes (`deleted_at`) propagate through sync |
| Polls/votes only in client state | Stored per row in `polls` (UI unchanged) |

## Free-tier budget
| Supabase Free limit | Expected use |
|---|---|
| 500 MB database | ~100–150 KB per active student/year → thousands of students |
| 1 GB storage | 25 MB quota per student → fills at ~40 heavy users; most use far less |
| 5 GB egress / month | Mitigated by on-device file cache and image compression |
| Paused after 7 days idle | Only relevant with no users; keep-alive ping during development |
| No backups | Run `pg_dump` periodically (see SETUP) |

When storage nears 1 GB, move files to another provider (e.g. Cloudflare R2) — file access goes
through a single repository class so only that class changes.


## Notifications (no Firebase)
- **Reminders** (tasks and events at 8 AM, classes 30 minutes before) are
  computed on the phone and booked as Android alarms through
  `flutter_local_notifications`. They fire with the app closed and are re-booked
  after a reboot. Re-planning happens after local edits and after a sync that
  pulled changes (`SyncEngine.onRemoteChanges`). `reminders_booked` stores the
  one-off reminders already booked, so a reminder never repeats.
- **Campus updates** (`features/notifications/feed_alerts.dart`): WorkManager
  runs a background isolate about every 15 minutes, only when online. It reads
  new `feed_posts` at the student's university since the last check (RLS scopes
  them) and shows local notifications. Titles and settings follow the legacy
  `sendCampus`. Android may delay runs under Doze or battery saver, and some
  OEMs (Xiaomi, Oppo, Vivo, Infinix) need battery optimisation turned off.
- **Session safety:** the app turns supabase_flutter's auto-refresh off and
  starts refresh itself.
  - The background isolate skips while the app is visible (a heartbeat in
    SharedPreferences).
  - When it does run, it may refresh the token and saves the new session to
    the shared storage key.
  - On resume, `AuthService.adoptStoredSession` takes that session before
    refreshing again, so a rotated refresh token is never reused.
