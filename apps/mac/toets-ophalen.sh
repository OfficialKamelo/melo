#!/bin/sh
# Toetst Over jou dat feiten ophaalt (Ophalen.swift): BM25, RRF, verval. Zonder model.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-ophalen.swift Vervangen.swift Ophalen.swift Samenvoegen.swift Talen.swift -o .toets/toets-ophalen
./.toets/toets-ophalen
