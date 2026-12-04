#!/bin/sh
# Toetst TijdVoorstel (Gedeeld/): vrije tijden voorstellen, verzetten herkennen, de zin voor het concept. Op de Mac, zonder agenda.
set -e
cd "$(dirname "$0")"
export MELO_ZONDER_VENSTER=1
uit="${TMPDIR:-/tmp}/melo-toets-tijdvoorstel"
swiftc -O -parse-as-library -o "$uit" toets-tijdvoorstel.swift Gedeeld/TijdVoorstel.swift Gedeeld/MailRegels.swift Gedeeld/Talen.swift
MELO_TALEN="$(pwd)/Talen" "$uit" -AppleLanguages "(nl)"
