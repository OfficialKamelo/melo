#!/bin/sh
# Toetst wat een artefact wordt (Artefacten.swift) op deze Mac, zonder simulator.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-artefacten"
swiftc -O -parse-as-library -o "$uit" toets-artefacten.swift Artefacten.swift Talen.swift Rekenen.swift
"$uit" -AppleLanguages "(${TAAL:-nl})"
