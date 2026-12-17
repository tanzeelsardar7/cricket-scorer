# Cricket Scorer — Flutter edition

This repository is a native Flutter implementation based on the supplied `index.html`.
It is not a WebView wrapper. The interface and scoring workflow are recreated with Flutter widgets.

## Included
- Green cricket-scorebook design, light/dark/system themes
- Match setup: teams, overs, ground, toss winner and decision, bowler over limit
- Live score, wickets, overs, current/required run rate, target and balls remaining
- Batter and bowler score tables, striker selection and swap
- Runs 0–6, custom runs, wides, no-balls, byes, leg-byes and penalty runs
- Wicket types, new batter selection, undo last delivery
- Over history, innings break and match result
- Saved teams and players, match history, resume match and player statistics
- Local persistence, JSON backup export/import
- PDF scorecard export/share
- GitHub Actions release APK build

## Build on GitHub (no Android Studio required)
1. Create a new GitHub repository.
2. Upload the contents of this ZIP (the `pubspec.yaml`, `lib` folder and `.github` folder must be at repository root).
3. Open **Actions** → **Build Android APK** → **Run workflow**.
4. Wait for the workflow to finish successfully.
5. Open the completed workflow run, scroll to **Artifacts**, and download `cricket-scorer-release-apk`.
6. Extract the artifact ZIP and install `app-release.apk` on your Android phone.

A push to `main` or `master` also starts a build automatically.

## Important conversion note
The supplied HTML app contains a large amount of browser-specific code and UI behavior. This project recreates its main user-facing workflow in native Flutter rather than embedding the HTML. Please test match scoring and tournament workflows with sample matches before using it for official scorekeeping. The initial native conversion focuses on match scoring, saved data, history, stats, backup and PDF; some of the original HTML's advanced tournament administration and native bridge integrations may need a follow-up parity pass.
