# UniVerse v2 — self-hosted deployment

The **dist/** folder contains the responsive student PWA and separate owner interface. The **backend/** folder is the Node.js / PostgreSQL implementation. No cloud storage provider is used; the operator's DATA_DIR stores uploaded files. The ChatGPT-hosted preview is local-browser only and cannot reach your hard drive.

## Installation (owner, not students)

1. Use an always-on Linux PC or VM with Node.js 22+, PostgreSQL, a reliable internet connection, and a separate backup drive. Do not expose PostgreSQL or your data directory publicly. Create a dedicated non-root OS service account.
2. Create a PostgreSQL database and limited application role. Example, using the PostgreSQL administrator shell: `CREATE ROLE universe LOGIN PASSWORD 'replace-with-a-strong-unique-password'; CREATE DATABASE universe OWNER universe;` Use a strong secret, not the example. The server initializes tables on startup. Keep the database directory and DATA_DIR on drives you control.
3. Extract the full release, enter backend/, copy .env.example to .env, set permissions so only the service account can read it. Set DATABASE_URL, DATA_DIR (absolute path on the hard disk), PUBLIC_ORIGIN and ADMIN_EMAILS (your verified Google account emails). Do not send the .env file to anyone.
4. In your own Google Cloud project, configure an OAuth web application for Google Sign-In. Register the exact HTTPS origin and the callback URL `https://your-domain.example/api/auth/callback`. Put the client ID and secret in .env. Configure the consent screen and user audience as appropriate. Google handles credentials; UniVerse never collects Google passwords. Start with a test audience.
5. Run `npm install` from backend/, and `npm run check`. Obtain VAPID keys with `npm run vapid`, copy them into .env, set VAPID_SUBJECT. Keys are private except the public key. Starting without VAPID is supported, but phone push is disabled.
6. Run `npm start` from backend/. The server binds to localhost on port 8080. Put a reputable HTTPS reverse proxy (e.g. Caddy or Nginx) in front of it, using a domain you control and a valid TLS certificate. Your ISP/network may require a secure reverse tunnel if inbound connections are blocked. Keep the OS, proxy and application updated. Never disable TLS.
7. Visit your configured origin. Sign in via Google, complete the profile, test records and an upload. Owner controls are at **/owner** (not linked in the student's app). The same Google sign in is used; every admin API checks the configured owner email on the server. Use MFA on your owner Google account.
8. On a supported Android browser, add the PWA to the home screen; allow phone alerts from Reminders. Service worker plus a VAPID subscription allows push when the page is closed, subject to OS/browser/network policy. Push uses the browser's push delivery service; uploaded data remains on your server. Native APK and Play Store release are separate work.
9. Set up automatic startup and service restart with the OS service manager. Verify from a mobile connection, not just your Wi-Fi.
10. Back up PostgreSQL (pg_dump) and DATA_DIR consistently, regularly, to another drive; stop writes during the backup or use a consistent storage snapshot. Test restoration. Keep backups encrypted and access-controlled. Request operational security/privacy review before onboarding real students.

## Current implementation

- Google OAuth login/logout, profile details, optional phone/birthday, account deletion and owner allowlist. The preview cannot authenticate until configured.
- Versioned, account-scoped records; conflict protection and queued edits while a logged-in tab is offline. Preview remains device-local. Existing browser data is not silently transferred to a newly registered student account. Export any important preview records first; migration requires an explicit reviewed import.
- WebP compression for photos. Profile and lost/found images are aggressively compressed; study-note images retain high quality within 8 MB, PDF/text up to 12 MB. PDFs are retained as provided to preserve text and layout; no audio/video. Uploaded images are decoded and sanely bounded on the server; files are stored under generated names with per-account quota (default 100 MB).
- Students explicitly publish shared notes, events, lost/found and timetable updates to a university feed. The university name is free text, normalized, **not verified membership**. Do not publish sensitive material. Owner can hide posts. University verification, content reporting, live friend accounts, comprehensive collaboration, anti-abuse additions and moderation workflows are future hardening.
- Two notification sections and configurable categories. Server reminder scanning supports due-today tasks/events, as well as campus update notifications. Exact-time scheduled class alerts and richer per-course subscriptions require additional testing/implementation. Push is not guaranteed during device/network outages. A private preview shows in-app reminders only.
- Owner dashboard displays real aggregate metrics, reviews suggestions, enables/disables accounts and hides/restores shared content. It does not display private marks, expenses or doubts. Backup operations are manual as described above.
- The self-hosted code has syntax checks; full deployment, OAuth, PostgreSQL, TLS, and real-device push must be tested on the actual server before public launch. This is a development release, not a production security audit.

## File limits

Supported uploads are PDF, text, JPEG, PNG and WebP. The student app compresses images; notes use a higher quality target. The server verifies the contents and enforces quota. User-visible study images should be checked for readability after compression. No data loss is acceptable as the app expands: keep original study documents until they are verified.

## Preview

Open the published UniVerse link in Android Chrome. Owner preview can be opened at /owner.html; it provides layout and locally saved feedback only, not a live admin system.
