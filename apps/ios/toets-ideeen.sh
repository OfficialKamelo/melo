#!/bin/sh
# Toetst Ideeën (Gedeeld/Ideeen.swift, gelijk aan de Mac): de lijst, Wat zit erin, "Klaar." alleen als de taak bestaat.
set -e
cd "$(dirname "$0")"
uit=$(mktemp -d)/toets-ideeen
swiftc -O -parse-as-library -o "$uit" toets-ideeen.swift Gedeeld/Ideeen.swift Gedeeld/MuseOpslag.swift Gedeeld/Talen.swift
"$uit" -AppleLanguages "(nl)"
