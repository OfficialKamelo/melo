#!/bin/sh
# Toetst de betaalgegevens uit een rekening (Gedeeld/Betalen.swift) op deze Mac, zonder simulator. Duurt een paar seconden.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-betalen"
swiftc -O -parse-as-library -o "$uit" toets-betalen.swift Gedeeld/Betalen.swift Gedeeld/Talen.swift
"$uit"
