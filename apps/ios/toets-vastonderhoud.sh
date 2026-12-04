#!/bin/sh
# Toetst VastOnderhoud (Gedeeld/): herhalingen als "CV-ketel elk jaar in oktober" en de volgende datum. Op de Mac, zonder model.
set -e
cd "$(dirname "$0")"
export MELO_ZONDER_VENSTER=1
uit="${TMPDIR:-/tmp}/melo-toets-vastonderhoud"
swiftc -O -parse-as-library -o "$uit" toets-vastonderhoud.swift Gedeeld/VastOnderhoud.swift
"$uit"
