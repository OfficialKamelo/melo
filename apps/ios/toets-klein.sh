#!/bin/sh
# Toetst het kleine model (App/KleinModel.swift) op de echte iPhone: een Debug-bouw (geoptimaliseerd) met de proefvragen,
# gestart alsof Apple Intelligence ontbreekt (-geenAI toestel). Melo stelt de vragen zelf (-autoVragen), tikt "Zet erin"
# op de plankaart (-planAutoJa) en maakt na elk antwoord een screenshot. Uitslag: build/klein/uitvoer.txt en build/klein/proef/.
#   sh toets-klein.sh            bouwen, installeren, vragen
#   ZONDER_BOUW=1 sh toets-klein.sh   alleen de vragen opnieuw
# Het model moet al op de iPhone staan (één tik in de app, of via de kabel: zie KLEIN-MODEL.md).
# Daarna staat de Debug-bouw op de iPhone: zet de gewone terug met WHATSAPP=1 sh iphone.sh.
set -e
cd "$(dirname "$0")"
TEAM=XXXXXXXXXX
LIJST=$(mktemp)
xcrun devicectl list devices --json-output "$LIJST" >/dev/null 2>&1 || true
TOESTEL=$(python3 -c 'import json,sys
d=json.load(open(sys.argv[1])).get("result",{}).get("devices",[])
p=[x["identifier"]+" "+x.get("hardwareProperties",{}).get("udid","") for x in d if x.get("hardwareProperties",{}).get("platform")=="iOS" and x.get("connectionProperties",{}).get("pairingState")=="paired"]
print(p[0] if p else "")' "$LIJST" 2>/dev/null)
rm -f "$LIJST"
[ -n "$TOESTEL" ] || { echo "Geen iPhone gevonden. Kabel erin, ontgrendelen."; exit 1; }
UDID=${TOESTEL#* }; TOESTEL=${TOESTEL%% *}
mkdir -p build/klein
if [ -z "$ZONDER_BOUW" ]; then
  xcodegen generate -q
  xcodebuild -project MeloProef.xcodeproj -scheme MeloProef -configuration Debug -destination "id=$UDID" -derivedDataPath build -skipMacroValidation -skipPackagePluginValidation \
    -allowProvisioningUpdates CODE_SIGN_STYLE=Automatic DEVELOPMENT_TEAM="$TEAM" CODE_SIGN_IDENTITY="Apple Development" \
    SWIFT_OPTIMIZATION_LEVEL=-O GCC_OPTIMIZATION_LEVEL=s SWIFT_ACTIVE_COMPILATION_CONDITIONS='$(inherited) DEBUG MELO_ZOEKEN' build \
    | grep -E "error:|BUILD" || true
  APP=build/Build/Products/Debug-iphoneos/MeloProef.app
  [ -d "$APP" ] || { echo "Bouwen mislukt."; exit 1; }
  xcrun devicectl device install app --device "$TOESTEL" "$APP" >/dev/null
fi
BRIEF="Gemeente Utrecht. Onderwerp: aanslag gemeentelijke belastingen 2026. Geachte heer De Vries, op 3 maart 2026 hebben wij u de aanslag gestuurd. U heeft het bedrag van € 412,60 nog niet betaald. Wij vragen u het bedrag binnen 14 dagen over te maken op NL16 TEST 1234 5670 00 onder vermelding van aanslagnummer 8841 2290 1133. Betaalt u niet op tijd, dan sturen wij een dwangbevel en komen er kosten bij. Datum: 20 oktober 2026. Wat moet ik hiermee doen?"
VRAGEN="${VRAGEN:-Hoi, wie ben jij?|Zet morgen om 15:00 de tandarts in mijn agenda|Hoeveel is 15% van 240?|Wie won de Tour de France van 2025?|$BRIEF|Ik slaap al weken slecht door stress over mijn studie.|Mijn vriend en ik hebben steeds ruzie over het huishouden. Hoe pak ik dat aan?}"
script -q /dev/null xcrun devicectl device process launch --device "$TOESTEL" --terminate-existing --console -- eu.kamelo.melo \
  -geenAI toestel -chat -losseVragen -planAutoJa -zoekAan -zoekAutoJa -autoVragen "$VRAGEN" < /dev/null 2>&1 | tee build/klein/uitvoer.txt | grep --line-buffered -E "^\[klein\]|^\[Proef\]|^V: |^A: " &
LEES=$!
# Wachten tot alle vragen klaar zijn (of 15 minuten).
for i in $(seq 1 450); do grep -q "\[Proef\] klaar" build/klein/uitvoer.txt 2>/dev/null && break; sleep 2; done
kill $LEES 2>/dev/null || true
rm -rf build/klein/proef
xcrun devicectl device copy from --device "$TOESTEL" --domain-type appDataContainer --domain-identifier eu.kamelo.melo \
  --source Documents/proef --destination build/klein/proef >/dev/null 2>&1 || true
echo "Uitslag: build/klein/uitvoer.txt, screenshots in build/klein/proef/"
