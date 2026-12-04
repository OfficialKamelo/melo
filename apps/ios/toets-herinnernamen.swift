// toets-herinnernamen.swift — namen van herinneringen in Je dag (23 nov: "Herinneringen: Praktijkexamen auto,
// HerinneringHerinnering."). Nieuwe gevallen. sh toets-herinnernamen.sh
import Foundation

@main struct ToetsHerinnerNamen {
  static func main() {
    var goed = 0, fout = 0
    func check(_ ok: Bool, _ naam: String, _ extra: String = "") { if ok { goed += 1 } else { fout += 1; print("✗ \(naam)  \(extra)") } }
    let a = Dagstart.schoneTitels(["Praktijkexamen auto", "HerinneringHerinnering"])
    check(a == ["Praktijkexamen auto"], "HerinneringHerinnering telt niet", "\(a)")
    let b = Dagstart.schoneTitels(["Bel mamBel mam", "  ", "Reminder", "Paspoort verlengen", "paspoort verlengen"])
    check(b == ["Bel mam", "Paspoort verlengen"], "herhaling, leeg, kaal woord en dubbel", "\(b)")
    let c = Dagstart.schoneTitels(["Abba", "Tandarts bellen"])
    check(c == ["Abba", "Tandarts bellen"], "een gewone naam blijft (Abba is geen herhaling van 2+ tekens)", "\(c)")
    // De hele regel in de melding.
    let nu = Date()
    let i = Dagstart.inhoud(om: nu, afspraken: [], herinneringen: [.init(titel: "Praktijkexamen auto", tijd: nil), .init(titel: "HerinneringHerinnering", tijd: nil)],
                            weer: nil, trein: nil, vluchten: [])
    check(i != nil && !i!.tekst.contains("HerinneringHerinnering") && i!.tekst.contains("Praktijkexamen auto"), "melding zonder dubbele titel", i?.tekst ?? "nil")
    print("toets-herinnernamen: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
