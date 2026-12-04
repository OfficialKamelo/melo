#!/bin/sh
# Toetst Gedeeld/Kaarten.swift (verdelen, nooit een verzonnen getal, eerlijk tot op de cent, grafiek, punten). Op de Mac,
# zonder simulator en zonder model. Een paar seconden.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library toets-kaarten.swift Gedeeld/Kaarten.swift Gedeeld/Vondsten.swift Gedeeld/SoepelLezen.swift -o build/toets/toets-kaarten
./build/toets/toets-kaarten
