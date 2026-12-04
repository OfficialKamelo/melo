#!/bin/sh
# Toetst brieven en uitslagen lezen (Documenten.swift) op deze Mac: opknippen binnen het tokenbudget, tellen, PDF met tekstlaag,
# gescande PDF, foto met tabel, meer pagina's, samenvatten met de echte AI van Apple, en dat tekst uit een document Over jou niet
# verandert. Maakt zijn eigen testdocumenten; je eigen Over jou blijft onaangeroerd. ~2 minuten.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -D TOETS -O -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-documenten.swift $(sh toets-lijst.sh) -o .toets/toets-documenten 2>&1 | grep -E "error" || true
./.toets/toets-documenten "$@"
