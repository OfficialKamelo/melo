#!/bin/sh
# Toetst de bestanden die Melo maakt (App/Bestanden*.swift) op deze Mac, zonder simulator. UIT=<map>: bestanden bewaren.
# KIJK=1: daarna van elk bestand een plaatje met Quick Look (qlmanage), in de map van UIT, om te bekijken.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-bestanden"
swiftc -O -parse-as-library -o "$uit" toets-bestanden.swift App/Bestanden.swift App/BestandenPdf.swift App/BestandenOffice.swift \
  Gedeeld/Schrijfstijl.swift Gedeeld/Gespreksvorm.swift Gedeeld/Notitie.swift Gedeeld/MeloGesprek.swift Gedeeld/EerderZoeken.swift Gedeeld/MeloRegio.swift Gedeeld/Termijnen.swift Gedeeld/Korter.swift Gedeeld/Modelgrens.swift Gedeeld/KaartTaal.swift Gedeeld/Vlucht.swift Gedeeld/Reizen.swift Gedeeld/Openingstijden.swift Gedeeld/ContactGegevens.swift Gedeeld/TreinRit.swift Gedeeld/Vondsten.swift Gedeeld/SoepelLezen.swift Gedeeld/Router.swift Gedeeld/Sessie.swift Gedeeld/Beweging.swift Gedeeld/Stappen.swift Gedeeld/Kennis.swift Gedeeld/Beeld.swift Gedeeld/Talen.swift Gedeeld/Rekenen.swift Gedeeld/Bronsteun.swift Gedeeld/Herkomst.swift Gedeeld/Hulplijn.swift
if [ -n "$KIJK" ]; then UIT="${UIT:-${TMPDIR:-/tmp}/melo-bestanden-kijk}"; export UIT; fi
"$uit" -AppleLanguages "(${TAAL:-nl})"
if [ -n "$KIJK" ]; then for f in "$UIT"/*; do case "$f" in *.png) ;; *) qlmanage -t -s 900 -o "$UIT" "$f" >/dev/null 2>&1 ;; esac; done; echo "plaatjes in $UIT"; fi
