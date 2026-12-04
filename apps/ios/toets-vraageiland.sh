#!/bin/sh
# Toets: Vraag Melo met het Dynamic Island, zonder "Praat met Melo" als ingang (3 dec 2026; toets-vraageiland.swift).
# Bronnen (snelkoppelingen, bediening, widgetbundel, perform, project.yml), het verloop van het eiland met een nep-lijn, de
# haak naar MeloStappen, en de teksten in nl, en en de: geen modelnaam, geen gedachtestreepje. Zonder netwerk, model of app.
# Zaad in de uitslag; opnieuw met WILLEKEUR_ZAAD=<zaad>, langer met WILLEKEUR_AANTAL=<n>.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -Onone -parse-as-library -target arm64-apple-macos26.0 toets-vraageiland.swift Willekeur.swift Widget/VraagEiland.swift \
  App/MeloStappen.swift App/VraagEilandStap.swift Gedeeld/Talen.swift -o .toets/toets-vraageiland
uitslag=0
for t in nl en de; do
  echo "== taal $t"
  TOETS_TAAL=$t MELO_ZONDER_VENSTER=1 MELO_TALEN="$(pwd)/Talen" ./.toets/toets-vraageiland -AppleLanguages "($t)" || uitslag=1
done
exit $uitslag
