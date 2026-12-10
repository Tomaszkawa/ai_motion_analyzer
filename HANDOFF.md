# HANDOFF — AI Motion Analyzer

**Updated:** 2026-12-02 15:24 · Sesja zakończona na dziś

## Goal

Aplikacja lab Flutter (Edge AI): kamera → ML Kit Pose Detection → szkielet + kąty stawów + START/STOP/RESET, opcjonalnie powtórzenia/FPS/wykres. Spec: `C:\Users\admin\Documents\AI_Motion_Analyzer_Laboratorium.pdf`.

## Status

- Branch: `main` · commit `6b84415` (initial) · lokalne repo OK
- Sprawozdanie: `sprawozdanie/` (MD + HTML + 4 screeny unoszenia ramion)
- Online remote (Cursor Origin / GitHub CLI): **niedostępne na tym Windowsie** (Origin nie wspiera native Win; brak `gh` i WSL)
- Emulator: `Medium_Phone_API_37.0` + webcam0

## Done so far

- Flutter SDK **3.50.1** w `C:\src\flutter` (PATH użytkownika + `ANDROID_HOME` / `JAVA_HOME`)
- Projekt: `C:\Users\admin\Documents\ai_motion_analyzer` (Android + iOS)
- Pakiety: `camera`, `google_mlkit_pose_detection`, `google_mlkit_commons`, `permission_handler`, `fl_chart`, `material_ui`
- Funkcje: podgląd kamery, pose, punkty+szkielet (`CustomPainter`), kąty, kolor od kąta, START/STOP/RESET, reps, FPS, wykres, tryby (przysiady/pompki/unoszenie ramion)
- Android: `compileSdk = 37`, `minSdk = 26`, CAMERA w manifeście; iOS: `NSCameraUsageDescription`
- Emulator: kamera laptopa jako `webcam0` (`-camera-back/front webcam0`)
- `flutter analyze lib` — bez issues (po fixie rotacji)

## In progress

- Brak aktywnej implementacji. Sesja handoff.

## Next steps

1. Potwierdzić wyrównanie szkieletu na emulatorze (START); jeśli dalej źle — sprawdzić `sensorOrientation` / front mirror w `lib/pose/pose_painter.dart`.
2. Pierwszy commit gita (użytkownik musi poprosić).
3. Opcjonalnie: eksport CSV (wymóg dodatkowy z PDF).
4. Zrzuty ekranu do sprawozdania lab (bez nich ocena automatycznie 3).

## How to verify / run

```powershell
$env:Path = "C:\src\flutter\bin;$env:LOCALAPPDATA\Android\Sdk\platform-tools;$env:LOCALAPPDATA\Android\Sdk\emulator;$env:Path"
$env:JAVA_HOME = "C:\Program Files\Android\Android Studio\jbr"
$env:ANDROID_HOME = "$env:LOCALAPPDATA\Android\Sdk"

flutter emulators --launch Medium_Phone_API_37.0
# poczekaj aż `flutter devices` pokaże emulator-5554
cd C:\Users\admin\Documents\ai_motion_analyzer
flutter run -d emulator-5554
```

Hot reload w terminalu `flutter run`: `r` / hot restart: `R`.

## Decisions and why

- `material_ui` zamiast `flutter/material.dart` — Flutter 3.50 deprecation.
- `compileSdk = 37` — wymóg `permission_handler_android`.
- Mapowanie landmarków jak w oficjalnym przykładzie ML Kit (skala wg rotacji, **bez** ręcznej zamiany X/Y).
- Telefon fizyczny pominięty — zablokowany tryb deweloperski; używany emulator + webcam.

## Dead ends

- Uszkodzony NDK `28.2.13676358` (`invalid stored block lengths`) — usunięty i przeinstalowany przez `sdkmanager`.
- Stare cmdline-tools (XML v3 vs v4) — zaktualizowane do nowszego ZIP (`commandlinetools-win-13114758`).
- `sdkmanager "platforms;android-37"` fails name; folder istnieje jako `platforms\android-37.0` — `compileSdk = 37` i tak działa przy buildzie.

## Open questions for the human

- Czy szkielet po fixie jest już poprawnie nałożony?
- Która grupa lab (1–10 z PDF) ma być w sprawozdaniu? (obecnie 3 tryby: kolana/łokcie/barki)

## Do not touch

- `C:\src\flutter` (SDK)
- `C:\Users\admin\AppData\Local\Android\Sdk` poza koniecznymi pakietami
- Nie force-push / nie amend bez prośby; nie commit bez prośby

## Key files

```
lib/main.dart
lib/screens/analyzer_screen.dart
lib/pose/pose_painter.dart          # transformacja canvas ↔ ML Kit
lib/pose/angle_calculator.dart
lib/pose/rep_counter.dart
lib/utils/input_image_converter.dart
android/app/build.gradle.kts        # compileSdk 37, minSdk 26
android/app/src/main/AndroidManifest.xml
```
