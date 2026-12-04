#!/bin/sh
# Toetst welke zinnen een plaatje worden (PlaatjeVraag.swift), op deze Mac zonder simulator.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-plaatjes"
swiftc -O -parse-as-library -o "$uit" toets-plaatjes.swift PlaatjeVraag.swift
"$uit"
