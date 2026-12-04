#!/bin/sh
# Toetst AgendaKiezer.swift: in welke agenda een nieuwe afspraak komt (5 nov). Draait op deze Mac, zonder agenda.
set -e
cd "$(dirname "$0")"
mkdir -p .toets/agendakiezer
cp toets-agendakiezer.swift .toets/agendakiezer/main.swift
swiftc -O .toets/agendakiezer/main.swift AgendaKiezer.swift -o .toets/toets-agendakiezer 2>&1 | grep -v -i warning || true
./.toets/toets-agendakiezer
