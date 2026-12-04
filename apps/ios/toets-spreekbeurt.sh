#!/bin/sh
# Toetst de beurtlogica van het spraakgesprek (Gedeeld/Spreekbeurt.swift) op deze Mac: luisteren, denken, spreken,
# onderbreken, time-outs, fouten en de kaart; scherm uit (doorgaan of stoppen met een zin), "stop" zeggen en rateLimited; en welke stem Melo kiest (Gedeeld/Stem.swift). Zonder microfoon, model of simulator. Een paar seconden.
#   sh toets-spreekbeurt.sh
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library toets-spreekbeurt.swift Gedeeld/Spreekbeurt.swift Gedeeld/Stem.swift Gedeeld/Voorlezen.swift Gedeeld/Talen.swift Gedeeld/Modelgrens.swift -o build/toets/toets-spreekbeurt
./build/toets/toets-spreekbeurt
