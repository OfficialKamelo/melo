#!/bin/sh
# Toets 2 dec: je geheugen gaat mee bij een vraag over jezelf; "Zo wil je het" altijd; zuinig budget.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-geheugenvraag.swift $(sh toets-lijst.sh) -o .toets/toets-geheugenvraag
./.toets/toets-geheugenvraag
