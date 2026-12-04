#!/bin/sh
# Toetst welke meldingen Time Sensitive zijn (Dringend.swift) op deze Mac, zonder simulator. Duurt een paar seconden.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-dringend"
swiftc -O -parse-as-library -o "$uit" toets-dringend.swift Dringend.swift Betalen.swift Talen.swift
"$uit"
