#!/bin/sh
# Toetst Over jou samenvoegen (Samenvoegen.swift): groepen en de controle van de samengevoegde zin. Zonder model.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-samenvoegen.swift Vervangen.swift Ophalen.swift Samenvoegen.swift Talen.swift -o .toets/toets-samenvoegen
.toets/toets-samenvoegen
