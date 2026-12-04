#!/bin/sh
# De kaart "Koppel <connector>" op de Mac (17 nov 2026, KoppelKaart.swift, KoppelKaartView.swift), gelijk met melo-ios: Koppel →
# de vraag precies één keer, Niet nu → nooit, na 10 minuten → nooit, afgebroken/mislukt → kaart blijft. Tekent de kaart zonder
# venster naar .toets/koppelkaart-*.png. Zonder netwerk, inloggen, Sleutelhanger of venster.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -D TOETS -parse-as-library -target arm64-apple-macos26.0 toets-koppelkaart.swift KoppelKaart.swift Beweging.swift KoppelKaartView.swift Talen.swift MailRegels.swift TreinRit.swift Connectors.swift Google.swift Sleutelkast.swift Ruimte.swift MailPeriode.swift MailActies.swift Herkomst.swift AppleNotities.swift Poort.swift Uitgang.swift Oplichting.swift Buitenschoon.swift Geheimfilter.swift Startpoort.swift JouwRegels.swift AgendaActies.swift GitHubActies.swift BestandActies.swift ChatRoute.swift AppleMuziek.swift Notitie.swift Intentie.swift Keurder.swift -o .toets/toets-koppelkaart
MELO_ZONDER_VENSTER=1 TZ=Europe/Amsterdam ./.toets/toets-koppelkaart -AppleLanguages "(nl)"
