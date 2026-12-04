#!/bin/sh
# Reserveren op de site van het restaurant (17 nov 2026): bewijs lezen, domeinen. Op deze Mac, een paar seconden.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-reserveersite.swift Gedeeld/Reserveersite.swift Gedeeld/Zenchef.swift Gedeeld/Talen.swift -o build/toets/toets-reserveersite
./build/toets/toets-reserveersite
node toets-reserveersite.mjs
