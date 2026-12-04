#!/bin/sh
# Toetst "Zet Melo in Apps?" (NaarApps.swift) zonder scherm en zonder /Applications aan te raken: waar Melo het vraagt, en
# het kopiëren naar een tijdelijke map (oude kopie weg, quarantainevlag weg, origineel weg).
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-naarapps"
swiftc -O -parse-as-library -o "$uit" toets-naarapps.swift NaarApps.swift
"$uit"
