#!/bin/sh
# Toetst Doelen (Gedeeld/Doelen.swift, gelijk aan de Mac): herkennen, gelijk doel eerst, plan, check-in, reeks, bewaren.
set -e
cd "$(dirname "$0")"
uit=$(mktemp -d)/toets-doelen
swiftc -O -parse-as-library -o "$uit" toets-doelen.swift Gedeeld/Doelen.swift Gedeeld/MuseOpslag.swift Gedeeld/Talen.swift
"$uit" -AppleLanguages "(nl)"
