#!/bin/sh
# Toets punt 6, iPhone (2 dec 2026): met Melo Cloud of je eigen AI blokkeert niets de ingang "Vraag Melo" (Siri, Opdrachten,
# widget) omdat Apple Intelligence uit staat. Aparte toetsschrijver (docs/testen/TOETS-EERST.md). Twee delen:
#  1. broncontrole in App/Intenties.swift: Ingang.kanAntwoorden(appleKlaar:kluis:) bestaat; Ingang.antwoord(op:) gebruikt hem;
#     de oude guard (alleen SystemLanguageModel.default.availability, anders zonderAI) is weg uit antwoord(op:).
#  2. gedrag: de echte functie kanAntwoorden wordt uit Intenties.swift geknipt (dat bestand bouwt niet los op de Mac) en met de
#     echte AltijdKluis.swift en Denkplek.swift gebouwd (toets-kluiszonderai.swift). toets-app.sh toetst de intenties alleen in
#     de simulator; dat mag hier niet.
# Geen netwerk, model, simulator of venster. Opnieuw met hetzelfde zaad: WILLEKEUR_ZAAD=<zaad>.
cd "$(dirname "$0")"
F=0
kijk() { if [ "$1" = 0 ]; then echo "  ✓ $2"; else echo "  ✗ $2"; F=$((F+1)); fi; }
mkdir -p .toets
I=App/Intenties.swift

# Een functie uit de bron, van zijn kop tot de bijbehorende sluitaccolade (tekst in strings en commentaar telt niet mee).
knip() { python3 -I - "$1" "$2" <<'PY'
import re, sys
bron = open(sys.argv[1], encoding="utf-8").read()
m = re.search(sys.argv[2], bron)
if not m: sys.exit(1)
start = bron.rfind("\n", 0, m.start()) + 1
i = bron.index("{", m.end()); diep = 0; j = i; s = None
while j < len(bron):
    c = bron[j]
    if s:
        if c == "\\": j += 2; continue
        if c == s: s = None
    elif bron.startswith("//", j): j = bron.find("\n", j); continue
    elif c == '"': s = '"'
    elif c == "{": diep += 1
    elif c == "}":
        diep -= 1
        if diep == 0: break
    j += 1
print(bron[start:j + 1])
PY
}

echo "1. Broncontrole ($I)"
grep -qE 'static[[:space:]]+func[[:space:]]+kanAntwoorden\(appleKlaar:[[:space:]]*Bool,[[:space:]]*kluis:[[:space:]]*Bool[[:space:]]*=[[:space:]]*AltijdKluis\.aan\)[[:space:]]*->[[:space:]]*Bool' $I
kijk $? "Ingang.kanAntwoorden(appleKlaar: Bool, kluis: Bool = AltijdKluis.aan) -> Bool"
awk '/^@MainActor enum Ingang|^enum Ingang/{a=1} a&&/^}/{exit} a' $I | grep -q 'func kanAntwoorden'
kijk $? "kanAntwoorden staat in enum Ingang"
ANTW=$(knip $I 'static func antwoord\(op vraag')
[ -n "$ANTW" ]; kijk $? "Ingang.antwoord(op:) gevonden"
printf '%s\n' "$ANTW" | grep -q 'kanAntwoorden('; kijk $? "antwoord(op:) gebruikt kanAntwoorden"
printf '%s\n' "$ANTW" | grep -E 'SystemLanguageModel\.default\.availability' | grep -E 'zonderAI' | grep -vqE 'kanAntwoorden|AltijdKluis' ; [ $? != 0 ]
kijk $? "de oude guard (alleen Apple, anders zonderAI) is weg uit antwoord(op:)"

echo "2. Gedrag van de echte kanAntwoorden"
FUNC=$(knip $I 'static func kanAntwoorden\(')
if [ -z "$FUNC" ]; then
  kijk 1 "kanAntwoorden niet gevonden in $I: gedragstoets bouwt niet"
else
  { echo "// Geknipt uit $I door toets-kluiszonderai.sh. Niet bewerken."; echo "import Foundation"; echo "@MainActor enum Ingang {"; printf '%s\n' "$FUNC"; echo "}"; } > .toets/kluiszonderai-ingang.swift
  if swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-kluiszonderai.swift .toets/kluiszonderai-ingang.swift Willekeur.swift App/AltijdKluis.swift App/Antwoordvorm.swift \
       App/Denkplek.swift App/DenkplekMelder.swift App/EigenServer.swift App/MeloStappen.swift App/Streepjes.swift Gedeeld/Talen.swift -o .toets/toets-kluiszonderai 2> .toets/toets-kluiszonderai.log; then
    MELO_ZONDER_VENSTER=1 MELO_TALEN="$(pwd)/Talen" ./.toets/toets-kluiszonderai -AppleLanguages "(nl)"; kijk $? "gedragstoets kanAntwoorden"
  else
    grep -E 'error:' .toets/toets-kluiszonderai.log | head -5
    kijk 1 "gedragstoets bouwt niet (zie .toets/toets-kluiszonderai.log; kanAntwoorden moet op zichzelf staan)"
  fi
fi

echo
[ $F = 0 ] && echo "✓ kluiszonderai (iPhone)" || echo "kluiszonderai (iPhone): $F fout"
[ $F = 0 ]
