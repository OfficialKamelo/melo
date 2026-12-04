#!/bin/sh
# Toets OverMelo in de kluis (30 nov 2026): App/OverMelo.swift kluisAntwoord(taal:) in nl/en/de belooft niets wat voor Melo Cloud
# niet klopt. Aparte toetsschrijver (docs/testen/TOETS-EERST.md). Broncontrole (knippen + grep), niets gebouwd.
# Eisen: geen "Apple Intelligence", geen "blijven op deze iPhone" (of en/de) als belofte over vragen, geen "ChatGPT slimmer";
# wel de modelnaam (\(m) uit AltijdKluis.modelNaam) en Tinfoil, in elk van de drie talen.
cd "$(dirname "$0")"
goed=0; fout=0
ok() { goed=$((goed+1)); }
nee() { fout=$((fout+1)); echo "✗ $1"; }
F=$(awk '/static func kluisAntwoord\(taal:/{b=1} b{print} b&&/^  }$/{exit}' App/OverMelo.swift)
[ -n "$F" ] && ok || nee "kluisAntwoord(taal:) niet gevonden in App/OverMelo.swift"
# 2 dec: de naam komt van de aanroeper (Chat.swift geeft AltijdKluis.modelNaam mee, met Melo Cloud is dat "Melo Cloud").
echo "$F" | grep -q '\\(m)' && grep -q 'kluisAntwoord(.*model: AltijdKluis.modelNaam' App/Chat.swift && ok || nee "kluisAntwoord krijgt AltijdKluis.modelNaam niet mee"
for p in "Apple Intelligence" "Apple-Intelligence" "blijven op deze iPhone" "blijft op deze iPhone" "stay on this iPhone" "stays on this iPhone" \
         "bleiben auf diesem iPhone" "bleibt auf diesem iPhone" "ChatGPT slimmer" "ChatGPT is smarter" "ChatGPT ist schlauer" "ChatGPT klüger" \
         "op je iPhone draai" "on your iPhone" "kan niets opzoeken" "can't look"; do
  echo "$F" | grep -qi "$p" && nee "kluisAntwoord bevat \"$p\"" || ok
done
# Per taal: elke t(…)-regel heeft drie teksten; de eerste zin noemt in nl, en en de de modelnaam en Tinfoil.
E=$(echo "$F" | grep -n '\\(m)' | head -3 | wc -l | tr -d ' ')
[ "$E" -ge 3 ] && ok || nee "de modelnaam staat niet in alle drie de talen (\(m) op $E regels)"
T=$(echo "$F" | grep -o 'Tinfoil' | wc -l | tr -d ' ')
[ "$T" -ge 3 ] && ok || nee "Tinfoil staat niet in alle drie de talen ($T keer)"
# Wat er wél over het toestel gezegd wordt (gesprekken bewaard, niet de vragen): ter info.
echo "$F" | grep -o '"[^"]*\(iPhone\)[^"]*"' | sed 's/^/  info, over het toestel: /'
echo "OverMelo kluis: $goed goed, $fout fout"
[ $fout -eq 0 ]
