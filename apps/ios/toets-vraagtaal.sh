#!/bin/sh
# Toetst MeloTaal.van: de taal van een vraag in alle 15 talen (Gedeeld/Talen.swift of Talen.swift op de Mac).
set -e
cd "$(dirname "$0")"
mkdir -p .toets
T=Gedeeld/Talen.swift; [ -f "$T" ] || T=Talen.swift
swiftc -O -parse-as-library toets-vraagtaal.swift "$T" -o .toets/toets-vraagtaal
./.toets/toets-vraagtaal -AppleLanguages "(${TAAL:-nl})"
