#!/bin/sh
# Melo-taken in de app zelf, zonder klikken (alleen Debug, met -plus): een taak in de chat, de kaart, Start, het voorstel,
# Zet erin, nagekeken in Agenda, de melding, de pagina Taken. Bij elke stap een foto van alleen het Melo-venster (en de melding)
# in bewijs-taken/. Schrijft alleen in de kalender "Melo proef" (wordt aan het eind gewist), nooit in je eigen agenda.
#   sh proef-taken.sh                                    "Plan deze week drie keer sporten waar ik tijd heb"
#   sh proef-taken.sh "Elke ochtend om 7:30: wat staat er vandaag?" -taakNu
set -e
cd "$(dirname "$0")"
DOEL="${1:-Plan deze week drie keer sporten waar ik tijd heb}"; [ $# -gt 0 ] && shift
node "${KAMELO_EXT:-$HOME/KAMELO}/tools/pack.mjs" --safari --out safari-extensie > /dev/null
xcodegen generate -q
mkdir -p build/proef .toets bewijs-taken
swiftc -O venster.swift -o .toets/venster
APP=build/proef/Build/Products/Debug/Melo.app
xcodebuild -project Melo.xcodeproj -scheme Melo -configuration Debug -derivedDataPath build/proef -allowProvisioningUpdates \
  build > build/proef/log.txt 2>&1 || { grep -E "error:" build/proef/log.txt | head -20; echo "Bouwen mislukt."; exit 1; }
LOG=build/proef/uitvoer.txt; : > "$LOG"
# Via open (LaunchServices), niet direct: dan vraagt macOS de toestemming voor Agenda en meldingen aan Melo zelf. Direct
# gestart hoort Melo bij de terminal en krijgt hij zonder vraag geen toegang.
open -n -F "$APP" --stderr "$(pwd)/$LOG" --args -plus -proefAgenda -agendaVul -takenWis -taakProef "$DOEL" -taakAutoJa -toonTaken "$@"
sleep 2; PID=$(pgrep -nf "$APP/Contents/MacOS/Melo")
gezien=""
while kill -0 $PID 2>/dev/null; do
  for f in $(sed -n 's/^\[Proef\] foto //p' "$LOG"); do
    case " $gezien " in *" $f "*) continue;; esac
    gezien="$gezien $f"
    sleep 1
    id=$(./.toets/venster Melo) && screencapture -o -x -l "$id" "bewijs-taken/$f.png" && echo "foto bewijs-taken/$f.png"
    id=$(./.toets/venster melding) && screencapture -o -x -l "$id" "bewijs-taken/$f-melding.png" && echo "foto bewijs-taken/$f-melding.png"
  done
  grep -q "^\[Proef\] taak klaar" "$LOG" && break
  sleep 0.5
done
sleep 2; kill $PID 2>/dev/null || true
grep "^\[Proef\]\|^  \[" "$LOG"
# De proefkalender weer weg.
: > build/proef/weg.txt
open -n -W -F "$APP" --stderr "$(pwd)/build/proef/weg.txt" --args -proefAgenda -proefAgendaWeg -takenWis
grep "\[Proef\]" build/proef/weg.txt || true
