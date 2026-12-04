#!/bin/sh
# Toetst meteen (Plannen.swift, Meteen): buiten de app zonder kaart, in de app en met een brief wel; lange blokken botsen niet; "terug". Zonder model, verandert je agenda niet.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -D TOETS -O -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-meteen.swift $(sh toets-lijst.sh RemoteControl.swift Voorstellen.swift Keurder.swift Herkomst.swift) -o .toets/toets-meteen
MELO_TALEN="$(pwd)/Talen" ./.toets/toets-meteen ${TAAL:+-AppleLanguages "($TAAL)"}
