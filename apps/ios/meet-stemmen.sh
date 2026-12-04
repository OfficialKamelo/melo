#!/bin/sh
# Welke stemmen het toestel heeft en hoe snel ze beginnen (meet-stemmen.swift). Een halve minuut.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library meet-stemmen.swift -o build/toets/meet-stemmen-mac
echo "### Mac"; ./build/toets/meet-stemmen-mac
[ "$1" = mac ] && exit 0
xcrun --sdk iphonesimulator swiftc -O -parse-as-library -target arm64-apple-ios26.0-simulator meet-stemmen.swift -o build/toets/meet-stemmen-sim
echo "### Simulator"; xcrun simctl spawn ${SIM:-booted} "$(pwd)/build/toets/meet-stemmen-sim"
