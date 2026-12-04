#!/bin/sh
# Toets voor de kluis (Kluis.swift, KluisInvullen.swift, 15 nov 2026). Zonder venster en zonder Dock-icoon; raakt je keychain,
# agenda, mail, Safari en Melo-map niet aan (geheimen in het geheugen, nep-websites). ~1 minuut.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-kluis.swift Geheimfilter.swift Buitenschoon.swift Kluis.swift Sleutelkast.swift KluisInvullen.swift Webregels.swift Webzandbak.swift Webklusjes.swift Poort.swift Uitgang.swift Oplichting.swift Herkomst.swift Startpoort.swift JouwRegels.swift Keurder.swift -o .toets/toets-kluis
./.toets/toets-kluis "$@"
