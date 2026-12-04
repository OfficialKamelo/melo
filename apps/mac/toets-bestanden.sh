#!/bin/sh
# Bestanden maken op de Mac (8 nov 2026, af-mac): dezelfde toets als melo-ios toets-bestanden.sh, op dezelfde code
# (Bestanden.swift, BestandenPdf.swift, BestandenOffice.swift). Geen model, geen netwerk.
# UIT=<map>: de bestanden blijven daar staan; KIJK=1: ook plaatjes met Quick Look.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-bestanden.swift Bestanden.swift BestandenPdf.swift BestandenOffice.swift \
  Schrijfstijl.swift Gespreksvorm.swift Talen.swift Beeld.swift Rekenen.swift -o .toets/toets-bestanden
if [ -n "$KIJK" ]; then UIT="${UIT:-${TMPDIR:-/tmp}/melo-bestanden-kijk}"; export UIT; fi
MELO_TALEN="$(pwd)/Talen" ./.toets/toets-bestanden -AppleLanguages "(${TAAL:-nl})"
if [ -n "$KIJK" ]; then for f in "$UIT"/*; do case "$f" in *.png) ;; *) qlmanage -t -s 900 -o "$UIT" "$f" >/dev/null 2>&1 ;; esac; done; echo "plaatjes in $UIT"; fi
