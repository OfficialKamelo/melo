#!/bin/sh
# Toetst App/Nieuws.swift (herkennen, rubriek, onderwerp, RSS lezen, kiezen, antwoord). Op de Mac, zonder simulator en
# zonder model. Met -live haalt hij ook echt de NOS-feeds op. Een paar seconden.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library -D MELO_ZOEKEN toets-nieuws.swift App/Nieuws.swift harnas/waarnemer-toets.swift -o build/toets/toets-nieuws
./build/toets/toets-nieuws "$@"
