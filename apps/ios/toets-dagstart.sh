#!/bin/sh
# Toetst keuze 4 van de maker (8 nov): de dagstart als enige ochtendfunctie (Gedeeld/ProactiefRegels.swift: wordtDagstart,
# omzetting, omzetBericht, taakIsDubbel). Op de Mac, zonder netwerk en zonder model. Een paar seconden.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-dagstart.swift Gedeeld/Vlucht.swift Gedeeld/Ochtend.swift Gedeeld/ProactiefRegels.swift Gedeeld/TreinRit.swift Gedeeld/Talen.swift -o build/toets/toets-dagstart
./build/toets/toets-dagstart -AppleLanguages "(nl)"
