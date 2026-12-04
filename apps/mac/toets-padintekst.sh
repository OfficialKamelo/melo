#!/bin/sh
# Toetst PadInTekst.swift: een gesleepte of geplakte schermafbeelding (pad in het invoerveld) wordt een bijlage.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-padintekst"
swiftc -O -parse-as-library -o "$uit" toets-padintekst.swift PadInTekst.swift
"$uit"
