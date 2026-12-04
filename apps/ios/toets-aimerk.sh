#!/bin/sh
# Toetst App/AIMerk.swift op deze Mac (15 nov): AI-plaatjes dragen het IPTC-merk trainedAlgorithmicMedia. Een paar seconden.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library toets-aimerk.swift App/AIMerk.swift -o build/toets/toets-aimerk
build/toets/toets-aimerk
