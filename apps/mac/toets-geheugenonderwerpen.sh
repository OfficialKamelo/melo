#!/bin/sh
# Toets GeheugenOnderwerpen (1 dec 2026): onderwerpen in een groep van het Geheugen (GeheugenOnderwerpen.swift): maak, belang, top, tal.
# Aparte toetsschrijver (docs/testen/TOETS-EERST.md). Alleen Foundation, geen netwerk, zonder venster.
# Compileert GeheugenOnderwerpen.swift met een stub voor Bron (kopie van de enum uit OverJouBron.swift) en voor L.
# Ander zaad voor de willekeurige invoer: ZAAD=123 sh toets-geheugenonderwerpen.sh
set -e
cd "$(dirname "$0")"
if [ -f App/GeheugenOnderwerpen.swift ]; then G=App/GeheugenOnderwerpen.swift; else G=GeheugenOnderwerpen.swift; fi
mkdir -p .toets
WERK=$(mktemp -d "${TMPDIR:-/tmp}/toets-geheugenonderwerpen.XXXXXX")
trap 'rm -rf "$WERK"' EXIT
cat > "$WERK/L.swift" <<'SW'
func L(_ nl: String, _ en: String) -> String { nl }
func L(_ nl: String, _ en: String, _ de: String) -> String { nl }
enum Bron: String, Codable, Sendable, CaseIterable { case gesprek, zelf, overnemen }
SW
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-geheugenonderwerpen.swift "$G" "$WERK/L.swift" -o .toets/toets-geheugenonderwerpen
./.toets/toets-geheugenonderwerpen
