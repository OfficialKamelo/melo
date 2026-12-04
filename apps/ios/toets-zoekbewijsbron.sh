#!/bin/sh
# Toets waar het zoekbewijs vandaan kwam (WhatsApp of elders) en de bewaarde proefreden (2 dec 2026, toets-zoekbewijsbron.swift).
# Aparte toetsschrijver (docs/testen/TOETS-EERST.md). Zelfde script op de Mac en de iPhone. -D TOETS: zonder StoreKit.
# Geen sleutelhanger (woordenboek), eigen UserDefaults-suite, geen netwerk. Zaad in de uitslag; opnieuw met WILLEKEUR_ZAAD=<zaad>.
set -e
cd "$(dirname "$0")"
if [ -f App/Zoekbewijs.swift ]; then Z=App/Zoekbewijs.swift; else Z=Zoekbewijs.swift; fi
mkdir -p .toets
swiftc -O -D TOETS -parse-as-library -target arm64-apple-macos26.0 toets-zoekbewijsbron.swift Willekeur.swift "$Z" -o .toets/toets-zoekbewijsbron
./.toets/toets-zoekbewijsbron
