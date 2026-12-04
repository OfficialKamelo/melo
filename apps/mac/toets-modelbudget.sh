#!/bin/sh
# Toetst ModelBudget.swift: nooit meer taalmodellen tegelijk dan het budget van deze Mac (zonder MLX, zonder venster).
set -e
cd "$(dirname "$0")"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-modelbudget.swift ModelBudget.swift -o .toets/toets-modelbudget
./.toets/toets-modelbudget
