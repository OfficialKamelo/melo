#!/bin/sh
# Toetst wat een artefact wordt (Gedeeld/Artefacten.swift) op deze Mac, zonder simulator.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-artefacten"
swiftc -O -parse-as-library -o "$uit" toets-artefacten.swift Gedeeld/Artefacten.swift Gedeeld/Talen.swift Gedeeld/Rekenen.swift
"$uit" -AppleLanguages "(${TAAL:-nl})"
