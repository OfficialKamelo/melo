#!/bin/sh
# Toetst opzeggen (Gedeeld/Opzeggen.swift, gelijk aan de Mac): voorstellen, nooit-lijst, Apple, de kaart, de opzegpagina.
set -e
cd "$(dirname "$0")"
uit=$(mktemp -d)/toets-opzeggen
swiftc -O -parse-as-library -o "$uit" toets-opzeggen.swift Gedeeld/Opzeggen.swift Gedeeld/Abonnement.swift Gedeeld/Mandje.swift Gedeeld/BronZin.swift Gedeeld/Betalen.swift Gedeeld/Talen.swift
"$uit" -AppleLanguages "(nl)"
