#!/bin/sh
# Haalt alle teksten uit Melo voor iPhone (deze map) en Melo voor Mac (MAC, standaard ../melo-mac-talen) naar vertalen/teksten.json,
# en zegt per taal hoeveel teksten nog geen vertaling hebben. Daarna: python3 vertalen/maak.py ios . en python3 vertalen/maak.py mac $MAC.
set -e
cd "$(dirname "$0")/.."
MAC=${MAC:-../melo-mac-talen}
python3 vertalen/haal.py . > vertalen/.ios.json
python3 vertalen/haal.py "$MAC" > vertalen/.mac.json
python3 - <<'PY'
import json, os
i = json.load(open('vertalen/.ios.json')); m = json.load(open('vertalen/.mac.json'))
alle = {}
for t in m: alle[t['en']] = dict(t, plek='mac:' + t['plek'])
for t in i:
    o = alle.get(t['en']); alle[t['en']] = dict(t, plek='ios:' + t['plek'], de=t['de'] or (o and o['de']))
# Codes en namen, geen tekst voor mensen (Talen.swift regelt die per taal).
niet = {'en-US', 'en_US', 'en_GB', 'en', 'keychain', 'HIIT', 'Noor'}
uit = [{k: t[k] for k in ('en', 'nl', 'de', 'plek')} for e, t in sorted(alle.items(), key=lambda x: x[1]['plek']) if e not in niet]
json.dump(uit, open('vertalen/teksten.json', 'w'), ensure_ascii=False, indent=1)
os.remove('vertalen/.ios.json'); os.remove('vertalen/.mac.json')
print(len(uit), 'teksten')
for taal in ['de', 'fr', 'es', 'it', 'pt', 'da', 'sv', 'nb', 'tr', 'ja', 'ko', 'zh', 'vi']:
    v = json.load(open(f'vertalen/vertaald/{taal}.json'))
    mist = [t['en'] for t in uit if not (t['de'] if taal == 'de' else None) and t['en'] not in v]
    if mist: print(taal, len(mist), 'zonder vertaling:', mist[:8])
PY
