#!/bin/sh
# Toetst Betaaldag (Gedeeld/Betaaldag.swift): datum en bedrag op de agendakaart uit een rekening of brief. Op de Mac, zonder
# model, simulator of agenda. Duurt een paar seconden.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-betaaldag"
swiftc -O -parse-as-library -o "$uit" toets-betaaldag.swift Gedeeld/Betaaldag.swift Gedeeld/BronZin.swift Gedeeld/Betalen.swift Gedeeld/Talen.swift
MELO_TALEN="$(pwd)/Talen" "$uit" -AppleLanguages "(nl)"
