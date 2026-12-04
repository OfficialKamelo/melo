#!/bin/sh
# Een gesprek in twee beurten met de echte Chat en de AI van Apple (toets-gesprek.swift). Met Gemma: sh gemma-toets.sh gesprek.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -D TOETS -O -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-gesprek.swift $(sh toets-lijst.sh) -o .toets/toets-gesprek
./.toets/toets-gesprek
