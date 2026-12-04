#!/bin/sh
# Toetst Abonnement en MailVondsten (Gedeeld/): abonnementen en rekeningen uit mail. Op de Mac, zonder model of agenda.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-abonnement"
swiftc -O -parse-as-library -o "$uit" toets-abonnement.swift Gedeeld/Abonnement.swift Gedeeld/MailVondsten.swift Gedeeld/TermijnVondsten.swift Gedeeld/Schoolmail.swift Gedeeld/MailRegels.swift Gedeeld/Boekingen.swift Gedeeld/Prijswijziging.swift Gedeeld/Betaaldag.swift Gedeeld/BronZin.swift Gedeeld/Betalen.swift Gedeeld/Talen.swift
MELO_TALEN="$(pwd)/Talen" "$uit" -AppleLanguages "(nl)"
