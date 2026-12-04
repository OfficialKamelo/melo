#!/bin/sh
# Een kort antwoord op een vraag van de app ("noem de plaats" → "in amsterdam") wordt weer een hele vraag (13 nov,
# Gedeeld/OpenVraag.swift Gedeeld/Gespreksvorm.swift, toets-openvraag.swift). Op deze Mac, zonder model, netwerk of simulator. Een paar seconden.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-openvraag.swift Gedeeld/OpenVraag.swift Gedeeld/Gespreksvorm.swift -o build/toets/toets-openvraag
./build/toets/toets-openvraag
