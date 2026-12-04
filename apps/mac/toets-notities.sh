#!/bin/sh
# Toetst het herkennen van notities (Notitie.swift) en de AppleScript-teksten voor Notities (AppleNotities.swift).
# En de scripts voor Mail.app (MailAppleScript.swift Buitenschoon.swift Geheimfilter.swift Herkomst.swift Talen.swift). Draait geen enkel script: Notities en Mail gaan niet open.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-notities"
swiftc -O -parse-as-library Keurder.swift Poort.swift Uitgang.swift Oplichting.swift Startpoort.swift JouwRegels.swift -o "$uit" toets-notities.swift Notitie.swift AppleNotities.swift MailAppleScript.swift Buitenschoon.swift Geheimfilter.swift Herkomst.swift Talen.swift
"$uit"
