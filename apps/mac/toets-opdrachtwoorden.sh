#!/bin/sh
# Toetst Opdrachtwoord (Talen.swift): terug, verslag, ja en nee in alle 15 talen, en of de vertaalde zinnen het werkende
# woord noemen. Zonder model en zonder venster, een paar seconden.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
T=Gedeeld/Talen.swift; [ -f "$T" ] || T=Talen.swift
swiftc -O -parse-as-library toets-opdrachtwoorden.swift "$T" -o .toets/toets-opdrachtwoorden
MELO_ZONDER_VENSTER=1 MELO_TALEN="$(pwd)/Talen" ./.toets/toets-opdrachtwoorden
