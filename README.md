# UniVerse

Student life app — timetable, tasks, notes, marks, budget, campus feed — for universities in Lahore.
Native Android app built with **Flutter**, backed by **Supabase** (Postgres, Auth, Storage), offline-first.

| Folder | What it is |
|---|---|
| [`app/`](app/) | Flutter app (Android) |
| [`supabase/`](supabase/) | Database migrations, security (RLS) policies and their tests |
| [`docs/`](docs/) | Setup, architecture, feature parity checklist, testing |
| [`legacy/`](legacy/) | Retired web (PWA) version and its Node.js backend — reference only |

## Quick start
See [docs/SETUP.md](docs/SETUP.md).

## Ground rules
- **Frontend = legacy web app.** Screens, features, wording and look must match `legacy/dist/`.
  Track parity in [docs/FEATURES.md](docs/FEATURES.md).
- **Free tier only** (Supabase Free). Limits and their consequences: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md#free-tier-budget).
- **No secrets in git.** `app/env/*.json` is ignored; only `*.example.json` is committed.
- Every module ships with tests; see [docs/TESTING.md](docs/TESTING.md).
