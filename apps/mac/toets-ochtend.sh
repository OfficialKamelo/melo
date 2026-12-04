#!/bin/sh
# Toetst de regels van Je ochtend op de Mac (18 nov 2026): Ochtend.swift (gelijk aan melo-ios Gedeeld/Ochtend.swift), zonder
# netwerk, agenda of echte instellingen. Een paar seconden.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-ochtend.swift Ochtend.swift Talen.swift -o .toets/toets-ochtend
./.toets/toets-ochtend -AppleLanguages "(nl)"
