#!/bin/sh
# Toetst Herkomst (Gedeeld/Herkomst.swift): wat van buiten komt, wordt geen ontvanger of zoekterm. Op de Mac, zonder model.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-herkomst"
swiftc -O -parse-as-library -o "$uit" toets-herkomst.swift Gedeeld/Herkomst.swift Gedeeld/Talen.swift
"$uit" -AppleLanguages "(${TAAL:-nl})"
