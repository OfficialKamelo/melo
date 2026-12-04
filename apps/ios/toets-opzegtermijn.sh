#!/bin/sh
# Opzegdatum in code (Gedeeld/Termijnen.swift), niet door het model; en het gesprek geeft het mee (15 nov 2026).
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-opzegtermijn.swift Gedeeld/Termijnen.swift -o .toets/toets-opzegtermijn
./.toets/toets-opzegtermijn
