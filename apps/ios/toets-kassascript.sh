#!/bin/sh
# Toetst de scripts van de kassa (Kassascript in Gedeeld/Kaartbetalen.swift): domein van je tik, velden buiten het venster.
# Op de Mac in een WKWebView zonder scherm, nep-kassa's onder melotoets://. Review van de betaalcode 29 nov, punt 2 en 4.
set -e
cd "$(dirname "$0")"
uit=$(mktemp -d)/toets-kassascript
swiftc -O -parse-as-library -o "$uit" toets-kassascript.swift Gedeeld/Kaartbetalen.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Oplichting.swift \
  Gedeeld/Herkomst.swift Gedeeld/Buitenschoon.swift Gedeeld/Geheimfilter.swift Gedeeld/JouwRegels.swift Gedeeld/Startpoort.swift Gedeeld/Mandje.swift \
  Gedeeld/Sleutelkast.swift Gedeeld/Talen.swift
"$uit" -AppleLanguages "(nl)"
