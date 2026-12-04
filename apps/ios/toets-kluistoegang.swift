// Toets KluisToegang (2 dec 2026): van abonnement of TestFlight naar een bewijs voor Melo Cloud, met nep-StoreKit en een nep-relay.
// Aanleiding: tester op Discord, "Melo Cloud is part of Pro, and this device doesn't have Pro yet" vlak na "Je bent Pro".
// sh toets-kluistoegang.sh
import Foundation

func L(_ nl: String, _ en: String) -> String { nl }

var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ extra: String = "") {
  if ok { goed += 1; print("  ✓ \(naam)") } else { fout += 1; print("  ✗ \(naam) \(extra)") }
}

/// Wat de nep-relay terugzegt, en hoe vaak hij gevraagd werd.
final class NepRelay: @unchecked Sendable {
  private let slot = NSLock()
  var bewijsAntwoord: KluisToegang.Antwoord?
  var testFlightAntwoord: KluisToegang.Antwoord?
  var aankopen: [KluisToegang.Aankoop] = []
  var isTestFlight = false
  var wacht: UInt64 = 0
  private(set) var vragen: [String] = []
  func stuur(_ adres: URL, _ jws: String) async -> KluisToegang.Antwoord? {
    if wacht > 0 { try? await Task.sleep(nanoseconds: wacht) }
    slot.lock(); vragen.append(adres.lastPathComponent + ":" + jws); slot.unlock()
    return adres.lastPathComponent == "bewijs" ? bewijsAntwoord : testFlightAntwoord
  }
  var aantal: Int { slot.lock(); defer { slot.unlock() }; return vragen.count }
  func leeg() { slot.lock(); vragen = []; slot.unlock() }
}

func json(_ status: Int, _ o: [String: Any]) -> KluisToegang.Antwoord {
  KluisToegang.Antwoord(status: status, body: try! JSONSerialization.data(withJSONObject: o))
}
let b1 = String(repeating: "a1", count: 24), b2 = String(repeating: "b2", count: 24), wa = String(repeating: "c3", count: 24)
let nu = Date(timeIntervalSince1970: 1_796_000_000)   // vast moment
let nuMs = nu.timeIntervalSince1970 * 1000

var sleutelhanger: [String: String] = [:]
var relay = NepRelay()

/// Alles schoon: lege sleutelhanger, eigen UserDefaults, nieuwe nep-relay.
func opnieuw() {
  sleutelhanger = [:]
  Zoekbewijs.opslag = Zoekbewijs.Opslag(lees: { sleutelhanger[$0] }, schrijf: { k, v in sleutelhanger[k] = v })
  Zoekbewijs.profiel = { "hoofd" }
  let d = UserDefaults(suiteName: "toets-kluistoegang")!
  d.removePersistentDomain(forName: "toets-kluistoegang")
  KluisToegang.d = d
  relay = NepRelay()
  let r = relay
  KluisToegang.bronnen = KluisToegang.Bronnen(aankopen: { r.aankopen }, testFlight: { r.isTestFlight ? "tf-jws" : nil },
                                              stuur: { await r.stuur($0, $1) })
}
var d: UserDefaults { KluisToegang.d }

