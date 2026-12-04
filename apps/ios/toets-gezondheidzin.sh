#!/bin/sh
# Toetst het herkennen van een vraag naar je slaap en stappen en het antwoord met getallen (App/GezondheidAntwoord.swift),
# in het Engels en het Nederlands, zonder simulator en zonder Gezondheid. sh toets-gezondheidzin.sh
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-gezondheidzin"
swiftc -O -parse-as-library -o "$uit" toets-gezondheidzin.swift App/GezondheidAntwoord.swift Gedeeld/Talen.swift
"$uit" -AppleLanguages "(en)"
"$uit" -AppleLanguages "(nl)"
