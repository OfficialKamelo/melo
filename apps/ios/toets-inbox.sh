#!/bin/sh
# Toetst Inbox tot wat telt (Gedeeld/InboxTelt.swift, gelijk aan de Mac).
set -e
cd "$(dirname "$0")"
uit=$(mktemp -d)/toets-inbox
swiftc -O -parse-as-library -o "$uit" toets-inbox.swift Gedeeld/InboxTelt.swift Gedeeld/Talen.swift
"$uit" -AppleLanguages "(nl)"
