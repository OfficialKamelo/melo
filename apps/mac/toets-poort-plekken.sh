#!/bin/sh
# Keurt of de poort (Gedeeld/Poort.swift) niet om te lopen is (15 nov 2026):
#  1. Een Toestemming (Poort.naTik) ontstaat alleen in een kaart of terugzetknop, op jouw tik.
#  2. Elke uitvoerder die iets buiten Melo verandert, vraagt Poort.mag in de functie zelf.
# Gebruik: sh toets-poort-plekken.sh  (vanuit de map van de app; werkt voor melo-ios en melo-mac)
cd "$(dirname "$0")"
fout=0

# 1. Waar Poort.naTik( mag staan: de kaarten en de terugzetknoppen. Pas deze lijst alleen aan met een reden in de commit.
# App.swift (Mac): de knoppen Stuur via WhatsApp/Berichten/Mail onder een antwoord (StuurKnoppen), jouw klik.
# 16 nov (release-review): Voorstellen.swift (Ja in de melding of de bel, de Ja-knop in WhatsApp, Verwijder in de vraag), elk
# op jouw tik voor precies dat voorstel; TakenLijst.swift (alleen de Debug-proef -botsingProef); Afmelden.swift (de knoppen
# Afmelden en Archiveer mails in Nieuwsbrieven, jouw klik).
# 23 nov: MailTerug.swift in plaats van Melo.swift SnelAntwoord.swift: dezelfde terugzetknop (naTik), nu in een eigen bestand (bon en balk).
MAG="App.swift Poort.swift Startpoort.swift Goedkeuring.swift Voorstellen.swift Afmelden.swift TakenLijst.swift MailOrdenen.swift MailOrdenenMac.swift BestandOrdenen.swift AgendaOrdenen.swift AgendaOrdenenMac.swift GitHubOrdenen.swift TaakWereld.swift DoeHetWereld.swift MeloMap.swift Chat.swift MailTerug.swift EerderZoeken.swift toets-regels.swift toets-rechten.swift toets-winkelen.swift toets-betalenkaart.swift BetaalKaart.swift"
for f in $(grep -rl --include='*.swift' 'Poort\.naTik(' . | grep -v '/\.toets/' | grep -v '/werkmappen/'); do
  naam=$(basename "$f")
  case " $MAG " in *" $naam "*) ;; *) echo "FOUT  Poort.naTik in $f (alleen in een kaart of terugzetknop)"; fout=$((fout+1));; esac
done

# 1b. De vooraf gegeven tik van "Netjes houden" (18 nov, Poort.netjesHouden): alleen in Voorstellen.swift (en zijn toets).
for f in $(grep -rl --include='*.swift' 'Poort\.netjesHouden(' . | grep -v '/\.toets/' | grep -v '/werkmappen/'); do
  case "$(basename "$f")" in Voorstellen.swift|Poort.swift|toets-voorstellen-mac.swift) ;; *) echo "FOUT  Poort.netjesHouden in $f (alleen Netjes houden)"; fout=$((fout+1));; esac
done

# 2. De uitvoerders: elk bestand dat bestaat, moet Poort.mag( bevatten.
for f in Voorstellen.swift Afmelden.swift MCP.swift MailActies.swift BestandActies.swift GitHubActies.swift AgendaActies.swift TaakWereld.swift DoeHetWereld.swift MeloMap.swift WhatsApp.swift WhatsAppZelf.swift BerichtAan.swift BerichtAanMac.swift Uitschrijven.swift; do
  for p in $(find . -name "$f" -not -path '*/.toets/*' -not -path '*/werkmappen/*' -not -path '*/bewijs*'); do
    grep -q 'Poort\.mag(' "$p" && continue
    # Op de Mac keurt DoeHetWereld de tik (Poort.mag) vlak vóór de echte TaakWereld; die kijkt zelf naar regels en proef.
    if [ "$f" = TaakWereld.swift ] && [ -f "$(dirname "$p")/DoeHetWereld.swift" ] && grep -q 'Poort\.mag(' "$(dirname "$p")/DoeHetWereld.swift" && grep -q 'Poort\.vooraf(' "$p"; then continue; fi
    # BerichtAan.swift (Mac) heeft alleen de regels; het openen van WhatsApp, Berichten en Mail staat in BerichtAanMac.swift.
    if [ "$f" = BerichtAan.swift ] && ! grep -q 'NSWorkspace\|UIApplication' "$p" && [ -f "$(dirname "$p")/BerichtAanMac.swift" ]; then continue; fi
    echo "FOUT  $p vraagt Poort.mag niet"; fout=$((fout+1))
  done
done

# 3. Geen echte schrijfweg die op Droog.aan leunt in plaats van op de poort.
for p in $(grep -rl --include='*.swift' 'if Droog.aan { u.gelukt' . | grep -v '/\.toets/'); do
  echo "FOUT  $p kijkt zelf naar Droog in plaats van naar de poort"; fout=$((fout+1))
done

# 4. De toetstik (Poort.toetsTik, alleen met -D TOETS) alleen in de toetsen zelf.
for f in $(grep -rl --include='*.swift' 'Poort\.toetsTik(' . | grep -v '/\.toets/' | grep -v '/werkmappen/'); do
  case "$(basename "$f")" in toets-*.swift) ;; *) echo "FOUT  Poort.toetsTik in $f (alleen in toets-*.swift)"; fout=$((fout+1));; esac
done

if [ "$fout" -eq 0 ]; then echo "toets-poort-plekken: goed"; else echo "toets-poort-plekken: $fout fout"; exit 1; fi
