# Pilotka: kontekst projektu

Pilotka to natywna aplikacja macOS (SwiftUI) do sterowania telewizorem LG z webOS przez sieć lokalną. Projekt osobisty: jeden telewizor (LG OLED C5, webOS 25, zrootowany), jeden Mac (Apple Silicon). Nie budujemy produktu na wiele modeli ani do App Store.

## Zakres wersji 0.1

- Ikona w pasku menu (MenuBarExtra, styl .window) plus opcjonalne okno (Window, id "remote", nie otwiera się przy starcie).
- Pilot: strzałki, OK, Wstecz, Home, głośność, wyciszenie.
- Pisanie z klawiatury Maca do pola tekstowego w TV, w tym polskie znaki.
- Wklejanie schowka Maca (⌘V i przycisk).
- Celowo poza zakresem v0.1: serwer MCP, touchpad do kursora, lista aplikacji i wejść HDMI, Wake-on-LAN, globalny skrót. Nie dodawaj ich bez prośby.

## Stan

Kod napisany bez dostępu do kompilatora, nigdy nie był budowany. Pierwszy krok: `./build.sh`, naprawa błędów kompilacji, potem test z prawdziwym telewizorem.

## Struktura

- `Package.swift`: SwiftPM, executable target, macOS 15+, tools 5.9 (tryb języka Swift 5).
- `Sources/Pilotka/PilotkaApp.swift`: sceny aplikacji.
- `Sources/Pilotka/WebOSClient.swift`: klient SSAP (@MainActor ObservableObject).
- `Sources/Pilotka/Manifest.swift`: manifest rejestracji skopiowany z biblioteki aiowebostv (Home Assistant). Blok `signed` musi zostać identyczny, bo obejmuje go podpis.
- `Sources/Pilotka/RemoteView.swift`: interfejs i mapowanie klawiszy.
- `Sources/Pilotka/KeyCapture.swift`: NSView przechwytujące klawiaturę, gdy ma fokus.
- `Resources/Info.plist`: LSUIElement, NSLocalNetworkUsageDescription, NSAllowsLocalNetworking.
- `build.sh`: `swift build -c release`, składa `build/Pilotka.app`, podpis ad hoc, `--install` kopiuje do /Applications.

## Protokół (SSAP)

- Główny WebSocket: najpierw `wss://IP:3001` (certyfikat self-signed, akceptowany tylko dla IP telewizora w TrustDelegate), zapasowo `ws://IP:3000`.
- Kolejność: `hello` → `ssap://system/getSystemInfo` → `register` z manifestem. Odpowiedź z `pairingType: PROMPT` oznacza prośbę na ekranie TV; potem przychodzi `registered` z `client-key`. Jeśli TV odrzuci podpisany manifest, druga próba bez podpisu (połączona lista uprawnień).
- Przyciski idą osobnym socketem: adres z `ssap://com.webos.service.networkinput/getPointerInputSocket`, wiadomości tekstowe `type:button\nname:UP\n\n`.
- Tekst: `ssap://com.webos.service.ime/insertText` `{"text": "...", "replace": false}`, Backspace: `deleteCharacters {"count": 1}`, zatwierdzenie: `sendEnterKey`. Działa tylko przy aktywnym polu tekstowym z widoczną klawiaturą ekranową.
- Klucz parowania i IP w UserDefaults (domena `com.kamil.pilotka`).
- Referencja: biblioteka Python `aiowebostv` (`pip install aiowebostv`), ta sama logika połączenia była przetestowana na atrapie TV.

## Testy z telewizorem

1. `./build.sh`, kliknij ikonę w pasku menu, wpisz IP, zaakceptuj prośbę na TV.
2. Otwórz pole wyszukiwania (np. YouTube), wpisz z klawiatury Maca „zażółć gęślą jaźń”.
3. Sprawdź ⌘V, Backspace, ⌘↩, strzałki, Esc, ⌘H, ⌘↑/⌘↓.
4. Uśpij i wybudź Maca: aplikacja powinna połączyć się ponownie przy następnej akcji.

## Zasady

- Interfejs i komunikaty po polsku, nagłówki zdaniowe (wielka litera tylko na początku).
- Nie używaj pauz ani półpauz w tekstach interfejsu i dokumentacji.
- Prostota przed funkcjami: to narzędzie dla jednej osoby.
