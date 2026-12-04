#!/bin/sh
# Toetst Feed en Ochtendkrant (Feed.swift): mail naar items, volgorde, instructie per editie, wanneer de krant komt, de tekst.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-feed.swift Feed.swift MuseOpslag.swift -o .toets/toets-feed
./.toets/toets-feed
