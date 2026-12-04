#!/bin/sh
# Toetst "dicteer overal" zonder de app: de toetslogica (DicteerToets.swift) en het netjes maken (Opschonen.swift, met Apple's
# model als Apple Intelligence aan staat). ~10 s. Het echte vasthouden en plakken: zie de stappen die de toets afdrukt.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-dicteren.swift DicteerToets.swift MeloNaam.swift Opschonen.swift \
  -o .toets/toets-dicteren 2> .toets/dicteren-bouw.log || { grep -E "error" .toets/dicteren-bouw.log; exit 1; }
./.toets/toets-dicteren "$@"
