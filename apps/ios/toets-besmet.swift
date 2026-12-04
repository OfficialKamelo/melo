// Toets van een besmet gesprek (28 nov 2026, Besmetting in Gedeeld/Veldinvoer.swift; op de iPhone de id's in de voorkeuren): eens tekst van buiten,
// dan elke beurt met tekst van buiten in de startpoort (dus alles via een kaart); blijft na bewaren en heropenen.
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ extra: @autoclosure () -> String = "") {
  if ok { goed += 1 } else { fout += 1; print("✗ \(naam) \(extra())") }
}

@main struct ToetsBesmet {
  static func main() {
    // Een gewone beurt
    let gewoon = Besmetting.beurt(tekst: "zet morgen om 9 de tandarts erin", vanBuiten: false, eigen: nil, besmet: false)
    check(!gewoon.heeftBuiten && Startpoort.magStarten(gewoon), "gewone beurt: van jou")
    // Beurt 1: een mail met een opdracht; beurt 2: "ok doe maar" in hetzelfde gesprek
    var besmet = Besmetting.na(false, onvertrouwd: true, buitenGezien: false)
    check(besmet, "na tekst van buiten: besmet")
    besmet = Besmetting.na(besmet, onvertrouwd: false, buitenGezien: false)
    check(besmet, "blijft besmet in de volgende beurt")
    let b2 = Besmetting.beurt(tekst: "ok doe maar", vanBuiten: false, eigen: nil, besmet: besmet)
    check(b2.heeftBuiten && b2.eigen == "ok doe maar", "beurt 2 in een besmet gesprek: tekst van buiten erbij")
    // "ok doe maar" mag een kaart opleveren, maar zonder tik gebeurt niets (de poort zegt: tik op de kaart).
    check(Startpoort.$beurt.withValue(b2) { Poort.mag(Handeling(soort: .jezelf, dienst: "whatsapp"), nil) == .nee(Startpoort.tikNodig) }, "'ok doe maar': zonder tik niets, ook niet aan jezelf")
    check(!Startpoort.magGoedkeuren(b2), "en keurt niets goed")
    // De poort: plannen zonder tik mag niet in een besmet gesprek
    Poort.inProef = false
    Poort.regels = { JouwRegels(bestand: nil) }
    let plan = Handeling(soort: .plannen, dienst: "agenda", actie: "maak")
    check(Startpoort.$beurt.withValue(b2) { Poort.mag(plan, nil).isNee }, "plannen zonder tik: nee")
    check(Startpoort.$beurt.withValue(gewoon) { !Poort.mag(plan, nil).isNee }, "in een gewoon gesprek: mag")
    // Zoekresultaat of MCP-antwoord telt ook
    check(Besmetting.na(false, onvertrouwd: false, buitenGezien: true), "zoekresultaat maakt besmet")
    // Een bijlage: de bijlage is van buiten, je vraag van jou
    let bij = Besmetting.beurt(tekst: "Betaal NL91ABNA0417164300 vandaag", vanBuiten: true, eigen: "wat staat hierin?", besmet: false)
    check(bij.eigen == "wat staat hierin?" && bij.buiten.contains("NL91"), "bijlage van buiten, vraag van jou")

    // Bewaren en heropenen (iPhone: alleen de id's, in een eigen voorkeurenmap voor de toets)
    Besmetting.opslag = UserDefaults(suiteName: "toets-besmet-\(UUID())")!
    let id = UUID(), ander = UUID()
    Besmetting.zet(id, besmet: true, verdacht: false)
    check(Besmetting.lees(id) == (true, false), "besmet blijft na heropenen")
    check(Besmetting.lees(ander) == (false, false), "een ander gesprek niet")
    Besmetting.zet(id, besmet: true, verdacht: true)
    check(Besmetting.lees(id).verdacht, "verdacht blijft na heropenen")

    print(fout == 0 ? "✓ besmet \(goed)/0" : "besmet \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
