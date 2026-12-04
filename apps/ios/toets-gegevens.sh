#!/bin/sh
# Toetst Download je gegevens (Gedeeld/Gegevensexport.swift, gelijk aan de Mac): de bestanden in de zip, namen, Markdown.
set -e
cd "$(dirname "$0")"
uit=$(mktemp -d)/toets-gegevens
swiftc -O -parse-as-library -o "$uit" toets-gegevens.swift Gedeeld/Gegevensexport.swift Gedeeld/Doelen.swift Gedeeld/Geschiedenis.swift Gedeeld/MuseOpslag.swift Gedeeld/Talen.swift
"$uit" -AppleLanguages "(nl)"
