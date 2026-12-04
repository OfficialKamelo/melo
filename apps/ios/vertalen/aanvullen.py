#!/usr/bin/env python3
"""Vult de vertaaltabellen aan zonder iets weg te halen (17 nov 2026). maak.py schrijft de tabellen opnieuw en haalde op
hele-markt ~40 regels per taal en nieuwere InfoPlist-teksten weg; dit script voegt alleen toe wat er nog niet staat.
Gebruik: python3 vertalen/aanvullen.py <repo> [<repo> ...]
Per taal: elke tekst die de code nu gebruikt (haal.py over alle opgegeven repo's) en die in vertaald/<taal>.json staat maar
nog niet in <repo>/Talen/<taal>.lproj/Melo.strings, komt onderaan die tabel. Duits: de tekst uit de code (L(nl, en, de))
of vertaald/de.json."""
import sys, os, json, re, subprocess
hier = os.path.dirname(os.path.abspath(__file__))
LPROJ = {'zh': 'zh-Hans'}
TALEN = ['de', 'fr', 'es', 'it', 'pt', 'da', 'sv', 'nb', 'tr', 'ja', 'ko', 'zh', 'vi']
NIET = {'en-US', 'en_US', 'en_GB', 'en', 'keychain', 'HIIT', 'Noor'}
# Sjablonen die de code niet letterlijk in L() heeft maar wel opzoekt: Hulplijn.inTaal (Hulplijn.swift) vertaalt zijn Engelse
# zinnen voor it, pt, da, sv, nb, tr, ja, ko, zh, vi via de tabel. haal.py vindt ze niet; daarom staan ze hier.
EXTRA = ["call %@ on %@", "call %@", "call or text %@", "call %@ on %@, or 112 at any time", "call %@ on %@ or chat at %@",
         "call or text a local crisis line", "your emergency number", "call your emergency number", "Talk to someone: %@.",
         "Talk to someone: call or text %@.", "Talk to someone: %@, day and night.", "Talk to someone: %@, daily %@.",
         "Talk to a crisis line, day or night."]

def esc(t): return t.replace('\\', '\\\\').replace('"', '\\"').replace('\n', '\\n')
def regel(k, v): return f'"{esc(k)}" = "{esc(v)}";\n'

def lees(pad):
    """De sleutels van een .strings-bestand (zoals maak.py ze schrijft: één regel per tekst)."""
    d = {}
    if not os.path.exists(pad): return d
    for l in open(pad, encoding='utf-8'):
        m = re.match(r'^"((?:[^"\\]|\\.)*)" = "((?:[^"\\]|\\.)*)";$', l.rstrip('\n'))
        if m:
            un = lambda s: re.sub(r'\\(.)', lambda x: {'n': '\n'}.get(x.group(1), x.group(1)), s)
            d[un(m.group(1))] = un(m.group(2))
    return d

def teksten(repos):
    alle = {}
    for r in repos:
        uit = subprocess.run([sys.executable, os.path.join(hier, 'haal.py'), r], capture_output=True, text=True, check=True).stdout
        for t in json.loads(uit):
            o = alle.get(t['en'])
            alle[t['en']] = dict(t, de=t['de'] or (o and o['de']))
    for e in EXTRA: alle.setdefault(e, {'en': e, 'nl': '', 'de': None, 'plek': 'Hulplijn.inTaal'})
    return {e: t for e, t in alle.items() if e not in NIET}

def main():
    repos = sys.argv[1:] or ['.']
    tk = teksten(repos)
    for taal in TALEN:
        pad = os.path.join(hier, 'vertaald', f'{taal}.json')
        vertaald = json.load(open(pad)) if os.path.exists(pad) else {}
        # Wat al in de tabel van een andere repo staat, telt ook (de tabellen van iPhone en Mac liepen uiteen).
        bron = {}
        for r in repos: bron.update(lees(os.path.join(r, 'Talen', f'{LPROJ.get(taal, taal)}.lproj', 'Melo.strings')))
        bron.update(vertaald)
        for r in repos:
            doel = os.path.join(r, 'Talen', f'{LPROJ.get(taal, taal)}.lproj', 'Melo.strings')
            staat = lees(doel)
            nieuw = []
            for e, t in tk.items():
                if e in staat: continue
                v = (t['de'] or bron.get(e)) if taal == 'de' else bron.get(e)
                if v: nieuw.append(regel(e, v))
            if nieuw:
                s = open(doel, encoding='utf-8').read()
                if not s.endswith('\n'): s += '\n'
                open(doel, 'w', encoding='utf-8').write(s + ''.join(nieuw))
            print(f'{taal} {r}: {len(nieuw)} erbij')

if __name__ == '__main__': main()
