#!/bin/sh
# Toets punt 8, Mac (2 dec 2026): in de Mac App Store-bouw kun je aankopen herstellen buiten de onboarding (App Review 3.1.1).
# Aparte toetsschrijver (docs/testen/TOETS-EERST.md). Broncontrole op Instellingen.swift, struct InstPro:
#  - de App Store-bouw (zonder MELO_WHATSAPP) heeft een knop "Herstel aankopen" / "Restore purchases" die KluisToegang.herstel()
#    aanroept;
#  - de kamelo.eu-bouw (met MELO_WHATSAPP) blijft precies gelijk aan commit 3198a913 (zelfde tekst na #if/#else/#endif).
# De #if-regels worden voor beide bouwen uitgerekend (ook genest, ook #if !MELO_WHATSAPP); andere vlaggen blijven staan zoals ze
# zijn (beide takken tellen mee). Geen bouw, geen app, geen StoreKit, geen netwerk.
cd "$(dirname "$0")"
F=0
kijk() { if [ "$1" = 0 ]; then echo "  ✓ $2"; else echo "  ✗ $2"; F=$((F+1)); fi; }
mkdir -p .toets

# InstPro (van "struct InstPro" tot de volgende "// MARK:"), voor één bouw: $2 = 1 met MELO_WHATSAPP, 0 zonder.
bouw() { python3 -I - "$1" "$2" <<'PY'
import re, sys
bron = open(sys.argv[1], encoding="utf-8").read()
wa = sys.argv[2] == "1"
m = re.search(r"^struct InstPro\b", bron, re.M)
if not m: sys.exit(1)
eind = bron.find("\n// MARK:", m.start())
stuk = bron[m.start(): eind if eind > 0 else len(bron)]
uit, stapel = [], []   # per #if: (gaat over MELO_WHATSAPP?, tak aan?)
def aan(): return all(t for g, t in stapel if g is not None)
for regel in stuk.split("\n"):
    r = regel.strip()
    k = re.match(r"#if\s+(!?)\s*MELO_WHATSAPP\s*$", r)
    if k: stapel.append((True, wa != (k.group(1) == "!"))); continue
    if r.startswith("#if"): stapel.append((None, True)); uit.append(regel) if aan() else None; continue
    if r.startswith("#else") and stapel and stapel[-1][0]: stapel[-1] = (True, not stapel[-1][1]); continue
    if r.startswith("#endif") and stapel:
        g, _ = stapel.pop()
        if g is None and aan(): uit.append(regel)
        continue
    if aan(): uit.append(regel)
print("\n".join(uit))
PY
}

I=Instellingen.swift
bouw $I 0 > .toets/kluiskopen-appstore.txt; kijk $? "InstPro gevonden (App Store-bouw)"
bouw $I 1 > .toets/kluiskopen-kameloeu.txt
git show 3198a913:$I > .toets/kluiskopen-oud.swift && bouw .toets/kluiskopen-oud.swift 1 > .toets/kluiskopen-kameloeu-oud.txt
kijk $? "InstPro op 3198a913 gevonden"

echo "App Store-bouw (zonder MELO_WHATSAPP)"
grep -qF 'Herstel aankopen' .toets/kluiskopen-appstore.txt; kijk $? "knop \"Herstel aankopen\""
grep -qF 'Restore purchases' .toets/kluiskopen-appstore.txt; kijk $? "Engels \"Restore purchases\""
grep -qF 'KluisToegang.herstel()' .toets/kluiskopen-appstore.txt; kijk $? "roept KluisToegang.herstel() aan"
# Niet in commentaar: de aanroep staat op een regel die niet met // begint.
grep -F 'KluisToegang.herstel()' .toets/kluiskopen-appstore.txt | grep -qvE '^[[:space:]]*//'; kijk $? "KluisToegang.herstel() staat in code, niet alleen in commentaar"
grep -qE 'https?://|NSWorkspace|betaalLink' .toets/kluiskopen-appstore.txt; [ $? != 0 ]; kijk $? "geen link om buiten de App Store te kopen"

echo "kamelo.eu-bouw (met MELO_WHATSAPP) gelijk aan 3198a913"
if cmp -s .toets/kluiskopen-kameloeu.txt .toets/kluiskopen-kameloeu-oud.txt; then kijk 0 "InstPro met MELO_WHATSAPP ongewijzigd"
else diff .toets/kluiskopen-kameloeu-oud.txt .toets/kluiskopen-kameloeu.txt | head -10; kijk 1 "InstPro met MELO_WHATSAPP ongewijzigd"; fi
grep -qF 'Herstel aankopen' .toets/kluiskopen-kameloeu.txt; [ $? != 0 ]; kijk $? "geen herstelknop in de kamelo.eu-bouw"

echo
[ $F = 0 ] && echo "✓ kluiskopen (Mac)" || echo "kluiskopen (Mac): $F fout"
[ $F = 0 ]
