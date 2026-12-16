# Kameti (Android)

Flutter app for the kameti (rotating savings committee) manager, built from the
Stitch export (light and dark), with a free Firebase backend (Spark plan: no
card, no Cloud Functions).

- Built **with** `android/app/google-services.json`: real backend (Google
  sign-in, Firestore, Realtime Database presence, invite links).
- Built **without** it: demo mode with sample data, nothing saved.

Setting up Firebase, step by step (Roman Urdu): [docs/FIREBASE_SETUP.md](docs/FIREBASE_SETUP.md).

## Set up

```bash
flutter pub get
flutter run            # demo mode unless android/app/google-services.json exists
```

Release builds are signed with `android/key.properties` + the keystore it
names (kept out of git). Without them the debug key is used, and Google
sign-in will not work unless that key's SHA-1 is added in Firebase.

## Structure

```
lib/
  main.dart                  App entry, light/dark theme
  theme/palette.dart         Colours and text styles from the Stitch tokens
  models/models.dart         Committee, Member, PayState, Access, ...
  data/store.dart            AppStore interface used by every screen
  data/firebase_store.dart   Firebase backend (Auth, Firestore, Realtime DB)
  data/mock_store.dart       Demo mode: sample data in memory
  utils/format.dart          Rs. formatting (1,20,000), Urdu detection
  widgets/common.dart        Status chip, role badge, cards, buttons, dialogs
  screens/
    splash_screen.dart       Splash and 3-step onboarding
    login_screen.dart        Google sign-in
    home_screen.dart         Committee list (admin / member)
    create_committee_screen  Name, members, frequency, amount, start date
    committee_hub.dart      Sheet / Chat / Members tabs
    committee_sheet_screen   Payment grid, admin taps to change a state
    live_draw_screen.dart    Spin next (method A) and draw all (method B)
    members_screen.dart      Members, payout position, access
    invite_sheet.dart        Read or one-time write link
    chat_screen.dart         Admin-only chat by default, report and block
    activity_screen.dart     Audit trail
    committee_settings.dart  Rename, chat toggle, end, delete
    profile_screen.dart      Account, logout, delete account
```

## Backend

| Area | How |
|---|---|
| Login | Google sign-in (Firebase Auth). SMS OTP needs a paid plan. |
| Data | Firestore; `firestore.rules` allow only the admin to edit |
| Draw | Secure random on the admin's phone in a transaction; rules accept only one new position (or a full order) |
| Write link | Member is on `writers`; rules make the edit remove them |
| Invite links | `invites/{token}` doc, single use, checked by rules; `https://<project>.web.app/join/<token>` opens the app (App Links) or can be pasted in Join |
| Presence | Realtime Database `status/{uid}` with onDisconnect; `watching/{committee}` for the live draw |
| Account deletion | In the app (Profile), plus `hosting/delete-account.html` for Play |
| Push notifications | Not yet: needs a server (not on the free plan) |

Other files: `firebase.json`, `database.rules.json`, `hosting/` (web pages),
`rules-test/` (52 emulator tests for the rules), `.github/workflows/`
(rules tests, and a manual "Deploy Firebase" for rules and hosting).

## Next steps

1. Push notifications through a free worker (e.g. Cloudflare Workers) that
   sends FCM messages.
2. Play Store: AAB build, add Play's app-signing SHA-1/SHA-256 to Firebase
   and to `hosting/.well-known/assetlinks.json`.
3. Test on real phones with 12+ members.
