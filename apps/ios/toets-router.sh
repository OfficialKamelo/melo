#!/bin/sh
# Toetst de router "intentie eerst" (Gedeeld/Intentie.swift, Uitvoering.swift, IntentieWoorden.swift, 16 nov 2026): het
# voorstel van een nagebootste kiezer en van de woordregels, de effecten per koppeling, de rechten vlak voor elke aanroep,
# en de echte mailweg (MailRoute + Connectors.vastMetKaarten) met een nagebootste Graph die elk verzoek bijhoudt.
# Zonder netwerk, zonder inloggen, zonder de echte Sleutelhanger, zonder venster.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -D TOETS -target arm64-apple-macos26.0 toets-router.swift Gedeeld/Geheimfilter.swift Gedeeld/Buitenschoon.swift Gedeeld/TweeStapTip.swift Gedeeld/Intentie.swift Gedeeld/Uitvoering.swift Gedeeld/IntentieWoorden.swift Gedeeld/NepIMAP.swift Gedeeld/Talen.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Oplichting.swift Gedeeld/Startpoort.swift Gedeeld/JouwRegels.swift Gedeeld/MailRegels.swift Gedeeld/TreinRit.swift Gedeeld/Connectors.swift Gedeeld/MeloRegio.swift Gedeeld/Google.swift Gedeeld/AgendaActies.swift Gedeeld/Sleutelkast.swift harnas/meeschalend-toets.swift App/Ruimte.swift Gedeeld/Mailbronnen.swift Gedeeld/MailZoeken.swift Gedeeld/MailPeriode.swift Gedeeld/MailActies.swift Gedeeld/Eml.swift Gedeeld/ContactGegevens.swift Gedeeld/Herkomst.swift Gedeeld/Keurder.swift -o .toets/toets-router
MELO_ZONDER_VENSTER=1 TZ=Europe/Amsterdam ./.toets/toets-router -AppleLanguages "(nl)"
