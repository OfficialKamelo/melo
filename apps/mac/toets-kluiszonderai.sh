#!/bin/sh
# Toets punt 6, Mac (2 dec 2026): met Melo Cloud of je eigen AI (AltijdKluis.aan) is de chat beschikbaar, ook zonder Apple
# Intelligence (toets-kluiszonderai.swift). Aparte toetsschrijver (docs/testen/TOETS-EERST.md). Twee delen:
#  1. broncontrole: Chat.available in Melo.swift kijkt naar AltijdKluis.aan (op een Mac waar Apple Intelligence klaar is, kan
#     de gedragstoets "aan → waar" niet van "zoals het was" onderscheiden);
#  2. gedrag met de echte Chat (toets-lijst.sh, -D TOETS).
# Geen model, geen netwerk, zonder venster. Opnieuw met hetzelfde zaad: WILLEKEUR_ZAAD=<zaad>.
cd "$(dirname "$0")"
F=0
kijk() { if [ "$1" = 0 ]; then echo "  ✓ $2"; else echo "  ✗ $2"; F=$((F+1)); fi; }
mkdir -p .toets

echo "1. Broncontrole (Melo.swift, Chat.available)"
LIJF=$(awk '/^  var available: Bool \{/{a=1} a{print} a&&/^  \}/{exit}' Melo.swift)
[ -n "$LIJF" ]; kijk $? "var available gevonden"
printf '%s\n' "$LIJF" | grep -q 'AltijdKluis\.aan'; kijk $? "available kijkt naar AltijdKluis.aan"
printf '%s\n' "$LIJF" | grep -q 'SystemLanguageModel\.default\.availability'; kijk $? "zonder AltijdKluis.aan nog steeds de stand van Apple Intelligence"

echo "2. Gedrag (echte Chat)"
# Op 2 dec bouwde toets-lijst.sh niet: Melo.swift roept DenkplekLijnen.antwoord aan, en die staat in DenkplekApp.swift (import
# Tinfoil), niet in toets-lijst.txt ("cannot find 'DenkplekLijnen' in scope"). Staat hij in geen enkel bestand van de lijst, dan
# een stub die altijd faalt (deze toets komt nooit in dat pad), alleen om te bouwen.
EXTRA=""
if ! grep -qE '^(enum|struct|final class|class) DenkplekLijnen' $(sh toets-lijst.sh) 2>/dev/null; then
  printf '%s\n' 'enum DenkplekLijnen {' '  struct Niet: Error {}' \
    '  static func antwoord(systeem: String, vraag: String, getypt: String? = nil, eerder: [ChatBericht] = []) async throws -> String { throw Niet() }' '}' > .toets/kluiszonderai-stub.swift
  EXTRA=.toets/kluiszonderai-stub.swift
  echo "  (DenkplekLijnen ontbreekt in toets-lijst.sh: stub gebruikt)"
fi
if swiftc -D TOETS -O -D MELO_TOETS -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-kluiszonderai.swift Willekeur.swift $EXTRA $(sh toets-lijst.sh) \
     -o .toets/toets-kluiszonderai 2> .toets/toets-kluiszonderai.log; then
  MELO_ZONDER_VENSTER=1 ./.toets/toets-kluiszonderai; kijk $? "gedragstoets chat.available"
else
  grep -E 'error:' .toets/toets-kluiszonderai.log | head -8
  kijk 1 "bouwt niet met toets-lijst.sh (zie .toets/toets-kluiszonderai.log)"
fi

echo
[ $F = 0 ] && echo "✓ kluiszonderai (Mac)" || echo "kluiszonderai (Mac): $F fout"
[ $F = 0 ]
