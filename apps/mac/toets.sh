#!/bin/sh
# Toetst "Over jou" met de echte AI van Apple op deze Mac (zelfde code als de app). Duurt ~1 minuut.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 toets.swift $(sh toets-lijst.sh) -o .toets/toets
# Netwerkcode alleen in Zoeken.swift en DuckDuckGo.swift (zoeken op het web, standaard uit).
# WhatsApp.swift praat met wa.kamelo.eu, alleen in de kamelo.eu-versie (MELO_WHATSAPP), 23 okt.
# MailRegels.swift TreinRit.swift Connectors.swift Sleutelkast.swift Herkomst.swift haalt je mail rechtstreeks bij Microsoft (Outlook), alleen als jij Outlook verbindt, 2 nov.
# Afmelden.swift: na jouw tik één POST naar de afmeldlink uit de kop van een nieuwsbrief (RFC 8058), 3 nov.
# MCP.swift praat alleen met MCP-servers die jij zelf toevoegt op de pagina Connectors (proef, 5 nov).
# Gemma.swift ModelBudget.swift MLXVeilig.swift haalt het model één keer op bij Hugging Face (vaste versie, SHA-256), alleen als je Gemma kiest, 27 okt.
# Supertonic.swift idem voor de natuurlijke stem (vaste revisie, SHA-256), alleen na jouw Download in Instellingen, 10 nov.
# Openingstijden.swift en OpeningstijdenZoek.swift: Kaarten, de site van de winkel, OpenStreetMap en DuckDuckGo vanaf deze Mac,
# alleen met Zoeken aan (8 nov, gelijk met de iPhone).
# Kluis.swift: lekcheck van een wachtwoord bij Have I Been Pwned (k-anonimiteit: alleen de eerste 5 tekens van de hash, met
# padding). VluchtKaart.swift: positie bij adsb.lol (alleen de roepnaam). Webzandbak.swift: de onzichtbare browser van de
# webklusjes, alleen https. toets-google.swift: nagebootste antwoorden. Alle vier stonden al in bouw 87 (16 nov in de lijst).
# EigenBeeld.swift haalt het eigen beeldmodel één keer op bij Hugging Face (vaste versies, SHA-256), alleen als je erom vraagt (6 nov).
if grep -l -E "URLSession|URLRequest|NWConnection|CFStream|WebSocket" *.swift */*.swift | grep -v -x -E "Zoeken.swift|DuckDuckGo.swift|toets-duckduckgo.swift|WhatsApp.swift|Gemma.swift|Connectors.swift|Google.swift|Afmelden.swift|MCP.swift|toets-mcp.swift|toets-connectors.swift|toets.swift|Zelftoets.swift|Openingstijden.swift|OpeningstijdenZoek.swift|EigenBeeld.swift|Supertonic.swift|Kluis.swift|VluchtKaart.swift|Webzandbak.swift|toets-google.swift"; then echo "✗ netwerkcode buiten Zoeken.swift en DuckDuckGo.swift"; exit 1; fi
./.toets/toets
