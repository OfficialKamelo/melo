#!/bin/sh
# Toets GeheugenGroepen (1 dec 2026): de regels van het nieuwe Geheugen (GeheugenGroepen.swift): van, bronRegel, zoek, netGeleerd, telling.
# Aparte toetsschrijver (docs/testen/TOETS-EERST.md). Alleen Foundation, geen netwerk, zonder venster.
# Compileert GeheugenGroepen.swift met een stub voor Bron (uit OverJouBron.swift, dat ook Geheugen nodig heeft) en voor L.
# Ander zaad voor de willekeurige invoer: ZAAD=123 sh toets-geheugengroepen.sh
set -e
cd "$(dirname "$0")"
if [ -f App/GeheugenGroepen.swift ]; then G=App/GeheugenGroepen.swift; else G=GeheugenGroepen.swift; fi
mkdir -p .toets
WERK=$(mktemp -d "${TMPDIR:-/tmp}/toets-geheugengroepen.XXXXXX")
trap 'rm -rf "$WERK"' EXIT
cat > "$WERK/L.swift" <<'SW'
func L(_ nl: String, _ en: String) -> String { nl }
func L(_ nl: String, _ en: String, _ de: String) -> String { nl }
enum Bron: String, Codable, Sendable, CaseIterable { case gesprek, zelf, overnemen }
SW
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-geheugengroepen.swift "$G" "$WERK/L.swift" -o .toets/toets-geheugengroepen
./.toets/toets-geheugengroepen
