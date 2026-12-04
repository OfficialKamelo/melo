#!/bin/sh
# Toetst Probleem melden (Melden.swift): wat er weggaat, het voorbeeld, het meldingsnummer. Verstuurt niets.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-melden.swift Melden.swift -o .toets/toets-melden
./.toets/toets-melden
