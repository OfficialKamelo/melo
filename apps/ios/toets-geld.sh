#!/bin/sh
# Toetst Gedeeld/Geld.swift (csv en CAMT.053 lezen, categorieën, vaste lasten, duurder, dubbel, tot je salaris). Op de Mac,
# zonder simulator en zonder model. Een paar seconden.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library toets-geld.swift Gedeeld/Geld.swift Gedeeld/Budget.swift Gedeeld/Talen.swift -o build/toets/toets-geld 2>&1 | grep -E "error" || true
./build/toets/toets-geld
