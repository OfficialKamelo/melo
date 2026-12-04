#!/bin/sh
# Toetst de regels van Nieuwe mail (18 nov 2026, App/NieuweMail.swift): tijdvak, stempel, volgorde. Zonder netwerk en zonder
# mailboxen (het ophalen staat achter #if !TOETS). Een paar seconden.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets
swiftc -O -parse-as-library -D TOETS -target arm64-apple-macos26.0 toets-nieuwemail.swift App/NieuweMail.swift -o build/toets/toets-nieuwemail
./build/toets/toets-nieuwemail
