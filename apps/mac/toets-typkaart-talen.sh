#!/bin/bash
# Toetst de typkaart in 15 talen: afspraakzinnen A01–A08 uit harnas/toets20/talen door Vormen.herken, zonder model en zonder
# agenda (16 nov 2026). Bronnen uit project.yml (zoals harnas/bouw-toets20.sh). Een paar talen: TALEN="fr ja" sh toets-typkaart-talen.sh
set -o pipefail
cd "$(dirname "$0")" || exit 1
mkdir -p .toets
BRONNEN=$(ruby -ryaml -e 'y=YAML.load_file("project.yml"); puts y["targets"]["Melo"]["sources"].map{|e| e.is_a?(Hash) ? e["path"] : e}.select{|p| p.to_s.end_with?(".swift") && File.exist?(p) && !["KluisLijnTinfoil.swift", "DenkplekApp.swift", "DenkplekScherm.swift"].include?(p)}.join(" ")')
xcrun swiftc -Onone -j 10 -parse-as-library -enable-bare-slash-regex -D MELO_ZONDER_PLAATJES -D VOORBEELD -target arm64-apple-macos26.0 \
  toets-typkaart-talen.swift $BRONNEN -o .toets/toets-typkaart-talen 2>&1 | grep -E "error:"
[ "${PIPESTATUS[0]}" = 0 ] || exit 1
MELO_ZONDER_VENSTER=1 MELO_TALEN="$(pwd)/Talen" ./.toets/toets-typkaart-talen -AppleLanguages "(${TAAL:-nl})"
