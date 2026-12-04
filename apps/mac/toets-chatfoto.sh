#!/bin/sh
# Toets ChatFoto (30 nov 2026): ChatFoto.naam(_:) (tegelfoto bij een chattitel), ruimte alleen uit de schaal in
# StrakKeuze.swift en MacOnboarding.swift, en KlusPaneel (0,25 s easeOut, geen offset bij Minder beweging).
# Aparte toetsschrijver (docs/testen/TOETS-EERST.md). Alleen Foundation, geen netwerk, zonder venster.
# StrakKeuze.swift hangt van SwiftUI en veel andere bestanden af: alleen het blok `enum ChatFoto { ... }` wordt uitgeknipt.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
TMPDIR_TOETS="${TMPDIR:-/tmp}/toets-chatfoto.$$"
mkdir -p "$TMPDIR_TOETS"
trap 'rm -rf "$TMPDIR_TOETS"' EXIT
awk '/^enum ChatFoto[ {]/{binnen=1} binnen{print} binnen && /^}/{exit}' StrakKeuze.swift > "$TMPDIR_TOETS/ChatFoto.swift"
grep -q 'static func naam' "$TMPDIR_TOETS/ChatFoto.swift" || { echo "✗ enum ChatFoto niet gevonden in StrakKeuze.swift"; exit 1; }
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-chatfoto.swift "$TMPDIR_TOETS/ChatFoto.swift" -o .toets/toets-chatfoto
./.toets/toets-chatfoto --bron StrakKeuze.swift MacOnboarding.swift --klus IdeeenPagina.swift
