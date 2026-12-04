#!/bin/sh
# Toetst welke berichten Melo uit een chatvenster haalt (Meelezen.swift, kamelo.eu-versie), met een nagemaakt venster.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -D MELO_DIRECT -target arm64-apple-macos26.0 toets-meelezen.swift Talen.swift Meelezen.swift Antwoord.swift -o .toets/toets-meelezen 2>&1 | grep -E "error" || true
./.toets/toets-meelezen -AppleLanguages "(${TAAL:-nl})"
