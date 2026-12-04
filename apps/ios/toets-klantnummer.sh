#!/bin/sh
# Toetst Klantnummers en Jarig (Gedeeld/Klantnummer.swift). Op de Mac, zonder model of mail.
set -e
cd "$(dirname "$0")"
export MELO_ZONDER_VENSTER=1
uit="${TMPDIR:-/tmp}/melo-toets-klantnummer"
swiftc -O -parse-as-library -o "$uit" toets-klantnummer.swift Gedeeld/Klantnummer.swift Gedeeld/Abonnement.swift Gedeeld/Betalen.swift Gedeeld/BronZin.swift Gedeeld/Talen.swift
MELO_TALEN="$(pwd)/Talen" "$uit" -AppleLanguages "(nl)"
