#!/bin/sh
# De gedeelde bestandenlijst voor de swiftc-toetsen die de echte Chat (Melo.swift SnelAntwoord.swift) meebouwen (15 nov 2026). Eerst had elk
# script een eigen lijst; kwam er in de app een bestand bij, dan brak het ene script na het andere stilletjes (toets.sh sinds
# 14 nov: Vlucht, ContactKaart, Interactief, TreinKaart, Allergie). Nu staat de lijst één keer in toets-lijst.txt.
# Gebruik in een toets: L=$(sh toets-lijst.sh [extra.swift …]); swiftc … toets-x.swift $L -o …
# Extra bestanden komen erbij, dubbele vallen weg. Bouwt een toets niet meer omdat de app een nieuw bestand gebruikt: zet het
# in toets-lijst.txt (één regel per bestand), niet in het script.
cd "$(dirname "$0")"
{ cat toets-lijst.txt; for x in "$@"; do echo "$x"; done; } | awk 'NF && !gezien[$0]++' | tr '\n' ' '
