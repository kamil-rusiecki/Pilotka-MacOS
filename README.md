# Pilotka

Mała aplikacja w pasku menu macOS do sterowania telewizorem LG z webOS przez sieć domową.

Pilotka 0.1:
- pilot: strzałki, OK, Wstecz, Home, głośność, wyciszenie,
- pisanie z klawiatury Maca prosto do pola tekstowego w TV (z polskimi znakami),
- wklejanie schowka Maca,
- panel w pasku menu albo zwykłe okno.

Bez serwera MCP, bez chmury, bez telemetrii. Klucz parowania jest zapisany tylko w ustawieniach aplikacji na Twoim Macu.

## Wymagania

- macOS 15 lub nowszy,
- narzędzia Swift: `xcode-select --install` (wystarczą Command Line Tools, pełne Xcode nie jest potrzebne),
- telewizor i Mac w tej samej sieci; najlepiej ze stałym adresem IP telewizora (rezerwacja DHCP w routerze).

## Budowanie

```bash
cd ~/Documents/GIT/Pilotka-MacOS
chmod +x build.sh
./build.sh            # zbuduj i uruchom z folderu build/
./build.sh --install  # zbuduj, skopiuj do /Applications i uruchom
```

Przy pierwszym połączeniu macOS zapyta o dostęp do sieci lokalnej: zezwól.

## Pierwsze uruchomienie

1. Kliknij ikonę telewizora w pasku menu.
2. Wpisz IP telewizora i kliknij „Połącz i sparuj”.
3. Zaakceptuj prośbę o połączenie na ekranie TV (masz na to 90 sekund).

## Skróty w polu klawiatury

| Klawisz | Działanie |
|---|---|
| strzałki | nawigacja |
| Enter | OK |
| Esc | Wstecz |
| Backspace | usuń znak w polu tekstowym |
| ⌘H | Home |
| ⌘V | wklej schowek Maca |
| ⌘↩ | zatwierdź tekst (Enter klawiatury ekranowej) |
| ⌘↑ / ⌘↓ | głośność |
| zwykłe znaki | wpisywane do pola tekstowego w TV |

Pisanie działa tylko wtedy, gdy w telewizorze jest aktywne pole tekstowe i widać klawiaturę ekranową.

## Gdy coś nie działa

- **„Telewizor nie odpowiedział”**: sprawdź, czy TV jest włączony i czy IP się nie zmieniło.
- **Brak prośby o parowanie na TV**: w ustawieniach telewizora włącz sterowanie z aplikacji mobilnych (opcja zwykle nazywa się „LG Connect Apps” albo jest w sekcji urządzeń zewnętrznych/połączeń mobilnych).
- **Zapomnij parowanie**: kliknij zębatkę i sparuj ponownie, albo w Terminalu: `defaults delete com.kamil.pilotka`.
