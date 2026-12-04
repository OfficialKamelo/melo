#!/bin/sh
# Toetst de pagina Agent (Gedeeld/Agent.swift, Taakjournaal.recent; gelijk aan de Mac). Een eigen sqlite in een tijdelijke map.
set -e
cd "$(dirname "$0")"
uit=$(mktemp -d)/toets-agent
swiftc -O -D TOETS -parse-as-library -o "$uit" toets-agent.swift Gedeeld/Agent.swift Gedeeld/Taakjournaal.swift Gedeeld/Taakvoorstel.swift Gedeeld/Mandje.swift Gedeeld/Reizen.swift Gedeeld/Talen.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Oplichting.swift Gedeeld/Herkomst.swift Gedeeld/Startpoort.swift Gedeeld/JouwRegels.swift
"$uit" -AppleLanguages "(nl)"
