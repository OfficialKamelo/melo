#!/bin/sh
# Toetst het herkennen van de koppelingen (Koppelingen.swift, Spraak.swift MeloNaam.swift Stem.swift Voorlezen.swift). Leest niets uit je Contacten, Foto's of Muziek.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-koppelingen.swift Talen.swift Koppelingen.swift AppleMuziek.swift Rit.swift Herkomst.swift Beweging.swift Spraak.swift Spreektekst.swift Supertonic.swift Stembron.swift MeloNaam.swift Stem.swift Voorlezen.swift -o .toets/toets-koppelingen
./.toets/toets-koppelingen -AppleLanguages "(${TAAL:-nl})"
