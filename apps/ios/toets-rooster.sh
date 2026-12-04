#!/bin/sh
# Toets Rooster (30 nov 2026): schoolrooster via de agenda-link (Rooster.swift): link(in:), webcal, bron, isVraag, zonderLink,
# bericht/uitBericht en duizenden willekeurige teksten. Aparte toetsschrijver (docs/testen/TOETS-EERST.md).
# Alleen Foundation, geen netwerk, zonder venster. Compileert Rooster.swift met een stub voor L.
# Ander zaad voor de willekeurige invoer: ZAAD=123 sh toets-rooster.sh
set -e
cd "$(dirname "$0")"
if [ -f App/Rooster.swift ]; then R=App/Rooster.swift; else R=Rooster.swift; fi
mkdir -p .toets
WERK=$(mktemp -d "${TMPDIR:-/tmp}/toets-rooster.XXXXXX")
trap 'rm -rf "$WERK"' EXIT
cat > "$WERK/L.swift" <<'SW'
func L(_ nl: String, _ en: String) -> String { nl }
func L(_ nl: String, _ en: String, _ de: String) -> String { nl }
SW
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-rooster.swift "$R" "$WERK/L.swift" -o .toets/toets-rooster
./.toets/toets-rooster
