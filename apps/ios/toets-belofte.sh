#!/bin/sh
# Geen belofte die Melo niet nakomt (MeloRegels.zonderBelofte in Gedeeld/MeloGesprek.swift Gedeeld/EerderZoeken.swift Gedeeld/Notitie.swift Gedeeld/Hulplijn.swift, 15 nov 2026).
set -e
cd "$(dirname "$0")"
mkdir -p .toets
L=$(sed -n 's/^swiftc .*toets-lek.swift \(.*\) -o .*/\1/p' toets-lek.sh)
swiftc -Onone -parse-as-library -D TOETS -target arm64-apple-macos26.0 toets-belofte.swift $L -o .toets/toets-belofte
./.toets/toets-belofte
