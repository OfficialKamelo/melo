// Toets van Gedeeld/HerinnerGesprek.swift (17 nov 2026): opvulling als titel, ontbrekende tijd, vervolg op een open kaart,
// en "verzet die" / "haal hem weg" / "wat moet ik nog doen vandaag". Zonder model, zonder agenda, zonder simulator: draait als
// gewoon programma op de Mac (toets-herinner.sh). Vaste "nu": dinsdag 17 november 2026, 10:00.
import Foundation

func toetsHerinner() {

var goed = 0, fout = 0
func ziet(_ ok: Bool, _ wat: String) { if ok { goed += 1 } else { fout += 1; print("FOUT: \(wat)") } }

let k = Calendar.current
let nu = k.date(from: DateComponents(year: 2026, month: 11, day: 17, hour: 10))!
let vandaag = k.startOfDay(for: nu)
func dag(_ n: Int) -> Date { k.date(byAdding: .day, value: n, to: vandaag)! }
func op(_ d: Date, _ u: Int, _ m: Int = 0) -> Date { k.date(bySettingHour: u, minute: m, second: 0, of: d)! }

// Opvulling is geen titel.
for t in ["ergens aan", "Ergens aan", "iets", "het", "", "  ", "something", "it", "etwas", "ergens", "aan iets", "dat"] {
  ziet(HerinnerGesprek.opvulling(t), "opvulling: «\(t)»")
}
for t in ["vuilnis buiten zetten", "de huur", "tandarts", "water drinken", "Mama bellen"] {
  ziet(!HerinnerGesprek.opvulling(t), "geen opvulling: «\(t)»")
}

// "Herinner me ergens aan": geen kaart, eerst "Waaraan?".
func stapVoor(_ zin: String) -> HerinnerGesprek.Stap? {
  guard let rest = HerinnerGesprek.vraagNaHerinnering(zin) else { return nil }
  return HerinnerGesprek.stap(HerinnerGesprek.concept(uit: rest, nu: nu), nu: nu)
}
ziet(stapVoor("Herinner me ergens aan") == .vraagTitel, "ergens aan → Waaraan?")
ziet(stapVoor("herinner me") == .vraagTitel, "herinner me → Waaraan?")
ziet(stapVoor("remind me about something") == .vraagTitel, "remind me about something → Waaraan?")
ziet(stapVoor("herinner me aan iets morgen") == .vraagTitel, "aan iets morgen → Waaraan?")
// Titel zonder tijd: "Wanneer?", nooit stil de hele dag.
ziet(stapVoor("herinner me aan de huur") == .vraagWanneer, "huur zonder tijd → Wanneer?")
ziet(stapVoor("remind me to call mom") == .vraagWanneer, "call mom → Wanneer?")
// Titel met alleen een dag: "Hoe laat?".
ziet(stapVoor("herinner me morgen aan de huur") == .vraagHoeLaat, "morgen huur → Hoe laat?")
// Compleet: meteen de kaart.
ziet(stapVoor("herinner me morgen om 9 aan de huur") == .kaart(titel: "Huur", begin: op(dag(1), 9), metTijd: true), "morgen om 9 huur → kaart")
ziet(stapVoor("herinner me vanavond om 20:00 aan het vuilnis") == .kaart(titel: "Vuilnis", begin: op(dag(0), 20), metTijd: true), "vanavond 20:00 vuilnis")
ziet(stapVoor("herinner me over een uur om water te drinken") == .kaart(titel: "Water drinken", begin: nu.addingTimeInterval(3600), metTijd: true), "over een uur water")
ziet(stapVoor("wat is het weer") == nil, "geen herinneringsvraag")

// Antwoorden op de vragen, getypt of als keuze.
var c = HerinnerGesprek.concept(uit: "ergens aan", nu: nu)
c = HerinnerGesprek.vul("Vuilnis buiten zetten, vanavond 20:00", in: c, wacht: .titel, nu: nu)
ziet(HerinnerGesprek.stap(c, nu: nu) == .kaart(titel: "Vuilnis buiten zetten", begin: op(dag(0), 20), metTijd: true), "keuze vuilnis vanavond 20:00")
c = HerinnerGesprek.vul("Water drinken, over een uur", in: HerinnerConcept(), wacht: .titel, nu: nu)
ziet(HerinnerGesprek.stap(c, nu: nu) == .kaart(titel: "Water drinken", begin: nu.addingTimeInterval(3600), metTijd: true), "keuze water over een uur")
c = HerinnerGesprek.vul("de plantjes", in: HerinnerConcept(), wacht: .titel, nu: nu)
ziet(HerinnerGesprek.stap(c, nu: nu) == .vraagWanneer, "alleen titel → Wanneer?")
c = HerinnerGesprek.vul("morgen 9:00", in: c, wacht: .wanneer, nu: nu)
ziet(HerinnerGesprek.stap(c, nu: nu) == .kaart(titel: "Plantjes", begin: op(dag(1), 9), metTijd: true), "Wanneer: morgen 9:00")
var d = HerinnerGesprek.vul("de plantjes", in: HerinnerConcept(), wacht: .titel, nu: nu)
d = HerinnerGesprek.vul("iets", in: d, wacht: .wanneer, nu: nu)
ziet(HerinnerGesprek.stap(d, nu: nu) == .vraagWanneer, "onzin als tijd → nog steeds Wanneer?")
d = HerinnerGesprek.vul("morgen", in: d, wacht: .wanneer, nu: nu)
ziet(HerinnerGesprek.stap(d, nu: nu) == .vraagHoeLaat, "alleen morgen → Hoe laat?")
d = HerinnerGesprek.vul("hele dag", in: d, wacht: .wanneer, nu: nu)
ziet(HerinnerGesprek.stap(d, nu: nu) == .kaart(titel: "Plantjes", begin: dag(1), metTijd: false), "zelf hele dag gekozen")
// Alleen een uur dat al voorbij is: morgen.
c = HerinnerGesprek.vul("om 8 uur", in: HerinnerConcept(titel: "Pillen"), wacht: .wanneer, nu: nu)
ziet(HerinnerGesprek.stap(c, nu: nu) == .kaart(titel: "Pillen", begin: op(dag(1), 8), metTijd: true), "8 uur is voorbij → morgen 8:00")

// Tijd lezen.
ziet(HerinnerGesprek.leesTijd("half 9", nu: nu).0.uur == 8 && HerinnerGesprek.leesTijd("half 9", nu: nu).0.minuut == 30, "half 9 = 8:30")
ziet(HerinnerGesprek.leesTijd("9pm", nu: nu).0.uur == 21, "9pm = 21")
ziet(HerinnerGesprek.leesTijd("vrijdag", nu: nu).0.dag == dag(3), "vrijdag = over 3 dagen")
ziet(HerinnerGesprek.leesTijd("dinsdag", nu: nu).0.dag == dag(7), "dinsdag = volgende week")
ziet(HerinnerGesprek.leesTijd("vanavond om 8", nu: nu).0.uur == 20, "vanavond om 8 = 20:00")
ziet(HerinnerGesprek.leesTijd("over 30 minuten", nu: nu).0.absoluut == nu.addingTimeInterval(1800), "over 30 minuten")
ziet(HerinnerGesprek.leesTijd("over een kwartier", nu: nu).0.absoluut == nu.addingTimeInterval(900), "over een kwartier")

// Vervolg op een open kaart.
let kaart = op(dag(0), 20)
func wijzig(_ zin: String) -> Date? {
  if case .wijzig(let t)? = HerinnerGesprek.vervolg(zin, nu: nu) { return t.pas(op: kaart, nu: nu) }
  return nil
}
ziet(wijzig("maak het 9 uur") == op(dag(0), 9), "maak het 9 uur")
ziet(wijzig("nee morgen") == op(dag(1), 20), "nee morgen houdt 20:00")
ziet(wijzig("liever vrijdag om 10:30") == op(dag(3), 10, 30), "liever vrijdag 10:30")
ziet(wijzig("make it 9am") == op(dag(0), 9), "make it 9am")
if case .voegToe(let t)? = HerinnerGesprek.vervolg("ook om 8 uur", nu: nu) { ziet(t.pas(op: kaart, nu: nu) == op(dag(0), 8), "ook om 8 uur zelfde dag") } else { ziet(false, "ook om 8 uur = voegToe") }
ziet(HerinnerGesprek.vervolg("noem het tandarts", nu: nu) == .titel("Tandarts"), "noem het tandarts")
ziet(HerinnerGesprek.vervolg("wat is het weer morgen", nu: nu) == nil, "gewone vraag met morgen is geen vervolg")
ziet(HerinnerGesprek.vervolg("herinner me morgen aan de huur", nu: nu) == nil, "nieuwe herinnering is geen vervolg")
ziet(HerinnerGesprek.vervolg("dank je", nu: nu) == nil, "dank je is geen vervolg")

// Wat er al staat.
if case .verzet(let t)? = HerinnerGesprek.bestaand("verzet die naar vrijdag", nu: nu) { ziet(t.dag == dag(3), "verzet die naar vrijdag") } else { ziet(false, "verzet die naar vrijdag herkend") }
if case .verzet(let t)? = HerinnerGesprek.bestaand("zet hem op 9 uur", nu: nu) { ziet(t.uur == 9, "zet hem op 9 uur") } else { ziet(false, "zet hem op 9 uur herkend") }
ziet(HerinnerGesprek.bestaand("haal hem weg", nu: nu) == .weg, "haal hem weg")
ziet(HerinnerGesprek.bestaand("verwijder die", nu: nu) == .weg, "verwijder die")
ziet(HerinnerGesprek.bestaand("wat moet ik nog doen vandaag", nu: nu) == .vandaag, "wat moet ik nog doen vandaag")
ziet(HerinnerGesprek.bestaand("wat moet ik doen", nu: nu) == .vandaag, "wat moet ik doen")
ziet(HerinnerGesprek.bestaand("zet hem op de tafel", nu: nu) == nil, "zet hem op de tafel is geen verzetten")
ziet(HerinnerGesprek.bestaand("haal de kinderen weg", nu: nu) == nil, "haal de kinderen weg is niet weghalen")

// Keuzes bij Wanneer?.
ziet(HerinnerGesprek.wanneerKeuzes(nu: nu) == [.vanavond, .morgenOchtend, .overEenUur], "keuzes om 10:00")
ziet(HerinnerGesprek.wanneerKeuzes(nu: op(dag(0), 21)) == [.morgenAvond, .morgenOchtend, .overEenUur], "keuzes na 20:00")

print("toets-herinner: \(goed) goed, \(fout) fout")
exit(fout == 0 ? 0 : 1)
}
