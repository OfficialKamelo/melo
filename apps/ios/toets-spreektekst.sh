#!/bin/sh
# Toetst de tekst die Supertonic krijgt (Gedeeld/Spreektekst.swift): getallen, bedragen, datums, tijden en codes in woorden.
#   sh toets-spreektekst.sh            de toets
#   sh toets-spreektekst.sh -json f    zet de zinnen uit f om (voor de meting met Whisper)
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library toets-spreektekst.swift Gedeeld/Spreektekst.swift -o build/toets/toets-spreektekst
./build/toets/toets-spreektekst "$@"
