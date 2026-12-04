#!/bin/sh
# Toetst betalen met je kaart (Kaartbetalen.swift): schakelaar uit, geen ja, geen Touch ID, ja + Touch ID met bon, bedrag dat
# verandert, boven het maximum, cadeaukaart, verboden sites, geen kaart. Nep-winkels, nepkaart in het geheugen, geen venster.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-betalenkaart.swift Kaartbetalen.swift Oplichting.swift Geschiedenis.swift MuseOpslag.swift Mandje.swift Webregels.swift Webzandbak.swift Webklusjes.swift Kluis.swift Sleutelkast.swift KluisInvullen.swift Poort.swift Uitgang.swift Herkomst.swift Buitenschoon.swift Geheimfilter.swift Startpoort.swift JouwRegels.swift -o .toets/toets-betalenkaart
./.toets/toets-betalenkaart
