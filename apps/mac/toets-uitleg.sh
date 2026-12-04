#!/bin/sh
# Toets Uitleg (30 nov 2026): visuele antwoorden bij huiswerk (Uitleg.swift): isLeervraag, lees, leesbaar, instructies.
# Aparte toetsschrijver (docs/testen/TOETS-EERST.md). Alleen Foundation, geen netwerk, zonder venster.
# Compileert Uitleg.swift met het echte Interactief.swift (voor taalNaam) en een stub voor L.
# Ander zaad voor de willekeurige invoer: ZAAD=123 sh toets-uitleg.sh
set -e
cd "$(dirname "$0")"
if [ -f App/Uitleg.swift ]; then U=App/Uitleg.swift; I=App/Interactief.swift; else U=Uitleg.swift; I=Interactief.swift; fi
mkdir -p .toets
WERK=$(mktemp -d "${TMPDIR:-/tmp}/toets-uitleg.XXXXXX")
trap 'rm -rf "$WERK"' EXIT
cat > "$WERK/L.swift" <<'SW'
func L(_ nl: String, _ en: String) -> String { nl }
func L(_ nl: String, _ en: String, _ de: String) -> String { nl }
SW
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-uitleg.swift "$U" "$I" "$WERK/L.swift" -o .toets/toets-uitleg
./.toets/toets-uitleg
