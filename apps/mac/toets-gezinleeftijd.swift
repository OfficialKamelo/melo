// Toets GezinLeeftijd (30 nov 2026): leeftijd rond de verjaardag, 29 februari, isVolwassen(nil), ouderMag en achttien().
// Geschreven door een aparte agent (docs/testen/TOETS-EERST.md). Echte GezinLeeftijd.swift, alleen Foundation.
// Vaste Gregoriaanse kalender in Europe/Amsterdam, zodat de uitslag niet van de Mac afhangt.
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String) { if ok { goed += 1 } else { fout += 1; print("✗ \(naam)") } }

/// SplitMix64: vaste reeks per zaad, zodat een fout altijd terugkomt.
struct Zaadreeks { var s: UInt64
  mutating func volgende() -> UInt64 { s &+= 0x9E3779B97F4A7C15; var z = s; z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB; return z ^ (z >> 31) }
  mutating func tot(_ n: Int) -> Int { Int(volgende() % UInt64(n)) }
}

@main struct ToetsGezinLeeftijd {
  static func main() {
    var k = Calendar(identifier: .gregorian); k.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
    // ouderMag kent geen kalender-parameter en gebruikt .current: die zetten we op dezelfde tijdzone.
    NSTimeZone.default = k.timeZone
    func d(_ j: Int, _ m: Int, _ dg: Int, _ u: Int = 12, _ mi: Int = 0) -> Date { k.date(from: DateComponents(year: j, month: m, day: dg, hour: u, minute: mi))! }
    let L = GezinLeeftijd.self

    // 1. Rond de 18e verjaardag (geboren 15 maart 2008, 14:30).
    let geb = d(2008, 3, 15, 14, 30)
    check(L.leeftijd(geboren: geb, nu: d(2026, 3, 14, 23, 59), kalender: k) == 17, "dag voor 18e verjaardag 23:59: 17")
    check(L.leeftijd(geboren: geb, nu: d(2026, 3, 15, 0, 0), kalender: k) == 18, "op de verjaardag 00:00: 18 (vóór het geboorte-uur)")
    check(L.leeftijd(geboren: geb, nu: d(2026, 3, 15, 9, 0), kalender: k) == 18, "op de verjaardag 09:00: 18")
    check(!L.isVolwassen(geboren: geb, nu: d(2026, 3, 14, 23, 59), kalender: k), "dag ervoor: niet volwassen")
    check(L.isVolwassen(geboren: geb, nu: d(2026, 3, 15, 0, 0), kalender: k), "op de dag: volwassen")
    check(L.leeftijd(geboren: geb, nu: d(2008, 3, 15, 15, 0), kalender: k) == 0, "dag van geboorte: 0")
    check(L.leeftijd(geboren: geb, nu: d(2000, 1, 1), kalender: k) == 0, "nu vóór geboorte: 0 (niet negatief)")
    check(L.leeftijd(geboren: geb, nu: d(2066, 3, 15), kalender: k) == 58, "58 jaar later: 58")

    // 2. Geboren op 29 februari 2008. Wat de code doet (gemeten): in een gewoon jaar telt 28 februari als verjaardag.
    let schrikkel = d(2008, 2, 29)
    let l27 = L.leeftijd(geboren: schrikkel, nu: d(2026, 2, 27), kalender: k)
    let l28 = L.leeftijd(geboren: schrikkel, nu: d(2026, 2, 28), kalender: k)
    let l01 = L.leeftijd(geboren: schrikkel, nu: d(2026, 3, 1), kalender: k)
    print("  29 feb 2008 → 27 feb 2026: \(l27), 28 feb 2026: \(l28), 1 mrt 2026: \(l01); achttien: \(L.achttien(geboren: schrikkel, kalender: k).map { k.dateComponents([.year, .month, .day], from: $0) }.debugDescription)")
    check(l27 == 17, "29 feb: 27 feb 2026 nog 17")
    check(l01 == 18, "29 feb: 1 maart 2026 zeker 18")
    check(l28 == 17 || l28 == 18, "29 feb: 28 feb 2026 is 17 of 18")
    if let a = L.achttien(geboren: schrikkel, kalender: k) {
      check(L.isVolwassen(geboren: schrikkel, nu: a, kalender: k), "29 feb: volwassen op de dag van achttien()")
      check(!L.isVolwassen(geboren: schrikkel, nu: a.addingTimeInterval(-1), kalender: k), "29 feb: één seconde vóór achttien() niet volwassen")
      check(l28 == 18 ? k.component(.day, from: a) == 28 : k.component(.day, from: a) == 1, "29 feb: achttien() en leeftijd() zijn het eens over 28 feb / 1 mrt")
    } else { check(false, "29 feb: achttien() geeft een datum") }
    check(L.leeftijd(geboren: schrikkel, nu: d(2028, 2, 29), kalender: k) == 20, "29 feb: in schrikkeljaar 2028 op 29 feb: 20")
    check(L.leeftijd(geboren: schrikkel, nu: d(2028, 2, 28), kalender: k) == 19, "29 feb: in schrikkeljaar 2028 op 28 feb nog 19")

    // 3. nil en ouderMag.
    check(!L.isVolwassen(geboren: nil, nu: d(2026, 1, 1), kalender: k), "isVolwassen(nil) = false")
    check(L.ouderMag(geboren: nil, nu: d(2026, 1, 1)), "ouderMag(nil) = true")
    check(!L.ouderMag(geboren: geb, nu: d(2026, 3, 15, 9, 0)), "ouderMag op de 18e verjaardag: false")
    check(L.ouderMag(geboren: geb, nu: d(2026, 3, 14, 12, 0)), "ouderMag de dag ervoor: true")

    // 4. achttien(): de 18e verjaardag om 00:00.
    if let a = L.achttien(geboren: geb, kalender: k) {
      check(a == d(2026, 3, 15, 0, 0), "achttien(): 15 maart 2026 00:00 Amsterdam")
      check(a == k.startOfDay(for: a), "achttien(): begin van de dag")
    } else { check(false, "achttien() geeft een datum") }
    // Over de zomertijd heen (geboren in de winter, nu in de zomer en andersom): nog steeds 00:00.
    if let a = L.achttien(geboren: d(2008, 7, 1, 0, 30), kalender: k) { check(a == d(2026, 7, 1, 0, 0), "achttien() zomer: 1 juli 00:00") }
    else { check(false, "achttien() zomer") }

    // 5. 200 willekeurige geboortedatums (vast zaad); nu rond de 18e verjaardag en ook ver ervandaan.
    var r = Zaadreeks(s: 20261130)
    var gemeten = 0
    for i in 0..<200 {
      let j = 1990 + r.tot(30), m = 1 + r.tot(12), maxDag = k.range(of: .day, in: .month, for: d(j, m, 1))!.count
      let dag = i % 25 == 0 && m == 2 && maxDag == 29 ? 29 : 1 + r.tot(maxDag)
      let geboren = d(j, m, dag, r.tot(24), r.tot(60))
      guard let a = L.achttien(geboren: geboren, kalender: k) else { check(false, "willekeurig \(i): achttien() nil"); continue }
      let afstand: TimeInterval = i % 2 == 0 ? TimeInterval(r.tot(5 * 86400) - 5 * 86400 / 2) : TimeInterval(r.tot(40 * 365 * 86400)) - 20 * 365 * 86400
      let nu = a.addingTimeInterval(afstand)
      let verwacht = a <= k.startOfDay(for: nu)
      check(L.isVolwassen(geboren: geboren, nu: nu, kalender: k) == verwacht, "willekeurig \(i): isVolwassen == (achttien <= startOfDay(nu)) voor \(geboren) op \(nu)")
      check(L.ouderMag(geboren: geboren, nu: nu) == !L.isVolwassen(geboren: geboren, nu: nu, kalender: .current), "willekeurig \(i): ouderMag = !isVolwassen")
      gemeten += 1
    }
    check(gemeten == 200, "200 willekeurige gevallen gemeten")
    // Ook elke 29 februari tussen 1992 en 2024 apart.
    for j in stride(from: 1992, through: 2024, by: 4) {
      let geboren = d(j, 2, 29, 8)
      guard let a = L.achttien(geboren: geboren, kalender: k) else { check(false, "29 feb \(j): achttien() nil"); continue }
      for uur in [-36, -12, 0, 12, 36] {
        let nu = a.addingTimeInterval(TimeInterval(uur * 3600))
        check(L.isVolwassen(geboren: geboren, nu: nu, kalender: k) == (a <= k.startOfDay(for: nu)), "29 feb \(j) \(uur) u: isVolwassen == achttien-regel")
      }
    }

    print(fout == 0 ? "✓ gezinleeftijd \(goed)/0" : "✗ gezinleeftijd \(goed)/\(fout)")
    exit(fout == 0 ? 0 : 1)
  }
}
