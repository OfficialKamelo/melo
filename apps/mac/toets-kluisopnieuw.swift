// Toets kluis opnieuw (30 nov 2026): KluisLijnTinfoil.moetOpnieuw(_:nu:) en KluisBewijs.vers(nu:).
// Geschreven door een aparte agent (docs/testen/TOETS-EERST.md). Echte KluisLijnTinfoil.swift en Denkplek.swift; de Tinfoil-SDK
// komt uit de laatste Xcode-bouw in build-strakker/ (toets-kluisopnieuw.sh). Geen netwerk: er wordt geen client gemaakt.
import Foundation

// Denkplek.swift gebruikt TaakModel uit Taakmotor.swift; die toetsen we hier niet.
typealias TaakModel = @Sendable (_ instructies: String, _ bericht: String) async -> String

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String) { if ok { goed += 1 } else { fout += 1; print("✗ \(naam)") } }

struct Zaadreeks { var s: UInt64
  mutating func volgende() -> UInt64 { s &+= 0x9E3779B97F4A7C15; var z = s; z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB; return z ^ (z >> 31) }
}

@main struct ToetsKluisOpnieuw {
  static func main() {
    let nu = Date(timeIntervalSince1970: 1_796_000_000)  // vast moment, niet de klok van de Mac
    func bewijs(_ leeftijd: TimeInterval, geslaagd: Bool = true, pin: Bool = true) -> KluisBewijs {
      KluisBewijs(gecontroleerd: nu.addingTimeInterval(-leeftijd), geslaagd: geslaagd, vingerafdruk: "a3f961c208be4d7e9b10a3f961c208be", gelijkAanPin: pin)
    }
    let M = KluisLijnTinfoil.moetOpnieuw
    check(KluisBewijs.geldig == 3600, "geldig = 3600 s")

    // Geslaagd, 10 minuten oud: vers, niet opnieuw.
    check(bewijs(600).vers(nu: nu), "geslaagd 10 min: vers")
    check(!M(bewijs(600), nu), "geslaagd 10 min: niet opnieuw")
    // Geslaagd, 61 minuten oud: niet vers, opnieuw.
    check(!bewijs(61 * 60).vers(nu: nu), "geslaagd 61 min: niet vers")
    check(M(bewijs(61 * 60), nu), "geslaagd 61 min: opnieuw")
    // Mislukt: nooit opnieuw (de aanroeper weigert toch), nooit vers.
    for l: TimeInterval in [0, 600, 3599, 3600, 61 * 60, 7 * 86400, -600] {
      check(!M(bewijs(l, geslaagd: false), nu), "mislukt \(Int(l)) s: moetOpnieuw false")
      check(!bewijs(l, geslaagd: false).vers(nu: nu), "mislukt \(Int(l)) s: niet vers")
    }
    // Uit de toekomst: niet vers, dus (geslaagd) opnieuw.
    check(!bewijs(-60).vers(nu: nu), "toekomst 1 min: niet vers")
    check(M(bewijs(-60), nu), "toekomst 1 min: opnieuw")
    check(!bewijs(-1).vers(nu: nu), "toekomst 1 s: niet vers")
    // Randen.
    check(bewijs(0).vers(nu: nu) && !M(bewijs(0), nu), "precies nu: vers, niet opnieuw")
    check(bewijs(3599).vers(nu: nu) && !M(bewijs(3599), nu), "3599 s: vers, niet opnieuw")
    check(!bewijs(3600).vers(nu: nu) && M(bewijs(3600), nu), "precies 3600 s: niet vers, opnieuw")
    // Geslaagd maar andere vingerafdruk dan de pin: niet vers, en moetOpnieuw zegt dan ja (gemeten gedrag).
    check(!bewijs(600, pin: false).vers(nu: nu), "verkeerde pin, 10 min: niet vers")
    check(M(bewijs(600, pin: false), nu), "verkeerde pin, 10 min: moetOpnieuw true (geslaagd && !vers)")
    // Standaard-nu (Date()): een bewijs van zojuist is vers.
    check(KluisBewijs(gecontroleerd: Date(), geslaagd: true, vingerafdruk: "", gelijkAanPin: true).vers(), "vers() met de echte klok: zojuist = vers")

    // 500 willekeurige bewijzen: moetOpnieuw == geslaagd && !vers, en vers == geslaagd && pin && 0 <= leeftijd < 3600.
    var r = Zaadreeks(s: 1130)
    var ok = true
    for _ in 0..<500 {
      let l = TimeInterval(Int64(r.volgende() % 20000) - 4000) + Double(r.volgende() % 1000) / 1000
      let g = r.volgende() % 4 != 0, p = r.volgende() % 4 != 0
      let b = bewijs(l, geslaagd: g, pin: p)
      let vers = g && p && l >= 0 && l < 3600
      if b.vers(nu: nu) != vers || M(b, nu) != (g && !vers) { ok = false; print("  fout: leeftijd \(l) geslaagd \(g) pin \(p)") }
    }
    check(ok, "500 willekeurige bewijzen volgen de regel")

    print(fout == 0 ? "✓ kluisopnieuw \(goed)/0" : "✗ kluisopnieuw \(goed)/\(fout)")
    exit(fout == 0 ? 0 : 1)
  }
}
