# UniVerse — complete source (Personal Edition + self-hosted server)

This is the source of the latest Personal Edition (version 3), commit
26e9373d50bf99ca635eba8777c846bbfe0504ed. The application source is unchanged.
The original README.md documents the self-hosted backend and its limitations.

## Try the personal app on a computer

1. Extract this ZIP.
2. Open a terminal in the extracted UniVerse folder.
3. Run `python -m http.server 8000 --directory dist`.
4. Open http://localhost:8000 in a browser. Use localhost rather than opening index.html directly, so that the service worker and local storage work as intended.
5. Stop the server with Ctrl+C when finished.

The frontend uses plain HTML, CSS and JavaScript and does not require npm to
run in personal mode. Data is stored locally in the browser, including
uploaded files. To install it on Android, use the existing private HTTPS
site (or a trusted HTTPS deployment of dist/) in Chrome, and choose
Install app / Add to Home screen. Open it once online before going offline.
Export complete backups periodically from Profile. Uninstalling or clearing
browser storage can remove your data. Local alerts are limited while the
app is closed. No native APK is included.

## Source layout

- dist/index.html, style.css, app.js: student app and design
- dist/upgrade.js: extended features and optional server integration
- dist/personal.js: private offline edition, installation, local alerts and backup
- dist/sw.js, manifest.webmanifest, icons: PWA and offline shell
- dist/owner.html, owner.js: separate owner dashboard
- backend/server.mjs, schema.sql, package.json, .env.example: optional Node.js/PostgreSQL server

## Run the multi-user server later

See README.md for full setup, local hard-drive uploads, PostgreSQL,
Google OAuth, notification configuration, and security notes. These
integrations require your own credentials and deployment. Do not expose
the server publicly until tested and reviewed. No credentials, runtime
database, uploaded user files, installed dependencies, or site-specific
hosting metadata are included.

JavaScript syntax checks passed. This ZIP does not certify end-to-end
production deployment or Android background notification behavior.
