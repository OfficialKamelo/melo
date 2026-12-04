#!/bin/sh
# Toetst Connectors (Connectors.swift): mailvragen herkennen en het antwoord van Microsoft lezen. Zonder netwerk of inloggen.
# 15 nov: Google.swift en Ruimte.swift erbij, en Proef (uit Koppelingen.swift) als los stukje, anders bouwde de toets niet.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-connectors.swift Talen.swift MailRegels.swift TreinRit.swift Connectors.swift Google.swift AgendaActies.swift Sleutelkast.swift JouwRegels.swift Poort.swift Uitgang.swift Oplichting.swift Buitenschoon.swift Geheimfilter.swift Startpoort.swift Ruimte.swift MailPeriode.swift Herkomst.swift Keurder.swift -o .toets/toets-connectors
./.toets/toets-connectors -AppleLanguages "(${TAAL:-nl})"
