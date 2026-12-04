// Toets voor ProGrens.swift (17 nov 2026): grenzen van Free, blokken van 10 met stop, tellers per maand en dag.
import Foundation

@main struct ToetsProGrens {
  nonisolated(unsafe) static var goed = 0, fout = 0
  static func kijk(_ ok: Bool, _ wat: String) { if ok { goed += 1 } else { fout += 1; print("FOUT: \(wat)") } }

  static func main() async {
    // Onderdelen alleen met Pro
    for o in ProOnderdeel.allCases { kijk(!ProGrens.mag(o, pro: false), "\(o) dicht in Free"); kijk(ProGrens.mag(o, pro: true), "\(o) open in Pro") }
    // Papieren 25 per maand
    kijk(ProGrens.mag(.papieren, gebruikt: 24, pro: false), "25e papier mag")
    kijk(!ProGrens.mag(.papieren, gebruikt: 25, pro: false), "26e papier niet")
    kijk(ProGrens.mag(.papieren, gebruikt: 500, pro: true), "Pro zonder grens")
    // Prijs volgen 3
    kijk(ProGrens.magPrijs(actief: 2, pro: false) && !ProGrens.magPrijs(actief: 3, pro: false) && ProGrens.magPrijs(actief: 9, pro: true), "prijs 3")
    // Blokken
    kijk(ProGrens.blokken(7, pro: false) == [0..<7], "7 in Free = één blok")
    kijk(ProGrens.blokken(25, pro: false) == [0..<10], "25 in Free = eerste 10")
    kijk(ProGrens.blijftLiggen(25, pro: false) == 15, "15 blijven liggen")
    kijk(ProGrens.blokken(25, pro: true) == [0..<10, 10..<20, 20..<25], "25 in Pro = 10+10+5")
    kijk(ProGrens.blijftLiggen(25, pro: true) == 0, "Pro laat niets liggen")
    kijk(ProGrens.blokken(0, pro: true).isEmpty && ProGrens.blokken(-3, pro: false).isEmpty, "leeg")
    // doe: Free stopt bij 10
    let a = await ProGrens.doe(Array(0..<23), pro: false, stop: { false }, klus: { _ in })
    kijk(a.gedaan == 10 && a.liggen == 13, "Free doet 10 van 23 (\(a))")
    let b = await ProGrens.doe(Array(0..<23), pro: true, stop: { false }, klus: { _ in })
    kijk(b.gedaan == 23 && b.liggen == 0, "Pro doet 23 (\(b))")
    // doe: stopknop na 12
    final class Teller: @unchecked Sendable { var n = 0 }
    let t = Teller()
    let c = await ProGrens.doe(Array(0..<40), pro: true, stop: { t.n >= 12 }, klus: { _ in t.n += 1 })
    kijk(c.gedaan == 12 && c.liggen == 28, "stop na 12 (\(c))")
    // Tellers
    let domein = "toets-progrens"
    UserDefaults(suiteName: domein)!.removePersistentDomain(forName: domein)
    var k = Calendar(identifier: .gregorian); k.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
    func dag(_ s: String) -> Date { let f = ISO8601DateFormatter(); return f.date(from: s + "T12:00:00Z")! }
    let p = ProTeller(.papieren, domein: domein)
    for _ in 0..<25 { p.tel(op: dag("2026-11-17")) }
    kijk(p.aantal(op: dag("2026-11-30")) == 25, "25 in november")
    kijk(!p.mag(pro: false, op: dag("2026-11-30")), "26e in november niet")
    kijk(p.mag(pro: true, op: dag("2026-11-30")), "Pro wel")
    kijk(p.aantal(op: dag("2026-12-01")) == 0 && p.mag(pro: false, op: dag("2026-12-01")), "december weer nul")
    // Zinnen niet leeg, zonder punt-kop-probleem
    for t in ProTel.allCases { kijk(!ProGrens.zin(t).isEmpty, "zin \(t)") }
    for o in ProOnderdeel.allCases { kijk(!ProGrens.zin(o).isEmpty, "zin \(o)") }
    kijk(ProGrens.zinReeks(liggen: 13).contains("13"), "zin reeks")
    UserDefaults(suiteName: domein)!.removePersistentDomain(forName: domein)
    print("toets-progrens: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
