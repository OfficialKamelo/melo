#!/bin/sh
# Toetst de regels van Melo meldt zich zelf (Voorstellen.swift: botsingen, vluchten, pakketjes, abonnementen, ja/nee).
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-voorstel"
swiftc -O -parse-as-library Herkomst.swift Keurder.swift Buitenschoon.swift Geheimfilter.swift -o "$uit" toets-voorstel.swift Voorstellen.swift Poort.swift Uitgang.swift Oplichting.swift Startpoort.swift JouwRegels.swift Dringend.swift Betalen.swift Talen.swift Koppelingen.swift AppleMuziek.swift Rit.swift Rekenen.swift
"$uit"
