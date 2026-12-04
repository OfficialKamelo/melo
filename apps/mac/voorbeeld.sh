#!/bin/sh
# Plaatjes van de schermen (zonder schermopname), licht en donker: sh voorbeeld.sh [map]
set -e
cd "$(dirname "$0")"
mkdir -p "${1:-.toets}"
# WHATSAPP=1: als de kamelo.eu-versie (met WhatsApp in Instellingen), gekoppeld en met Pro als voorbeeld.
# Alle bronbestanden van Melo.app, behalve de toetsen en hulpprogramma's (de vaste lijst liep achter, 24 okt).
# KluisLijnTinfoil gebruikt het pakket Tinfoil, dat swiftc niet laadt: VoorbeeldKluis.swift neemt zijn plaats in (28 nov).
BRONNEN=$(ls *.swift | grep -vE '^(toets.*|maak-.*|venster|Winkelfotos|Zelftoets|Updates|Gemma|NaarApps|KluisLijnTinfoil|VozOor|Dicteren|DicteerToets|Opschonen|EigenBeeld|MCP|Herkenner|Veiligheid|Specialisten|Afmelden|MijnMappen|MijnMappenMelo|MijnMappenChat|MijnMappenScherm)\.swift$')   # de bestanden van alleen project-direct.yml (pakketten)
EXTRA=""; [ -n "$WHATSAPP" ] && EXTRA="-D MELO_WHATSAPP -D MELO_DIRECT"
[ -n "$WHATSAPP" ] && defaults write voorbeeld whatsappGekoppeld -bool true && defaults write voorbeeld whatsappPro -bool true && defaults write voorbeeld whatsappKanAppen -bool true && defaults write voorbeeld waVoorstel -bool true && defaults write voorbeeld waVoorstelMail -bool true
swiftc -O -parse-as-library -enable-bare-slash-regex -D VOORBEELD $EXTRA -target arm64-apple-macos26.0 $BRONNEN -o .toets/voorbeeld
./.toets/voorbeeld "${1:-.toets}"
