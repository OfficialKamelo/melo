#!/bin/sh
# Toetst winkelen en live meekijken (Muse stap 11): vergelijken, in je mandje na je ja, nooit naar de kassa, Stop taak en
# Neem over. Nep-winkels, geen venster, geen internet. ~20 s.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-winkelen.swift Webregels.swift Webzandbak.swift Webklusjes.swift Kluis.swift Sleutelkast.swift KluisInvullen.swift Poort.swift Uitgang.swift Oplichting.swift Herkomst.swift Startpoort.swift JouwRegels.swift -o .toets/toets-winkelen
./.toets/toets-winkelen
