#!/bin/sh
# Toets Sleutel herstel (2 dec 2026). Aparte toetsschrijver (docs/testen/TOETS-EERST.md).
# Aanleiding: een swiftc-toets die Geheugen.swift meebouwde, zette vandaag de echte gegevens in
# ~/Library/Application Support/Melo apart. Deze toets controleert:
#   1. een losse swiftc-binary gebruikt een tijdelijke map (melo-toets-<pid>) en een sleutel in het geheugen;
#   2. Kluis.standaardMap / zonderSleutelhanger ("Melo-zonderSleutel");
#   3. Sleutel.magNieuweSleutel, Kluis.heeftGegevens, Sleutel.geenToegang + melding;
#   4. Kluis.herstelApart: apart gezette bestanden die met de sleutel van nu opengaan, komen terug (nooit iets gewist);
#   5. Sleutel.haal met een sleutel in de (geheugen-)Sleutelkast herstelt die bestanden, zonder nieuwe sleutel (apart proces).
#
# VEILIG: bouwt NIET met toets-lijst.sh. Alleen enum Kluis (zonder wis), extension Kluis, JSONWaarde, Los, KluisLijst,
# enum Sleutel en extension Sleutel worden met awk uit Geheugen.swift geknipt, met Sleutelkast.swift (in een toets: alles in
# het geheugen, nooit de echte sleutelhanger). De binary draait met een eigen CFFIXED_USER_HOME en HOME, en stopt meteen
# als Kluis.map niet in een tijdelijke map begint. Vóór en na de run wordt de lijst (namen, grootte, mtime) van
# ~/Library/Application Support/Melo vergeleken, alleen met ls; verschilt die, dan is de toets rood.
#
# Draaien: sh toets-sleutelherstel.sh            (WILLEKEUR_ZAAD=<zaad> en WILLEKEUR_AANTAL=<n> werken)
# Alleen typecheck (voert niets uit):  ALLEEN_TYPECHECK=1 GEHEUGEN=<pad naar Geheugen.swift> sh toets-sleutelherstel.sh
set -e
cd "$(dirname "$0")"
ECHT="$HOME/Library/Application Support/Melo"
GEHEUGEN="${GEHEUGEN:-Geheugen.swift}"
mkdir -p .toets
T=$(mktemp -d "${TMPDIR:-/tmp}/toets-sleutelherstel.XXXXXX")
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/thuis"
{
  echo 'import Foundation'; echo 'import CryptoKit'; echo 'import Security'
  echo 'nonisolated(unsafe) var toetsTaal = "nl"'
  echo 'func L(_ nl: String, _ en: String) -> String { toetsTaal == "en" ? en : nl }'
  echo 'func L(_ nl: String, _ en: String, _ de: String) -> String { toetsTaal == "en" ? en : toetsTaal == "de" ? de : nl }'
  echo 'enum Plannen { static let welkomProef = false }'
  echo 'struct Profiel: Codable, Equatable {}'
  echo 'enum Zoekbewijs { static let heeft = false; nonisolated(unsafe) static var waarde: String? = nil }'
  # Zonder wis(): die raakt de rest van de app (gesprekken, mappen, Pro-bewijs).
  awk '/^enum Kluis[ {]/{p=1} p && /static func wis\(\)/{w=1} p && !w{print} w && /^  }$/{w=0} p && /^}$/{exit}' "$GEHEUGEN"
  awk '/^extension (Kluis|Sleutel)[ {:]/{p=1} p{print} p && /^}$/{p=0}' "$GEHEUGEN"
  awk '/^indirect enum JSONWaarde/{p=1} p{print} p && /^}$/{exit}' "$GEHEUGEN"
  awk '/^(private )?struct Los</{p=1} p{print} p && /^}$/{exit}' "$GEHEUGEN"
  awk '/^struct KluisLijst</{p=1} p{print} p && /^}$/{exit}' "$GEHEUGEN"
  awk '/^enum Sleutel[ {]/{p=1} p{print} p && /^}$/{exit}' "$GEHEUGEN"
} > "$T/Kluis.swift"
grep -q '^enum Kluis' "$T/Kluis.swift" && grep -q '^enum Sleutel' "$T/Kluis.swift" && grep -q '^struct KluisLijst' "$T/Kluis.swift" \
  || { echo "✗ enum Kluis, enum Sleutel of KluisLijst niet gevonden in $GEHEUGEN"; exit 1; }
# Geen -D TOETS: Kluis.losseToets moet ook zonder vlag waar zijn in een losse swiftc-binary.
BRONNEN="toets-sleutelherstel.swift Willekeur.swift Sleutelkast.swift $T/Kluis.swift"
if [ -n "$ALLEEN_TYPECHECK" ]; then
  swiftc -typecheck -parse-as-library -target arm64-apple-macos26.0 $BRONNEN
  exit $?
fi
swiftc -O -parse-as-library -target arm64-apple-macos26.0 $BRONNEN -o .toets/toets-sleutelherstel

stand() { ls -laTR "$ECHT" 2>&1 || true; }
VOOR=$(stand)
uitslag=0
CFFIXED_USER_HOME="$T/thuis" HOME="$T/thuis" ./.toets/toets-sleutelherstel || uitslag=1
echo "--- apart proces: Sleutel.haal herstelt ---"
CFFIXED_USER_HOME="$T/thuis" HOME="$T/thuis" ./.toets/toets-sleutelherstel haal || uitslag=1
NA=$(stand)
if [ "$VOOR" != "$NA" ]; then
  echo "✗ ~/Library/Application Support/Melo is tijdens de toets veranderd (lijst, grootte of mtime)"
  uitslag=1
else
  echo "✓ ~/Library/Application Support/Melo onveranderd"
fi
[ $uitslag -eq 0 ] && echo "toets-sleutelherstel: groen" || echo "toets-sleutelherstel: ROOD"
exit $uitslag
