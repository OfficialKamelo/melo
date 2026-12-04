#!/bin/sh
# Toetst de tip tweestapsverificatie (Gedeeld/TweeStapTip.swift, gelijk aan de Mac): één keer per account, juiste link.
set -e
cd "$(dirname "$0")"
uit=$(mktemp -d)/toets-tweestap
swiftc -O -parse-as-library -o "$uit" toets-tweestap.swift Gedeeld/TweeStapTip.swift Gedeeld/Talen.swift
"$uit" -AppleLanguages "(nl)"
