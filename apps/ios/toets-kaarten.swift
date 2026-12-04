// Toetst Gedeeld/Kaarten.swift: verdelen herkennen, nooit een verzonnen getal, eerlijk tot op de cent, grafiek uit een
// tabel, punten. Zonder model. Gebruik: sh toets-kaarten.sh
import Foundation

@main struct ToetsKaarten {
  static var goed = 0, fout = 0
  static func zie(_ ok: Bool, _ wat: String) { if ok { goed += 1 } else { fout += 1; print("✗ \(wat)") } }

  static func main() {
    // 1. Verdelen herkennen: (vraag, bedrag, personen, fooi)
    let ja: [(String, Double, Int, Int)] = [
      ("Verdeel € 84,60 over 6", 84.60, 6, 0),
      ("verdeel 84,60 over 6 personen", 84.60, 6, 0),
      ("We waren met z'n zessen en de rekening was 84,60 euro, wat moet ieder betalen?", 84.60, 6, 0),
      ("we waren met 4 mensen, de rekening was €132 en we willen 10% fooi. hoeveel per persoon?", 132, 4, 10),
      ("Split €120 between 4 people", 120, 4, 0),
      ("split 120 euro between four with a 15% tip", 120, 4, 15),
      ("Teile 90 € durch 3", 90, 3, 0),
      ("Tikkie voor €45 met z'n drieën", 45, 3, 0),
      ("verdeel € 1.250 over 5", 1250, 5, 0),
      ("Hoeveel moet iedereen betalen als we met 7 man €210,35 uitgaven?", 210.35, 7, 0),
    ]
    for (v, b, n, f) in ja {
      let u = Kaarten.verdeel(uit: v)
      zie(u?.bedrag == b && u?.personen == n && u?.fooi == f, "verdeel: \(v) → \(String(describing: u))")
      if let u { zie(Kaarten.klopt(u, met: v), "klopt met vraag: \(v)") }
    }
    let nee = [
      "Hoeveel is 84,60 gedeeld door 6?",          // geen bedrag met €, geen mensen → de rekenkaart doet dit
      "Wat kost een etentje voor 6 personen in Amsterdam?",
      "Ik heb € 84 en € 60 uitgegeven, verdeel dat over 2",  // twee bedragen: niet raden
      "Verdeel de taken over 3 mensen",
      "Bel me om 6 over de rekening van 84 euro",  // geen verdeelwoord
      "verdeel €50 over 1 persoon",
      "verdeel €50 over 200 mensen",
    ]
    for v in nee { zie(Kaarten.verdeel(uit: v) == nil, "geen kaart: \(v) → \(String(describing: Kaarten.verdeel(uit: v)))") }

    // 2. Nooit een verzonnen getal: wat het model invult moet in de vraag staan.
    let vraag = "We waren met z'n zessen en het kwam op 84,60 euro"
    zie(Kaarten.klopt(VerdeelGegevens(bedrag: 84.60, personen: 6), met: vraag), "klopt: echte getallen")
    zie(!Kaarten.klopt(VerdeelGegevens(bedrag: 84.00, personen: 6), met: vraag), "verzonnen bedrag")
    zie(!Kaarten.klopt(VerdeelGegevens(bedrag: 84.60, personen: 5), met: vraag), "verzonnen aantal")
    zie(!Kaarten.klopt(VerdeelGegevens(bedrag: 84.60, personen: 6, fooi: 10), met: vraag), "verzonnen fooi")
    zie(!Kaarten.klopt(VerdeelGegevens(bedrag: -5, personen: 6), met: "verdeel -5 over 6"), "negatief")

    // 3. Eerlijk tot op de cent: samen precies het totaal, verschil hooguit 1 cent.
    var rng = SystemRandomNumberGenerator()
    for _ in 0..<5000 {
      let v = VerdeelGegevens(bedrag: Double(Int.random(in: 1...999_999, using: &rng)) / 100, personen: Int.random(in: 2...50, using: &rng), fooi: [0, 5, 10, 12, 15, 20].randomElement()!)
      let d = Kaarten.delen(v)
      if d.reduce(0, +) != Kaarten.totaalCenten(v) || (d.max()! - d.min()!) > 1 || d.count != v.personen { zie(false, "delen \(v) → \(d)"); break }
    }
    zie(Kaarten.delen(VerdeelGegevens(bedrag: 66.50, personen: 3)) == [2217, 2217, 2216], "66,50 over 3")
    zie(Kaarten.totaalCenten(VerdeelGegevens(bedrag: 132, personen: 4, fooi: 10)) == 14520, "132 + 10% = 145,20")

    // 4. Grafiek uit een tabel
    let uitgaven = [["Categorie", "Bedrag"], ["Boodschappen", "€ 412,30"], ["Huur", "€ 1.250,00"], ["Vervoer", "€ 96,40"], ["**Totaal**", "**€ 1.758,70**"]]
    let g = Kaarten.grafiek(uit: uitgaven)
    zie(g?.labels == ["Boodschappen", "Huur", "Vervoer"] && g?.waarden == [412.30, 1250, 96.40] && g?.geld == true, "grafiek uitgaven → \(String(describing: g))")
    zie(Kaarten.grafiek(uit: [["Dag", "Wat"], ["Ma", "Zwemmen"], ["Di", "Tennis"]]) == nil, "geen getallen: geen grafiek")
    zie(Kaarten.grafiek(uit: [["Dag", "Km"], ["Ma", "5"]]) == nil, "één regel: geen grafiek")
    let mix = Kaarten.grafiek(uit: [["Stad", "Inwoners", "Provincie"], ["Amsterdam", "931.298", "NH"], ["Utrecht", "374.238", "UT"], ["Groningen", "-", "GR"]])
    zie(mix == nil, "een lege cel: geen grafiek")
    let pct = Kaarten.grafiek(uit: [["Partij", "Stemmen"], ["A", "31%"], ["B", "24,5%"], ["C", "12%"]])
    zie(pct?.waarden == [31, 24.5, 12], "procenten → \(String(describing: pct?.waarden))")

    // 5. Punten: alleen met echte coördinaten, minstens twee
    let a = Plek(naam: "A", breedte: 52.37, lengte: 4.89), b = Plek(naam: "B", breedte: 52.09, lengte: 5.12), leeg = Plek(naam: "C", breedte: 0, lengte: 0)
    zie(Kaarten.punten([a, b, leeg]).map(\.naam) == ["A", "B"], "punten zonder 0,0")
    zie(Kaarten.punten([a, leeg]).isEmpty, "één punt: geen kaart")

    print("toets-kaarten: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
