#!/bin/sh
# Toets van Antwoordlinks.swift (28 nov 2026): links in een besmet gesprek en plaatjes van internet. Zonder venster of netwerk.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
nice -n 15 swiftc -Onone -parse-as-library -target arm64-apple-macos26.0 toets-antwoordlinks.swift Antwoordlinks.swift -o .toets/toets-antwoordlinks
MELO_ZONDER_VENSTER=1 ./.toets/toets-antwoordlinks
