# AI Motion Analyzer

Aplikacja laboratoryjna (Flutter / Dart / Google ML Kit) do lokalnej analizy ruchu człowieka — **Edge AI**.

**Zadanie indywidualne:** Unoszenie ramion (kąty barków).

## Funkcje

- podgląd kamery + Pose Detection
- szkielet i punkty (`CustomPainter`)
- kąty stawów, kolor zależny od kąta
- START / STOP / RESET
- powtórzenia, FPS, czas inferencji, wykres kąta

## Uruchomienie

```bash
flutter pub get
flutter emulators --launch Medium_Phone_API_37.0
flutter run
```

## Sprawozdanie

Folder [`sprawozdanie/`](sprawozdanie/) — dokument Markdown/HTML + zrzuty ekranu.
Otwórz `Sprawozdanie_AI_Motion_Analyzer.html` w przeglądarce i zapisz jako PDF.
