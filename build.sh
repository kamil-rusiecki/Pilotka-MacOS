#!/bin/bash
# Buduje "Pilotka.app" w folderze build/ i (opcjonalnie) kopiuje do /Applications.
# Użycie: ./build.sh            buduje i uruchamia
#         ./build.sh --install  buduje, kopiuje do /Applications i uruchamia
set -euo pipefail
cd "$(dirname "$0")"

if ! command -v swift >/dev/null; then
    echo "Brak kompilatora Swift. Zainstaluj Xcode z App Store."
    exit 1
fi

# SwiftUI w nowych SDK wymaga wtyczki SwiftUIMacros (np. dla @State), której
# nie ma w Command Line Tools. Jeśli jest Xcode, używamy jego narzędzi.
if [[ -z "${DEVELOPER_DIR:-}" && "$(xcode-select -p)" == *CommandLineTools* \
      && -d /Applications/Xcode.app ]]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi

echo "Kompiluję..."
swift build -c release

APP="build/Pilotka.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$(swift build -c release --show-bin-path)/Pilotka" "$APP/Contents/MacOS/Pilotka"
cp Resources/Info.plist "$APP/Contents/Info.plist"

# Tłumaczenia: katalogi .xcstrings kompilujemy do Contents/Resources/<język>.lproj.
mkdir -p "$APP/Contents/Resources"
for catalog in Resources/*.xcstrings; do
    xcrun xcstringstool compile "$catalog" --output-directory "$APP/Contents/Resources"
done

# Podpis ad hoc: wystarczy do uruchamiania na własnym Macu.
codesign --force --sign - "$APP"

# Zamykamy działającą wersję, inaczej "open" tylko ją aktywuje zamiast uruchomić nową.
pkill -x Pilotka 2>/dev/null && sleep 0.5 || true

if [[ "${1:-}" == "--install" ]]; then
    rm -rf "/Applications/Pilotka.app"
    cp -R "$APP" /Applications/
    APP="/Applications/Pilotka.app"
    echo "Zainstalowano w /Applications."
fi

open "$APP"
echo "Gotowe. Ikona Pilotki pojawiła się w pasku menu."
