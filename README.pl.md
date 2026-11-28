# Pilotka

[English](README.md)

Mała aplikacja w pasku menu macOS do sterowania telewizorem LG z webOS przez sieć domową.

- Pilot: strzałki, OK, Wstecz, Home, głośność, wyciszenie.
- Pisanie z klawiatury Maca prosto do pola tekstowego w TV, z polskimi znakami.
- Wklejanie schowka Maca (⌘V albo przycisk).
- Panel w pasku menu albo zwykłe okno.
- Interfejs po polsku, angielsku, hiszpańsku i francusku (zgodnie z językiem macOS).

Bez chmury, bez telemetrii, bez kont. Aplikacja łączy się tylko z Twoim telewizorem w sieci lokalnej. Klucz parowania jest zapisany w ustawieniach aplikacji na Twoim Macu.

Pilotka to projekt osobisty, testowany na LG OLED C5 (webOS 25). Inne telewizory z webOS obsługujące protokół SSAP (ten sam, którego używa aplikacja LG ThinQ i Home Assistant) najpewniej też zadziałają, ale nie były testowane.

## Wymagania

- macOS 15 lub nowszy.
- Xcode (pełna aplikacja, same Command Line Tools nie wystarczą: makra SwiftUI i kompilator katalogów tekstów są tylko w Xcode).
- Telewizor i Mac w tej samej sieci. Najlepiej ze stałym adresem IP telewizora (rezerwacja DHCP w routerze).

## Budowanie

```bash
git clone https://github.com/kamil-rusiecki/Pilotka-MacOS.git
cd Pilotka-MacOS
./build.sh            # zbuduj i uruchom z folderu build/
./build.sh --install  # zbuduj, skopiuj do /Applications i uruchom
```

Aplikacja ma podpis ad hoc, co wystarcza do uruchamiania na Macu, na którym ją zbudowano. Przy pierwszym połączeniu macOS zapyta o dostęp do sieci lokalnej: zezwól.

## Pierwsze uruchomienie

1. Kliknij ikonę śmigła w pasku menu.
2. Wpisz IP telewizora i kliknij „Połącz i sparuj”.
3. Zaakceptuj prośbę o połączenie na ekranie TV (masz na to 90 sekund).

## Skróty klawiszowe

Działają, gdy pole klawiatury w panelu jest aktywne.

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
- **Brak prośby o parowanie na TV**: w ustawieniach telewizora włącz sterowanie z aplikacji mobilnych (opcja zwykle nazywa się „LG Connect Apps” albo jest w sekcji urządzeń zewnętrznych lub połączeń mobilnych).
- **Zapomnij parowanie**: kliknij zębatkę i sparuj ponownie, albo w Terminalu: `defaults delete com.kamil.pilotka`.

## Tłumaczenia

Teksty są w katalogach String Catalog w `Resources/`: `Localizable.xcstrings` dla interfejsu i `InfoPlist.xcstrings` dla komunikatów systemowych. Językiem źródłowym jest polski, angielski jest zapasowy dla języków, których aplikacja nie obsługuje.

Jak dodać język:

1. Otwórz `Resources/Localizable.xcstrings` i `Resources/InfoPlist.xcstrings` w Xcode i dodaj język (albo edytuj JSON ręcznie).
2. Dopisz kod języka do listy `languages` w `scripts/update-strings.sh` i do `CFBundleLocalizations` w `Resources/Info.plist`.
3. Uruchom `scripts/update-strings.sh`. Skrypt zsynchronizuje katalog z tekstami w kodzie i wypisze to, czego jeszcze brakuje.

## Jak to działa

Pilotka używa protokołu SSAP firmy LG przez WebSocket (`wss://TV:3001`, zapasowo `ws://TV:3000`). Przyciski pilota idą osobnym gniazdem wejścia, tekst przez usługę IME telewizora. Telewizor ma certyfikat self-signed, który aplikacja akceptuje tylko dla wpisanego adresu IP.

## Podziękowania

Manifest rejestracji klienta (`Sources/Pilotka/Manifest.swift`) pochodzi z biblioteki [aiowebostv](https://github.com/home-assistant-libs/aiowebostv) (licencja Apache 2.0), na której opiera się integracja LG webOS w Home Assistant.

LG i webOS są znakami towarowymi LG Electronics. Projekt nie jest powiązany z LG ani przez nie wspierany.

## Licencja

[MIT](LICENSE)
