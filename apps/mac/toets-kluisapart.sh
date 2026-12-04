#!/bin/sh
# Toets Kluis apart (2 dec 2026): een lijst met een oude, verloren sleutel gaat apart als .onleesbaar, Melo bewaart verder.
# Zoals toets-kluismelding.sh: enum Kluis, KluisLijst en Los worden met awk uit Geheugen.swift geknipt, met kleine stubs,
# zodat de toets niet afhangt van de hele app (toets-lijst.txt bouwt sinds Tinfoil niet meer met swiftc alleen).
set -e
cd "$(dirname "$0")"
mkdir -p .toets
T=$(mktemp -d "${TMPDIR:-/tmp}/toets-kluisapart.XXXXXX")
trap 'rm -rf "$T"' EXIT
{
  echo 'import Foundation'; echo 'import CryptoKit'
  echo 'func L(_ nl: String, _ en: String) -> String { nl }'
  echo 'func L(_ nl: String, _ en: String, _ de: String) -> String { nl }'
  echo 'enum Plannen { static let welkomProef = false }'
  echo 'enum Sleutel { static func haal() -> SymmetricKey? { nil }; static func vergeet() {} }'
  echo 'struct Profiel: Codable {}'; echo 'enum Zoekbewijs { static let heeft = false }'
  # Zonder wis(): die raakt de rest van de app (gesprekken, mappen, Pro-bewijs).
  awk '/^enum Kluis[ {]/{p=1} p && /static func wis\(\)/{w=1} p && !w{print} w && /^  }$/{w=0} p && /^}$/{exit}' Geheugen.swift
  awk '/^(private )?struct Los</{p=1} p{print} p && /^}$/{exit}' Geheugen.swift
  awk '/^struct KluisLijst</{p=1} p{print} p && /^}$/{exit}' Geheugen.swift
} > "$T/Kluis.swift"
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-kluisapart.swift "$T/Kluis.swift" -o .toets/toets-kluisapart
./.toets/toets-kluisapart
