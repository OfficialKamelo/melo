#!/bin/sh
# Schermen voor het tabsblok op kamelo.eu (SiteSchermen.swift), Engels en Nederlands: sh site-schermen.sh [map]
# Daarna voor de site: sips -s format jpeg -s formatOptions 82 -Z 1800 <png> --out kamelo-website/assets/mac/tabs/<naam>.jpg
set -e
cd "$(dirname "$0")"
UIT="${1:-.toets/site}"; mkdir -p "$UIT" .toets
BRONNEN=$(ls *.swift | grep -vE '^(toets.*|maak-.*|venster|Winkelfotos|Zelftoets|Updates|Gemma|NaarApps|Voorbeeld)\.swift$')
swiftc -O -parse-as-library -D VOORBEELD -D SITE -D MELO_WHATSAPP -D MELO_DIRECT -target arm64-apple-macos26.0 $BRONNEN -o .toets/site-schermen
./.toets/site-schermen "$UIT" -AppleLanguages "(en)" -AppleLocale en_US
./.toets/site-schermen "$UIT" -AppleLanguages "(nl)" -AppleLocale nl_NL
