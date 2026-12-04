#!/bin/sh
# Toets GeheugenRegels (1 dec 2026): niet onthouden, tijdgebonden feiten (einde, isVoorbij) en "Klopt dit nog?" (vragen).
# Aparte toetsschrijver (docs/testen/TOETS-EERST.md). Alleen Foundation, geen netwerk, zonder venster.
# Ander zaad voor de willekeurige invoer: ZAAD=123 sh toets-geheugenregels.sh
set -e
cd "$(dirname "$0")"
if [ -f App/GeheugenRegels.swift ]; then G=App/GeheugenRegels.swift; else G=GeheugenRegels.swift; fi
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-geheugenregels.swift "$G" -o .toets/toets-geheugenregels
./.toets/toets-geheugenregels
