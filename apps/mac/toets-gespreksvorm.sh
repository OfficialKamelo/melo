#!/bin/sh
# Gesprekken als een gesprek (14 nov, Gespreksvorm.swift; zelfde bestand als Gedeeld/Gespreksvorm.swift op de iPhone).
# Zonder model of netwerk. Een paar seconden.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-gespreksvorm.swift Gespreksvorm.swift -o .toets/toets-gespreksvorm
./.toets/toets-gespreksvorm
