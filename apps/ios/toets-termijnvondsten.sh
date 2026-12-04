#!/bin/sh
# Toetst TermijnVondsten (Retour, Garantie, Verloopt) en MailVondsten (Gedeeld/). Op de Mac, zonder model of agenda.
set -e
cd "$(dirname "$0")"
export MELO_ZONDER_VENSTER=1
uit="${TMPDIR:-/tmp}/melo-toets-termijnvondsten"
swiftc -O -parse-as-library -o "$uit" toets-termijnvondsten.swift Gedeeld/TermijnVondsten.swift Gedeeld/Schoolmail.swift Gedeeld/MailRegels.swift Gedeeld/Boekingen.swift Gedeeld/Prijswijziging.swift Gedeeld/Abonnement.swift Gedeeld/MailVondsten.swift Gedeeld/Betaaldag.swift Gedeeld/BronZin.swift Gedeeld/Betalen.swift Gedeeld/Talen.swift
MELO_TALEN="$(pwd)/Talen" "$uit" -AppleLanguages "(nl)"
