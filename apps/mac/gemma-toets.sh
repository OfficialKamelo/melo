#!/bin/sh
# Draait de toetsen van Melo met Gemma 4 E4B in plaats van de AI van Apple (Gemma.swift, 27 okt): dezelfde toetscode,
# gebouwd met mlx-swift-lm. Haalt Gemma eerst op zoals de app (5,2 GB, één keer) en laadt het.
#   sh gemma-toets.sh                 Over jou (toets.swift), plannen (toets-plannen.swift), beeldtoets (beeldtoets/meet.swift)
#   sh gemma-toets.sh plannen beeld   alleen die
#   sh gemma-toets.sh gesprek         vervolgvraag houdt het gesprek vast (toets-gesprek.swift)
#   sh gemma-toets.sh tegelijk        twee antwoorden tegelijk blijven heel (GemmaRij, toets-tegelijk.swift)
#   sh gemma-toets.sh specialisten    Automatisch: welke specialist, en Phi rekent + Gemma legt uit (toets-specialisten.swift)
#   sh gemma-toets.sh herkenner       EmbeddingGemma: marge van de specialist en zorgdrempels (toets-herkenner.swift)
#   sh gemma-toets.sh ophalen         Over jou ophalen: huidig tegen BM25 + EmbeddingGemma + RRF (toets-ophalen-meting.swift)
#   sh gemma-toets.sh vervangen       EmbeddingGemma: drempel waarboven Over jou een feit vervangt (toets-vervangen-vector.swift)
#   sh gemma-toets.sh samenvoegen     Gemma voegt verwante Over jou-feiten samen, de app keurt (toets-samenvoegen-meting.swift)
#   sh gemma-toets.sh oordeel         EmbeddingGemma kiest het oude feit, een taalmodel beslist (toets-vervangen-oordeel.swift)
#   sh gemma-toets.sh melomap         Gemma met de schrijftools van de Melo-map, tijdelijke map (toets-melomap-gesprek.swift)
#   sh gemma-toets.sh melomapweb      echte webzoekopdracht, daarna geen schrijftool in die beurt (toets-melomap-web.swift)
#   sh gemma-toets.sh mijnmappen      Mijn mappen: nepmap indexeren en zoeken, woorden/vector/samen (toets-mijnmappen.swift)
#   sh gemma-toets.sh bouw-toets20    alleen bouwen: de toets van 20 met Gemma (harnas/toets20-mac.swift, draai via harnas/draai-talen.sh)
#   sh gemma-toets.sh bouw-afmaken    alleen bouwen: de afmaak-toets van de takenmotor (toets-afmaken.swift, draai via toets-afmaken.sh)
#   sh gemma-toets.sh mcp             MCP: DeepWiki, een eigen echo-server en Gemma die een tool kiest (toets-mcp.swift)
set -e
cd "$(dirname "$0")"
BRONNEN=$(ls *.swift | grep -vE '^(toets.*|maak-.*|venster|Winkelfotos|Zelftoets|Updates|Voorbeeld|NaarApps)\.swift$' | sed 's#^#      - ../#')
doel() { # naam, toetsbestand
  cat <<YML
  $1:
    type: tool
    platform: macOS
    sources:
      - ../$2
$BRONNEN
    settings:
      base:
        SWIFT_ACTIVE_COMPILATION_CONDITIONS: VOORBEELD
        ENABLE_HARDENED_RUNTIME: NO
    dependencies:
      - { package: MLXSwiftLM, product: MLXLLM }
      - { package: MLXSwiftLM, product: MLXGuidedGeneration }   # afgedwongen JSON voor de takenmotor (17 nov)
      - { package: MLXSwiftLM, product: MLXLMCommon }
      - { package: MLXSwiftLM, product: MLXEmbedders }
      - { package: MLXSwiftLM, product: MLXHuggingFace }
      - { package: SwiftHuggingFace, product: HuggingFace }
      - { package: SwiftTransformers, product: Tokenizers }
      - { package: DesertAnt, product: Voz }   # VozOor.swift (dicteer overal, 9 nov)
YML
}
mkdir -p .toets   # een verse werkkopie heeft hem nog niet (31 okt)
# mlx-swift-lm op revisie 38d14938da9cd58fc1e693229ba8a03813f3e147 (3.32.3 + 18 commits, t/m #654), net als project-direct.yml:
# 3.32.3 draaide EmbeddingGemma causaal, het model wil aandacht in twee richtingen (10 nov, Mijn mappen: samen top 5 43 → 52 van 53).
DD=.toets/gemma-dd
MLXPKG="{ url: https://github.com/ml-explore/mlx-swift-lm, revision: 38d14938da9cd58fc1e693229ba8a03813f3e147 }"
# Vergelijken met de oude versie: OUDE_MLX=1 (3.32.3, eigen bouwmap .toets/gemma-dd-oud).
[ -n "$OUDE_MLX" ] && { MLXPKG="{ url: https://github.com/ml-explore/mlx-swift-lm, exactVersion: 3.32.3 }"; DD=.toets/gemma-dd-oud; [ -d $DD ] || cp -c -R .toets/gemma-dd $DD; }
{
  echo "name: GemmaToets"
  echo "options: { deploymentTarget: { macOS: \"26.0\" } }"
  echo "packages:"
  echo "  MLXSwiftLM: $MLXPKG"
  echo "  SwiftHuggingFace: { url: https://github.com/huggingface/swift-huggingface, from: 0.9.0 }"
  echo "  SwiftTransformers: { url: https://github.com/huggingface/swift-transformers, from: 1.3.0 }"
  echo "  DesertAnt: { url: https://github.com/Desert-Ant-Labs/desert-ant-core, exactVersion: 4.3.0 }"
  echo "settings: { base: { SWIFT_VERSION: \"5.0\", CODE_SIGN_IDENTITY: \"-\", CODE_SIGN_STYLE: Manual } }"
  echo "targets:"
  doel GemmaOverJou toets.swift
  doel GemmaPlannen toets-plannen.swift
  doel GemmaBeeld beeldtoets/meet.swift
  doel GemmaGesprek toets-gesprek.swift
  doel GemmaDagelijks toets-dagelijks.swift
  doel GemmaTegelijk toets-tegelijk.swift
  doel GemmaMCP toets-mcp.swift
  doel GemmaSpecialisten toets-specialisten.swift
  doel GemmaMijnMappen toets-mijnmappen.swift
  doel GemmaHerkenner toets-herkenner.swift
  doel GemmaVervangen toets-vervangen-vector.swift
  doel GemmaOphalen toets-ophalen-meting.swift
  doel GemmaOordeel toets-vervangen-oordeel.swift
  doel GemmaSamenvoegen toets-samenvoegen-meting.swift
  doel GemmaMeloMap toets-melomap-gesprek.swift
  doel GemmaMeloMapWeb toets-melomap-web.swift
  doel GemmaAfmaken toets-afmaken.swift
  doel GemmaBasis harnas/basis/toets-basis-motor.swift
  doel GemmaToets20 harnas/toets20-mac.swift
} > .toets/gemma-toets.yml
xcodegen generate -q --spec .toets/gemma-toets.yml --project .toets
for t in ${*:-overjou plannen beeld}; do
  case $t in overjou) D=GemmaOverJou;; plannen) D=GemmaPlannen;; beeld) D=GemmaBeeld;; gesprek) D=GemmaGesprek;; dagelijks) D=GemmaDagelijks;; tegelijk) D=GemmaTegelijk;; mcp) D=GemmaMCP;; specialisten) D=GemmaSpecialisten;; mijnmappen) D=GemmaMijnMappen;; herkenner) D=GemmaHerkenner;; vervangen) D=GemmaVervangen;; ophalen) D=GemmaOphalen;; oordeel) D=GemmaOordeel;; samenvoegen) D=GemmaSamenvoegen;; melomap) D=GemmaMeloMap;; melomapweb) D=GemmaMeloMapWeb;; bouw-afmaken) D=GemmaAfmaken;; bouw-basis) D=GemmaBasis;; bouw-toets20) D=GemmaToets20;; esac
  xcodebuild -project .toets/GemmaToets.xcodeproj -scheme $D -configuration Release -derivedDataPath $DD -skipMacroValidation build > .toets/gemma-$D.log 2>&1 \
    || { grep -E "error:" .toets/gemma-$D.log | head -10; echo "Bouwen mislukt ($D)."; exit 1; }
  [ $t = bouw-afmaken ] || [ $t = bouw-basis ] || [ $t = bouw-toets20 ] && continue
  echo "== $D (Gemma 4 E4B)"
  [ $D = GemmaBeeld ] && { mkdir -p .toets; swift beeldtoets/maak.swift .toets/beelden > /dev/null; ./$DD/Build/Products/Release/$D .toets/beelden || true; } \
                      || ./$DD/Build/Products/Release/$D || true
done
