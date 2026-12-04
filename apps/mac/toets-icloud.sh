#!/bin/sh
# Toetst de regels van de iCloud-sync (ICloudRegels.swift) op deze Mac, zonder iCloud. Duurt een paar seconden.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-icloud"
swiftc -parse-as-library -o "$uit" toets-icloud.swift ICloudRegels.swift
"$uit"
