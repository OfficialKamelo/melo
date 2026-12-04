#!/bin/sh
# Toetst Schuiven.doel: waar het gesprek heen schuift als er iets bijkomt.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
S=Gedeeld/Schuiven.swift; [ -f "$S" ] || S=Schuiven.swift
swiftc -O -parse-as-library toets-schuiven.swift "$S" -o .toets/toets-schuiven
./.toets/toets-schuiven
