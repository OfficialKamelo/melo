#!/bin/sh
# Toetst de rechten per koppeling (Gedeeld/Poort.swift, Rechten; gelijk aan de Mac): uit = nee, ook met een tik.
set -e
cd "$(dirname "$0")"
uit=$(mktemp -d)/toets-rechten
swiftc -O -parse-as-library -o "$uit" toets-rechten.swift Gedeeld/JouwRegels.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Oplichting.swift Gedeeld/Herkomst.swift Gedeeld/Startpoort.swift Gedeeld/Talen.swift
"$uit" -AppleLanguages "(nl)"
