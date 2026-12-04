#!/bin/sh
# Toetst het lezen van afbeeldingen (Gedeeld/Beeld.swift) met Vision op deze Mac, zonder simulator.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-beeld"
swiftc -parse-as-library -o "$uit" toets-beeld.swift Gedeeld/Beeld.swift Gedeeld/Rekenen.swift Gedeeld/Talen.swift
"$uit" -AppleLanguages "(${TAAL:-nl})"
