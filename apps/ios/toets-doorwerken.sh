#!/bin/sh
# Toetst wanneer Melo op de achtergrond doorwerkt (Gedeeld/DoorwerkenRegels.swift), op deze Mac. Duurt een paar seconden.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-doorwerken"
swiftc -parse-as-library -o "$uit" toets-doorwerken.swift Gedeeld/DoorwerkenRegels.swift
"$uit"

# App/Doorwerken.swift (14 nov, "'schrijf mijn week' closed de app"): elke klus krijgt een handler op precies zijn eigen
# naam vlak voor submit, en de uitkomst van register telt. Een handler op de wildcard laat submit de app stoppen.
d=App/Doorwerken.swift
fout=0
grep -q 'register(forTaskWithIdentifier: id,' "$d" || { echo "✗ register met de naam van de klus"; fout=1; }
grep -q 'guard meldAan(id) else' "$d" || { echo "✗ niet indienen als register mislukt"; fout=1; }
grep -n 'register(forTaskWithIdentifier:.*\.\*' "$d" && { echo "✗ register op de wildcard (….*)"; fout=1; }
grep -q 'expirationHandler = { @Sendable' "$d" || { echo "✗ expirationHandler zonder @Sendable (MainActor-controle op de queue van iOS)"; fout=1; }
grep -q 'eu.kamelo.melo.doorwerken.\*' App/Info.plist || { echo "✗ Info.plist mist eu.kamelo.melo.doorwerken.*"; fout=1; }
[ $fout = 0 ] && echo "✓ Doorwerken: handler per klus, uitkomst telt, @Sendable expiratie, Info.plist"
exit $fout

