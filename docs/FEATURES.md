# Feature parity: legacy web app → Flutter

Source of truth: `legacy/dist/app.js`, `upgrade.js` (signed-in "server mode"),
`personal.js`. The Flutter app reproduces the signed-in experience.
✅ = same behaviour/text · 🔁 = adapted for Android/new backend (reason given).

## Shell
| Legacy | Flutter | |
|---|---|---|
| Header: brand, Suggestions, Notifications (badge), Profile | `app/shell.dart` `_Header` | ✅ same SVG icons, badge = tasks due ≤3 days + campus updates |
| Bottom nav Home/Study/Planner/Campus/More (⌂ ▤ ▦ ♧ ⋯) | `_BottomNav` | ✅ |
| Floating "My Doubts N" on Home | `_DoubtFab` | ✅ |
| Toast (2.4 s) | `core/widgets/dialogs.dart` | ✅ |
| `<dialog>` forms with Cancel/Save | `showFormModal` | ✅ same fields/labels; date/time use Android pickers |
| `confirm()` prompts | `confirmDialog` | ✅ same messages |
| Browser back | Android back → page's ‹ target, Home exits | 🔁 |
| Sign-in card "Continue with Google" | Email + password, sign up, reset password | 🔁 requested change |

## Pages
| Page | Status | Notes |
|---|---|---|
| Home | ✅ | greeting, today's classes, pending-work metrics, next exam countdown, today's deadlines, quick access, events |
| Notifications (2 tabs, settings, phone alerts, campus updates) | ✅ 🔁 | phone alerts instead of web push. Reminders are scheduled local notifications that fire with the app closed. Campus updates come from a background check about every 15 minutes (WorkManager, no Firebase), with legacy titles and settings. |
| Suggestions | ✅ | stored in `suggestions`, visible to admins |
| Study, Subjects | ✅ | |
| Notes library (folders, search, upload, open, image notes) | ✅ 🔁 | files in Supabase Storage + device cache; opens in system viewer |
| Marks | ✅ | |
| My Doubts | ✅ | |
| Focus timer | ✅ | wall-clock based, survives backgrounding |
| Planner, Timetable (+ publish update), Pending work, Exam planner | ✅ | |
| Campus (+ University updates feed) | ✅ | feed scoped to the university chosen from the closed list |
| Events (+ publish), Study groups, Friends | ✅ | |
| Class polls | ✅ | private, manually counted votes (as legacy) |
| Lost & found (photo, status, recovered, share) | ✅ | contact details public when shared (as decided) |
| Share notes (share sheet + publish) | ✅ | Android share sheet |
| More, Budget (month switcher, donut chart), Calculator (+history), Bucket list, Memories | ✅ | calculator history is device-local |
| Mini-games: tic-tac-toe, memory, sudoku, word scramble, quiz | ✅ | same content |
| Profile (details, edit/complete profile, log out, delete account, notification settings, export) | ✅ 🔁 | university is a picker; export uses the share sheet |

## Intentionally not ported
| Legacy | Why |
|---|---|
| Personal edition (no account, browser storage) | The app is account-based and offline-first; data lives on the device *and* syncs |
| PWA install / persistent-storage buttons | Not applicable to a native app |
| `.uvbackup` export/restore | Replaced by cloud sync; JSON export kept |
| Sample/demo seed data | Signed-in legacy mode also started empty |
| Owner dashboard (`owner.html`) | Use Supabase Studio + admin role for now; separate web admin later |

## Upload rules (identical to `prepareUpload`)
PDF/text ≤ 12 MB unchanged · images → WebP · profile ≈180 KB / 512 px ·
lost & found ≈500 KB / 1400 px · memories ≈900 KB / 1800 px ·
note/doubt images high quality, ≤ 2800 px, ≤ 8 MB · photos > 35 MB rejected.
Per-student quota: `app_config.user_quota_bytes` (25 MB default on the Free tier).
