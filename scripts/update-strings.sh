#!/bin/bash
# Odświeża Resources/Localizable.xcstrings na podstawie tekstów w kodzie
# i wypisuje teksty, którym brakuje tłumaczenia.
# Użycie: scripts/update-strings.sh
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ -z "${DEVELOPER_DIR:-}" && "$(xcode-select -p)" == *CommandLineTools* \
      && -d /Applications/Xcode.app ]]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi

OUT="$(mktemp -d)"
trap 'rm -rf "$OUT"' EXIT

# Kompilator zapisuje użyte w kodzie teksty do plików .stringsdata.
swift build -c release \
    -Xswiftc -emit-localized-strings \
    -Xswiftc -emit-localized-strings-path -Xswiftc "$OUT"
xcrun xcstringstool sync Resources/Localizable.xcstrings --stringsdata "$OUT"/*.stringsdata

python3 - <<'PY'
import json
catalog = json.load(open("Resources/Localizable.xcstrings"))
languages = ["pl", "en", "es", "fr"]
missing = []
for key, entry in catalog["strings"].items():
    if entry.get("shouldTranslate") is False:
        continue
    if entry.get("extractionState") == "stale":
        missing.append(f"nieużywany: {key!r}")
        continue
    done = entry.get("localizations", {})
    for lang in languages:
        if done.get(lang, {}).get("stringUnit", {}).get("state") != "translated":
            missing.append(f"{lang}: {key!r}")
print("\n".join(missing) if missing else "Wszystkie teksty są przetłumaczone.")
PY
