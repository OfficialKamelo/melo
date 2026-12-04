#!/bin/sh
# Toets GezinLeeftijd (30 nov 2026): leeftijd, 29 februari, ouderMag, achttien() en 200 willekeurige geboortedatums.
# Aparte toetsschrijver (docs/testen/TOETS-EERST.md). Alleen Foundation, geen netwerk, zonder venster.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-gezinleeftijd.swift GezinLeeftijd.swift -o .toets/toets-gezinleeftijd
TZ=Europe/Amsterdam ./.toets/toets-gezinleeftijd -AppleLanguages "(nl)" -AppleLocale nl_NL
