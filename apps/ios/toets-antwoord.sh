#!/bin/sh
# Toetst het antwoord op een bericht (Gedeeld/Antwoord.swift) met de AI van Apple op deze Mac, zonder simulator.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-antwoord"
swiftc -O -parse-as-library -o "$uit" toets-antwoord.swift Gedeeld/Antwoord.swift Gedeeld/Talen.swift
"$uit"
