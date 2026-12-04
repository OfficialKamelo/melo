#!/bin/sh
# Toetst bestanden ordenen (BestandActies.swift, 15 nov 2026): OneDrive en Dropbox nagebootst, geen netwerk.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -D TOETS -parse-as-library -target arm64-apple-macos26.0 toets-bestandacties.swift Talen.swift MailRegels.swift TreinRit.swift Connectors.swift Google.swift Sleutelkast.swift Ruimte.swift MailPeriode.swift AgendaActies.swift BestandActies.swift Herkomst.swift Poort.swift Uitgang.swift Oplichting.swift Buitenschoon.swift Geheimfilter.swift Startpoort.swift JouwRegels.swift Keurder.swift -o .toets/toets-bestandacties
TZ=Europe/Amsterdam ./.toets/toets-bestandacties -AppleLanguages "(nl)"
