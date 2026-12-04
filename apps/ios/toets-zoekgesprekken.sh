#!/bin/sh
# Toetst zoeken in gesprekken (Gedeeld/GesprekZoeken.swift, gelijk aan de Mac): lege vraag, geen treffer, accenten, stukje.
set -e
cd "$(dirname "$0")"
uit=$(mktemp -d)/toets-zoekgesprekken
swiftc -O -parse-as-library -o "$uit" toets-zoekgesprekken.swift Gedeeld/GesprekZoeken.swift
"$uit"
