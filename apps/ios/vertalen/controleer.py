#!/usr/bin/env python3
"""Controleert de vertaaltabellen in <map>/<taal>.lproj/Melo.strings tegen vertalen/teksten.json: elke tekst vertaald,
evenveel tussenvoegsels, geen lege vertaling, en geen punt achter een tekst die in het Engels zonder punt eindigt (een kop
of knop eindigt nooit op een punt, SCHRIJFREGELS)."""
import sys, os, json, re, plistlib, subprocess
hier = os.path.dirname(os.path.abspath(__file__))
map_ = sys.argv[1]
teksten = json.load(open(os.path.join(hier, 'teksten.json')))
fout = 0
def tel(t): return len(re.findall(r'%(?:\d\$)?@', t))
for lproj in sorted(os.listdir(map_)):
    taal = lproj.split('.')[0]
    d = plistlib.loads(subprocess.run(['plutil', '-convert', 'xml1', '-o', '-', os.path.join(map_, lproj, 'Melo.strings')], capture_output=True, check=True).stdout)
    fouten = []
    for t in teksten:
        en = t['en']
        if '%@%@' in en: fouten.append(f'twee tussenvoegsels tegen elkaar in de code (niet te vertalen): {t["plek"]}')
        if taal == 'de' and t['de']: continue
        v = d.get(en)
        if not v: fouten.append(f'ontbreekt: {en[:60]}'); continue
        if tel(v) != tel(en): fouten.append(f'tussenvoegsels: {en[:50]} → {v[:50]}')
        if re.search(r'[A-Za-z0-9)]$', en.rstrip()) and re.search(r'(?<!\.)[.。]$', v.rstrip()) and not en.endswith('…'):
            fouten.append(f'punt erachter: {en[:50]} → {v[:50]}')
    print(f'{taal}: {len(d)} teksten, {len(fouten)} fouten')
    for f in fouten[:10]: print('  ', f)
    fout += len(fouten)
sys.exit(1 if fout else 0)
