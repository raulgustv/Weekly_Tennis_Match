# Madrid Tennis Community — Flutter mobile

Native Android/iOS member app for the existing MTC Express API. The web client is unchanged; a separate local test entrypoint is available for the API. This branch is based on `main` at `cd01bad9a02f28cebce78e35f1b06cc9e122f9f5` (December 8, 2026).

## Run locally (Windows, macOS or Linux)

Install Flutter stable (CI target: Flutter 3.32.8 / Dart 3.8, Java 17), Git, and Android SDK. iOS compilation and signing require macOS and Xcode.

From the repository root:

```powershell
git fetch origin
git switch client-mobile
cd client-mobile
flutter doctor
dart tool/bootstrap.dart
flutter pub get
flutter analyze
flutter test
flutter devices
flutter run
```

The bootstrap command creates the Android/iOS platform hosts in a temporary project and copies only the native directories. It never writes over the Flutter code, React client, or Express backend. The generated hosts are intentionally ignored by Git; the script recreates their settings. If they already exist, use `dart tool/bootstrap.dart --harden-existing`. If you change native code for production signing or push, review this ignore policy and commit the reviewed native source (not keys/credentials).

For a staging API with HTTPS and the same `/api` contract, explicitly build:

```powershell
flutter run --dart-define=MTC_API_ORIGIN=https://your-staging-api.example.com
```

Android debug builds default to `http://10.0.2.2:7000/api` (host computer). Release/profile builds default to the production HTTPS API. In `server/.env`, set `MONGO_URI_TEST` and `MONGO_TEST_DB` (the exact name of a dedicated database different from production). Start with `npm ci` and `npm run dev:mobile` from `server/`, then start Flutter from `client-mobile/`. Existing native hosts need `dart tool/bootstrap.dart --harden-existing`. Use a test account or register inside the app. Verification emails are suppressed in local mode; the short-lived verification code appears in the private backend terminal. Never share that terminal output. The separate local entrypoint has no cron jobs, email delivery or push; photo upload, URL shortening and production website links are disabled. The database is real test MongoDB, not mock data. Never put secrets into dart-defines.

## Implemented member experience

- Tennis-inspired deep green, lime and clay palette, responsive Material 3 navigation and reduced-motion-aware transitions.
- Native three-step account registration, email verification, login, rotating refresh cookie, session expiration, password reset email and email verification.
- Upcoming doubles games, my games and history, venue / time / courts / availability, roster, pairings, match join with payment selection, backup queue, leave, and skill feedback.
- Wallet balance and transactions from the API, explicit deposit request (no real transfer is processed in the app).
- Ranking season, my match and history, standings, published current round matches, registered players, strict two-set / match-tie-break result reporting, and unregister.
- Native admin/booker match creation, court additions/removals, payment record management, pair generation, opening/closing NTRP voting; admin venue/court creation and surfaces, favourites, basic player activation and level adjustments. Bookers see their own matches. The server remains the authority for permissions, payment mutations and voting.
- Community notifications (in-app), profile editing, help, bilingual community terms and version-aware acceptance.

The app surfaces website links for password reset completion, ranking registration, account deletion and help. Staff have a native role-gated Admin tab and match management screen. This is intentional: it avoids duplicating sensitive or frequently changing flows without an API contract for retrieving current documents and additional release testing. Manual pair editing, match schedule editing, full ranking/wallet administration, feedback surveys, photo upload, push/FCM, round history selector, and universal links are not feature-complete yet.

## Security design

- HTTPS-only production API transport (the exact Android emulator loopback is allowed in debug only) using the platform trust store; no custom certificate bypass or automatic redirects. API origin is build-time configuration, never supplied by a link, response, or user input. All session cookies are restricted to refresh/logout and only HttpOnly refresh cookies (Secure required outside local debug) matching the existing server contract are retained.
- Access and refresh credentials are kept in process memory, not local preferences, files, key-value caches, or logs. Closing the process requires login again; ten minutes away from the app clears the local session and attempts revocation. An obscuring layer hides the UI during inactive/background states, but is not a guaranteed screen-capture prevention mechanism.
- Single-flight refresh, retry at most once for GET, no automatic retry of mutations. Every session has a generation guard; logout clears the local identity, drops screen history, and attempts server-side revocation. Backend remains responsible for authorization, transaction consistency, validation, abuse prevention, and revocation.
- Bounded response sizes and timeouts, JSON only, identifier validation, explicit payload fields, no embedded keys, no browser WebViews or untrusted dynamic navigation. External links are a fixed, reviewed allowlist and open in the system browser without supplying credentials.
- No local optimistic wallet updates or invented match state. Refresh server data on sensitive actions and after mutations. Duplicate buttons are disabled while requests are in progress. Never treat a client-side check as a security boundary.
- Android default release INTERNET permission, cleartext disabled (debug allows only 10.0.2.2), app backup disabled; iOS retains ATS defaults. Platform screenshots, debugger/root/jailbreak or memory extraction cannot be prevented by Flutter alone. No claim of zero vulnerabilities is made.

## Release gate

Before public release, run tests and build in CI plus on real Android and iOS devices; use the committed dependency lockfile, check dependencies for known vulnerabilities and verify signing configuration. Use a staging backend/account to check authentication, 401/403/429, rotation, logout, cancellation deadlines, backup promotion, insufficient funds, simultaneous joins, double deposits, score submission, account suspension, and device background/foreground transitions. Verify terms version and ranking rules against production. Run a server authorization / security audit and mobile security assessment before store submission. Set up separate platform Firebase projects and test notification registration/revocation before enabling native push.

GitHub Actions runs analysis, unit/widget tests, and an Android debug build using Java 17. On successful builds, download the debug APK from the workflow run artifacts tab (not an app-store release). The dependency lockfile was captured from the verified CI build, with hosted package SHA-256 digests. CI enforces the lockfile.

No production data was modified by developing this client. Documentation and UI are in English to match the web application.
