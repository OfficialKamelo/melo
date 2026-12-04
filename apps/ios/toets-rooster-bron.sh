#!/bin/sh
# Broncontrole schoolrooster (30 nov 2026): de agenda-link gaat nooit naar een model (Rooster.zonderLink). Aparte toetsschrijver
# (docs/testen/TOETS-EERST.md). Alleen grep, niets gebouwd. Werkt in melo-mac-strakker (Melo.swift) en melo-ios-strakker
# (Gedeeld/MeloGesprek.swift + App/App.swift).
cd "$(dirname "$0")"
goed=0; fout=0
ok() { goed=$((goed+1)); }
nee() { fout=$((fout+1)); echo "✗ $1"; }
if [ -f Melo.swift ]; then
  # Chat.prompt: t en vorigeVraag door zonderLink.
  P=$(awk '/static func prompt\(_ t0: String/{b=1} b{print} b&&/^  }$/{exit}' Melo.swift)
  echo "$P" | grep -q 'let t = Rooster.zonderLink(t0)' && ok || nee "Chat.prompt: t gaat niet door Rooster.zonderLink"
  echo "$P" | grep -q 'vorigeVraag = v0.map(Rooster.zonderLink)' && ok || nee "Chat.prompt: vorigeVraag gaat niet door Rooster.zonderLink"
  echo "$P" | grep -q 't0' | grep -v zonderLink >/dev/null; [ "$(echo "$P" | grep -c 't0')" -le 2 ] && ok || nee "Chat.prompt gebruikt t0 (ongefilterd) nog ergens anders"
  # Elke geschiedenisregel ("Gebruiker: " + tekst van een bericht) door zonderLink.
  n=$(grep -c 'L("Gebruiker: ", "User: ")' Melo.swift)
  [ "$n" -ge 1 ] && ok || nee "geen geschiedenisregels gevonden"
  grep -n 'L("Gebruiker: ", "User: ")' Melo.swift | grep -v 'Rooster.zonderLink($0.text)' | cut -c1-140 | while IFS= read -r r; do echo "✗ geschiedenisregel zonder Rooster.zonderLink: $r"; done
  z=$(grep 'L("Gebruiker: ", "User: ")' Melo.swift | grep -vc 'Rooster.zonderLink($0.text)')
  fout=$((fout+z)); goed=$((goed+n-z))
  # De zoekterm bij vraagtWeb.
  grep -q 'Zoeken.kort(Rooster.zonderLink(modelVraag))' Melo.swift && ok || nee "zoekterm gaat niet door Rooster.zonderLink"
else
  G=Gedeeld/MeloGesprek.swift
  grep -q 'static var geheim: @Sendable (String) -> String' $G && ok || nee "Gesprek.geheim bestaat niet"
  S=$(awk '/private func stroom\(_ t: String/{b=1} b{print} b&&/return a$/{exit}' $G)
  echo "$S" | grep -q 'Self.geheim(\$0.tekst)' && ok || nee "kluisroute: vorige berichten gaan niet door Self.geheim"
  echo "$S" | grep -qE 'Self\.geheim\(t\)\)? \+' && ok || nee "kluisroute: t gaat niet door Self.geheim"
  grep -q 'Gesprek.geheim = { Rooster.zonderLink($0) }' App/App.swift && ok || nee "App.swift zet Gesprek.geheim niet op Rooster.zonderLink"
  # geheim staat alleen aan binnen `if AltijdKluis.aan` (zonder kluis geen kluisAntwoord, dan gaat er ook niets naar de kluis).
  # 2 dec: de haak staat er altijd (Gesprek.kluisAan beslist per vraag); strenger dan alleen binnen `if AltijdKluis.aan`.
  awk '/Gesprek.kluisAan = \{/{b=1} b&&/AltijdKluis.aan/{print "ja"; exit}' App/App.swift | grep -q ja && ok || nee "Gesprek.kluisAan volgt AltijdKluis.aan niet"
  # De zoekterm bij vraagtWeb (30 nov): alleen wat je typte, zonder agenda-link.
  grep -q 'AltijdKluis.vraagtWeb(getypt) ? Zoeken.kort(Rooster.zonderLink(getypt))' App/App.swift && ok || nee "iPhone: zoekterm bij vraagtWeb gaat niet door Rooster.zonderLink"
  grep 'ZoekDienst.zoek(' App/App.swift | grep -v 'ZoekDienst.zoek(term)' | grep -q . && nee "iPhone App.swift zoekt nog met iets anders dan term" || ok
fi
echo "Rooster bron: $goed goed, $fout fout"
[ $fout -eq 0 ]
