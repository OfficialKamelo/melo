#!/bin/sh
# Toetst het vangnet van Melo voor Mac (Chat.crisis in MailTerug.swift Melo.swift SnelAntwoord.swift EerderZoeken.swift) tegen vangnet.json, de kopie van
# kamelo-prive/tools/vangnet.json die tools/vangnet.mjs hier neerzet. Een paar seconden, zonder de app te bouwen.
#   sh toets-vangnet.sh
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-vangnet.swift -o .toets/toets-vangnet
./.toets/toets-vangnet
