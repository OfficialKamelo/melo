#!/bin/sh
# Toetst de logica van de app zelf (App/ en Gedeeld/) in de simulator, zonder scherm: Over jou (bron, gevoelig, alleen eigen
# woorden), documenten opknippen, Mijn papieren (FTS5) en de ingang "Vraag Melo" (vangnet). Bouwt toets-app.swift met alle
# bronnen van de app behalve App.swift, voor de simulator, en draait het met simctl spawn (de app zelf blijft onaangeroerd).
#   sh toets-app.sh            alles
#   sh toets-app.sh overjou    alleen één deel (overjou, documenten, papieren, intenties)
# Nodig: Xcode 26 en een opgestarte simulator (iOS 26).
set -e
cd "$(dirname "$0")"
SIM=$(xcrun simctl list devices booted -j | python3 -c 'import json,sys
d=[x for r in json.load(sys.stdin)["devices"].values() for x in r if x["state"]=="Booted"]
v=[x for x in d if x["name"]=="iPhone 17 Pro"] or d
print(v[0]["udid"] if v else "")')
[ -n "$SIM" ] || { echo "Start eerst een simulator (iPhone 17 Pro, iOS 26)."; exit 1; }
SDK=$(xcrun --sdk iphonesimulator --show-sdk-path)
mkdir -p build/toets; rm -f build/toets/app
BRONNEN="$(ls App/*.swift Gedeeld/*.swift | grep -v '^App/App.swift$') Widget/NieuweVraag.swift Widget/GesprekActiviteit.swift"
# Gemma (App/GrootModel.swift, App/KleinModel.swift) gebruikt MLX uit Swift-pakketten. Die bouwt Xcode één keer in build/dd
# (als .o en .swiftmodule); deze toets linkt daartegen. Een ander build-pad: MELO_DD=...
PAKKET=""
if grep -qs '^import MLX' $BRONNEN; then
  DD="${MELO_DD:-build/dd}"
  PROD="$DD/Build/Products/Debug-iphonesimulator"
  if [ ! -f "$PROD/MLX.o" ]; then
    echo "Swift-pakketten bouwen in $DD (eenmalig, een paar minuten)…"
    xcodebuild -project MeloProef.xcodeproj -scheme MeloProef -configuration Debug -destination "generic/platform=iOS Simulator" \
      -derivedDataPath "$DD" CODE_SIGNING_ALLOWED=NO -skipMacroValidation -skipPackagePluginValidation build > build/toets/pakketten.log 2>&1 || { tail -20 build/toets/pakketten.log; exit 1; }
  fi
  DD=$(cd "$DD" && pwd -P); PROD="$DD/Build/Products/Debug-iphonesimulator"
  KAARTEN=""
  for m in $(find "$DD/SourcePackages/checkouts" -path '*/include/module.modulemap' -not -path '*/Benchmarks/*' -not -path '*/swift-syntax/*'); do
    KAARTEN="$KAARTEN -Xcc -fmodule-map-file=$m -Xcc -I$(dirname "$m")"
  done
  # C-doelen zonder eigen include/module.modulemap (cLogSupport, yyjson): de kaart die Xcode maakte.
  for m in "$DD"/Build/Intermediates.noindex/GeneratedModuleMaps-iphonesimulator/*.modulemap; do
    [ -e "$PROD/$(basename "$m" .modulemap).swiftmodule" ] || KAARTEN="$KAARTEN -Xcc -fmodule-map-file=$m"
  done
  PAKKET="-I $PROD -I $DD/Build/Intermediates.noindex/GeneratedModuleMaps-iphonesimulator $KAARTEN $(ls "$PROD"/*.o) -lc++ -framework Metal -framework Accelerate"
  # Macro's (MLXHuggingFaceMacros) draaien als programma op de Mac zelf.
  for x in "$DD"/Build/Products/Debug/*Macros; do [ -x "$x" ] && PAKKET="$PAKKET -load-plugin-executable $x#$(basename "$x")"; done
fi
# shellcheck disable=SC2086
swiftc -parse-as-library -sdk "$SDK" -target arm64-apple-ios26.4-simulator -D MELO_ZOEKEN -D DEBUG -suppress-warnings \
  toets-app.swift $BRONNEN $PAKKET -o build/toets/app 2>&1 | grep -v "incompatible-sysroot" || true
[ -x build/toets/app ] || { echo "Bouwen mislukt."; exit 1; }
# -geenFaceID: Over jou wissen zonder Face ID (alleen in deze toets; de app kent dezelfde proefvlag).
xcrun simctl spawn "$SIM" "$PWD/build/toets/app" -geenFaceID "$@"
