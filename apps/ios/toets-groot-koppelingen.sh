#!/bin/sh
# Grote gegenereerde toets (harnas 5 nov): connectorvragen herkennen, opdrachten aan een AI in mail (Herkomst), reis- en
# fotovragen. Bouwt voor de iOS-simulator met Connectors + Koppelingen samen. Leest niets uit Contacten, Foto's of Kaarten.
# Uitslag: harnas/uitslagen/groot-koppelingen-ruw.txt. Gebruik een eigen simulator (SIM=<udid>).
set -e
cd "$(dirname "$0")"
mkdir -p build/toets harnas/uitslagen
xcrun --sdk iphonesimulator swiftc -O -parse-as-library -target arm64-apple-ios26.0-simulator \
  toets-groot-koppelingen.swift App/MailVoorstellen.swift Gedeeld/MeloGezicht.swift Gedeeld/ConnectorRegio.swift Gedeeld/TweeStapTip.swift Gedeeld/Connectors.swift Gedeeld/MeloRegio.swift Gedeeld/Google.swift Gedeeld/AgendaActies.swift Gedeeld/Sleutelkast.swift App/Ruimte.swift Gedeeld/TreinRit.swift Gedeeld/MailRegels.swift Gedeeld/Mailbronnen.swift Gedeeld/Keurder.swift Gedeeld/Poort.swift Gedeeld/Startpoort.swift Gedeeld/JouwRegels.swift Gedeeld/MailZoeken.swift Gedeeld/MailPeriode.swift Gedeeld/Eml.swift Gedeeld/Koppelingen.swift Gedeeld/AppleMuziek.swift Gedeeld/OpenData.swift Gedeeld/OpenDataHaal.swift Gedeeld/Allergie.swift Gedeeld/Voorvraag.swift Gedeeld/ContactGegevens.swift Gedeeld/Herkomst.swift Gedeeld/Spreektekst.swift Gedeeld/Supertonic.swift Gedeeld/Stembron.swift Gedeeld/Beweging.swift Gedeeld/Spraak.swift Gedeeld/Opschonen.swift Gedeeld/Stem.swift Gedeeld/Voorlezen.swift \
  Gedeeld/Talen.swift Gedeeld/Tekstgrootte.swift -o build/toets/toets-groot-koppelingen
xcrun simctl spawn ${SIM:-booted} "$(pwd)/build/toets/toets-groot-koppelingen" -AppleLanguages "(${TAAL:-nl})" < /dev/null \
  | tee harnas/uitslagen/groot-koppelingen-ruw.txt
