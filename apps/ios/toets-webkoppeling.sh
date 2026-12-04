#!/bin/sh
# Toetst de links naar kamelo.eu/open (Gedeeld/Webkoppeling.swift) op deze Mac, zonder simulator. Duurt een paar seconden.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-webkoppeling"
swiftc -parse-as-library -o "$uit" toets-webkoppeling.swift Gedeeld/Webkoppeling.swift
"$uit"
