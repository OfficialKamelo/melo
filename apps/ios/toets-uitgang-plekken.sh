#!/bin/sh
# Keurt of de uitgang (Gedeeld/Uitgang.swift, 28 nov 2026) niet om te lopen is op de iPhone. Op de iPhone zit de uitgang in de
# poort zelf (Poort.vooraf, dus ook in Poort.mag van elke uitvoerder): elke handeling die verstuurt of tekst meeneemt gaat erlangs.
# Daarom keurt deze toets: (1) de poort vraagt de uitgang en de massaal-regel, vóór je regels en je tik; (2) zoeken vraagt de
# uitgang vóór het echte zoeken; (3) elke handeling die tekst naar buiten stuurt, geeft die tekst mee (uitgaand), zodat de uitgang
# hem kan lezen. Gebruik: sh toets-uitgang-plekken.sh
cd "$(dirname "$0")"
fout=0
fout() { echo "FOUT  $1"; fout=$((fout+1)); }

# 1. De poort
awk '/static func vooraf\(/{z=1} z&&/Uitgang\.mag\(Uitgang\.verzoek/{u=1} z&&/Uitgang\.massaal\(/{m=1} z&&/regels\(\)\.botst/{exit !(u&&m)}' Gedeeld/Poort.swift \
  || fout "Gedeeld/Poort.swift: Poort.vooraf vraagt Uitgang.mag en Uitgang.massaal niet vóór je regels"
grep -q 'Poort\.vooraf\|vooraf(h' Gedeeld/Poort.swift && awk '/private static func oordeel\(/{z=1} z&&/vooraf\(h/{print; exit}' Gedeeld/Poort.swift | grep -q vooraf \
  || fout "Gedeeld/Poort.swift: Poort.mag vraagt vooraf niet"

# 2. Zoeken
awk '/func zoek\(_ term: String\) async throws/{z=1} z&&/Uitgang\.mag\(/{u=1} z&&/ZoekDienst\.zoek\(/{exit !u}' App/Zoeken.swift \
  || fout "App/Zoeken.swift: Uitgang.mag niet vóór het zoeken"

# 3. Tekst die weggaat, gaat mee als uitgaand
for p in "App/TaakWereld.swift:dienst: \"mail\", aan: \[aan\]" "App/TaakWereld.swift:dienst: \"whatsapp\", aan: \[aan\]"; do
  f=${p%%:*}; patroon=${p#*:}
  grep -E "$patroon" "$f" | grep -qv 'uitgaand' && fout "$f: $patroon zonder uitgaand"
done
for f in Gedeeld/Taakvoorstel.swift Gedeeld/NaAankoopRegels.swift; do
  awk '/Handeling\(soort: \.versturen/{z=1; n=0} z{n++; if(/uitgaand:/){ok=1; z=0} else if(n>2){bad=1; z=0}} END{exit bad||!ok}' "$f" || fout "$f: een versturen-handeling zonder uitgaand"
done

if [ "$fout" -eq 0 ]; then echo "toets-uitgang-plekken: goed"; else echo "toets-uitgang-plekken: $fout fout"; exit 1; fi
