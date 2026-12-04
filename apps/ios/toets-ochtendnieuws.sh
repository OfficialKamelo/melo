#!/bin/sh
# Je nieuws elke ochtend (29 nov 2026, Gedeeld/Ochtendnieuws.swift): kiezen op het toestel, onderwerpen, ophaalmoment.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-ochtendnieuws.swift Gedeeld/Ochtendnieuws.swift Gedeeld/Talen.swift -o build/toets/toets-ochtendnieuws
./build/toets/toets-ochtendnieuws -AppleLanguages "(nl)"
