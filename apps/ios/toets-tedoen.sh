#!/bin/sh
# Toetst TeDoen (Jij moet nog) en WachtOpAntwoord (Nog geen antwoord) in Gedeeld/. Op de Mac, zonder model of mail.
set -e
cd "$(dirname "$0")"
export MELO_ZONDER_VENSTER=1
uit="${TMPDIR:-/tmp}/melo-toets-tedoen"
swiftc -O -parse-as-library -o "$uit" toets-tedoen.swift Gedeeld/TeDoen.swift Gedeeld/WachtOpAntwoord.swift Gedeeld/MailRegels.swift Gedeeld/BronZin.swift Gedeeld/Talen.swift
MELO_TALEN="$(pwd)/Talen" "$uit" -AppleLanguages "(nl)"
