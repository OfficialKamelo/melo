#!/bin/sh
# Toetst Over jou samenvoegen (Samenvoegen.swift): groepen en de controle van de samengevoegde zin. Zonder model.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-samenvoegen.swift App/Vervangen.swift App/Ophalen.swift App/Samenvoegen.swift Gedeeld/Talen.swift -o build/toets/toets-samenvoegen
build/toets/toets-samenvoegen
