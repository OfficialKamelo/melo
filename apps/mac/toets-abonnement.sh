#!/bin/sh
# Toetst Abonnement en MailVondsten (): abonnementen en rekeningen uit mail. Op de Mac, zonder model of agenda.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-abonnement"
swiftc -O -parse-as-library -o "$uit" toets-abonnement.swift Abonnement.swift MailVondsten.swift Betaaldag.swift BronZin.swift Betalen.swift Talen.swift
MELO_TALEN="$(pwd)/Talen" "$uit" -AppleLanguages "(nl)"
