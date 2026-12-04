#!/bin/sh
# Toets voor Gedeeld/ModelRij.swift (15 nov 2026): achtergrondwerk alleen als de GPU vrij is, nooit blijven wachten.
cd "$(dirname "$0")" && mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-modelrij.swift Gedeeld/ModelRij.swift -o .toets/toets-modelrij && ./.toets/toets-modelrij
