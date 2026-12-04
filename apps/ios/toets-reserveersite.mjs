// Het invulscript van Reserveren op hun site (Gedeeld/Reserveersite.swift) in echte Chrome (17 nov 2026), met nagebootste
// reserveringspagina's: vult het datum, tijd en personen in, laat het naam en telefoon leeg, klikt het nergens op, en werkt
// het ook in een iframe en bij velden die later verschijnen? Geen netwerk. Gebruik: node toets-reserveersite.mjs
import { execFileSync } from 'node:child_process'
import { createRequire } from 'node:module'
import { homedir } from 'node:os'
const require = createRequire(homedir() + '/KAMELO/package.json')
const puppeteer = require('puppeteer')
import('node:fs').then(f => f.mkdirSync('build/toets', { recursive: true }))
execFileSync('swiftc', ['-O', '-parse-as-library', '-target', 'arm64-apple-macos26.0', 'Gedeeld/Reserveersite.swift', 'toets-reserveersite-druk.swift', '-o', 'build/toets/druk-script'])
const script = execFileSync('./build/toets/druk-script').toString()
const stub = `window.__melo=[];window.webkit={messageHandlers:{melo:{postMessage:function(m){(window.top.__melo||window.__melo).push(m)}}}};
  window.__klik=0;document.addEventListener('click',function(){window.__klik++},true);document.addEventListener('submit',function(e){window.__klik++;e.preventDefault()},true);`
const paginas = {
  gewoon: `<form><label>Datum <input type=date id=d></label><label for=t>Tijd</label><select id=t name=time><option>18:30</option><option>19:00</option></select>
    <label>Aantal personen <select id=p><option value="">-</option><option value="1">1 persoon</option><option value="2">2 personen</option><option value="12">12 personen</option></select></label>
    <label>Naam <input id=n></label><label>Telefoon <input id=tel type=tel></label><button type=submit>Bevestig reservering</button></form>`,
  later: `<div id=w>laden…</div><script>setTimeout(function(){document.getElementById('w').innerHTML='<input type=date id=d><input type=time id=t><input type=number name=guests id=p>'},300)</script>`,
  iframe: `<iframe id=f srcdoc="<input type=date id=d><select name=persons id=p><option>1</option><option>2</option></select>"></iframe>`,
  vol: `<input type=date id=d value="2026-12-01"><select name=people id=p><option>3</option><option selected>4</option></select>`,
}
let goed = 0, fout = 0
const check = (ok, naam, extra = '') => { if (ok) goed++; else { fout++; console.log('✗', naam, extra) } }
const b = await puppeteer.launch({ headless: true })
try {
  for (const [naam, html] of Object.entries(paginas)) {
    const p = await b.newPage()
    await p.evaluateOnNewDocument(stub + script)
    await p.goto('data:text/html;charset=utf-8,' + encodeURIComponent(`<!doctype html><body>${html}</body>`))
    await new Promise(r => setTimeout(r, 1200))
    const f = naam === 'iframe' ? p.frames().find(x => x !== p.mainFrame()) : p.mainFrame()
    const v = await f.evaluate(() => ({ d: document.getElementById('d')?.value, t: document.getElementById('t')?.value, p: document.getElementById('p')?.value,
      n: document.getElementById('n')?.value, tel: document.getElementById('tel')?.value, klik: window.__klik }))
    const berichten = await p.evaluate(() => window.__melo)
    if (naam === 'gewoon') {
      check(v.d === '2026-11-20' && v.t === '19:00' && v.p === '2', 'gewoon: datum, tijd, personen', JSON.stringify(v))
      check(v.n === '' && v.tel === '', 'gewoon: naam en telefoon leeg')
      check(berichten.some(m => m.soort === 'ingevuld' && m.datum && m.tijd && m.personen), 'gewoon: meldt ingevuld')
      check(berichten.some(m => m.soort === 'tekst' && m.tekst.includes('Bevestig')), 'gewoon: meldt de tekst')
    }
    if (naam === 'later') check(v.d === '2026-11-20' && v.t === '19:00' && v.p === '2', 'velden die later komen', JSON.stringify(v))
    if (naam === 'iframe') check(v.d === '2026-11-20' && v.p === '2', 'in een iframe', JSON.stringify(v))
    if (naam === 'vol') check(v.d === '2026-12-01' && v.p === '4', 'al ingevuld: niet overschreven', JSON.stringify(v))
    check(v.klik === 0, `${naam}: nergens op geklikt`)
    await p.close()
  }
} finally { await b.close() }
console.log(`toets-reserveersite (Chrome): ${goed} goed, ${fout} fout`)
process.exit(fout ? 1 : 0)
