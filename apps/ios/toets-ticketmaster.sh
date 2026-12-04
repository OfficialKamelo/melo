#!/bin/sh
# Ticketmaster (17 nov 2026): zoekvraag en antwoord lezen. Zonder netwerk, een paar seconden.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-ticketmaster.swift Gedeeld/Ticketmaster.swift Gedeeld/Talen.swift -o build/toets/toets-ticketmaster
./build/toets/toets-ticketmaster -AppleLanguages "(nl)"
