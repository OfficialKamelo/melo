#!/bin/sh
# Toetst Melo-taken (Taken.swift) met de echte AI van Apple op deze Mac, zoals toets-taken.sh van de iPhone. Schrijft niets
# in een agenda (de agenda is hier nep). Per taal ~1 minuut.
#   sh toets-taken.sh          nl, en en de
#   sh toets-taken.sh de       alleen Duits
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -D TOETS -O -parse-as-library -enable-bare-slash-regex -target arm64-apple-macos26.0 toets-taken.swift $(sh toets-lijst.sh) -o .toets/toets-taken
fout=0
for t in ${@:-nl en de}; do
  echo; ./.toets/toets-taken -AppleLanguages "($t)" || fout=1
done
exit $fout
