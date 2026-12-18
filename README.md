# Cricket Scorer (Flutter)

Offline cricket scoring app for Android with full match flow, ball-by-ball voice, stats and tournaments.

## Get the APK from GitHub (no setup on your computer)

1. Create a new repository on GitHub.
2. Upload everything in this folder (including the hidden `.github` folder) and commit to `main`.
3. Open the **Actions** tab. The **Build Android APK** workflow starts by itself (or press **Run workflow**).
4. When it finishes (about 5-8 minutes), open the run and download **cricket-scorer-apk** from *Artifacts*.
5. Unzip it and install `app-release.apk` on your phone (allow "install unknown apps").

Tip: push a tag such as `v1.0.0` and the APK is also attached to a GitHub Release.

## Build on your own computer

```
flutter create --platforms=android --project-name cricket_scorer --org com.cricketscorer .
flutter pub get
flutter run                # debug on a connected phone
flutter build apk --release
```

For ball-by-ball voice on Android 11+, add this inside `<manifest>` of `android/app/src/main/AndroidManifest.xml`:

```
<queries><intent><action android:name="android.intent.action.TTS_SERVICE"/></intent></queries>
```

## Features

- Start Match: team A and B (compulsory, saved teams in a dropdown), ground, overs 1-50, today's date, toss winner, bat or bowl
- Opening players page: striker, non-striker, opening bowler (suggestions from saved teams)
- Scoring screen: score card with CRR and target/RRR, batsmen and bowler boxes, "This over" strip, 0 1 2 3 4 6 / Custom / OUT pad, wide, no ball, leg bye, bye and penalty buttons
- Wicket dialog (delivery type, dismissal, catcher/thrower/keeper, run-out details), next batsman dialog (as striker / non-striker)
- Over complete flow with Next Bowler dialog, undo with confirmation, swap strike, end innings
- Innings break, automatic result, applause sound and victory dialog
- Every match is saved when started and after every ball: Resume Match shows ongoing matches, Match History keeps completed ones, with full scorecards
- Add Team (one captain per team and players), Tournaments (league fixtures and points table), Player Stats (batting and bowling details)
- Light/dark toggle on every page, voice announcement of every ball, Settings page

## Latest additions

- Single "Start New Match" button at the top of the home screen
- Full match cards (live and completed) on the home screen
- Team and player names are saved on the device automatically; a dropdown button on the left of every name box lists saved names
- Settings: dark theme, voice on/off and speed, applause sound, vibration, ask-before-undo, match defaults, backup/restore via clipboard, delete all data
- Extras use umpire signals (wide, no ball, leg bye, bye); penalty runs are under the three-dots Custom button
- Large vertical OUT button; wider 4 and 6 buttons; no tick marks on selections

- App icon from your logo (`assets/logo.png`), generated automatically in the GitHub build, and an animated splash screen shorter than 1 second
