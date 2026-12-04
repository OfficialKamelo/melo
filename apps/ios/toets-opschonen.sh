#!/bin/sh
# Toetst het netjes maken van gedicteerde tekst (Gedeeld/Opschonen.swift): vaste regels, nakijken, en Nederlandse
# voorbeelden door Apple's model op deze Mac (Apple Intelligence aan).
#   sh toets-opschonen.sh
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library toets-opschonen.swift Gedeeld/Opschonen.swift -o build/toets/toets-opschonen
./build/toets/toets-opschonen
