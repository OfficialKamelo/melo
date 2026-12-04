#!/bin/sh
# reizen op de Mac (8 nov 2026, af-mac): dezelfde toets en hetzelfde bestand als melo-ios (Gedeeld/). Geen netwerk.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-reizen.swift Reizen.swift Talen.swift -o .toets/toets-reizen
MELO_TALEN="$(pwd)/Talen" ./.toets/toets-reizen -AppleLanguages "(nl)"
