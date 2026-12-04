// Toets voor tokenvernieuwing (17 nov 2026, review bouw 89): een eigen categorie zonder kaart, maar in een proef nooit naar de
// echte dienst. Bewijs met een nagebootste transportlaag: (1) in een proef zonder Verkeer.nep gaat er niets het netwerk op en
// blijft de sleutel staan; (2) met Verkeer.nep wordt precies één verzoek gedaan en komt de nieuwe sleutel terug; (3) invalid_grant
// = opnieuw koppelen, zonder tweede poging. Sleutels alleen in het geheugen (Sleutelhanger.geheugen). Draaien: sh toets-tokenvernieuwing.sh.
import Foundation
import SwiftUI

extension Color { init(hex: UInt32) { self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255) } }
enum Proef { static let zonderKoppelingen = false }

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ extra: String = "") { if ok { goed += 1 } else { fout += 1; print("✗ \(naam) \(extra)") } }

final class Teller: @unchecked Sendable {
  private let slot = NSLock(); private var _n = 0
  var n: Int { slot.lock(); defer { slot.unlock() }; return _n }
  func tel() { slot.lock(); _n += 1; slot.unlock() }
}

@main struct ToetsTokenvernieuwing {
  static func main() async {
    let oud = Sleutels(toegang: "oud", vernieuw: "r1", tot: Date().addingTimeInterval(-60), account: "proef@voorbeeld.nl")
    Sleutelhanger.geheugen = [.microsoft: oud]
    let echt = Teller()
    Verkeer.echtGezien = { _ in echt.tel() }
    check(Droog.aan, "deze toets draait als proef (MELO_TOETS)")

    // 1. Proef zonder nagebootste transportlaag: niets naar buiten, sleutel ongewijzigd.
    Verkeer.nep = nil
    var gooide = false
    do { _ = try await Koppeling.vernieuw("https://login.microsoftonline.com/common/oauth2/v2.0/token", ["grant_type": "refresh_token", "refresh_token": "r1"], vorige: oud, plek: .microsoft) }
    catch { gooide = true }
    check(gooide && echt.n == 0, "proef: geen echt verzoek bij vernieuwen", "echt=\(echt.n)")
    check(Sleutelhanger.geheugen?[.microsoft] == oud, "proef: sleutel blijft staan")

    // 2. Met Verkeer.nep: één verzoek, de nieuwe sleutel.
    let nep = Teller()
    Verkeer.nep = { r in
      nep.tel()
      let d = try! JSONSerialization.data(withJSONObject: ["access_token": "nieuw", "refresh_token": "r2", "expires_in": 3600])
      return (d, HTTPURLResponse(url: r.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
    }
    let n = try? await Koppeling.vernieuw("https://login.microsoftonline.com/common/oauth2/v2.0/token", ["grant_type": "refresh_token", "refresh_token": "r1"], vorige: oud, plek: .microsoft)
    check(n?.toegang == "nieuw" && n?.vernieuw == "r2" && nep.n == 1 && echt.n == 0, "nep: één verzoek, nieuwe sleutel", "nep=\(nep.n) echt=\(echt.n)")

    // 3. invalid_grant: opnieuw koppelen, geen tweede poging.
    let nep3 = Teller()
    Verkeer.nep = { r in
      nep3.tel()
      let d = try! JSONSerialization.data(withJSONObject: ["error": "invalid_grant"])
      return (d, HTTPURLResponse(url: r.url!, statusCode: 400, httpVersion: nil, headerFields: nil)!)
    }
    var verlopen = false
    do { _ = try await Koppeling.vernieuw("https://login.microsoftonline.com/common/oauth2/v2.0/token", [:], vorige: oud, plek: .microsoft) }
    catch ConnectorFout.verlopen { verlopen = true } catch {}
    check(verlopen && nep3.n == 1 && echt.n == 0, "invalid_grant: opnieuw koppelen, één verzoek", "n=\(nep3.n)")
    Koppeling.inOrde(.microsoft)
    print("toets-tokenvernieuwing: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
