# Kameti (Android)

Flutter UI for the kameti (rotating savings committee) manager, built from the
Stitch export (light and dark). This version runs on in-memory mock data.
Firebase, deep links, notifications and account deletion on the backend are
not wired yet.

## Set up

Flutter SDK 3.24 or newer is required (the code uses `ColorScheme` surface
containers, `ListenableBuilder`, records and switch expressions).

```bash
flutter create --platforms=android kameti_tmp
cp -r kameti_app/lib kameti_app/pubspec.yaml kameti_app/analysis_options.yaml kameti_tmp/
cd kameti_tmp
flutter pub get
flutter run
```

Copy the code into a freshly created project rather than running
`flutter create` inside this folder, so the generated Android files are
not mixed with the source.

## Structure

```
lib/
  main.dart                  App entry, light/dark theme
  theme/palette.dart         Colours and text styles from the Stitch tokens
  models/models.dart         Committee, Member, PayState, Access, ...
  data/store.dart            In-memory AppStore (replace with Firebase)
  utils/format.dart          Rs. formatting (1,20,000), Urdu detection
  widgets/common.dart        Status chip, role badge, cards, buttons, dialogs
  screens/
    splash_screen.dart       Splash and 3-step onboarding
    login_screen.dart        Phone OTP (mocked) and Google button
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

## What is mocked

| Area | Current | Real version |
|---|---|---|
| Login | Any 6 digits | Firebase Phone Auth or Google Sign-In |
| Data | `AppStore` in memory | Firestore with security rules |
| Draw | Result decided in the store | Cloud Function decides, stores result and commit hash |
| Write link | Records the access level | Token consumed on first use (Cloud Function) |
| Links | Fake `kameti.app/join/...` | App Links plus a deep link service |
| Chat | Local list | Firestore stream, FCM notifications |

## Next steps

1. Add Firebase (Auth, Firestore, Functions, Messaging) and replace `AppStore`.
2. Enforce access in Firestore rules, not only in the UI.
3. Build the one-time write token and the join flow.
4. Add the account deletion path (required by Google Play for apps with accounts).
5. Test on a real Android phone and check the sheet layout with 12+ members.
