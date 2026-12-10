# Sprawozdanie z laboratorium  
## AI Motion Analyzer — Unoszenie ramion (kąty barków)

**Przedmiot:** Programowanie urządzeń mobilnych  
**Temat:** Lokalna analiza ruchu człowieka (Edge AI) z użyciem Flutter / Dart / Google ML Kit  
**Zadanie indywidualne:** Grupa 3 — Unoszenie ramion (kąty barków)  
**Data:** grudzień 2026  
**Autor:** *[uzupełnij: Imię i nazwisko, nr albumu]*

---

## 1. Cel laboratorium

Celem było opracowanie aplikacji mobilnej wykorzystującej lokalny model AI do analizy ruchu człowieka w czasie rzeczywistym. Aplikacja przetwarza obraz z kamery, estymuje pozycję ciała (punkty charakterystyczne), rysuje szkielet na podglądzie oraz oblicza parametry geometryczne ruchu. Wszystkie obliczenia odbywają się na urządzeniu (Edge AI), bez zewnętrznego serwera.

W zadaniu indywidualnym skupiono się na **unoszeniu ramion** — monitorowaniu kątów w stawach barkowych.

---

## 2. Opis rozwiązania

Aplikacja **AI Motion Analyzer**:

1. pobiera strumień obrazu z kamery,
2. konwertuje klatkę do `InputImage` (format, rotacja),
3. uruchamia **Google ML Kit Pose Detection** (do 33 punktów ciała),
4. oblicza kąty wybranych stawów,
5. nakłada grafikę 2D (`CustomPainter`) na `CameraPreview`: punkty, linie szkieletu, łuki i etykiety kątów.

Dla trybu **Unoszenie ramion** analizowane są kąty:

| Staw | Punkty A–B–C |
|------|----------------|
| Lewy bark | łokieć L – bark L – biodro L |
| Prawy bark | łokieć P – bark P – biodro P |

---

## 3. Wymagania funkcjonalne — realizacja

| Funkcjonalność | Priorytet | Status |
|----------------|-----------|--------|
| Podgląd obrazu z kamery | Obowiązkowe | Zrealizowano |
| Detekcja pozycji ciała | Obowiązkowe | Zrealizowano |
| Wyświetlanie punktów charakterystycznych | Obowiązkowe | Zrealizowano |
| Rysowanie szkieletu | Obowiązkowe | Zrealizowano |
| Obliczanie kąta wybranego stawu | Obowiązkowe | Zrealizowano (barki) |
| Wyświetlanie kąta na obrazie | Obowiązkowe | Zrealizowano |
| Zmiana koloru szkieletu zależnie od kąta | Obowiązkowe | Zrealizowano |
| Automatyczne zliczanie powtórzeń | Dodatkowe | Zrealizowano |
| Wykres kąta w czasie | Dodatkowe | Zrealizowano (`fl_chart`) |
| Pomiar FPS i czasu inferencji | Dodatkowe | Zrealizowano |
| Eksport CSV | Dodatkowe | Nie zrealizowano |

Interfejs: status detekcji, etykiety kątów, przyciski **START / STOP / RESET**, wybór trybu ćwiczenia.

---

## 4. Architektura

```
Kamera
  → przygotowanie InputImage (format NV21/BGRA, rotacja sensora)
  → ML Kit Pose Detection
  → analiza współrzędnych i kątów (dart:math)
  → CustomPainter (punkty, szkielet, łuki, etykiety)
  → warstwa Stack nad CameraPreview
```

### Główne pliki

| Plik | Rola |
|------|------|
| `lib/screens/analyzer_screen.dart` | UI, kamera, strumień, START/STOP/RESET |
| `lib/utils/input_image_converter.dart` | Konwersja `CameraImage` → `InputImage` |
| `lib/pose/angle_calculator.dart` | Wzór kąta, kolory, stawy |
| `lib/pose/pose_painter.dart` | `CustomPainter` — grafika 2D |
| `lib/pose/rep_counter.dart` | Licznik powtórzeń |

