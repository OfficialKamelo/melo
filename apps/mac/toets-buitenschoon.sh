#!/bin/sh
# Toets van Buitenschoon.swift Geheimfilter.swift (28 nov 2026): onzichtbare tekens en verborgen HTML. Zonder venster, netwerk of model.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
nice -n 15 swiftc -Onone -parse-as-library -target arm64-apple-macos26.0 toets-buitenschoon.swift Buitenschoon.swift Geheimfilter.swift Herkomst.swift Talen.swift -o .toets/toets-buitenschoon
MELO_ZONDER_VENSTER=1 ./.toets/toets-buitenschoon -AppleLanguages "(nl)"
