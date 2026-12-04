#!/bin/sh
# Toetst DuckDuckGo.swift (zelf zoeken vanaf de Mac, zonder relay). Met -live ook echt zoeken (netwerk).
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-duckduckgo.swift DuckDuckGo.swift -o .toets/toets-duckduckgo
./.toets/toets-duckduckgo "$@"
