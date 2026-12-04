#!/bin/sh
# Toetst welke meldingen Time Sensitive zijn (Gedeeld/Dringend.swift) op deze Mac, zonder simulator. Duurt een paar seconden.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-dringend"
swiftc -O -parse-as-library -o "$uit" toets-dringend.swift Gedeeld/Dringend.swift Gedeeld/Betalen.swift Gedeeld/Talen.swift
"$uit"
