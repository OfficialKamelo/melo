#!/bin/sh
# Toetst een bericht aan iemand (BerichtAan.swift): sh toets-bericht.sh, of sh toets-bericht.sh model voor de AI van Apple.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -enable-bare-slash-regex -D TOETS -target arm64-apple-macos26.0 toets-bericht.swift $(sh toets-lijst.sh) -o .toets/toets-bericht
MELO_TALEN="$(pwd)/Talen" ./.toets/toets-bericht "$@" ${TAAL:+-AppleLanguages "($TAAL)"}
