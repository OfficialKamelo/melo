#!/bin/sh
# Toetst Inbox tot wat telt (InboxTelt.swift): volgorde, stil, verdacht, oud en beantwoord eruit, hooguit zeven.
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-inbox.swift InboxTelt.swift -o .toets/toets-inbox
./.toets/toets-inbox
