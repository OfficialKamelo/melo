#!/bin/sh
# Maakt App/MeloUIPrompt.swift (iPhone) of MeloUIPrompt.swift (Mac) opnieuw uit openui/melo-catalogus.mjs, met de CLI van OpenUI
# (`openui generate`, @openuidev/cli 0.6.3 en @openuidev/lang-core 1.2.0, MIT, thesysdev/openui commit 2d9a646f0018).
# Installeert in een tijdelijke map, zonder install-scripts (die sturen telemetrie) en met DO_NOT_TRACK=1 en --no-telemetry.
# Geen observability-cloud, geen gateway. Gebruik: sh maak-openui-prompt.sh
set -e
cd "$(dirname "$0")"
if [ -f App/AltijdKluis.swift ]; then UIT=App/MeloUIPrompt.swift; else UIT=MeloUIPrompt.swift; fi
W="${TMPDIR:-/tmp}/melo-openui-cli"
mkdir -p "$W"
export DO_NOT_TRACK=1 OPENUI_TELEMETRY_DISABLED=1
if [ ! -x "$W/node_modules/.bin/openui" ]; then
  (cd "$W" && echo '{"name":"melo-openui-prompt","private":true,"type":"module"}' > package.json &&
    npm install --ignore-scripts --no-audit --no-fund --silent @openuidev/cli@0.6.3 @openuidev/lang-core@1.2.0 zod@4.6.7 >/dev/null)
fi
cp openui/melo-catalogus.mjs "$W/melo-catalogus.mjs"
(cd "$W" && ./node_modules/.bin/openui --no-telemetry generate melo-catalogus.mjs --no-interactive --out prompt.txt >/dev/null)
node openui/zet-in-swift.mjs "$W/prompt.txt" > "$UIT.nieuw"
mv "$UIT.nieuw" "$UIT"
echo "geschreven: $UIT"
