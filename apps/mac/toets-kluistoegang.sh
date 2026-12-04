#!/bin/sh
# Toets KluisToegang (2 dec 2026): abonnement of TestFlight-proef naar een bewijs voor Melo Cloud, met nep-StoreKit en nep-relay.
# Kijkt ook of de producten gelijk zijn aan wat de relay kent (zoek-relay/abonnement.js).
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-kluistoegang"
swiftc -parse-as-library -o "$uit" toets-kluistoegang.swift KluisToegang.swift Zoekbewijs.swift
"$uit"
# De relay staat op de branch kluis-relay (zoek-relay/abonnement.js); hier op deze branch kan hij ouder zijn.
relay="$(git -C ../melo-ios-1.1 show kluis-relay:zoek-relay/abonnement.js 2>/dev/null || cat zoek-relay/abonnement.js)"
for p in pro ultra family; do echo "$relay" | grep -q "eu.kamelo.melo.$p.maand" || { echo "✗ relay kent eu.kamelo.melo.$p.maand niet"; exit 1; }; done
echo "  ✓ producten gelijk aan zoek-relay/abonnement.js"
