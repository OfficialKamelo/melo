#!/bin/sh
# De evaluatieset (KAMELO/docs/testen/evaluatie-8nov/set.json) door de echte Chat van Melo op een iPhone of in de simulator,
# met de proefvlag -bronProef (alleen Debug). Antwoorden en wat de bronroute deed: Documents/proef/evaluatie-<tijd>.json.
#   IPHONE="15 Pro" sh bron-proef.sh       op de iPhone (Debug-bouw moet er al op staan: sh iphone.sh)
#   SIM=<udid> sh bron-proef.sh            in de simulator (Debug-bouw in build/harnas)
# Daarna ophalen: xcrun devicectl device copy from --device "$IPHONE" --domain-type appDataContainer
#   --domain-identifier eu.kamelo.melo --source Documents/proef --destination <map>
set -e
cd "$(dirname "$0")"
SET="${SET:-../../docs/testen/evaluatie-8nov/set.json}"
if [ -n "$IPHONE" ]; then
  xcrun devicectl device copy to --device "$IPHONE" --domain-type appDataContainer --domain-identifier eu.kamelo.melo \
    --source "$SET" --destination Library/Caches/set.json
  xcrun devicectl device process launch --device "$IPHONE" --terminate-existing eu.kamelo.melo -chat -welkomGezien YES -zoekAan -bronProef set.json
else
  U="${SIM:-3EE0AC59-32FB-470C-9F5F-ED4C4EC1C754}"
  xcrun simctl launch --terminate-running-process "$U" eu.kamelo.melo -chat -welkomGezien YES -zoekAan -bronProef "$(cd "$(dirname "$SET")" && pwd)/$(basename "$SET")"
fi
echo "Gestart: $(python3 -c "import json,sys;print(len(json.load(open(sys.argv[1]))))" "$SET") vragen, elk in een nieuw gesprek. Duurt ongeveer 15 s per vraag."
