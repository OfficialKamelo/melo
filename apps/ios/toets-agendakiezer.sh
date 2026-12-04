#!/bin/sh
# Toetst Gedeeld/AgendaKiezer.swift: in welke agenda een nieuwe afspraak komt (5 nov). Draait op deze Mac, zonder agenda.
set -e
cd "$(dirname "$0")"
mkdir -p build/toets/agendakiezer
cp toets-agendakiezer.swift build/toets/agendakiezer/main.swift
swiftc -O build/toets/agendakiezer/main.swift Gedeeld/AgendaKiezer.swift Gedeeld/Talen.swift -o build/toets/toets-agendakiezer 2>&1 | grep -v -i warning || true
./build/toets/toets-agendakiezer
