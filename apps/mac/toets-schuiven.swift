// Toets voor Schuiven.doel (sh toets-schuiven.sh): waar het gesprek heen schuift. Zonder scherm, een paar seconden.
import Foundation
@main struct ToetsSchuiven {
  static func main() {
    var fout = 0
    func c(_ w: Schuiven.Doel, _ v: Schuiven.Doel, _ n: String) { if w != v { fout += 1; print("✗ \(n): \(w), moet \(v)") } }
    c(Schuiven.doel(zelfGescrold: false, vanJou: false, kaartWacht: false, hulplijn: false), .begin, "antwoord: begin bovenaan")
    c(Schuiven.doel(zelfGescrold: false, vanJou: true, kaartWacht: false, hulplijn: false), .eind, "jouw vraag: einde")
    c(Schuiven.doel(zelfGescrold: false, vanJou: false, kaartWacht: true, hulplijn: false), .eind, "kaart wacht: einde")
    c(Schuiven.doel(zelfGescrold: false, vanJou: false, kaartWacht: false, hulplijn: true), .eind, "hulplijn: einde")
    c(Schuiven.doel(zelfGescrold: true, vanJou: false, kaartWacht: true, hulplijn: true), .niets, "zelf gescrold: niets")
    print("toets-schuiven: \(5 - fout) goed, \(fout) fout"); exit(fout == 0 ? 0 : 1)
  }
}
