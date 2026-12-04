#!/bin/sh
# Schrijft een opname uit op deze Mac met Gedeeld/Opname.swift (de iPhone-simulator heeft de spraakmodellen van Apple niet).
#   sh toets-opname.sh <opname.m4a> [nl_NL]
set -e
cd "$(dirname "$0")"
# Opname.swift gebruikt sinds het nieuwe ontwerp ook iPhone-schermcode (meeschalend): bouwen en draaien in de simulator.
mkdir -p build/toets
xcrun --sdk iphonesimulator swiftc -O -parse-as-library -target arm64-apple-ios26.0-simulator \
  toets-opname.swift Gedeeld/Beweging.swift Gedeeld/Opname.swift Gedeeld/Talen.swift Gedeeld/KaartTaal.swift Gedeeld/Rekenen.swift Gedeeld/Tekstgrootte.swift -o build/toets/toets-opname
SIMCTL_CHILD_MELO_TALEN="$(pwd)/Talen" xcrun simctl spawn ${SIM:-booted} "$(pwd)/build/toets/toets-opname" "$@"
