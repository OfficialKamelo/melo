#!/bin/sh
# Gesprekken als een gesprek (14 nov, Gedeeld/Gespreksvorm.swift): klein sociaal vervolg, om een lijst gevraagd, de aanwijzing
# en het nafilter. Op deze Mac, zonder model of netwerk. Een paar seconden.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-gespreksvorm.swift Gedeeld/Gespreksvorm.swift -o build/toets/toets-gespreksvorm
./build/toets/toets-gespreksvorm
