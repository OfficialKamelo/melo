#!/bin/sh
# Toetst Probleem melden (Gedeeld/Melden.swift, gelijk aan de Mac): wat er weggaat, het voorbeeld, het nummer. Verstuurt niets.
set -e
cd "$(dirname "$0")"
uit=$(mktemp -d)/toets-melden
swiftc -O -parse-as-library -o "$uit" toets-melden.swift Gedeeld/Melden.swift Gedeeld/Talen.swift
"$uit" -AppleLanguages "(nl)"
