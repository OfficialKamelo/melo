#!/usr/bin/env python3
"""Controleert per taal of elke tekst die de code gebruikt in de vertaaltabel staat, met dezelfde tussenvoegsels (17 nov 2026).
Gebruik: python3 vertalen/volledig.py <repo> [<repo> ...]   (de tabellen van de eerste repo, de teksten van alle repo's)
Stopt met code 1 bij een ontbrekende tekst of een kapot tussenvoegsel (%@, %d, \\n, **)."""
import sys, os, re, importlib.util
hier = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location('aanvullen', os.path.join(hier, 'aanvullen.py'))
a = importlib.util.module_from_spec(spec); spec.loader.exec_module(a)
ns = vars(a)

def tussen(s): return sorted(re.sub(r'\d\$', '', x) for x in re.findall(r'%(?:\d\$)?@|%(?:l?l)?d', s))

def main():
    repos = sys.argv[1:] or ['.']
    tk = ns['teksten'](repos)
    fout = 0
    for taal in ns['TALEN']:
        tabel = ns['lees'](os.path.join(repos[0], 'Talen', f"{ns['LPROJ'].get(taal, taal)}.lproj", 'Melo.strings'))
        mist, kapot = [], []
        for e, t in tk.items():
            if taal == 'de' and t['de']: continue
            if e in ns['EXTRA'] and taal in ('de', 'fr', 'es'): continue   # Hulplijn heeft daar een eigen tak
            v = tabel.get(e)
            if v is None: mist.append(e); continue
            if tussen(e) != tussen(v) or e.count('\n') != v.count('\n') or e.count('**') != v.count('**'): kapot.append(e)
        fout += len(mist) + len(kapot)
        print(f'{taal}: {len(tk)} teksten, {len(mist)} ontbreken, {len(kapot)} kapot' + (f'  bv. {mist[:3] or kapot[:3]}' if mist or kapot else ''))
    print('volledig' if not fout else f'NIET VOLLEDIG: {fout}')
    sys.exit(1 if fout else 0)

main()
