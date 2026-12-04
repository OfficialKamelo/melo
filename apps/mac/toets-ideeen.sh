#!/bin/sh
# Toetst Ideeën (Ideeen.swift): de lijst, Wat zit erin, de zin na Doe maar (alleen als de taak bestaat), Meer zoals dit en Niet voor mij.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-ideeen.swift Ideeen.swift MuseOpslag.swift -o .toets/toets-ideeen
./.toets/toets-ideeen
