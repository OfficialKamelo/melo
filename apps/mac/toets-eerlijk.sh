#!/bin/sh
# Toets Eerlijk (30 nov 2026): wat Melo over zichzelf zegt klopt voor Melo Cloud (Chat.kluisOverMelo in Melo.swift, AltijdKluis.swift),
# (vraagtBenchmark/vraagtWeb: toets-kluisvragen.sh). Aparte toetsschrijver (docs/testen/TOETS-EERST.md). Zonder netwerk.
# Bouwt de echte Chat mee via toets-lijst.sh; Denkplek.swift (modelNaam) komt erbij; TaakModel als stub als Taakmotor.swift niet in de lijst staat.
#   sh toets-eerlijk.sh        nl en en
set -e
cd "$(dirname "$0")"
mkdir -p .toets
# TaakModel staat in Taakmotor.swift; staat die niet in de lijst, dan alleen het type (zoals toets-altijdkluis en toets-denkplek).
STUB=""
if ! grep -qxE 'Taakmotor.swift|TaakModel.swift' toets-lijst.txt; then
  WERK=$(mktemp -d "${TMPDIR:-/tmp}/toets-eerlijk.XXXXXX"); trap 'rm -rf "$WERK"' EXIT
  echo 'typealias TaakModel = @Sendable (_ instructies: String, _ bericht: String) async -> String' > "$WERK/TaakModel.swift"; STUB="$WERK/TaakModel.swift"
fi
swiftc -O -parse-as-library -enable-bare-slash-regex -D TOETS -target arm64-apple-macos26.0 toets-eerlijk.swift $(sh toets-lijst.sh Denkplek.swift DenkplekMelder.swift EigenServer.swift MeloStappen.swift Streepjes.swift $STUB) -o .toets/toets-eerlijk
fout=0
for t in ${@:-nl en}; do
  echo; ./.toets/toets-eerlijk -AppleLanguages "($t)" || fout=1
done
exit $fout
