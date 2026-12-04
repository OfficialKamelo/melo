#!/bin/sh
# Toetst het omrekenen van een recept (App/ReceptSchaal.swift) op deze Mac, zonder simulator. sh toets-receptschaal.sh
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-receptschaal"
swiftc -O -parse-as-library -o "$uit" toets-receptschaal.swift App/ReceptSchaal.swift
"$uit"
