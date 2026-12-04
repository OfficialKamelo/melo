#!/bin/sh
# Toetst Media (Media.swift): plaatjes uit de map, nieuwste eerst, vrije naam bij bewaren. In een tijdelijke map.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-media.swift Media.swift -o .toets/toets-media
./.toets/toets-media
