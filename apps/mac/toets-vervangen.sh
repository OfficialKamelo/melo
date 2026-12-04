#!/bin/sh
# Toetst Over jou dat verouderde feiten vervangt (14 nov, Vervangen.swift): regels, vector-drempel, verval. Zonder model.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-vervangen.swift Vervangen.swift Talen.swift -o .toets/toets-vervangen
./.toets/toets-vervangen
