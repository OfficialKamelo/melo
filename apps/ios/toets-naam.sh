#!/bin/sh
# Toetst de eigen naam (Gedeeld/Kennismaken.swift, gelijk aan de Mac).
set -e
cd "$(dirname "$0")"
uit=$(mktemp -d)/toets-naam
swiftc -O -parse-as-library -o "$uit" toets-naam.swift Gedeeld/Kennismaken.swift Gedeeld/Feed.swift Gedeeld/NaAankoopRegels.swift Gedeeld/MuseOpslag.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Oplichting.swift Gedeeld/Herkomst.swift Gedeeld/Startpoort.swift Gedeeld/JouwRegels.swift Gedeeld/Talen.swift
"$uit" -AppleLanguages "(nl)"
