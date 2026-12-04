#!/bin/sh
# Afmaak-toets voor de takenmotor (Taakmotor.swift, 12 nov 2026): de 60 opdrachten uit ../afmaak-toets in een nep-wereld,
# daarna keur.py. Raakt je agenda, herinneringen, contacten, mail en Opdrachten nooit aan. Start geen app.
#   sh toets-afmaken.sh            de motor met Gemma 4 E4B en EmbeddingGemma (bouwt via gemma-toets.sh, ~5 min de eerste keer)
#   NUL=1 sh toets-afmaken.sh      nulmeting: de huidige route (Gemma met de tool plan en de Melo-map), zonder motor
#   DROOG=1 sh toets-afmaken.sh    zonder model (spiekmodel kiest de taak): alleen de regels in code, swiftc, ~1 minuut
#   AFMAAK_SET=../afmaak-toets/blind/blind.json   een andere set (zelfde nep-wereld); uitslag .toets/uitslag-motor-blind.json
#   TAAK_ADAPTER=lora/adapter   met de LoRA-adapter (stap c); uitslag .toets/uitslag-lora[-set].json
#   ALLEEN=A04,M03 of ALLEEN=X     alleen die opdrachten (of die letter); GEMMA_LOG=1: wat het model koos
set -e
cd "$(dirname "$0")"
mkdir -p .toets
export TZ=Europe/Amsterdam
AFMAAK=../afmaak-toets
if [ -n "$DROOG" ]; then
  L=$(sh toets-lijst.sh)
  swiftc -O -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-afmaken.swift Termijnen.swift Taakmotor.swift $L -o .toets/toets-afmaken
  MELO_TALEN="$(pwd)/Talen" AFMAAK_MAP=$AFMAAK ./.toets/toets-afmaken -AppleLanguages "(nl)"
  python3 $AFMAAK/keur.py .toets/uitslag-droog.json $AFMAAK/set.json
else
  sh gemma-toets.sh bouw-afmaken
  MELO_TALEN="$(pwd)/Talen" AFMAAK_MAP=$AFMAAK ./.toets/gemma-dd/Build/Products/Release/GemmaAfmaken -AppleLanguages "(nl)"
  SET=${AFMAAK_SET:-$AFMAAK/set.json}
  python3 $AFMAAK/keur.py .toets/uitslag-$([ -n "$NUL" ] && echo nul || { [ -n "$TAAK_ADAPTER" ] && echo lora || echo motor; })$([ -n "$AFMAAK_SET" ] && echo -$(basename $AFMAAK_SET .json)).json $SET
fi
