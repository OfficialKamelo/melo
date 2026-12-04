#!/bin/sh
# Toetst de geschiedenis en de statusregel (Gedeeld/Geschiedenis.swift, Gedeeld/MuseOpslag.swift). Zonder model of scherm.
set -e
cd "$(dirname "$0")"
uit=$(mktemp -d)/toets-wachtopjou
swiftc -O -parse-as-library -o "$uit" toets-wachtopjou.swift Gedeeld/Geschiedenis.swift Gedeeld/MuseOpslag.swift Gedeeld/Talen.swift
"$uit" -AppleLanguages "(nl)"
