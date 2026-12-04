#!/usr/bin/env python3
# Maakt Licenties.txt: de licenties van alle code van anderen in Melo en van het model (1 nov 2026: "fix everything
# that needs license"). MIT en Apache 2.0 vragen dat de licentietekst en de copyrightregels met de app meegaan; Apache 2.0
# ook de NOTICE-bestanden. Instellingen → Over Melo → Licenties toont dit bestand.
# 10 nov (stem-supertonic): plus het stemmodel Supertonic 3 (licenties-modellen.txt: MIT voor de code, OpenRAIL-M met de
# gebruiksregels voor het model). ONNX Runtime komt vanzelf mee als pakket.
# Opnieuw maken na een andere pakketversie (na een bouw, zodat de pakketten in de checkouts staan):
#   python3 maak-licenties.py <Package.resolved> <SourcePackages/checkouts> Licenties.txt [licenties-modellen.txt]
import json, os, sys

resolved, checkouts, uit = sys.argv[1:4]
pins = {p["identity"]: p for p in json.load(open(resolved))["pins"]}

def lees(pad):
    return open(pad, encoding="utf-8", errors="replace").read().strip()

def licentiebestanden(map):
    """De licentie- en NOTICE-bestanden van een pakket, ook die van meegeleverde code in submappen (mlx, fmt, xgrammar …)."""
    gevonden = []
    for wortel, mappen, bestanden in os.walk(map):
        mappen[:] = sorted(m for m in mappen if not m.startswith(".") and m.lower() not in ("tests", "test", "examples", "docs", "benchmarks"))
        for b in sorted(bestanden):
            n = b.lower()
            if n.startswith(("license", "licence", "copying", "notice")) and not n.endswith((".py", ".swift", ".h", ".c", ".cpp")):
                gevonden.append(os.path.join(wortel, b))
    return gevonden

delen = ["Melo uses open source software and open models. Their licences are below.\n"
         "Melo gebruikt open source software en open modellen. Hun licenties staan hieronder."]

delen.append("""Gemma 4 E4B
Model by Google DeepMind, 4-bit MLX conversion by mlx-community (huggingface.co/mlx-community/gemma-4-e4b-it-4bit).
Melo downloads it from Hugging Face and runs it on your device.
Licence: Apache License 2.0 (ai.google.dev/gemma/docs/gemma_4_license). The full text is under swift-transformers below.""")

if len(sys.argv) > 4:
    delen.append(lees(sys.argv[4]))

for naam in sorted(os.listdir(checkouts), key=str.lower):
    map = os.path.join(checkouts, naam)
    pin = pins.get(naam.lower())
    if not os.path.isdir(map) or not pin:
        continue
    versie = pin["state"].get("version") or pin["state"].get("revision", "")[:12]
    kop = f"{naam} {versie}\n{pin['location'].removesuffix('.git')}"
    teksten = []
    for pad in licentiebestanden(map):
        rel = os.path.relpath(pad, map)
        teksten.append(lees(pad) if rel == os.path.basename(rel) else f"[{rel}]\n{lees(pad)}")
    if not teksten:
        sys.exit(f"Geen licentie gevonden voor {naam}: zoek hem op en voeg hem toe.")
    delen.append(kop + "\n\n" + "\n\n".join(teksten))

with open(uit, "w", encoding="utf-8") as f:
    f.write(("\n\n" + "=" * 40 + "\n\n").join(delen) + "\n")
print(f"{uit}: {len(delen) - 2} pakketten en het model")
