#!/bin/sh
# Toetst de oefentoets en flitskaarten (App/Interactief.swift) op deze Mac, zonder simulator.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-interactief"
swiftc -O -parse-as-library -o "$uit" toets-interactief.swift App/Interactief.swift
"$uit"
