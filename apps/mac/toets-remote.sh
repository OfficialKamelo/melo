#!/bin/sh
# Toetst de regels van Remote control (RemoteControl.swift): opdracht → voorstel, ja/nee, verslag. Zonder model, schrijft niets in je agenda.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -D TOETS -O -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-remote.swift $(sh toets-lijst.sh RemoteControl.swift Voorstellen.swift Keurder.swift Herkomst.swift) -o .toets/toets-remote
MELO_TALEN="$(pwd)/Talen" ./.toets/toets-remote ${TAAL:+-AppleLanguages "($TAAL)"}
