#!/bin/sh
# Toetst het overnemen uit ChatGPT, Claude of Gemini (App/Overnemen.swift) op deze Mac. Duurt een paar seconden.
#   sh toets-overnemen.sh
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library toets-overnemen.swift App/Overnemen.swift -o build/toets/overnemen
./build/toets/overnemen
