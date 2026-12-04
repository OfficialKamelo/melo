#!/bin/sh
# Toets Antwoordvorm (2 dec 2026): sh toets-antwoordvorm.sh
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-antwoordvorm"
B=App/Antwoordvorm.swift; [ -f "$B" ] || B=Antwoordvorm.swift
swiftc -parse-as-library -o "$uit" toets-antwoordvorm.swift "$B"
"$uit"
