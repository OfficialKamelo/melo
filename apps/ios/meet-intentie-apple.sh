#!/bin/sh
# Meting stap 4: Apple FM kiest de weg voor de scenariozinnen (geen uitvoering). Zonder venster.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 meet-intentie-apple.swift -o .toets/meet-intentie-apple
./.toets/meet-intentie-apple "$@"
