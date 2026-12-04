#!/bin/sh
# Toets voor Gedeeld/Herinstallatie.swift (15 nov 2026): geen koppelingen wissen vóór de eerste ontgrendeling.
cd "$(dirname "$0")" && mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-herinstallatie.swift Gedeeld/Herinstallatie.swift -o .toets/toets-herinstallatie && ./.toets/toets-herinstallatie
