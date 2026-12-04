#!/bin/sh
# Toetst betalen met je kaart (Gedeeld/Kaartbetalen.swift en de poort; kaart-betalen-ios): de kaart, de volgorde, waar niet,
# het bedrag, de controle vlak voor het invullen, het begin en de poort. Geen venster, geen internet, geen Sleutelhanger.
set -e
cd "$(dirname "$0")"
uit=$(mktemp -d)/toets-betalenkaart
swiftc -O -parse-as-library -o "$uit" toets-betalenkaart.swift Gedeeld/Kaartbetalen.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Herkomst.swift Gedeeld/Buitenschoon.swift Gedeeld/Geheimfilter.swift Gedeeld/JouwRegels.swift Gedeeld/Startpoort.swift Gedeeld/Oplichting.swift Gedeeld/Mandje.swift Gedeeld/Sleutelkast.swift Gedeeld/Talen.swift
"$uit" -AppleLanguages "(nl)"
