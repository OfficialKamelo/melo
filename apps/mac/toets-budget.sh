#!/bin/sh
# Toetst het budget uit een bankafschrift (Budget.swift) op deze Mac, zonder simulator. Duurt een paar seconden.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-budget"
swiftc -O -parse-as-library -o "$uit" toets-budget.swift Budget.swift
"$uit"
