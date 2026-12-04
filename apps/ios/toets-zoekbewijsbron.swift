// Toets: waar het zoekbewijs vandaan kwam, en de bewaarde proefreden (2 dec 2026). Aparte toetsschrijver (docs/testen/TOETS-EERST.md).
// Met de echte Zoekbewijs.swift (-D TOETS: zonder StoreKit). Opslag in een woordenboek, eigen UserDefaults-suite: nooit de
// sleutelhanger of de instellingen van de gebruiker. Verzonnen bewijzen. Zelfde bestand op de Mac en de iPhone.
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func kijk(_ ok: Bool, _ naam: String, _ extra: String = "") {
  if ok { goed += 1; print("  ✓ \(naam)") } else { fout += 1; print("  ✗ \(naam) \(extra)") }
}

final class Kast: @unchecked Sendable { var w: [String: String] = [:] }
final class Prof: @unchecked Sendable { var p: String? = "hoofd" }

func bewijs(_ c: Character) -> String { String(repeating: c, count: 48) }

@main struct ToetsZoekbewijsBron {
  static func main() {
    let suite = "toets.zoekbewijsbron.\(UUID().uuidString)"
    guard let d = UserDefaults(suiteName: suite) else { print("✗ geen suite"); exit(1) }
    let kast = Kast()
    Zoekbewijs.opslag = Zoekbewijs.Opslag(lees: { kast.w[$0] }, schrijf: { k, v in kast.w[k] = v })
    Zoekbewijs.d = d
    let prof = Prof()
    Zoekbewijs.profiel = { prof.p }
    func schoon() { kast.w = [:]; for k in d.dictionaryRepresentation().keys { d.removeObject(forKey: k) } }

    print("WhatsApp-bewijs")
    schoon()
    Zoekbewijs.zetVanWhatsApp(bewijs("a"))
    kijk(Zoekbewijs.waarde == bewijs("a"), "zetVanWhatsApp met bewijs: dat is de waarde")
    Zoekbewijs.zetVanWhatsApp(nil)
    kijk(Zoekbewijs.waarde == nil, "zetVanWhatsApp(nil) wist een bewijs dat van WhatsApp kwam")

    schoon()
    Zoekbewijs.waarde = bewijs("b")   // TestFlight, test-Pro of relay
    Zoekbewijs.zetVanWhatsApp(nil)
    kijk(Zoekbewijs.waarde == bewijs("b"), "zetVanWhatsApp(nil) laat een ander bewijs staan")
    Zoekbewijs.wisVanWhatsApp()
    kijk(Zoekbewijs.waarde == bewijs("b"), "wisVanWhatsApp laat een ander bewijs staan")

    schoon()
    Zoekbewijs.zetVanWhatsApp(bewijs("c"))
    Zoekbewijs.wisVanWhatsApp()
    kijk(Zoekbewijs.waarde == nil, "wisVanWhatsApp wist het WhatsApp-bewijs")

    schoon()
    Zoekbewijs.zetVanWhatsApp(bewijs("c"))
    Zoekbewijs.waarde = bewijs("d")
    Zoekbewijs.zetVanWhatsApp(nil)
    kijk(Zoekbewijs.waarde == bewijs("d"), "na WhatsApp gewoon via waarde = gezet: zetVanWhatsApp(nil) wist dat niet")
    Zoekbewijs.wisVanWhatsApp()
    kijk(Zoekbewijs.waarde == bewijs("d"), "en wisVanWhatsApp ook niet")

    schoon()
    Zoekbewijs.waarde = bewijs("e")
    Zoekbewijs.zetVanWhatsApp(bewijs("f"))
    kijk(Zoekbewijs.waarde == bewijs("f"), "WhatsApp-bewijs vervangt een ander bewijs")
    Zoekbewijs.zetVanWhatsApp(nil)
    kijk(Zoekbewijs.waarde == nil, "en is daarna weer te wissen")

    schoon()
    Zoekbewijs.zetVanWhatsApp(nil)
    Zoekbewijs.wisVanWhatsApp()
    kijk(Zoekbewijs.waarde == nil, "wissen zonder bewijs: niets aan de hand")

    print("Proefreden")
    schoon()
    kijk(Zoekbewijs.proefReden == nil, "zonder reden: nil")
    Zoekbewijs.bewaarProefReden("vol")
    kijk(Zoekbewijs.proefReden == "vol", "vol bewaard")
    Zoekbewijs.bewaarProefReden("proef-voorbij")
    kijk(Zoekbewijs.proefReden == "proef-voorbij", "proef-voorbij vervangt vol")
    prof.p = "kind"
    kijk(Zoekbewijs.proefReden == nil, "ander profiel: eigen (lege) reden")
    Zoekbewijs.bewaarProefReden("vol")
    prof.p = "hoofd"
    kijk(Zoekbewijs.proefReden == "proef-voorbij", "per profiel gescheiden")
    Zoekbewijs.bewaarProefReden(nil)
    kijk(Zoekbewijs.proefReden == nil, "bewaarProefReden(nil) wist")
    prof.p = "kind"
    kijk(Zoekbewijs.proefReden == "vol", "het andere profiel houdt de zijne")
    Zoekbewijs.bewaarProefReden(nil)
    prof.p = "hoofd"

    print("Eigenschap: willekeurige reeksen")
    var w = Willekeur()
    let bewijzen = (0..<6).map { bewijs(Character(String(UnicodeScalar(UInt8(97 + $0))))) }
    w.eigenschap("zetVanWhatsApp/wisVanWhatsApp wissen alleen wat van WhatsApp kwam") { g in
      schoon()
      // Eigen model: de waarde en of die van WhatsApp kwam. WhatsApp-bewijzen (a-c) en andere (d-f) zijn nooit gelijk.
      var waarde: String?, vanWA = false
      var stappen: [String] = []
      for _ in 0..<g.geheel(1...15) {
        switch g.geheel(0...3) {
        case 0:
          let b = g.kies(Array(bewijzen[0..<3])); stappen.append("wa(\(b.prefix(1)))")
          Zoekbewijs.zetVanWhatsApp(b); waarde = b; vanWA = true
        case 1:
          let b = g.kies(Array(bewijzen[3..<6]).filter { $0 != waarde }); stappen.append("waarde=\(b.prefix(1))")
          Zoekbewijs.waarde = b; waarde = b; vanWA = false
        case 2:
          stappen.append("wa(nil)"); Zoekbewijs.zetVanWhatsApp(nil)
          if vanWA { waarde = nil; vanWA = false }
        default:
          stappen.append("wis"); Zoekbewijs.wisVanWhatsApp()
          if vanWA { waarde = nil; vanWA = false }
        }
        if Zoekbewijs.waarde != waarde { return "na \(stappen.joined(separator: " ")): \(Zoekbewijs.waarde?.prefix(1) ?? "nil") ≠ \(waarde?.prefix(1) ?? "nil")" }
      }
      return nil
    }
    w.eigenschap("proefReden per profiel") { g in
      schoon()
      var model: [String: String] = [:]
      for _ in 0..<g.geheel(1...12) {
        let p = g.kies(["hoofd", "kind", "gast"]); prof.p = p
        let r: String? = g.kies(["vol", "proef-voorbij", nil])
        Zoekbewijs.bewaarProefReden(r); model[p] = r
        for q in ["hoofd", "kind", "gast"] {
          prof.p = q
          if Zoekbewijs.proefReden != model[q] { return "profiel \(q): \(Zoekbewijs.proefReden ?? "nil") ≠ \(model[q] ?? "nil")" }
        }
      }
      return nil
    }
    prof.p = "hoofd"

    schoon()
    UserDefaults.standard.removePersistentDomain(forName: suite)
    let wk = w.klaar("zoekbewijsbron (willekeur)")
    print(fout == 0 ? "✓ zoekbewijsbron \(goed)/0 (zaad \(w.zaad))" : "zoekbewijsbron \(goed) goed, \(fout) fout (zaad \(w.zaad))")
    exit(fout == 0 && wk == 0 ? 0 : 1)
  }
}
