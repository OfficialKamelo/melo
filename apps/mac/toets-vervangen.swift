// Toets: Over jou vervangt wat niet meer klopt (Vervangen.swift, 14 nov). Zonder model, op de Mac.
//   sh toets-vervangen.sh
import Foundation

@main struct ToetsVervangen {
  static func main() {
    var goed = 0, fout = 0
    func kijk(_ ok: Bool, _ naam: String) { if ok { goed += 1; print("✓", naam) } else { fout += 1; print("✗", naam) } }
    // Zelfde soorten als Geheugen.eenmalig, kort (de echte staan in OverJou.swift / Geheugen.swift).
    let soort: (String) -> String? = { t in
      let l = t.lowercased()
      if l.hasPrefix("ik woon in") || l.hasPrefix("i live in") || l.hasPrefix("ich wohne in") { return "woont" }
      if l.hasPrefix("ik werk bij") || l.hasPrefix("ik werk als") || l.hasPrefix("i work at") { return "werk" }
      return nil
    }
    func v(_ n: String, _ o: String, _ g: Float? = nil) -> Vervangen.Reden? { Vervangen.vervangt(n, o, soort: soort, gelijkenis: g) }

    // Moet vervangen (nieuw, oud, reden)
    let wel: [(String, String, Vervangen.Reden)] = [
      ("Ik woon in Utrecht.", "Ik woon in Breda.", .zelfdeSoort),
      ("Ik werk bij ASML.", "Ik werk bij Philips.", .zelfdeSoort),
      ("Mijn lievelingskleur is groen.", "Mijn lievelingskleur is blauw.", .zelfdeOnderwerp),
      ("Mijn favoriete film is Up.", "Mijn favoriete film is Alien.", .zelfdeOnderwerp),
      ("My favourite colour is green.", "My favourite colour is blue.", .zelfdeOnderwerp),
      ("Meine Lieblingsfarbe ist Grün.", "Meine Lieblingsfarbe ist Blau.", .zelfdeOnderwerp),
      ("Ik drink eigenlijk liever thee.", "Ik drink liever koffie.", .zelfdeOnderwerp),
      ("Ik eet weer vlees.", "Ik eet geen vlees.", .omgedraaid),
      ("Ik rook niet meer.", "Ik rook.", .omgedraaid),
      ("Ik ben niet meer vegetarisch.", "Ik ben vegetarisch.", .omgedraaid),
      ("I don't drink coffee anymore.", "I drink coffee.", .omgedraaid),
      ("Ich trinke keinen Kaffee mehr.", "Ich trinke Kaffee.", .omgedraaid),
      ("Ik drink geen koffie meer.", "Ik drink elke ochtend koffie.", .omgedraaid),
      ("Mijn zus woont inmiddels in Leiden.", "Mijn zus woont in Gent.", .rechtgezet),
      ("Ik drink tegenwoordig thee.", "Ik drink koffie.", .rechtgezet),
      ("I actually prefer to run in the evening.", "I prefer to run in the morning.", .zelfdeOnderwerp),
    ]
    for (n, o, r) in wel { let u = v(n, o); kijk(u == r, "vervangt: \(o) → \(n) (\(u?.rawValue ?? "niet"))") }

    // Mag niet vervangen
    let niet: [(String, String)] = [
      ("Ik woon in Breda.", "ik woon in Breda"),                    // herhaling
      ("Mijn dochter heet Lot.", "Mijn dochter heet Noor."),        // twee dochters kan
      ("Ik speel inmiddels ook piano.", "Ik speel gitaar."),        // erbij
      ("Ik heb een kat.", "Ik heb een hond."),                      // twee huisdieren kan
      ("Ik ben inmiddels moeder.", "Ik ben verpleegkundige."),      // iets anders
      ("Ik hou niet van koriander.", "Ik hou van koken."),          // ander onderwerp
      ("Ik eet geen vlees.", "Ik eet geen vis."),                   // allebei waar
      ("Mijn lievelingskleur is groen.", "Mijn lievelingsfruit is mango."),
      ("Ik heb diabetes.", "Ik woon in Breda."),
      ("Ik drink geen alcohol.", "Ik drink graag wijn bij het eten."), // twijfel: alleen met een vector
      ("Ik krijg liever korte antwoorden.", "Ik krijg liever geen lijstjes."), // twee voorkeuren
      ("Ik drink liever thee.", "Ik drink liever koffie."),          // zonder "eigenlijk": alleen met een vector
    ]
    for (n, o) in niet { let u = v(n, o); kijk(u == nil, "blijft: \(o) + \(n) (\(u?.rawValue ?? "niet"))") }

    kijk(Vervangen.drempel > 1, "vectoren staan standaard uit")
    Vervangen.drempel = 0.85   // de vectorregel zelf blijft getoetst
    kijk(v("Ik drink geen alcohol.", "Ik drink graag wijn bij het eten.", 0.9) == .lijktOp, "vector hoog, zelfde begin: vervangt")
    kijk(v("Ik drink geen alcohol.", "Ik drink graag wijn bij het eten.", 0.7) == nil, "vector laag: blijft")
    kijk(v("Ik heb een kat.", "Mijn zus heet Lot.", 0.95) == nil, "vector hoog maar ander onderwerp: blijft")
    kijk(v("Ik speel ook piano.", "Ik speel gitaar.", 0.95) == nil, "vector hoog maar 'ook': blijft")
    kijk(Vervangen.twijfel("Ik drink geen alcohol.", "Ik drink graag wijn.") && !Vervangen.twijfel("Ik heb een kat.", "Mijn zus heet Lot."), "twijfelgevallen")
    kijk(abs(Vervangen.cosinus([1, 0], [1, 0]) - 1) < 0.0001 && abs(Vervangen.cosinus([1, 0], [0, 1])) < 0.0001 && Vervangen.cosinus([], []) == 0, "cosinus")

    // Oordeel van Gemma (14 nov): nooit bij kinderen, familie of namen; NO = vervangen.
    kijk(!Vervangen.magOordelen("Mijn zoon heet Daan.", "Mijn zoon heet Bram."), "geen oordeel: zoon met een naam")
    kijk(!Vervangen.magOordelen("Ich habe eine Tochter.", "Ich habe einen Sohn."), "geen oordeel: Tochter/Sohn")
    kijk(Vervangen.magOordelen("Ik drink geen alcohol.", "Ik drink graag wijn."), "wel oordeel: alcohol/wijn")
    kijk(Vervangen.vervangtVolgensOordeel("NO") && Vervangen.vervangtVolgensOordeel(" no.") && !Vervangen.vervangtVolgensOordeel("YES"), "NO = vervangen, YES = blijft")

    // Verval
    let nu = Date(), dag: Double = 86_400
    let vers = Vervangen.rang(datum: nu, bron: "gesprek", soort: nil, nu: nu)
    let halfjaar = Vervangen.rang(datum: nu - 180 * dag, bron: "gesprek", soort: nil, nu: nu)
    kijk(abs(halfjaar - vers / 2) < 0.001, "gesprek: na 180 dagen de helft (\(String(format: "%.2f", halfjaar)))")
    kijk(Vervangen.rang(datum: nu - 900 * dag, bron: "zelf", soort: nil, nu: nu) == 1.0, "zelf gezegd zakt niet")
    kijk(Vervangen.rang(datum: nu - 900 * dag, bron: "gesprek", soort: "woont", nu: nu) == 0.7, "woonplaats zakt niet")
    kijk(Vervangen.rang(datum: nu - 30 * dag, bron: "gesprek", soort: nil, nu: nu) > Vervangen.rang(datum: nu - 400 * dag, bron: "gesprek", soort: nil, nu: nu), "nieuwer gesprek boven ouder")
    kijk(Vervangen.rang(datum: nu - 365 * dag, bron: "overnemen", soort: nil, nu: nu) < Vervangen.rang(datum: nu - 365 * dag, bron: "zelf", soort: nil, nu: nu), "overgenomen zakt, zelf niet")

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
