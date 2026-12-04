#!/bin/sh
# Toetst de pagina Agent (Agent.swift, Taakjournaal.recent): activiteit op tijd, toestanden in gewone taal, sleutels zonder waarden.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -D TOETS -parse-as-library -target arm64-apple-macos26.0 toets-agent.swift Agent.swift Taakjournaal.swift Taakvoorstel.swift Mandje.swift Reizen.swift Talen.swift Poort.swift Uitgang.swift Oplichting.swift Herkomst.swift Startpoort.swift JouwRegels.swift -o .toets/toets-agent
./.toets/toets-agent -AppleLanguages "(nl)"
