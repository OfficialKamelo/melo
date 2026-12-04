#!/bin/sh
# Toets op de echte iPhone (5 nov 2026: "test alles aan melo, niet in een simulator maar in het echt op mijn telefoon").
# Bouwt de app zoals iphone.sh (Release, met NS-sleutel en WhatsApp) plus de XCUITest MeloToets, zet beide op de iPhone en
# laat de toets tikken en typen. Uitvoer: build-toets/<tijd>.xcresult en de bijlagen in build-toets/<tijd>/.
#   sh toets-iphone.sh                 alle toetsen
#   sh toets-iphone.sh Verken          alleen de klasse Verken (of Verken/test0Verken)
# De iPhone moet ontgrendeld blijven (Instellingen › Scherm › Automatisch slot: Nooit, tijdens de toets).
set -e
cd "$(dirname "$0")"
TEAM=XXXXXXXXXX
xcodegen generate -q
# De API-sleutel van App Store Connect (zoals testflight.sh): Xcode heeft geen account, en de toetsbundel heeft een eigen profiel nodig.
eval "$(node --input-type=module -e "
import { readEnv } from '${KAMELO_EXT:-$HOME/KAMELO}/tools/env.mjs';
const e = readEnv() || {};
console.log('KEY_ID=' + JSON.stringify(e.ASC_KEY_ID||'') + '; ISSUER=' + JSON.stringify(e.ASC_ISSUER_ID||'') + '; KEYPATH=' + JSON.stringify(e.ASC_KEY_PATH||''));
")"
MELO_NS_SLEUTEL="$(node --input-type=module -e "import { readEnv } from '${KAMELO_EXT:-$HOME/KAMELO}/tools/env.mjs'; process.stdout.write((readEnv() || {}).NS_API_KEY1 || '')" 2>/dev/null)"
NS_XC="$(mktemp -t melo-ns).xcconfig"; printf 'MELO_NS_SLEUTEL = %s\n' "$MELO_NS_SLEUTEL" > "$NS_XC"; trap 'rm -f "$NS_XC" "${NS_XC%.xcconfig}"' EXIT
LIJST=$(mktemp); xcrun devicectl list devices --json-output "$LIJST" >/dev/null 2>&1 || true
UDID=$(python3 -c 'import json,sys,os
d=json.load(open(sys.argv[1])).get("result",{}).get("devices",[])
d=[x for x in d if x.get("hardwareProperties",{}).get("platform")=="iOS" and x.get("connectionProperties",{}).get("pairingState")=="paired" and x.get("connectionProperties",{}).get("tunnelState")!="unavailable"]
w=os.environ.get("IPHONE","15 Pro").lower()
d=[x for x in d if w in (x.get("deviceProperties",{}).get("name","")+" "+x.get("hardwareProperties",{}).get("marketingName","")).lower()]
print(d[0]["hardwareProperties"]["udid"] if d else "")' "$LIJST" 2>/dev/null); rm -f "$LIJST"
[ -n "$UDID" ] || { echo "Geen iPhone gevonden. Kabel erin, ontgrendelen."; exit 1; }
WIE=""; for t in "$@"; do WIE="$WIE -only-testing:MeloToets/$t"; done
TIJD=$(date +%H%M%S); mkdir -p build-toets
xcodebuild -project MeloProef.xcodeproj -scheme MeloToets -configuration Release -destination "id=$UDID" -derivedDataPath build -xcconfig "$NS_XC" \
  -skipMacroValidation -skipPackagePluginValidation -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
  -authenticationKeyPath "$KEYPATH" -authenticationKeyID "$KEY_ID" -authenticationKeyIssuerID "$ISSUER" \
  CODE_SIGN_STYLE=Automatic DEVELOPMENT_TEAM="$TEAM" CODE_SIGN_IDENTITY="Apple Development" \
  SWIFT_ACTIVE_COMPILATION_CONDITIONS="\$(inherited) MELO_WHATSAPP MELO_ZOEKEN" \
  -resultBundlePath "build-toets/$TIJD.xcresult" $WIE test 2>&1 | grep -E "^\[Toets\]|^Test Case|: error:|^\*\* TEST|Failing tests|XCTAssert|Assertion" || true
xcrun xcresulttool export attachments --path "build-toets/$TIJD.xcresult" --output-path "build-toets/$TIJD" >/dev/null 2>&1 || true
echo "Uitvoer: build-toets/$TIJD"
# Bijlagen een leesbare naam geven (00-start.png, 00-start.boom.txt, log-….txt).
python3 - "build-toets/$TIJD" <<'PY'
import json,os,sys
d=sys.argv[1]
try: m=json.load(open(os.path.join(d,"manifest.json")))
except Exception: sys.exit()
for t in m:
  for a in t.get("attachments",[]):
    f=a["exportedFileName"]; n=a.get("suggestedHumanReadableName",f)
    n=n.replace("/","-")
    if os.path.exists(os.path.join(d,f)): os.rename(os.path.join(d,f),os.path.join(d,n))
PY
ls "build-toets/$TIJD"
