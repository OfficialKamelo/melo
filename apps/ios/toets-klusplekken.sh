#!/bin/sh
# Keurt of elke AI-klus via Klusroute loopt (2 dec 2026, besluit Robin: de route volgt de keuze uit de onboarding, nooit mengen).
# Aparte toetsschrijver (docs/testen/TOETS-EERST.md). Zelfde script op de Mac (hoofdmap) en de iPhone (App/ en Gedeeld/).
# Gebruik: sh toets-klusplekken.sh  (vanuit de map van de app). Exit-code 1 als er iets mist.
cd "$(dirname "$0")"
fout=0
if [ -f App/AltijdKluis.swift ]; then
  PLEKKEN="App/Mappen.swift App/Taken.swift App/InteractiefKaart.swift Gedeeld/Kaarten.swift App/Vertaal.swift App/OverJou.swift Gedeeld/Antwoord.swift App/Plaatjes.swift App/App.swift"
  PLAATJES=App/Plaatjes.swift; KLUIS=App/AltijdKluis.swift
else
  PLEKKEN="Nakijken.swift Facturen.swift Mappen.swift Veiligheid.swift WhatsAppZelf.swift Antwoord.swift Plaatjes.swift App.swift"
  PLAATJES=Plaatjes.swift; KLUIS=AltijdKluis.swift
fi
# 1. Klusroute bestaat (in AltijdKluis.swift).
if grep -q 'enum Klusroute' "$KLUIS"; then echo "  ✓ enum Klusroute in $KLUIS"; else echo "  ✗ enum Klusroute ontbreekt in $KLUIS"; fout=$((fout+1)); fi
# 2. Elke plek met een AI-klus noemt Klusroute.
for f in $PLEKKEN; do
  if [ ! -f "$f" ]; then echo "  ✗ $f bestaat niet"; fout=$((fout+1)); continue; fi
  if grep -q '\bKlusroute\b' "$f"; then echo "  ✓ $f gebruikt Klusroute"; else echo "  ✗ $f noemt Klusroute niet"; fout=$((fout+1)); fi
done
# 3. Plaatjes: de eerlijke zin dat Melo Cloud geen beeldmodel heeft.
if grep -Eq '(var|let)[[:space:]]+zonderBeeldmodel\b' "$PLAATJES"; then echo "  ✓ $PLAATJES heeft zonderBeeldmodel"
else echo "  ✗ $PLAATJES mist de eigenschap zonderBeeldmodel"; fout=$((fout+1)); fi
if [ $fout -eq 0 ]; then echo "✓ klusplekken"; exit 0; else echo "klusplekken: $fout fout"; exit 1; fi
