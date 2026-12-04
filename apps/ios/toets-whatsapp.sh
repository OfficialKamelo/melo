#!/bin/sh
# Toetst of de app (App/WhatsAppKluis.swift, CryptoKit) en wa.kamelo.eu (whatsapp-server/kluis.js, WebCrypto) elkaars
# handtekeningen en enveloppen begrijpen. Zonder netwerk, zonder simulator.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-whatsapp"; map=$(mktemp -d)
swiftc -O -parse-as-library -D MELO_WHATSAPP -o "$uit" toets-whatsapp.swift App/WhatsAppKluis.swift
"$uit" maak "$map"
node whatsapp-server/test/interop.mjs "$map"
"$uit" lees "$map"
rm -rf "$map"
