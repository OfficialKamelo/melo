#!/bin/sh
# Toetst de talen van Melo (Gedeeld/Talen.swift, vertalen/PLAN.md) op deze Mac, zonder model en zonder simulator. Een paar
# seconden. Eerst de tabellen (alles vertaald, tussenvoegsels, geen punt achter een kop), dan per taal L() en de sjablonen.
#   sh toets-talen.sh           alle 15 talen
#   sh toets-talen.sh fr ja     alleen die
set -e
cd "$(dirname "$0")"
python3 vertalen/controleer.py Talen
mkdir -p build/toets
swiftc -O -parse-as-library toets-talen.swift Gedeeld/Talen.swift -o build/toets/toets-talen
fout=0
for t in ${@:-nl en de fr es it pt da sv nb tr ja ko zh vi}; do
  l=$t; [ "$t" = zh ] && l=zh-Hans
  MELO_TALEN="$(pwd)/Talen" TAAL=$t build/toets/toets-talen -AppleLanguages "($l)" || fout=1
done
exit $fout