### Biblioteki

- `camera` — podgląd i strumień klatek  
- `google_mlkit_pose_detection` / `google_mlkit_commons` — estymacja pozycji  
- `permission_handler` — uprawnienie do kamery  
- `fl_chart` — wykres kąta w czasie  
- `CustomPainter` / `Canvas` — `drawCircle`, `drawLine`, `drawArc`, tekst  

---

## 5. Obliczanie kąta stawu

Zgodnie z instrukcją, dla stawu B (tu: bark) i punktów A, C:

\[
\theta = \arccos\left(\frac{\overrightarrow{BA}\cdot\overrightarrow{BC}}{|\overrightarrow{BA}|\,|\overrightarrow{BC}|}\right)\cdot\frac{180}{\pi}
\]

Punkty o niskiej wiarygodności (`likelihood < 0,5`) oraz wektory zerowe są odrzucane. Kolor szkieletu zależy od wartości kąta (czerwony → pomarańczowy → zielony → niebieski).

---

## 6. Zadanie indywidualne: unoszenie ramion

W trybie **Unoszenie ramion** aplikacja na bieżąco pokazuje kąty lewego i prawego barku. Uniesienie ramienia zwiększa kąt bark–tułów; na wykresie widać przebieg średniego kąta w czasie. Licznik powtórzeń reaguje na przejście kąta przez progi „dół / góra”.

Poniżej zrzuty ekranu z działającej aplikacji (emulator Android + kamera laptopa).

### Rys. 1 — Detekcja pozycji, start unoszenia

Status: wykryto pose, dwa kąty barków. Inferencja lokalna (Edge AI).

![Rys. 1 — start unoszenia](img/01_unoszenie_start.jpg)

### Rys. 2 — Asymetria kątów (jedno ramię wyżej)

Widoczna różnica L/P bark — aplikacja niezależnie liczy obie strony.

![Rys. 2 — asymetria](img/02_unoszenie_asymetria.jpg)

### Rys. 3 — Oba ramiona uniesione, kąty zbliżone

Szkielet i etykiety kątów nałożone na podgląd kamery; aktywny tryb „Unoszenie ramion”.

![Rys. 3 — symetria](img/03_unoszenie_symetria.jpg)

### Rys. 4 — Wysoki kąt prawego barku (~82°)

Kolor szkieletu i etykiety reagują na bieżący kąt; HUD pokazuje FPS oraz czas inferencji.

![Rys. 4 — wysoki kąt](img/04_unoszenie_wysoki_kat.jpg)

---

## 7. Testy i obserwacje

- Testowano na emulatorze Android (API 37) z kamerą laptopa (`webcam0`).
- Detekcja działa w czasie rzeczywistym; typowy czas inferencji w testach: ok. **20–90 ms**, FPS rzędu **~12–15**.
- Warstwa szkieletu wymaga poprawnego mapowania współrzędnych ML Kit → canvas (uwzględnienie rotacji sensora i lustra kamery przedniej).

---

## 8. Wnioski

1. Integracja gotowego modelu Pose Detection z Flutterem umożliwia lokalną analizę ruchu bez chmury.  
2. `CustomPainter` wystarcza do czytelnej wizualizacji punktów, szkieletu i kątów.  
3. Dla zadania **unoszenie ramion** kąty barków (łokieć–bark–biodro) dobrze oddają zakres ruchu ramion.  
4. Pomiary FPS i czasu inferencji potwierdzają charakter Edge AI — obliczenia na urządzeniu końcowym.  

---

## 9. Literatura / źródła

1. Instrukcja laboratoryjna *AI Motion Analyzer* (Programowanie urządzeń mobilnych).  
2. Dokumentacja Flutter: https://docs.flutter.dev/  
3. Google ML Kit Pose Detection: https://developers.google.com/ml-kit/vision/pose-detection  

---

*Załączniki: folder `sprawozdanie/img/` — cztery zrzuty ekranu z trybu „Unoszenie ramion”.*
