// Toets: de opzegdatum rekent de app (Gedeeld/Termijnen.swift), niet het model, en het gesprek geeft die feiten mee (15 nov 2026,
// M02 in de geheugenronde: "Notice period: 3 months … Today is 28 October 2026 … when does my membership end?").
import Foundation

@main struct ToetsOpzegtermijn {
  static func main() {
    var goed = 0, fout = 0
    func check(_ ok: Bool, _ t: String, _ u: String = "") { if ok { goed += 1 } else { fout += 1; print("✗ \(t)  \(u)") } }
    let nl = "My gym contract in the Netherlands says: The membership runs for 12 months from 1 March 2025. After that it renews automatically. Notice period: 3 months. Today is 28 October 2026. If I cancel today, when does my membership end?"
    let nu = Termijnen.dag(2026, 10, 28)
    // In Nederland: na de eerste looptijd hooguit 1 maand opzegtermijn (art. 6:236 onder j BW) → 28 november 2026.
    if let o = Termijnen.opzegging(nl, nu: nu) {
      let e = Termijnen.einde(o)
      check(e.einde == Termijnen.dag(2026, 11, 28), "NL: einde 28 nov 2026 (1 maand, wettelijke grens)", Termijnen.tekst(e.einde))
      check(e.zeker, "NL: zeker")
      check(e.regels.joined().contains("3 months") && e.regels.joined().contains("1 month"), "NL: noemt contract (3 mnd) én de wet (1 mnd)")
    } else { check(false, "NL: opzegging herkend") }
    // Zonder Nederland: de tekst zelf, 3 maanden vanaf 28 okt → vroegst 28 januari 2027.
    let elders = nl.replacingOccurrences(of: " in the Netherlands", with: "")
    if let o = Termijnen.opzegging(elders, nu: nu) {
      let e = Termijnen.einde(o)
      check(e.einde == Termijnen.dag(2027, 1, 28), "zonder NL: vroegst 28 jan 2027 (3 maanden)", Termijnen.tekst(e.einde))
      check(!e.zeker, "zonder NL: niet zeker (verlenging onbekend, recht van het land telt)")
    } else { check(false, "zonder NL: opzegging herkend") }
    // Binnen de eerste looptijd: einde van de eerste looptijd.
    let vroeg = nl.replacingOccurrences(of: "Today is 28 October 2026", with: "Today is 1 June 2025")
    if let o = Termijnen.opzegging(vroeg, nu: nu) { check(Termijnen.einde(o).einde == Termijnen.dag(2026, 3, 1), "binnen de eerste looptijd: 1 maart 2026", Termijnen.tekst(Termijnen.einde(o).einde)) }
    // De aanwijzing voor het model noemt de datum en zegt: niet zelf rekenen.
    let a = Termijnen.aanwijzing(nl, nu: nu)
    check(a.contains("28 November 2026") && a.contains("do not calculate dates yourself"), "aanwijzing: datum en niet zelf rekenen")
    check(Termijnen.aanwijzing("Wat is de hoofdstad van Frankrijk?", nu: nu).isEmpty, "gewone vraag: geen aanwijzing")
    // Het gesprek geeft het mee.
    let g = (try? String(contentsOfFile: "Gedeeld/MeloGesprek.swift", encoding: .utf8)) ?? ""
    check(g.contains("+ Termijnen.aanwijzing(t) +"), "MeloGesprek geeft de uitgerekende termijnen mee")
    print("toets-opzegtermijn: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
