#!/bin/sh
# Toets Kluisvragen (30 nov 2026): AltijdKluis.vraagtBenchmark en vraagtWeb, op de Mac en de iPhone met dezelfde toets.
# Aparte toetsschrijver (docs/testen/TOETS-EERST.md). Knipt de twee echte functies uit AltijdKluis.swift (alleen Foundation).
set -e
cd "$(dirname "$0")"
if [ -f App/AltijdKluis.swift ]; then A=App/AltijdKluis.swift; else A=AltijdKluis.swift; fi
mkdir -p .toets
WERK=$(mktemp -d "${TMPDIR:-/tmp}/toets-kluisvragen.XXXXXX")
trap 'rm -rf "$WERK"' EXIT
{ echo "import Foundation"; echo "enum AltijdKluis {"
  awk '/static func vraagtBenchmark\(/{b=1} /static var fout: String/{b=0} b{print}' "$A"
  echo "}"; } > "$WERK/Kluisvragen.swift"
grep -q 'func vraagtWeb' "$WERK/Kluisvragen.swift" || { echo "✗ vraagtBenchmark/vraagtWeb niet gevonden in $A"; exit 1; }
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-kluisvragen.swift "$WERK/Kluisvragen.swift" -o .toets/toets-kluisvragen
./.toets/toets-kluisvragen
