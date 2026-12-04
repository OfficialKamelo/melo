#!/bin/sh
# Toetst Gedeeld/Stappen.swift (tijd, tellen, omschrijvingen) en Gedeeld/GoedkeuringRegels.swift (welke acties een kaart
# vragen) op deze Mac, zonder simulator en zonder model.   sh toets-stappen.sh   TAAL=en sh toets-stappen.sh
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-stappen"
swiftc -O -parse-as-library -o "$uit" toets-stappen.swift Gedeeld/Beweging.swift Gedeeld/Stappen.swift Gedeeld/GoedkeuringRegels.swift Gedeeld/Talen.swift
"$uit" -AppleLanguages "(${TAAL:-nl})"
