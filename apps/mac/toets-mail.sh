#!/bin/sh
# Mail beantwoorden en opruimen met de echte Mail (toets-mail.swift). Zet eerst een mail met een vraag in een map
# "Melo-toets" op deze Mac. Na afloop: een concept-antwoord in Mail en de mail in "Opgeruimd door Melo".
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-mail"
swiftc -O -parse-as-library -D MELO_DIRECT Keurder.swift -o "$uit" toets-mail.swift Geheimfilter.swift Buitenschoon.swift Voorstellen.swift Poort.swift Uitgang.swift Oplichting.swift Startpoort.swift JouwRegels.swift Dringend.swift Betalen.swift Meelezen.swift Antwoord.swift Talen.swift Koppelingen.swift AppleMuziek.swift Rit.swift Rekenen.swift Herkomst.swift
"$uit"
