#!/bin/sh
# Toetst het rekenen van Melo (Gedeeld/Rekenen.swift) op deze Mac, zonder simulator.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-rekenen"
swiftc -O -parse-as-library -o "$uit" toets-rekenen.swift Gedeeld/Rekenen.swift Gedeeld/Talen.swift
"$uit" -AppleLanguages "(${TAAL:-nl})"
