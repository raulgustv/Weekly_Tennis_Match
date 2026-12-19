# Madrid Tennis Community — mobile

A Flutter Android/iOS client for the existing Weekly_Tennis_Match API. This is
the first mobile iteration, not a signed or store-published binary. The
existing `server/` and `client/` are unchanged.

## Setup

Install the Flutter stable SDK (Dart 3.4+; Flutter 3.29 or newer recommended),
Android Studio/Android SDK for Android, Python 3, and Xcode on macOS for iOS.
Run from the root of this repository:

```sh
cd mobile
python3 scripts/bootstrap.py
flutter doctor
flutter analyze
flutter test
flutter run
```

On Windows use `py -3 scripts/bootstrap.py`. Bootstrap generates standard
Android and iOS runners in place, keeping the checked-in Dart files intact.
It sets the Android INTERNET permission and disables Android backup of app
data. Commit generated platform files after reviewing them. Android release
signing and iOS signing/team/provisioning are local developer tasks. In Xcode
configure the Runner target signing and the Keychain capability as necessary.

Default API: `https://weekly-tennis-match.onrender.com/api`. For development
use a **separate HTTPS staging backend and database**:

```sh
flutter run --dart-define=API_URL=https://your-staging-host.example/api
flutter build appbundle --dart-define=API_URL=https://weekly-tennis-match.onrender.com/api
# macOS only; configure signing first
flutter build ipa --dart-define=API_URL=https://weekly-tennis-match.onrender.com/api
```

Do not test mutations against real member accounts or real wallet balances.
Login accepts the same existing web credentials; no API secrets are embedded.

## Implemented

- Account login, password-reset email, session restoration, logout; updated terms
  gating, email verification, and profile editing/NTRP history.
- Browse doubles games, my games, details, players/backups, join and leave,
  payment method selection, wallet availability and generated court assignments.
- Wallet balance, transaction history, deposit requests; no simulated payments.
- Active ranking standings, own match/history, ranking registration/withdrawal,
  score entry (two valid sets plus super tie-break if needed), correct A/B mapping.
- In-app notifications with read state.
- Admin: manage games, create a game with multiple courts, generate pairs, cancel,
  toggle payment, remove players, list players, adjust levels and activation, add
  notes, pending deposit approval/rejection, list seasons and review/propose/
  publish/discard/close rounds.
- Booker: game creation, management of own games and eligible match operations.
  Server middleware remains the source of authorization.

## Backend contract (dev)

The app uses the existing routes from the Express server: `/user/login`,
`/user/auth`, `/user/refresh`, `/user/logout`, `/user/verification`,
`/user/resend-verification`, `/user/terms/accept`, `/profile`,
`/profile/update`, `/profile/wallet-balance`, `/wallet/user/funds`,
`/wallet`, `/match/view-open-match`, `/match/view-all`, `/match/view-match/:id`,
`/match/join/:id`, `/match/leave/:id`, `/match/new`, `/match/generate/:id`,
`/match/update-status/:id`, `/location/view-all`, `/ranking/me/match`,
`/ranking/standings`, `/ranking/register`, `/ranking/unregister`,
`/ranking/matches/result`, `/season`, `/ranking/rounds/:seasonId`,
ranking round actions, `/notifications`, `/notifications/seen` and permitted
admin routes. Business rules, amounts, results, refunds and ranking updates
are decided by the server, not calculated authoritatively by the app.

Access JWT stays in RAM; the rotating refresh cookie is saved in native secure
storage, only sent explicitly to same-origin refresh/logout routes, and refreshes
are deduplicated. A definitive 401/403 during refresh ends the session; transient
errors allow retry. No password is persisted.

## Before publishing

- Run analysis, tests and device QA on iOS and Android (not yet run in ChatGPT:
  Flutter SDK and device simulators are unavailable in the authoring environment).
- Verify auth rotation/expiry, new terms, joining/backups, insufficient balance,
  24-hour cancellation, ranking and admin permissions against staging.
- Connect native FCM/APNs (currently only the authenticated in-app notification
  inbox is wired). Add Firebase native config and server support for multiple
  device tokens; the current single-token model can overwrite the web token.
- Implement remaining web-only flows: native onboarding/account creation and
  deletion, photo upload, player voting, editing generated pairs/courts, full
  sanction workflow, ranking admin result corrections and season creation.
  Account creation/deletion and help open the official website for this version.
- Set approved branding/icons, privacy policy, final bundle identifier,
  release signing, Store metadata, and production rollout.
