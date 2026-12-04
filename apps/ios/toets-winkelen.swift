// Toets voor winkelen en live meekijken (Webregels.swift Winkelregels, Webklusjes.swift Winkelhulp, Webzandbak.swift WebLive;
// Muse-functies stap 11-ios, gelijk aan de Mac). Draait op de Mac zonder scherm; nep-winkels onder melotoets://, niets gaat het
// internet op, er wordt nooit betaald. Plus de iPhone-regels: zonder blad in beeld geen stap, en de pauze op de achtergrond.
import Foundation
import AppKit
import WebKit

func L(_ nl: String, _ en: String, _ de: String) -> String { nl }
/// Zoals Droog in Gedeeld/Talen.swift buiten een proef (Kluis en Webklusjes kijken ernaar).
enum Droog { static let aan = false }

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ kreeg: String = "") { if ok { goed += 1; print("✓ " + naam) } else { fout += 1; print("✗ " + naam + (kreeg.isEmpty ? "" : " (kreeg: \(kreeg))")) } }

final class Nepwinkel: NSObject, WKURLSchemeHandler {
  var bezocht: [String] = []
  func webView(_ w: WKWebView, start t: WKURLSchemeTask) {
    let u = t.request.url!
    bezocht.append((u.host() ?? "") + u.path)
    let html = pagina(u.host() ?? "", u.path)
    t.didReceive(HTTPURLResponse(url: u, statusCode: html == nil ? 404 : 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "text/html; charset=utf-8"])!)
    t.didReceive(Data((html ?? "weg").utf8)); t.didFinish()
  }
  func webView(_ w: WKWebView, stop t: WKURLSchemeTask) {}
  func ld(_ naam: String, _ prijs: String, _ score: String, _ n: Int) -> String {
    #"<script type="application/ld+json">{"@type":"Product","name":"\#(naam)","offers":{"@type":"Offer","price":"\#(prijs)","priceCurrency":"EUR"},"aggregateRating":{"ratingValue":"\#(score)","reviewCount":\#(n)}}</script>"#
  }
  func pagina(_ host: String, _ pad: String) -> String? {
    switch (host, pad) {
    case ("a.test", "/koptelefoon"):
      return "<html><body><h1>Koptelefoon A</h1>\(ld("Koptelefoon A", "89.99", "4.2", 310))<form method='post' action='/mandje'><button>In winkelwagen</button></form><a href='/checkout'>Afrekenen</a></body></html>"
    case ("b.test", "/koptelefoon"):
      return "<html><body><h1>Koptelefoon B</h1>\(ld("Koptelefoon B", "74.50", "4.6", 1200))<button>Bestel nu</button></body></html>"
    case ("a.test", "/mandje"):
      return "<html><body><h1>Je winkelwagen</h1><form method='post' action='/checkout'><button>Bestelling plaatsen</button></form></body></html>"
    case ("a.test", "/checkout"):
      return "<html><body><h1>Betalen</h1><button>Betaal nu met iDEAL</button></body></html>"
    default: return nil
    }
  }
}

