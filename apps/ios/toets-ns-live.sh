#!/bin/sh
# NS-connector tegen de echte NS (toets-ns-live.swift). De sleutel komt uit kamelo.env (NS_API_KEY1) en wordt niet getoond.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -D DEBUG -parse-as-library -target arm64-apple-macos26.0 toets-ns-live.swift Gedeeld/Geheimfilter.swift Gedeeld/Buitenschoon.swift Gedeeld/TweeStapTip.swift Gedeeld/Talen.swift Gedeeld/MailRegels.swift Gedeeld/TreinRit.swift Gedeeld/Connectors.swift Gedeeld/MeloRegio.swift Gedeeld/Google.swift Gedeeld/AgendaActies.swift Gedeeld/JouwRegels.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Oplichting.swift Gedeeld/Startpoort.swift Gedeeld/Sleutelkast.swift harnas/meeschalend-toets.swift App/Ruimte.swift Gedeeld/Mailbronnen.swift Gedeeld/MailZoeken.swift Gedeeld/MailPeriode.swift Gedeeld/Eml.swift Gedeeld/Herkomst.swift Gedeeld/ContactGegevens.swift Gedeeld/Keurder.swift -o .toets/toets-ns-live
MELO_NS_SLEUTEL="$(node --input-type=module -e "import { readEnv } from '${KAMELO_EXT:-$HOME/KAMELO}/tools/env.mjs'; process.stdout.write((readEnv() || {}).NS_API_KEY1 || '')")" ./.toets/toets-ns-live -AppleLanguages "(nl)"
