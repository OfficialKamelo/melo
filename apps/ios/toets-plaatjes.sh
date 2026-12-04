#!/bin/sh
# Toetst welke zinnen een plaatje worden (App/PlaatjeVraag.swift), op deze Mac zonder simulator.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-plaatjes"
swiftc -O -parse-as-library -o "$uit" toets-plaatjes.swift App/PlaatjeVraag.swift
"$uit"
