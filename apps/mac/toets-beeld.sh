#!/bin/sh
# Toetst het lezen van afbeeldingen (Beeld.swift) met Vision op deze Mac, zonder simulator.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-beeld"
swiftc -parse-as-library -o "$uit" toets-beeld.swift Talen.swift Beeld.swift Rekenen.swift
"$uit" -AppleLanguages "(${TAAL:-nl})"
