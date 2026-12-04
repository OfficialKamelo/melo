#!/bin/sh
# Toetst Media (Gedeeld/Media.swift, gelijk aan de Mac), in een tijdelijke map.
set -e
cd "$(dirname "$0")"
uit=$(mktemp -d)/toets-media
swiftc -O -parse-as-library -o "$uit" toets-media.swift Gedeeld/Media.swift
"$uit"
