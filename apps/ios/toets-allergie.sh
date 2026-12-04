#!/bin/sh
# Toetst de allergieregels (Gedeeld/Allergie.swift) op deze Mac, zonder simulator: herkennen, bewaren, recepten nakijken.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-allergie"
swiftc -O -parse-as-library -o "$uit" toets-allergie.swift Gedeeld/Allergie.swift Gedeeld/Talen.swift
"$uit" -AppleLanguages "(${TAAL:-nl})"
