// Toetsen met willekeurige invoer voor Swift (plan tegen AI slop, stap 3, 29 nov 2026). Geen pakket: een kleine generator
// met een zaad (SplitMix64). Gaat een eigenschap mis, dan staan het zaad en de invoer in de uitvoer; met WILLEKEUR_ZAAD=<zaad>
// zie je dezelfde fout opnieuw. WILLEKEUR_AANTAL=<n> draait langer (standaard 500).
//
//   var w = Willekeur()
//   w.eigenschap("nooit negatief") { g in let x = g.geheel(-9...9); return f(x) >= 0 ? nil : "f(\(x)) = \(f(x))" }
//   exit(w.klaar("mijn-toets"))
//
// De controle geeft nil (goed) of een tekst met wat er mis is. Zet de invoer in die tekst.
import Foundation

struct Kans {
  private var s: UInt64
  init(_ zaad: UInt64) { s = zaad }
  mutating func volgende() -> UInt64 {
    s &+= 0x9E3779B97F4A7C15
    var z = s
    z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
    z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
    return z ^ (z >> 31)
  }
  mutating func geheel(_ r: ClosedRange<Int>) -> Int { r.lowerBound + Int(volgende() % UInt64(r.upperBound - r.lowerBound + 1)) }
  mutating func ja(_ p: Double = 0.5) -> Bool { Double(volgende() >> 11) / Double(1 << 53) < p }
  mutating func kies<T>(_ lijst: [T]) -> T { lijst[geheel(0...(lijst.count - 1))] }
  mutating func tekst(_ tekens: String, _ lengte: ClosedRange<Int>) -> String {
    let t = Array(tekens); return String((0..<geheel(lengte)).map { _ in kies(t) })
  }
}

struct Willekeur {
  let zaad: UInt64
  let aantal: Int
  var kans: Kans
  private(set) var goed = 0, fout = 0

  init() {
    let env = ProcessInfo.processInfo.environment
    zaad = env["WILLEKEUR_ZAAD"].flatMap(UInt64.init) ?? UInt64.random(in: 1...UInt64(Int32.max))
    aantal = env["WILLEKEUR_AANTAL"].flatMap(Int.init) ?? 500
    kans = Kans(zaad)
  }

  mutating func eigenschap(_ naam: String, aantal n: Int? = nil, _ controle: (inout Kans) -> String?) {
    let keer = n ?? aantal
    for i in 1...keer {
      if let waarom = controle(&kans) {
        fout += 1
        print("  ✗ \(naam)\n    zaad \(zaad), poging \(i): \(waarom)")
        return
      }
    }
    goed += 1
    print("  ✓ \(naam) (\(keer)×)")
  }

  /// Samenvatting; geeft de exitcode.
  func klaar(_ titel: String) -> Int32 {
    print("\n\(titel): \(goed) geslaagd, \(fout) mislukt (zaad \(zaad); opnieuw: WILLEKEUR_ZAAD=\(zaad))")
    return fout == 0 ? 0 : 1
  }
}
