#!/bin/sh
# Toetst Bezig, de kaart met de poort, de bon en de balk (23 nov, Mobbin), en tekent ze zonder venster naar bewijs-mobbin/ (licht
# en donker, nl en de).   sh toets-kaart.sh   TALEN="nl de fr" sh toets-kaart.sh
set -e
cd "$(dirname "$0")"
mkdir -p .toets bewijs-mobbin
swiftc -O -parse-as-library -D TOETS -target arm64-apple-macos26.0 toets-kaart.swift MeloKleur.swift Bezig.swift Bon.swift StartDag.swift MailTerug.swift Stappen.swift Goedkeuring.swift GoedkeuringRegels.swift BuitenDeApp.swift Beweging.swift MeloOrb.swift Talen.swift MailRegels.swift TreinRit.swift Connectors.swift Google.swift AgendaActies.swift Sleutelkast.swift Ruimte.swift MailPeriode.swift MailActies.swift Herkomst.swift AppleNotities.swift Poort.swift Uitgang.swift Oplichting.swift Buitenschoon.swift Geheimfilter.swift Startpoort.swift JouwRegels.swift Geschiedenis.swift MuseOpslag.swift Keurder.swift -o .toets/toets-kaart
for t in ${TALEN:-nl de}; do
  MELO_ZONDER_VENSTER=1 MELO_TALEN="$(pwd)/Talen" TZ=Europe/Amsterdam ./.toets/toets-kaart -AppleLanguages "($t)" || exit 1
done
