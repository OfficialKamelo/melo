#!/bin/sh
# Toetst facturen ordenen (Facturen.swift) op deze Mac, met de echte AI van Apple, in een tijdelijke map. ~30 s.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-facturen.swift Facturen.swift -o .toets/toets-facturen 2>&1 | grep -E "error" || true
./.toets/toets-facturen
