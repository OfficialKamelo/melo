#!/bin/sh
# De borden van 23 nov (Mobbin): toetst Bezig, de kaart met de poort, de bon en de balk, en tekent ze zonder venster en zonder
# simulator naar bewijs-mobbin/ (licht en donker, nl en de).   sh toets-borden.sh   TALEN="nl de fr" sh toets-borden.sh
set -e
cd "$(dirname "$0")"
mkdir -p .toets bewijs-mobbin
swiftc -O -parse-as-library -D TOETS -target arm64-apple-macos26.0 toets-borden.swift Gedeeld/Geheimfilter.swift Gedeeld/Buitenschoon.swift Gedeeld/TweeStapTip.swift Gedeeld/MuseOpslag.swift Gedeeld/Geschiedenis.swift toets-borden-meer.swift App/MeloKleur.swift App/Bezig.swift App/Bon.swift App/StartDag.swift App/EersteStartDelen.swift Gedeeld/Stappen.swift App/Goedkeuring.swift App/Ruimte.swift Gedeeld/Beweging.swift Gedeeld/MeloOrb.swift Gedeeld/GoedkeuringRegels.swift harnas/meeschalend-toets.swift Gedeeld/NepIMAP.swift Gedeeld/Talen.swift Gedeeld/Poort.swift Gedeeld/Uitgang.swift Gedeeld/Oplichting.swift Gedeeld/Startpoort.swift Gedeeld/JouwRegels.swift Gedeeld/MailRegels.swift Gedeeld/TreinRit.swift Gedeeld/Connectors.swift Gedeeld/MeloRegio.swift Gedeeld/Google.swift Gedeeld/AgendaActies.swift Gedeeld/Sleutelkast.swift Gedeeld/Mailbronnen.swift Gedeeld/MailZoeken.swift Gedeeld/MailPeriode.swift Gedeeld/MailActies.swift Gedeeld/Eml.swift Gedeeld/ContactGegevens.swift Gedeeld/Herkomst.swift $EXTRA Gedeeld/Keurder.swift -o .toets/toets-borden
for t in ${TALEN:-nl de}; do
  MELO_ZONDER_VENSTER=1 MELO_TALEN="$(pwd)/Talen" TZ=Europe/Amsterdam ./.toets/toets-borden -AppleLanguages "($t)" || exit 1
done
