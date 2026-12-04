#!/bin/sh
# Toetst het rekenen van Melo (Rekenen.swift) op deze Mac, zonder simulator.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-rekenen"
swiftc -O -parse-as-library -o "$uit" toets-rekenen.swift Talen.swift Rekenen.swift
"$uit" -AppleLanguages "(${TAAL:-nl})"
