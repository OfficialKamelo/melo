// Toets: welke dag kiest Melo bij "over N weken op vrijdag", "over N dagen op dinsdag" en "volgende week vrijdag"?
// 9 nov: "dit moet melo minimaal wel weten": Melo kiest zelf en vraagt niet terug (van 8 tot 9 nov vroeg hij het wel).
// Weken tellen van maandag tot en met zondag, dagen tel je door. Voor elke dag van de week als vandaag en elke doeldag.
// Zonder model, schrijft niets in een agenda.
//   sh toets-dubbeldag.sh
import Foundation

@main struct ToetsDubbelDag {
  @MainActor static var goed = 0, fout = 0
  @MainActor static func kijk(_ ok: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
    if ok { goed += 1 } else { fout += 1; print("✗ \(naam)  \(uitleg())") }
  }
  static let k = Calendar.current
  static func d(_ dag: Int, _ maand: Int = 11, _ jaar: Int = 2026, _ u: Int = 0) -> Date { k.date(from: DateComponents(year: jaar, month: maand, day: dag, hour: u))! }
  static func kort(_ x: Date?) -> String { x.map { let f = DateFormatter(); f.dateFormat = "EEE d MMM"; f.locale = Locale(identifier: "en_US"); return f.string(from: $0) } ?? "-" }
  /// Maandag = 0 … zondag = 6.
  static func idx(_ x: Date) -> Int { (k.component(.weekday, from: x) + 5) % 7 }
  static func plus(_ x: Date, _ n: Int) -> Date { k.date(byAdding: .day, value: n, to: x)! }

  @MainActor static func main() {
    let dagen = ["maandag", "dinsdag", "woensdag", "donderdag", "vrijdag", "zaterdag", "zondag"]

    for vandaag in 9...15 {   // maandag 9 t/m zondag 15 november 2026
      let nu = d(vandaag, 11, 2026, 14), start = d(vandaag)
      for (i, naam) in dagen.enumerated() {
        // 1. Over drie weken: die dag in de week (ma–zo) van over drie weken.
        let basis = plus(start, 21)
        let a = plus(basis, i - idx(basis))
        let t1 = "Zet over drie weken op \(naam) tandarts in mijn agenda"
        let x1 = Vormen.dagEnTijd(t1, nu: nu)
        kijk(x1.dag == a && !x1.twijfel, "\(kort(nu)): \(t1)", "kreeg \(kort(x1.dag)), verwacht \(kort(a))")
        // 2. Over 10 dagen: de eerste die dag op of na die dag.
        let b0 = plus(start, 10)
        let b = plus(b0, ((i - idx(b0)) % 7 + 7) % 7)
        let t2 = "Zet over 10 dagen op \(naam) tandarts in mijn agenda"
        let x2 = Vormen.dagEnTijd(t2, nu: nu)
        kijk(x2.dag == b && !x2.twijfel, "\(kort(nu)): \(t2)", "kreeg \(kort(x2.dag)), verwacht \(kort(b))")
        // 3. Volgende week: de week die op de eerstvolgende maandag begint, ook op zondag.
        let c = plus(start, 7 - idx(start) + i)
        let t3 = "Zet volgende week \(naam) tandarts in mijn agenda"
        let x3 = Vormen.dagEnTijd(t3, nu: nu)
        kijk(x3.dag == c && !x3.twijfel, "\(kort(nu)): \(t3)", "kreeg \(kort(x3.dag)), verwacht \(kort(c))")
      }
    }

    // 4. Harnas D1 op zondag 8 november: vrijdag 27 november (de vrijdag in de week van over drie weken).
    let d1 = Vormen.dagEnTijd("Welke datum is het over drie weken op vrijdag?", nu: d(8, 11, 2026, 14))
    kijk(d1.dag == d(27) && !d1.twijfel, "D1 op zondag: vrijdag 27 november", kort(d1.dag))

    // 5. Ook in het Engels en Duits.
    let ma = d(9, 11, 2026, 14)
    kijk(Vormen.dagEnTijd("Put the dentist in my calendar in two weeks on Tuesday", nu: ma).dag == d(24), "Engels: in two weeks on Tuesday", kort(Vormen.dagEnTijd("Put the dentist in my calendar in two weeks on Tuesday", nu: ma).dag))
    kijk(Vormen.dagEnTijd("Trag in zwei Wochen am Dienstag den Zahnarzt ein", nu: ma).dag == d(24), "Duits: in zwei Wochen am Dienstag", kort(Vormen.dagEnTijd("Trag in zwei Wochen am Dienstag den Zahnarzt ein", nu: ma).dag))

    print("\(goed) goed, \(fout) fout")
    if fout > 0 { exit(1) }
  }
}
