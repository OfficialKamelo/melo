#!/bin/sh
# Toetst BronZin (Gedeeld/BronZin.swift): de zin uit de brief naast de kaart bevat altijd de gekozen waarde. Op de Mac, zonder model.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-bronzin"
swiftc -O -parse-as-library -o "$uit" toets-bronzin.swift Gedeeld/BronZin.swift Gedeeld/Betalen.swift Gedeeld/Talen.swift
MELO_TALEN="$(pwd)/Talen" "$uit" -AppleLanguages "(${TAAL:-nl})"