@main struct Toets {
  static func main() async {
    print("KluisToegang")

    // 1. Een abonnement wordt een bewijs, met het niveau en de rol uit het bewijs.
    opnieuw()
    relay.aankopen = [.init(jws: "ultra-jws", kind: false)]
    relay.bewijsAntwoord = json(200, ["bewijs": b1, "n": "ultra", "p": "proef", "tot": nuMs + 26 * 3600e3])
    var s = await KluisToegang.zorg(nu: nu)
    check(s == .ok, "Ultra gekocht: ok", "\(s)")
    check(Zoekbewijs.waarde == b1, "bewijs in de sleutelhanger")
    check(d.string(forKey: "kluisNiveau") == "max", "ultra van de relay is max in de app", d.string(forKey: "kluisNiveau") ?? "nil")
    check(d.string(forKey: "kluisRol") == "ouder", "zelf gekocht: ouder")
    check(d.string(forKey: KluisToegang.bronSleutel("hoofd")) == "abonnement", "bron abonnement")
    check(relay.vragen == ["bewijs:ultra-jws"], "alleen /kluis/bewijs gevraagd", "\(relay.vragen)")

    // 2. Nog ruim geldig: niets vragen.
    relay.leeg()
    s = await KluisToegang.zorg(nu: nu.addingTimeInterval(3600))
    check(s == .ok && relay.aantal == 0, "geldig bewijs: geen nieuwe vraag aan de relay", "\(s) \(relay.aantal)")
    // Minder dan een uur over: vernieuwen.
    relay.bewijsAntwoord = json(200, ["bewijs": b2, "n": "ultra", "p": "maand", "tot": nuMs + 50 * 3600e3])
    s = await KluisToegang.zorg(nu: nu.addingTimeInterval(25.5 * 3600))
    check(s == .ok && Zoekbewijs.waarde == b2 && relay.aantal == 1, "bijna verlopen: vers bewijs", "\(s) \(relay.aantal)")

    // 3. Family via Delen met gezin: rol kind, niveau gezin (geen Kimi in de app, dus geen 403 van de relay).
    opnieuw()
    relay.aankopen = [.init(jws: "fam-jws", kind: true)]
    relay.bewijsAntwoord = json(200, ["bewijs": b1, "n": "family", "p": "maand", "tot": nuMs + 3600e3 * 26])
    s = await KluisToegang.zorg(nu: nu)
    check(s == .ok && d.string(forKey: "kluisNiveau") == "gezin" && d.string(forKey: "kluisRol") == "kind", "Family gedeeld: gezin en kind")

    // 4. Het geval van de tester: TestFlight, geen abonnement. De proef wordt meteen aangevraagd.
    opnieuw()
    relay.isTestFlight = true
    relay.testFlightAntwoord = json(200, ["bewijs": b1, "n": "pro", "p": "testflight", "tot": nuMs + 26 * 3600e3])
    s = await KluisToegang.zorg(nu: nu)
    check(s == .ok && Zoekbewijs.waarde == b1, "TestFlight: 7 dagen Pro, bewijs", "\(s)")
    check(d.string(forKey: KluisToegang.bronSleutel("hoofd")) == "testflight", "bron testflight")
    check(relay.vragen == ["testflight:tf-jws"], "alleen /kluis/testflight", "\(relay.vragen)")

    // 5. Een aankoop uit de sandbox (TestFlight-tester koopt): de relay weigert (403 omgeving), de proef neemt het over.
    opnieuw()
    relay.isTestFlight = true
    relay.aankopen = [.init(jws: "sandbox-jws", kind: false)]
    relay.bewijsAntwoord = json(403, ["fout": "omgeving"])
    relay.testFlightAntwoord = json(200, ["bewijs": b1, "n": "pro", "p": "testflight", "tot": nuMs + 26 * 3600e3])
    s = await KluisToegang.zorg(nu: nu)
    check(s == .ok && relay.vragen == ["bewijs:sandbox-jws", "testflight:tf-jws"], "sandbox-aankoop geweigerd, dan de proef", "\(s) \(relay.vragen)")

    // 6. De proef is vol: eerlijk zeggen, en een uur niet opnieuw vragen.
    opnieuw()
    relay.isTestFlight = true
    relay.testFlightAntwoord = json(403, ["fout": "vol"])
    s = await KluisToegang.zorg(nu: nu)
    check(s == .proefVol && Zoekbewijs.waarde == nil, "proef vol: proefVol, geen bewijs", "\(s)")
    relay.leeg()
    s = await KluisToegang.zorg(nu: nu.addingTimeInterval(600))
    check(s == .proefVol && relay.aantal == 0, "binnen het uur: niet opnieuw vragen, wel dezelfde reden", "\(s) \(relay.aantal)")
    relay.testFlightAntwoord = json(200, ["bewijs": b1, "n": "pro", "p": "testflight", "tot": nuMs + 30 * 3600e3])
    s = await KluisToegang.zorg(nu: nu.addingTimeInterval(3700))
    check(s == .ok && relay.aantal == 1, "na een uur: plek vrij, ok", "\(s) \(relay.aantal)")

    // 7. De 7 dagen zijn voorbij.
    opnieuw()
    relay.isTestFlight = true
    relay.testFlightAntwoord = json(402, ["fout": "proef-voorbij"])
    s = await KluisToegang.zorg(nu: nu)
    check(s == .proefVoorbij, "proef voorbij: proefVoorbij", "\(s)")

    // 8. Geen abonnement, geen TestFlight: geen vraag aan de relay en geenAbonnement.
    opnieuw()
    s = await KluisToegang.zorg(nu: nu)
    check(s == .geenAbonnement && relay.aantal == 0, "niets: geenAbonnement zonder netwerk", "\(s) \(relay.aantal)")

    // 9. Een bewijs van WhatsApp blijft staan, ook zonder abonnement.
    opnieuw()
    Zoekbewijs.waarde = wa
    s = await KluisToegang.zorg(nu: nu)
    check(s == .ok && Zoekbewijs.waarde == wa && relay.aantal == 0, "WhatsApp-bewijs: niet aanraken", "\(s)")
    // De relay kende het niet meer (dwing) en er is niets anders: het blijft staan (WhatsApp beheert het), de reden klopt.
    s = await KluisToegang.zorg(dwing: true, nu: nu)
    check(s == .geenAbonnement && Zoekbewijs.waarde == wa, "WhatsApp-bewijs onbekend bij de relay: niet wissen, wel geenAbonnement", "\(s)")
    // Met een abonnement erbij vervangt het abonnement het.
    relay.aankopen = [.init(jws: "pro-jws", kind: false)]
    relay.bewijsAntwoord = json(200, ["bewijs": b1, "n": "pro", "p": "maand", "tot": nuMs + 26 * 3600e3])
    s = await KluisToegang.zorg(dwing: true, nu: nu)
    check(s == .ok && Zoekbewijs.waarde == b1, "dwing met abonnement: vers bewijs uit het abonnement")

    // 10. Opgezegd: het eigen bewijs verloopt en er is geen abonnement meer: weg.
    opnieuw()
    relay.aankopen = [.init(jws: "pro-jws", kind: false)]
    relay.bewijsAntwoord = json(200, ["bewijs": b1, "n": "pro", "p": "maand", "tot": nuMs + 26 * 3600e3])
    _ = await KluisToegang.zorg(nu: nu)
    relay.aankopen = []
    s = await KluisToegang.zorg(nu: nu.addingTimeInterval(26 * 3600))
    check(s == .geenAbonnement && Zoekbewijs.waarde == nil, "opgezegd: bewijs weg, geenAbonnement", "\(s)")

    // 11. De relay even weg: een geldig eigen bewijs blijft; een verlopen niet.
    opnieuw()
    relay.aankopen = [.init(jws: "pro-jws", kind: false)]
    relay.bewijsAntwoord = json(200, ["bewijs": b1, "n": "pro", "p": "maand", "tot": nuMs + 1800e3])
    _ = await KluisToegang.zorg(nu: nu)
    relay.bewijsAntwoord = nil
    s = await KluisToegang.zorg(nu: nu.addingTimeInterval(60))
    check(s == .ok && Zoekbewijs.waarde == b1, "relay weg, bewijs geldt nog: ok", "\(s)")
    relay.bewijsAntwoord = json(503, ["fout": "teller-druk"])
    s = await KluisToegang.zorg(nu: nu.addingTimeInterval(3600))
    check(s == .onbereikbaar && Zoekbewijs.waarde == nil, "relay 503 en bewijs verlopen: onbereikbaar, bewijs weg", "\(s)")

    // 12. Het oude TestFlight-bewijs van 30 nov (testflightTot) gaat over.
    opnieuw()
    Zoekbewijs.waarde = b1
    d.set(nuMs + 20 * 3600e3, forKey: "testflightTot.hoofd")
    s = await KluisToegang.zorg(nu: nu)
    check(s == .ok && relay.aantal == 0 && d.string(forKey: KluisToegang.bronSleutel("hoofd")) == "testflight" && d.object(forKey: "testflightTot.hoofd") == nil,
          "oud TestFlight-bewijs overgezet, geen nieuwe vraag", "\(s) \(relay.aantal)")

    // 13. Eén aanvraag tegelijk: drie vragen tegelijk (start, naar voren, eerste vraag) = één keer de relay.
    opnieuw()
    relay.isTestFlight = true
    relay.wacht = 200_000_000
    relay.testFlightAntwoord = json(200, ["bewijs": b1, "n": "pro", "p": "testflight", "tot": nuMs + 26 * 3600e3])
    async let x = KluisToegang.zorg(nu: nu), y = KluisToegang.zorg(nu: nu), z = KluisToegang.zorg(nu: nu)
    let alle = await [x, y, z]
    check(alle == [.ok, .ok, .ok] && relay.aantal == 1, "drie tegelijk: één vraag aan de relay", "\(alle) \(relay.aantal)")

    // 13b. WhatsApp mag een abonnement niet wissen (review 2 dec).
    opnieuw()
    relay.aankopen = [.init(jws: "pro-jws", kind: false)]
    relay.bewijsAntwoord = json(200, ["bewijs": b1, "n": "pro", "p": "maand", "tot": Date().timeIntervalSince1970 * 1000 + 26 * 3600e3])
    _ = await KluisToegang.zorg()
    KluisToegang.vanWhatsApp(nil)
    check(Zoekbewijs.waarde == b1, "WhatsApp zonder Pro wist het abonnement niet")
    KluisToegang.vanWhatsApp(wa)
    check(Zoekbewijs.waarde == b1, "WhatsApp-bewijs overschrijft het abonnement niet")
    opnieuw()
    KluisToegang.vanWhatsApp(wa)
    check(Zoekbewijs.waarde == wa, "zonder abonnement: WhatsApp-bewijs erin")
    KluisToegang.vanWhatsApp(nil)
    check(Zoekbewijs.waarde == nil, "WhatsApp-Pro voorbij: zijn eigen bewijs weg")

    // 14. Wat de relay terugzegt, gelezen.
    check(KluisToegang.lees(nil) == .geenAntwoord, "geen antwoord")
    check(KluisToegang.lees(json(429, ["fout": "even wachten"])) == .geenAntwoord, "429 is geen nee")
    check(KluisToegang.lees(json(200, ["bewijs": "kort", "tot": 1])) == .geweigerd, "bewijs van de verkeerde vorm: geweigerd")
    check(KluisToegang.lees(json(403, ["fout": "product"])) == .geweigerd, "ander product: geweigerd")

    // 15. Plannen en producten zoals de relay ze kent.
    check(KluisToegang.product(plan: "Pro") == "eu.kamelo.melo.pro.maand" && KluisToegang.product(plan: "Ultra") == "eu.kamelo.melo.ultra.maand"
          && KluisToegang.product(plan: "Family") == "eu.kamelo.melo.family.maand", "plan → product")
    check(KluisToegang.appNiveau(relay: "pro") == "pro" && KluisToegang.appNiveau(relay: "gezinplus") == "gezin", "niveaus van de relay")

    // 16. De onboarding zegt alleen "Je bent …" als het zo is.
    for st in [KluisToegangStand.geenAbonnement, .proefVol, .proefVoorbij, .geweigerd, .onbereikbaar] {
      let t = KluisToegang.klaarTekst(st, plan: "Ultra", testFlight: true)
      check(!t.kop.hasPrefix("Je bent"), "\(st): geen 'Je bent' in de kop", t.kop)
    }
    check(KluisToegang.klaarTekst(.ok, plan: "Ultra", testFlight: true).kop == "Je bent Pro.", "TestFlight is Pro, ook als je Ultra koos")
    check(KluisToegang.klaarTekst(.ok, plan: "Ultra", testFlight: false).kop == "Je bent Ultra.", "App Store: het plan dat je kocht")

    print("\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
