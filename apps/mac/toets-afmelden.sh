#!/bin/sh
# Toetst de regels van nieuwsbrieven afmelden (Afmelden.swift): koppen lezen, route kiezen, groeperen, beschermde afzenders.
set -e
cd "$(dirname "$0")"
uit="${TMPDIR:-/tmp}/melo-toets-afmelden"
swiftc -O -parse-as-library Herkomst.swift Keurder.swift -o "$uit" toets-afmelden.swift Geheimfilter.swift Buitenschoon.swift Afmelden.swift Voorstellen.swift Poort.swift Uitgang.swift Oplichting.swift Startpoort.swift JouwRegels.swift Dringend.swift Betalen.swift Talen.swift Koppelingen.swift AppleMuziek.swift Rit.swift Rekenen.swift
# Een kleine server op een vrije poort die alleen een juiste RFC 8058-POST met 200 beantwoordt (anders 400).
poortbestand="${TMPDIR:-/tmp}/melo-afmeld-poort"; rm -f "$poortbestand"
python3 -c '
import http.server,sys
class H(http.server.BaseHTTPRequestHandler):
  def do_POST(s):
    n=int(s.headers.get("Content-Length",0)); b=s.rfile.read(n).decode()
    ok=s.path=="/u/abc123" and b=="List-Unsubscribe=One-Click" and s.headers.get("Content-Type")=="application/x-www-form-urlencoded" and "Cookie" not in s.headers
    s.send_response(200 if ok else 400); s.end_headers()
  def log_message(s,*a): pass
h=http.server.HTTPServer(("127.0.0.1",0),H); open(sys.argv[1],"w").write(str(h.server_port)); h.serve_forever()' "$poortbestand" &
server=$!
trap 'kill $server 2>/dev/null' EXIT
while [ ! -s "$poortbestand" ]; do sleep 0.1; done
MELO_AFMELD_POORT=$(cat "$poortbestand") "$uit"
