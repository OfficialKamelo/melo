#!/bin/sh
# Toetst Hulplijn.swift: de hulplijn en het noodnummer per land. Een paar seconden, zonder de app te bouwen.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
H=Hulplijn.swift; [ -f "$H" ] || H=Gedeeld/Hulplijn.swift
T=Talen.swift; [ -f "$T" ] || T=Gedeeld/Talen.swift
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-hulplijn.swift "$H" "$T" -o .toets/toets-hulplijn
MELO_TALEN="$(pwd)/Talen" ./.toets/toets-hulplijn
