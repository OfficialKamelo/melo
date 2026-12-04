#!/bin/sh
# Toetst de tip tweestapsverificatie (TweeStapTip.swift): één keer per account, de juiste link, geen tip zonder account.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-tweestap.swift TweeStapTip.swift -o .toets/toets-tweestap
./.toets/toets-tweestap
