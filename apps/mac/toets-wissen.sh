#!/bin/sh
# Toetst GegevensWissen.swift (Delete data, 28 okt 2026) in een eigen map en een eigen instellingendomein: nooit jouw Melo.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-wissen"
swiftc -O -parse-as-library -D WISTOETS -o "$uit" toets-wissen.swift GegevensWissen.swift Sleutelkast.swift
"$uit"
