#!/bin/sh
# Keurt of de uitgang (Uitgang.swift, 28 nov 2026) niet om te lopen is: elke uitvoerder die met Poort.mag iets verstuurt, en
# Zoeken en MCP.roep, vraagt ook Uitgang.mag. Naar het voorbeeld van toets-poort-plekken.sh.
# Gebruik: sh toets-uitgang-plekken.sh (vanuit de map van de app)
cd "$(dirname "$0")"
fout=0

# Uitzonderingen, met reden. Pas deze lijst alleen aan met een reden in de commit.
# Afmelden.swift: de afmeldmail of -pagina komt uit de kop List-Unsubscribe van die mail zelf (dat is de bedoeling); jij klikt
#   per rij in Nieuwsbrieven, nooit het model.
# Voorstellen.swift: de opzegmail gaat naar het adres van de dienst uit je eigen abonnementenlijst; jij tikt per voorstel.
# WhatsApp.swift, WhatsAppZelf.swift: alleen een bericht aan jezelf (.jezelf), niets naar een ander.
NIET="Afmelden.swift Voorstellen.swift WhatsApp.swift WhatsAppZelf.swift"

# 1. Elk bestand met Poort.mag( en een Handeling .versturen: ook Uitgang.mag(.
for f in $(grep -l --include='*.swift' 'Poort\.mag(' *.swift); do
  case "$f" in toets-*) continue;; esac
  case " $NIET " in *" $f "*) continue;; esac
  grep -q '\.versturen' "$f" || continue
  grep -q 'Uitgang\.mag(' "$f" || { echo "FOUT  $f verstuurt met Poort.mag, maar vraagt Uitgang.mag niet"; fout=$((fout+1)); }
done

# 2. Vaste plekken die iets naar buiten sturen zonder versturen-handeling.
for f in Zoeken.swift MCP.swift MailMac.swift MailActies.swift BestandActies.swift GitHubActies.swift BerichtAanMac.swift DoeHetWereld.swift; do
  [ -f "$f" ] || { echo "FOUT  $f bestaat niet meer: pas deze toets aan"; fout=$((fout+1)); continue; }
  grep -q 'Uitgang\.mag(' "$f" || { echo "FOUT  $f vraagt Uitgang.mag niet"; fout=$((fout+1)); }
done

# 3. MCP: de controle staat in MCPVerbinding.roep, vóór het onderscheid alleen-lezen (ook een tool die zichzelf alleen-lezen
#    noemt krijgt geen argumenten zonder de uitgang).
awk '/func roep\(_ tool: String, _ args/{z=1} z&&/Uitgang\.mag\(/{u=NR} z&&/leesAlleen != true/{l=NR; exit} END{exit !(u && l && u<l)}' MCP.swift \
  || { echo "FOUT  MCP.swift: Uitgang.mag staat niet vóór de alleen-lezen-uitzondering in MCPVerbinding.roep"; fout=$((fout+1)); }

# 4. Zoeken: vóór het echte zoeken in Zoeker.zoek.
awk '/func zoek\(_ term: String\) async throws/{z=1} z&&/Uitgang\.mag\(/{u=1} z&&/ZoekDienst\.(viaRelay|zelf)/{exit !u}' Zoeken.swift \
  || { echo "FOUT  Zoeken.swift: Uitgang.mag niet vóór het zoeken"; fout=$((fout+1)); }

if [ "$fout" -eq 0 ]; then echo "toets-uitgang-plekken: goed"; else echo "toets-uitgang-plekken: $fout fout"; exit 1; fi
