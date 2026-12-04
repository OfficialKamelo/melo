#!/bin/sh
# Toetst de vorm van een uitnodigingscode (Gedeeld/Uitnodigen.swift, achter -D MELO_UITNODIGEN). Verstuurt niets.
set -e
cd "$(dirname "$0")"
uit=$(mktemp -d)/toets-uitnodigen
swiftc -O -parse-as-library -D MELO_UITNODIGEN -o "$uit" toets-uitnodigen.swift Gedeeld/Uitnodigen.swift Gedeeld/Talen.swift
"$uit" -AppleLanguages "(nl)"
