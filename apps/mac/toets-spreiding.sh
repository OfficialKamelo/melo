#!/bin/sh
# Toets spreiding (30 nov 2026): Taken.spreiding(op:zaad:) en Taken.volgende(_:na:) rond de verschoven beurt van 07:00.
# Aparte toetsschrijver (docs/testen/TOETS-EERST.md). Geen netwerk, geen model, geen agenda, zonder venster.
# Echte Taken.swift + Talen.swift; Chat, Profiel, Plannen, AgendaKiezer en de decodeerhulpjes uit Geheugen zijn stubs in de toets. Tijdzone en kalender vast; het toestelzaad gaat mee als argument
# (-melo.spreiding), zodat er niets in de voorkeuren wordt geschreven.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-spreiding.swift Taken.swift Talen.swift AltijdKluis.swift Antwoordvorm.swift Denkplek.swift EigenServer.swift MeloStappen.swift Streepjes.swift TaakModel.swift DenkplekMelder.swift -o .toets/toets-spreiding
TZ=Europe/Amsterdam MELO_ZONDER_VENSTER=1 ./.toets/toets-spreiding -AppleLanguages "(nl)" -AppleLocale nl_NL -melo.spreiding 4242424242
