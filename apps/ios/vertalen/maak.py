#!/usr/bin/env python3
"""Maakt de vertaaltabellen voor L() (Talen.swift) uit vertalen/vertaald/<taal>.json, en de systeemteksten (toestemmingen,
Siri, widget) uit vertalen/vertaald/systeem.json.
Gebruik: python3 vertalen/maak.py ios <repo>   of   python3 vertalen/maak.py mac <repo>
- Talen/<taal>.lproj/Melo.strings: Engels -> vertaling. Duits: wat in de code staat (L(nl, en, de)) plus vertaald/de.json.
- de .lproj-mappen van de app (iOS: App/ en Widget/, Mac: Taal/) met de systeemteksten.
Alleen teksten die de code nu gebruikt (vertalen/teksten.json, opnieuw te maken met haal.py) komen in de tabel."""
import sys, os, json

LPROJ = {'zh': 'zh-Hans'}
TALEN = ['de', 'fr', 'es', 'it', 'pt', 'da', 'sv', 'nb', 'tr', 'ja', 'ko', 'zh', 'vi']
hier = os.path.dirname(os.path.abspath(__file__))

def regel(k, v):
    e = lambda t: t.replace('\\', '\\\\').replace('"', '\\"').replace('\n', '\\n')
    return f'"{e(k)}" = "{e(v)}";\n'

def main():
    soort, repo = sys.argv[1], sys.argv[2]
    teksten = json.load(open(os.path.join(hier, 'teksten.json')))
    systeem = json.load(open(os.path.join(hier, 'vertaald', 'systeem.json')))
    for taal in TALEN:
        pad = os.path.join(hier, 'vertaald', f'{taal}.json')
        vertaald = json.load(open(pad)) if os.path.exists(pad) else {}
        tabel = {}
        for t in teksten:
            v = (t['de'] or vertaald.get(t['en'])) if taal == 'de' else vertaald.get(t['en'])
            if v: tabel[t['en']] = v
        map_ = os.path.join(repo, 'Talen', f'{LPROJ.get(taal, taal)}.lproj'); os.makedirs(map_, exist_ok=True)
        with open(os.path.join(map_, 'Melo.strings'), 'w', encoding='utf-8') as f:
            f.write(f'/* Melo in {taal}: Engels = vertaling. Gemaakt door vertalen/maak.py, niet met de hand aanpassen. */\n')
            for k in sorted(tabel): f.write(regel(k, tabel[k]))
        # Systeemteksten: niet over bestaande Duitse bestanden van de iPhone heen.
        for bestand, d in systeem.get(taal, {}).items():
            app, rel = bestand.split('/', 1)
            if app != f'melo-{soort}': continue
            doel = os.path.join(repo, rel.replace('en.lproj', f'{LPROJ.get(taal, taal)}.lproj'))
            if taal == 'de' and soort == 'ios': continue
            os.makedirs(os.path.dirname(doel), exist_ok=True)
            with open(doel, 'w', encoding='utf-8') as f:
                f.write('/* Gemaakt door vertalen/maak.py uit vertalen/vertaald/systeem.json. */\n')
                for k, v in d.items(): f.write(regel(k, v))
        print(taal, len(tabel))

main()
