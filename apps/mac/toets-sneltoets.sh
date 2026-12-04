#!/bin/sh
# Toetst de sneltoets (Sneltoets.swift), het vraagvenster (VraagVenster.swift) en de dienst "Vraag Melo" (Dienst.swift) op deze
# Mac: lezen van toetscombinaties, de sneltoets echt aanmelden bij macOS, het venster openen en sluiten, en de echte AI van Apple
# met geselecteerde tekst (vangnet, geen opdracht, niets in Over jou). Je eigen Over jou blijft onaangeroerd. ~1 minuut.
# -D ZELFTOETS: App.swift zonder @main (zoals zandbak-toets.sh), zodat de echte views meedoen.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
# De bestanden van het doel Melo uit project.yml (zonder Zelftoets.swift), zodat deze lijst niet achterloopt.
BRON=$(awk '/^  Melo:/{f=1;next} f&&/^  [A-Za-z-]+:$/{f=0} f&&/^      - [A-Za-z]+\.swift/{print $2}' project.yml | grep -vE '^(Zelftoets|KluisLijnTinfoil|DenkplekApp|DenkplekScherm)\.swift$')
# shellcheck disable=SC2086
# DenkplekApp/DenkplekScherm/KluisLijnTinfoil hebben Tinfoil nodig; de stubs vullen wat App.swift, Melo.swift en MeloIngang.swift ervan
# gebruiken (2 dec), zonder sleutelhanger en zonder kluis.
swiftc -O -parse-as-library -enable-bare-slash-regex -D ZELFTOETS -target arm64-apple-macos26.0 toets-sneltoets.swift $BRON toets-stub-denkplek.swift toets-stub-denkplekscherm.swift \
  -o .toets/toets-sneltoets 2> .toets/sneltoets-bouw.log || { grep -E "error" .toets/sneltoets-bouw.log; exit 1; }
./.toets/toets-sneltoets "$@"
