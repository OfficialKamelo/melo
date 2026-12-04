#!/bin/sh
# Toetst Feed en Ochtendkrant (Gedeeld/Feed.swift, gelijk aan de Mac) met Gedeeld/NaAankoopRegels.swift.
set -e
cd "$(dirname "$0")"
uit=$(mktemp -d)/toets-feed
swiftc -O -parse-as-library -o "$uit" toets-feed.swift Gedeeld/Feed.swift Gedeeld/NaAankoopRegels.swift Gedeeld/MuseOpslag.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Oplichting.swift Gedeeld/Herkomst.swift Gedeeld/Startpoort.swift Gedeeld/JouwRegels.swift Gedeeld/Talen.swift
"$uit" -AppleLanguages "(nl)"
