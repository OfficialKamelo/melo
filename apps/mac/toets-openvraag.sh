#!/bin/sh
# Een kort antwoord op een vraag van de app ("noem de plaats" → "in amsterdam") wordt weer een hele vraag (13 nov,
# OpenVraag.swift Gespreksvorm.swift, toets-openvraag.swift; zelfde bestand als Gedeeld/OpenVraag.swift op de iPhone). Zonder model of netwerk.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-openvraag.swift OpenVraag.swift Gespreksvorm.swift -o .toets/toets-openvraag
./.toets/toets-openvraag
