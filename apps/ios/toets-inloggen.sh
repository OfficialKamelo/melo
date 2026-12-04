#!/bin/sh
# Toetst inloggen na Face ID (stap 12-ios): kaart, Face ID per login, exacte site, nooit banken, wachtwoord nooit in de uitvoer.
set -e
cd "$(dirname "$0")"
uit=$(mktemp -d)/toets-inloggen
swiftc -O -parse-as-library -o "$uit" toets-inloggen.swift App/Kluis.swift App/KluisInvullen.swift Gedeeld/Webregels.swift Gedeeld/Productbron.swift \
  Gedeeld/MuseOpslag.swift App/Webzandbak.swift App/Webklusjes.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Oplichting.swift Gedeeld/Herkomst.swift Gedeeld/Startpoort.swift Gedeeld/JouwRegels.swift Gedeeld/Sleutelkast.swift
"$uit"
