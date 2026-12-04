#!/bin/sh
# Toets Kluis-melding (30 nov 2026): Kluis.naamVoor, Kluis.melding en Kluis.alleenGeenSleutel uit Geheugen.swift.
# Aparte toetsschrijver (docs/testen/TOETS-EERST.md). Geheugen.swift hangt van veel af: alleen het stuk van `enum Reden` tot
# `sleutelNuTerug` en de functie `naamVoor` worden met awk uitgeknipt, in een eigen `enum Kluis` met een lege `bestanden`.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
T=$(mktemp -d "${TMPDIR:-/tmp}/toets-kluismelding.XXXXXX")
trap 'rm -rf "$T"' EXIT
{
  echo 'import Foundation'; echo 'import CryptoKit'
  echo 'func L(_ nl: String, _ en: String) -> String { nl }'
  echo 'func L(_ nl: String, _ en: String, _ de: String) -> String { nl }'
  echo 'enum Kluis {'
  echo '  static var bestanden: [URL] { [] }'
  awk '/^enum Kluis[ {]/{k=1} k && /Waarom een lijst niet open kon/{p=1} k && /static var sleutelNuTerug/{p=0} p{print}' Geheugen.swift
  awk '/^enum Kluis[ {]/{k=1} k && /static func naamVoor\(/{p=1} p{print} p && /^  }$/{exit}' Geheugen.swift
  echo '}'
} > "$T/Kluis.swift"
grep -q 'static var melding' "$T/Kluis.swift" && grep -q 'static func naamVoor' "$T/Kluis.swift" && grep -q 'alleenGeenSleutel' "$T/Kluis.swift" \
  || { echo "✗ Kluis.melding, naamVoor of alleenGeenSleutel niet gevonden in Geheugen.swift"; exit 1; }
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-kluismelding.swift "$T/Kluis.swift" -o .toets/toets-kluismelding
./.toets/toets-kluismelding
