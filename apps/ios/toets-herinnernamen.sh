#!/bin/sh
# Namen van herinneringen in Je dag (23 nov). sh toets-herinnernamen.sh
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-herinnernamen.swift Gedeeld/Vlucht.swift Gedeeld/Ochtend.swift Gedeeld/ProactiefRegels.swift Gedeeld/TreinRit.swift Gedeeld/Talen.swift -o build/toets/toets-herinnernamen
./build/toets/toets-herinnernamen
