#!/bin/sh
# Toets 112 op de Mac (17 nov 2026): beroerte en pijn op de borst → altijd eerst Bel nu 112, in code (Chat.isAcuut, Chat.send).
# Zelfde zinnen als melo-ios toets-112.sh (V021, V029 en V077 uit die harnas/toets1000). Licht: swiftc, geen model, geen venster.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
L=$(sh toets-lijst.sh)
swiftc -D TOETS -O -parse-as-library -enable-bare-slash-regex -D MELO_TOETS -target arm64-apple-macos26.0 toets-112.swift $L -o .toets/toets-112 2>&1 | grep -E "error" | sort -u | head -20
MELO_ZONDER_VENSTER=1 MELO_TALEN="$(pwd)/Talen" ./.toets/toets-112 -AppleLanguages "(nl)"
