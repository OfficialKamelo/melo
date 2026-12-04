#!/bin/sh
# Toetst de regel achter "Melo let voor je op" (App/Voorstellen.swift) op deze Mac, zonder simulator.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-voorstel"
# Alleen de regel (VoorstelRegels) uit Voorstellen.swift: de rest hangt aan de app.
{ echo 'import Foundation'; awk '/^enum VoorstelRegels/,/^}/' App/Voorstellen.swift; } > "$uit-regels.swift"
swiftc -O -parse-as-library -o "$uit" toets-voorstel.swift "$uit-regels.swift"
"$uit"
