#!/bin/sh
# Toetst wat Melo hardop zegt (Voorlezen.swift): opmaak, emoji, links, bronnen, lijsten, tabellen, afkortingen. Zonder stem.
#   sh toets-voorlezen.sh
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library toets-voorlezen.swift Voorlezen.swift -o build/toets/toets-voorlezen
./build/toets/toets-voorlezen
