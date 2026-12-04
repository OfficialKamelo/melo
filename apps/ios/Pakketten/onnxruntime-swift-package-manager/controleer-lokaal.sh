#!/bin/sh
# Controleert de lokale onnxruntime-frameworks (lokaal/) tegen lokaal-SHA256SUMS (1 dec 2026). Exit 1 bij een verschil.
cd "$(dirname "$0")/lokaal" || { echo "Geen lokaal/"; exit 1; }
shasum -a 256 -c ../lokaal-SHA256SUMS --quiet && echo "onnxruntime lokaal: alles klopt ($(wc -l < ../lokaal-SHA256SUMS | tr -d ' ') bestanden)"
