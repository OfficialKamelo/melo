#!/bin/sh
# Toetst Schrijfstijl.zonderHuisartsblok op deze Mac, zonder simulator (10 nov).
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-huisartsblok"
swiftc -O -parse-as-library -o "$uit" toets-huisartsblok.swift Gedeeld/Schrijfstijl.swift Gedeeld/Gespreksvorm.swift Gedeeld/Talen.swift Gedeeld/Rekenen.swift Gedeeld/Beeld.swift
"$uit" -AppleLanguages "(${TAAL:-nl})"
