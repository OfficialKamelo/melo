#!/bin/sh
# Toetst de typregels van het Melo-toetsenbord (Toetsenbord/TypRegels.swift) op deze Mac. Duurt een paar seconden.
#   sh toets-toetsenbord.sh
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library toets-toetsenbord.swift Toetsenbord/TypRegels.swift -o build/toets/toetsenbord
./build/toets/toetsenbord
