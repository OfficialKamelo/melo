#!/usr/bin/env python3
"""Haalt de teksten uit L(nl, en, de), L(nl, en), rekenTekst(nl, en, de) en Vertaling.van(en) in de Swift-bronnen.
Gebruik: python3 vertalen/haal.py <map> [<map> ...] > teksten.json
Elke tekst: {"en": sleutel, "nl": ..., "de": ... of null, "plek": "bestand:regel"}.
De sleutel is het Engels; een tussenvoegsel \\(...) wordt %@ (zie Talen.swift: Vertaling.sjabloon)."""
import sys, os, json, re

def lees_literal(s, i):
    """s[i] == '"'. Geeft (tekst met %@, einde) of None."""
    if s.startswith('"""', i):
        return None  # meerregelige teksten komen in L() niet voor
    i += 1; uit = []; n = len(s)
    while i < n:
        c = s[i]
        if c == '"': return ''.join(uit), i + 1
        if c == '\n': return None
        if c == '\\':
            d = s[i+1]
            if d == '(':
                diepte = 1; j = i + 2
                while j < n and diepte:
                    if s[j] == '"':
                        r = lees_literal(s, j)
                        if r is None: return None
                        j = r[1]; continue
                    if s[j] == '(': diepte += 1
                    elif s[j] == ')': diepte -= 1
                    j += 1
                uit.append('%@'); i = j; continue
            kaart = {'n': '\n', 't': '\t', '"': '"', '\\': '\\', "'": "'", '0': '\0'}
            if d in kaart: uit.append(kaart[d]); i += 2; continue
            if d == 'u':
                m = re.match(r'\\u\{([0-9a-fA-F]+)\}', s[i:])
                uit.append(chr(int(m.group(1), 16))); i += len(m.group(0)); continue
            return None
        uit.append(c); i += 1
    return None

def args(s, i):
    """s[i] is net na '('. Geeft lijst van literals als alle argumenten letterlijke teksten zijn."""
    uit = []
    while True:
        while s[i] in ' \t\n': i += 1
        if s[i] != '"': return None
        r = lees_literal(s, i)
        if r is None: return None
        uit.append(r[0]); i = r[1]
        while s[i] in ' \t\n': i += 1
        if s[i] == ')': return uit
        if s[i] != ',': return None
        i += 1

# Code achter een vlag die in de winkelbouw uit staat (App Review 2.5.1, 10 nov: Gezondheid achter MELO_GEZONDHEID) hoort niet
# in de vertaaltabel: die teksten staan dan in geen enkele bouw, en de tabel mag geen verborgen functie noemen.
UIT = ()   # 13 nov: MELO_GEZONDHEID staat weer aan (1.2), dus die teksten gaan mee
def zonder_vlag(s):
    uit, diepte, weg = [], 0, 0
    for regel in s.split('\n'):
        k = regel.strip()
        if weg:
            if k.startswith('#if'): diepte += 1
            elif k.startswith('#endif'):
                diepte -= 1
                if diepte == 0: weg = 0
            uit.append(''); continue
        if k.startswith('#if') and any(v in k.split() for v in UIT) and '!' not in k:
            weg, diepte = 1, 1; uit.append(''); continue
        uit.append(regel)
    return '\n'.join(uit)

def main():
    teksten = {}
    for map_ in sys.argv[1:]:
        for wortel, mappen, bestanden in os.walk(map_):
            mappen[:] = [m for m in mappen if m not in ('build', 'build-samen', 'geparkeerd', 'proef-17okt') and not m.startswith('.')]
            for b in bestanden:
                if not b.endswith('.swift') or b.startswith('toets'): continue
                pad = os.path.join(wortel, b); s = open(pad, encoding='utf-8').read()
                s = zonder_vlag(s)
                for m in re.finditer(r'(?<![\w.])(L|rekenTekst|Vertaling\.van)\(', s):
                    a = args(s, m.end())
                    if m.group(1) == 'Vertaling.van' and a and len(a) == 1: a = ['', a[0]]
                    if not a or len(a) not in (2, 3): continue
                    nl, en = a[0], a[1]; de = a[2] if len(a) == 3 else None
                    if en.strip() in ('', '%@') or not re.search(r'[A-Za-z]', en): continue
                    regel = s.count('\n', 0, m.start()) + 1
                    t = teksten.setdefault(en, {"en": en, "nl": nl, "de": de, "plek": f"{os.path.relpath(pad, map_)}:{regel}"})
                    if t["de"] is None and de is not None: t["de"] = de
    json.dump(sorted(teksten.values(), key=lambda t: t["plek"]), sys.stdout, ensure_ascii=False, indent=1)

main()
