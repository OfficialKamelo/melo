#!/bin/sh
# Toetst Prijswijzigingen.koppel en .zegOp (Gedeeld/Prijswijziging.swift) met Abonnement. Op de Mac, zonder model.
set -e
cd "$(dirname "$0")"
export MELO_ZONDER_VENSTER=1
uit="${TMPDIR:-/tmp}/melo-toets-zegop"
swiftc -O -parse-as-library -o "$uit" toets-zegop.swift Gedeeld/Prijswijziging.swift Gedeeld/MailVondsten.swift Gedeeld/TermijnVondsten.swift Gedeeld/Schoolmail.swift Gedeeld/MailRegels.swift Gedeeld/Boekingen.swift Gedeeld/Betaaldag.swift Gedeeld/Abonnement.swift Gedeeld/Betalen.swift Gedeeld/BronZin.swift Gedeeld/Talen.swift
MELO_TALEN="$(pwd)/Talen" "$uit" -AppleLanguages "(nl)"
