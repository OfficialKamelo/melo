#!/bin/sh
# Toets: de zorgcheck snel op lange tekst, met precies dezelfde uitkomst als de oude firstMatch (2 dec 2026; toets-zorgsnel.swift).
# Snelvangnet (Invoerrust.swift) en Chat.crisis / Chat.needsCare (Melo.swift), tegen vangnet.json. -O, zonder venster, netwerk
# of model. Een paar minuten (de oude functie is zelf traag). WILLEKEUR_ZAAD=<zaad> herhaalt. Exit ≠ 0 bij een fout of als hij niet bouwt.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -D TOETS -O -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 \
  toets-zorgsnel.swift $(sh toets-lijst.sh Invoerrust.swift Willekeur.swift) -o .toets/toets-zorgsnel
TZ=Europe/Amsterdam MELO_ZONDER_VENSTER=1 MELO_TALEN="$(pwd)/Talen" ./.toets/toets-zorgsnel -AppleLanguages "(nl)"
