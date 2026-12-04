#!/bin/sh
# Toetst het schuiven van het gesprek in het vraagvenster (VraagVenster.swift): een lang antwoord begint bij het begin, wie
# zelf scrolt wordt niet teruggetrokken, en de hulplijn blijft in beeld. Zonder het model; het venster staat een paar
# seconden onderaan in beeld en pakt geen toetsen. ~15 seconden na het bouwen.
# -D ZELFTOETS: App.swift zonder @main (zoals toets-sneltoets.sh), zodat de echte views meedoen.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
# De bestanden van het doel Melo uit project.yml (zonder Zelftoets.swift), zodat deze lijst niet achterloopt.
BRON=$(awk '/^  Melo:/{f=1;next} f&&/^  [A-Za-z-]+:$/{f=0} f&&/^      - [A-Za-z]+\.swift/{print $2}' project.yml | grep -vE '^(Zelftoets|KluisLijnTinfoil|DenkplekApp|DenkplekScherm)\.swift$')
# shellcheck disable=SC2086
swiftc -O -parse-as-library -enable-bare-slash-regex -D ZELFTOETS -target arm64-apple-macos26.0 toets-vraagscroll.swift $BRON \
  -o .toets/toets-vraagscroll 2> .toets/vraagscroll-bouw.log || { grep -E "error" .toets/vraagscroll-bouw.log; exit 1; }
./.toets/toets-vraagscroll "$@"
