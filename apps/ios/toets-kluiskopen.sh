#!/bin/sh
# Toets punt 8 (2 dec 2026): kopen en herstellen buiten de onboarding (App Review 3.1.1), iPhone. Aparte toetsschrijver
# (docs/testen/TOETS-EERST.md). Twee delen:
#  1. broncontrole: Instellingen › Koppelingen en Pro heeft "Herstel aankopen" (KluisToegang.herstel()) en "Kies je plan" (opent
#     KluisKoopBlad); App/KluisKoopBlad.swift bestaat (StoreKit-abonnementen voor KluisToegang.producten, met herstel);
#     de chat toont onder een abonnementszin een knop "Kies je plan" (AltijdKluis.vraagtAbonnement, KluisKoopBlad);
#     App/StrakKeuze.swift is niet veranderd sinds 37af412a (de eindstand van e5 met de foto-voorraad; eerder 3af47e43).
#  2. gedragstoets AltijdKluis.vraagtAbonnement (toets-kluiskopen.swift) in nl, en, de, met willekeurige invoer.
# Geen netwerk, geen StoreKit-aankoop, geen simulator, geen venster. Opnieuw met hetzelfde zaad: WILLEKEUR_ZAAD=<zaad>.
cd "$(dirname "$0")"
F=0
kijk() { if [ "$1" = 0 ]; then echo "  ✓ $2"; else echo "  ✗ $2"; F=$((F+1)); fi; }
heeft() { grep -qF -- "$2" "$1" 2>/dev/null; echo $?; }

echo "1. Broncontrole"
# De kaart "Koppelingen en Pro" in InstellingenScherm (vanaf die kop tot het einde van InstellingenScherm), plus alles wat in
# Instellingen.swift staat: de rijen mogen in een eigen view in hetzelfde bestand staan.
I=App/Instellingen.swift
kijk "$(heeft $I 'Herstel aankopen')" "Instellingen: rij \"Herstel aankopen\""
kijk "$(heeft $I 'Restore purchases')" "Instellingen: Engels \"Restore purchases\""
kijk "$(heeft $I 'KluisToegang.herstel()')" "Instellingen roept KluisToegang.herstel() aan"
kijk "$(heeft $I 'Kies je plan')" "Instellingen: rij \"Kies je plan\""
kijk "$(heeft $I 'Choose your plan')" "Instellingen: Engels \"Choose your plan\""
kijk "$(heeft $I 'KluisKoopBlad')" "Instellingen opent KluisKoopBlad"
# De rijen hangen aan de kaart Koppelingen en Pro: tussen de kop van die kaart en de volgende kaart (MuseInstKaart) staat
# iets nieuws (een rij of een view met die rijen), niet alleen verbindingen/OpJeIPhoneRij/upgrade zoals op 3af47e43.
kaart() { awk '/InstKaart\(kop: L\("Koppelingen en Pro"/{a=1} a{print} a&&/MuseInstKaart\(\)/{exit}' "$1"; }
nu=$(kaart $I | tr -d ' \t'); oud=$(git show 3af47e43:$I | kaart /dev/stdin | tr -d ' \t')
[ -n "$nu" ] && [ "$nu" != "$oud" ]; kijk $? "de kaart Koppelingen en Pro zelf is uitgebreid (niet alleen elders in het bestand)"

K=App/KluisKoopBlad.swift
[ -f $K ]; kijk $? "App/KluisKoopBlad.swift bestaat"
grep -qE 'struct[[:space:]]+KluisKoopBlad[[:space:]]*:[[:space:]]*View' $K 2>/dev/null; kijk $? "struct KluisKoopBlad: View"
kijk "$(heeft $K 'SubscriptionStoreView')" "KluisKoopBlad gebruikt de StoreKit-abonnementsweergave (SubscriptionStoreView)"
kijk "$(heeft $K 'KluisToegang.producten')" "KluisKoopBlad toont KluisToegang.producten"
{ grep -qF 'KluisToegang.herstel()' $K || grep -qE 'restorePurchases|AppStore\.sync' $K; } 2>/dev/null; kijk $? "KluisKoopBlad heeft een herstelknop"

C=App/Chat.swift
kijk "$(heeft $C 'AltijdKluis.vraagtAbonnement')" "Chat.swift noemt AltijdKluis.vraagtAbonnement"
kijk "$(heeft $C 'KluisKoopBlad')" "Chat.swift opent KluisKoopBlad"
kijk "$(heeft $C 'Kies je plan')" "Chat.swift: knop \"Kies je plan\""
git diff --quiet 37af412a -- App/StrakKeuze.swift; kijk $? "App/StrakKeuze.swift niet veranderd sinds 37af412a (e5: foto-voorraad)"

echo "2. AltijdKluis.vraagtAbonnement (gedrag)"
mkdir -p .toets
if swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-kluiskopen.swift Willekeur.swift App/AltijdKluis.swift App/Antwoordvorm.swift App/Denkplek.swift \
     App/DenkplekMelder.swift App/EigenServer.swift App/MeloStappen.swift App/Streepjes.swift Gedeeld/Talen.swift -o .toets/toets-kluiskopen 2> .toets/toets-kluiskopen.log; then
  MELO_ZONDER_VENSTER=1 MELO_TALEN="$(pwd)/Talen" ./.toets/toets-kluiskopen -AppleLanguages "(nl)"; kijk $? "gedragstoets vraagtAbonnement"
else
  grep -E 'error:' .toets/toets-kluiskopen.log | head -5
  kijk 1 "gedragstoets bouwt niet (zie .toets/toets-kluiskopen.log)"
fi

echo
[ $F = 0 ] && echo "✓ kluiskopen" || echo "kluiskopen: $F fout"
[ $F = 0 ]
