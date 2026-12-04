#!/bin/sh
# Blinde toets voor de vier Laya-ideeën (AllesZoeken, KlaarKaart, Voorkeuren, Samenhang). Zonder venster, zonder netwerk.
#   sh toets-laya-blind.sh                       (app-bestanden in deze map)
#   SRC=../werkmap sh toets-laya-blind.sh        (app-bestanden elders)
#   EXTRA="$SRC/Samenvoegen.swift" sh ...        (Mac: extra bestanden die de app-bestanden nodig hebben)
#   WILLEKEUR_ZAAD=123 WILLEKEUR_AANTAL=5000 sh toets-laya-blind.sh   dezelfde run opnieuw, of langer
set -e
cd "$(dirname "$0")"
SRC="${SRC:-.}"
EXTRA="${EXTRA:-}"
mkdir -p .toets
# shellcheck disable=SC2086
MELO_TOETS=1 nice -n 15 swiftc -O -parse-as-library -target arm64-apple-macos26.0 \
  toets-laya-blind.swift Willekeur.swift \
  "$SRC/AllesZoeken.swift" "$SRC/Samenhang.swift" "$SRC/Voorkeuren.swift" "$SRC/KlaarKaart.swift" \
  "$SRC/Ophalen.swift" "$SRC/Vervangen.swift" "$SRC/Talen.swift" $EXTRA \
  -o .toets/toets-laya-blind
MELO_TOETS=1 MELO_ZONDER_VENSTER=1 ./.toets/toets-laya-blind
