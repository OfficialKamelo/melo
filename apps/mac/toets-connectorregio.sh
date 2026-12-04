#!/bin/sh
# Toetst ConnectorRegio (ConnectorRegio.swift): de volgorde van de connectors per land, zes boven Meer, niets weg.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -D TOETS -parse-as-library -target arm64-apple-macos26.0 toets-connectorregio.swift ConnectorRegio.swift Talen.swift MailRegels.swift TreinRit.swift Connectors.swift Google.swift AgendaActies.swift Sleutelkast.swift JouwRegels.swift Poort.swift Uitgang.swift Oplichting.swift Buitenschoon.swift Geheimfilter.swift Startpoort.swift Ruimte.swift MailPeriode.swift Herkomst.swift Keurder.swift -o .toets/toets-connectorregio
MELO_ZONDER_VENSTER=1 ./.toets/toets-connectorregio -AppleLanguages "(nl)"
