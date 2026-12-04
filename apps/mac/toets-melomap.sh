#!/bin/sh
# Toetst MeloMap.swift: de ene Melo-map (indeling, namen, nooit dubbel, grens, Doe het). In een tijdelijke map.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-melomap"
swiftc -O -parse-as-library -D MELO_DIRECT -D TOETS Keurder.swift -o "$uit" toets-melomap.swift Geheimfilter.swift Buitenschoon.swift MeloMap.swift Poort.swift Uitgang.swift Oplichting.swift Herkomst.swift Startpoort.swift JouwRegels.swift Talen.swift
"$uit"