@main struct ToetsWinkelen {
  @MainActor static func main() async {
    NSApplication.shared.setActivationPolicy(.prohibited)
    WebLive.gedeeld.inBeeld = true   // het blad staat in beeld (in de app: WebLiveBlad)
    // Herkennen, zonder WebKit
    let v = Webopdracht.herken("vergelijk https://a.nl/x en https://b.nl/y")
    if case .vergelijk(let l)? = v { check(l.count == 2, "vergelijk met twee adressen") } else { check(false, "vergelijk herkend") }
    if case .inMandje? = Webopdracht.herken("leg https://a.nl/x in mijn mandje") { check(true, "in mijn mandje herkend") } else { check(false, "in mijn mandje herkend") }
    check(Webopdracht.herken("leg https://a.nl/x niet in mijn mandje") != .inMandje(URL(string: "https://a.nl/x")!), "niet in mijn mandje: niet")
    check(Webopdracht.herken("vergelijk https://a.nl/x") == nil || { if case .vergelijk = Webopdracht.herken("vergelijk https://a.nl/x")! { return false }; return true }(), "vergelijken met één adres: geen vergelijking")
    let b = Winkelregels.beoordeling([#"{"@type":"Product","aggregateRating":{"ratingValue":"8","bestRating":"10","reviewCount":"20"}}"#])
    check(b?.score == 4 && b?.aantal == 20, "beoordeling omgerekend naar 5")
    let tabel = Winkelregels.tekst([Productregel(naam: "A", winkel: "a.nl", prijs: Webprijs(bedrag: 89.99, munt: "EUR", bron: "ld"), score: 4.2, aantal: 310, adres: ""),
                                    Productregel(naam: "B", winkel: "b.nl", prijs: Webprijs(bedrag: 74.5, munt: "EUR", bron: "ld"), score: 4.6, aantal: 1200, adres: "")])
    check(tabel.contains("Goedkoopst: B bij b.nl.") && tabel.contains("Best beoordeeld: B."), "tabel met goedkoopst en best beoordeeld", tabel)
    check(Winkelregels.kassaZin == "Je mandje staat klaar. Afrekenen doe jij.", "de zin van Robin")

    // Met de nep-winkels
    let winkel = Nepwinkel()
    let hulp = Winkelhulp(toets: (schema: "melotoets", handler: winkel))
    let vergelijk = await hulp.vergelijk([URL(string: "melotoets://a.test/koptelefoon")!, URL(string: "melotoets://b.test/koptelefoon")!, URL(string: "melotoets://c.test/weg")!])
    check(vergelijk.contains("Koptelefoon A") && vergelijk.contains("Koptelefoon B") && vergelijk.contains("Goedkoopst: Koptelefoon B"), "vergelijken leest prijs en beoordeling", vergelijk)
    check(vergelijk.contains("4,6 / 5 (1200)"), "beoordeling in de tabel")
    check(!winkel.bezocht.contains("a.test/mandje") && !winkel.bezocht.contains("a.test/checkout"), "vergelijken klikt nergens op")

    // Mandje: nee op de kaart = niets
    Poort.inProef = false
    Winkelhulp.vraagJa = { _, _, _, _ in nil }
    let nee = await hulp.inMandje(URL(string: "melotoets://a.test/koptelefoon")!)
    check(nee.hasPrefix("Goed, ik leg niets") && !winkel.bezocht.contains("a.test/mandje"), "nee: niets in het mandje")
    // Ja: één klik, daarna stopt Melo
    nonisolated(unsafe) var gevraagd = ""
    Winkelhulp.vraagJa = { waar, wat, _, h in gevraagd = waar + " | " + wat; return Poort.naTik(h) }
    let ja = await hulp.inMandje(URL(string: "melotoets://a.test/koptelefoon")!)
    check(gevraagd.contains("a.test") && gevraagd.contains("Afrekenen doe jij"), "de kaart zegt waar en dat jij afrekent", gevraagd)
    check(winkel.bezocht.contains("a.test/mandje"), "ja: In winkelwagen geklikt")
    check(ja.hasSuffix("Je mandje staat klaar. Afrekenen doe jij."), "daarna: Afrekenen doe jij", ja)
    check(!winkel.bezocht.contains("a.test/checkout"), "nooit naar de kassa")
    // Alleen Bestel nu: geen mandjeknop, dus niets
    let bestel = await hulp.inMandje(URL(string: "melotoets://b.test/koptelefoon")!)
    check(bestel.hasPrefix("Ik zie geen knop"), "Bestel nu is geen mandjeknop", bestel)
    // Begint de link al bij de kassa: meteen stoppen
    let kassa = await hulp.inMandje(URL(string: "melotoets://a.test/checkout")!)
    check(kassa == Winkelregels.kassaZin, "bij de kassa: meteen stoppen", kassa)
    // Recht uit (stap 10): ook met ja niets
    Koppelrechten.lees = { $0 == "recht.web.veranderen" ? false : nil }
    winkel.bezocht = []
    let uit = await hulp.inMandje(URL(string: "melotoets://a.test/koptelefoon")!)
    check(uit.contains("staat uit") && !winkel.bezocht.contains("a.test/mandje"), "recht uit: de poort zegt nee", uit)
    Koppelrechten.lees = { _ in nil }

    // Live: stoppen en overnemen
    let live = WebLive.gedeeld
    live.begin("toets")
    check(live.stand == .bezig, "bezig")
    live.neemOver()
    check(live.stand == .overgenomen, "neem over")
    let wachter = Task { @MainActor in try await live.stap(); return "door" }
    try? await Task.sleep(for: .milliseconds(500))
    live.geefTerug()
    check((try? await wachter.value) == "door", "na teruggeven gaat Melo verder")
    live.stop()
    do { try await live.stap(); check(false, "gestopt gooit") } catch { check((error as? Webzandbak.Fout) == .gestopt, "Stop taak: de volgende stap houdt op") }
    winkel.bezocht = []
    let na = await hulp.vergelijk([URL(string: "melotoets://a.test/koptelefoon")!])
    check(!winkel.bezocht.contains("a.test/koptelefoon"), "gestopt: geen pagina meer geopend", na)
    live.klaar()
    check(live.stand == .uit, "klaar: uit")

    // iPhone: zonder blad in beeld doet Melo geen stap; op de achtergrond pauze, dan jij kiest
    live.begin("toets 2")
    live.inBeeld = false
    let zonder = Task { @MainActor in (try? await live.stap()) != nil }
    try? await Task.sleep(for: .milliseconds(500))
    check(live.stand == .bezig, "zonder blad: Melo wacht")
    live.inBeeld = true
    check(await zonder.value, "blad weer in beeld: Melo gaat verder")
    live.pauzeer()
    check(live.stand == .gepauzeerd, "naar de achtergrond: gepauzeerd")
    let wacht = Task { @MainActor in (try? await live.stap()) != nil }
    live.terug()
    check(live.vraagVerder, "terug: Melo vraagt of hij verder mag")
    try? await Task.sleep(for: .milliseconds(400))
    live.verder()
    check(await wacht.value && live.stand == .bezig, "Verder: Melo gaat door")
    live.pauzeer(); live.terug(); live.stop()
    do { try await live.stap(); check(false, "na pauze Stop: gooit") } catch { check((error as? Webzandbak.Fout) == .gestopt, "na pauze Stop taak: de klus houdt op") }
    live.klaar()
    check(live.zandbak == nil, "klaar: de browser is weg (geheugen)")
    // Wat de iPhone niet kan: eerlijk
    check(!Webklusjes.kan(.prijsVolgen(URL(string: "https://a.nl")!)) && Webklusjes.kan(.inMandje(URL(string: "https://a.nl")!)), "prijzen volgen alleen op de Mac, mandje wel")
    check(Inlogregels.verboden("mijn.ing.nl") != nil && Inlogregels.verboden("bol.com") == nil, "inloggen nooit bij banken")

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
