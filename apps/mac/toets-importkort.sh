#!/bin/sh
# Toets ImportKort (1 dec 2026): een export uit een andere AI kort samengevat (ImportKort.swift): systeem, vraag, lees, kort.
# Aparte toetsschrijver (docs/testen/TOETS-EERST.md). Alleen Foundation, geen netwerk, zonder venster.
# Ander zaad voor de willekeurige invoer: ZAAD=123 sh toets-importkort.sh
set -e
cd "$(dirname "$0")"
if [ -f App/ImportKort.swift ]; then K=App/ImportKort.swift; else K=ImportKort.swift; fi
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-importkort.swift "$K" -o .toets/toets-importkort
./.toets/toets-importkort
