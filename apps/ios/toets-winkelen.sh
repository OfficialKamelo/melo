#!/bin/sh
# Toetst winkelen en live meekijken op de iPhone (stap 11-ios): dezelfde nep-winkels als de Mac, op de Mac zonder scherm.
set -e
cd "$(dirname "$0")"
uit=$(mktemp -d)/toets-winkelen
swiftc -O -parse-as-library -o "$uit" toets-winkelen.swift Gedeeld/Webregels.swift Gedeeld/Productbron.swift Gedeeld/MuseOpslag.swift \
  App/Webzandbak.swift App/Webklusjes.swift App/Kluis.swift App/KluisInvullen.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Oplichting.swift Gedeeld/Herkomst.swift Gedeeld/Startpoort.swift Gedeeld/JouwRegels.swift Gedeeld/Sleutelkast.swift
"$uit"
