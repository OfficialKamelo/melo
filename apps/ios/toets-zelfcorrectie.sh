#!/bin/sh
# Zelfverbetering en agenda boven presentatie (23 nov). sh toets-zelfcorrectie.sh
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-zelfcorrectie"
swiftc -O -parse-as-library -o "$uit" toets-zelfcorrectie.swift Gedeeld/Zelfcorrectie.swift App/Bestanden.swift App/BestandenPdf.swift App/BestandenOffice.swift \
  Gedeeld/Schrijfstijl.swift Gedeeld/Gespreksvorm.swift Gedeeld/Notitie.swift Gedeeld/MeloGesprek.swift Gedeeld/EerderZoeken.swift Gedeeld/MeloRegio.swift Gedeeld/Termijnen.swift Gedeeld/Korter.swift Gedeeld/Modelgrens.swift Gedeeld/KaartTaal.swift Gedeeld/Vlucht.swift Gedeeld/Reizen.swift Gedeeld/Openingstijden.swift Gedeeld/ContactGegevens.swift Gedeeld/TreinRit.swift Gedeeld/Vondsten.swift Gedeeld/SoepelLezen.swift Gedeeld/Router.swift Gedeeld/Sessie.swift Gedeeld/Beweging.swift Gedeeld/Stappen.swift Gedeeld/Kennis.swift Gedeeld/Beeld.swift Gedeeld/Talen.swift Gedeeld/Rekenen.swift Gedeeld/Bronsteun.swift Gedeeld/Herkomst.swift Gedeeld/Hulplijn.swift
"$uit" -AppleLanguages "(${TAAL:-nl})"
