#!/bin/sh
# App Review 5.1.1 (iOS 1.1 werd hierop afgekeurd): het blad vóór een vraag van iOS (App/Toegang.swift, VoorvraagBlad) heeft
# precies één knop, Doorgaan / Continue / Weiter, geen Niet nu, en is niet weg te vegen. Nergens "Geef toegang" vóór iOS.
#   sh toets-voorvraag.sh
cd "$(dirname "$0")"
goed=0; fout=0
check() { if [ "$1" = 0 ]; then goed=$((goed+1)); else fout=$((fout+1)); echo "MISLUKT: $2"; fi; }
BLAD=$(awk '/^struct VoorvraagBlad/,/^}/' App/Toegang.swift)
n=$(printf '%s\n' "$BLAD" | grep -c 'Button')
[ "$n" = 1 ]; check $? "VoorvraagBlad heeft $n knoppen, verwacht 1"
printf '%s\n' "$BLAD" | grep -q 'Voorvraag.Soort.doorgaan'; check $? "de knop heet niet Voorvraag.Soort.doorgaan"
grep -q 'static var doorgaan: String { L("Doorgaan", "Continue", "Weiter") }' App/Toegang.swift; check $? "doorgaan is niet Doorgaan/Continue/Weiter"
printf '%s\n' "$BLAD" | grep -q 'interactiveDismissDisabled()'; check $? "het blad is weg te vegen"
printf '%s\n' "$BLAD" | grep -q 'antwoord(false)'; [ $? != 0 ]; check $? "het blad kan nog nee zeggen (antwoord(false))"
printf '%s\n' "$BLAD" | grep -qi 'Niet nu\|Not now\|Nicht jetzt\|xmark'; [ $? != 0 ]; check $? "Niet nu of een sluitknop op het blad"
grep -rqi 'Geef toegang\|"Allow access"\|Zugriff erlauben\|"Sta toe' App Gedeeld; [ $? != 0 ]; check $? "\"Geef toegang\" of \"Sta toe\" staat nog in App/ of Gedeeld/"
echo "$goed geslaagd, $fout mislukt"
[ "$fout" = 0 ]
