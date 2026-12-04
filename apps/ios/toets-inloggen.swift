// Toets voor inloggen na Face ID op de iPhone (Muse-functies stap 12-ios: App/Kluis.swift, App/KluisInvullen.swift,
// Inloggen.metKluis in App/Webklusjes.swift). Op de Mac zonder scherm, geheimen in het geheugen (GeheugenOpslag), nep-sites
// onder melotoets://, niets gaat het internet op. Het wachtwoord staat nooit in de uitvoer. sh toets-inloggen.sh
import Foundation
import AppKit
import WebKit

func L(_ nl: String, _ en: String, _ de: String) -> String { nl }
/// Zoals Droog in Gedeeld/Talen.swift buiten een proef (Kluis en Webklusjes kijken ernaar).
enum Droog { static let aan = false }

nonisolated(unsafe) var goed = 0, fout = 0
let ww = "Paard-Batterij-Nietje-42"
func check(_ ok: Bool, _ naam: String, _ kreeg: String = "") {
  let k = kreeg.replacingOccurrences(of: ww, with: "•••")
  if ok { goed += 1; print("✓ " + naam) } else { fout += 1; print("✗ " + naam + (k.isEmpty ? "" : " (kreeg: \(k))")) }
}

final class Nepsite: NSObject, WKURLSchemeHandler {
  func webView(_ w: WKWebView, start t: WKURLSchemeTask) {
    let u = t.request.url!
    let vang = "<script>document.addEventListener('submit', e => { e.preventDefault(); document.body.dataset.uit = [...e.target.querySelectorAll('input')].map(i => i.value).join('|'); }, false);</script>"
    let html: String? = switch (u.host() ?? "", u.path) {
      case ("winkel.test", "/login"), ("winkel-test.test", "/login"):
        "<html><body><h1>Inloggen</h1><form method='post' action='/sessie'><input name='email' type='email'><input type='password' name='ww'><button>Inloggen</button></form>\(vang)</body></html>"
      default: nil
    }
    t.didReceive(HTTPURLResponse(url: u, statusCode: html == nil ? 404 : 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "text/html; charset=utf-8"])!)
    t.didReceive(Data((html ?? "weg").utf8)); t.didFinish()
  }
  func webView(_ w: WKWebView, stop t: WKURLSchemeTask) {}
}

@main struct ToetsInloggen {
  @MainActor static func main() async {
    NSApplication.shared.setActivationPolicy(.prohibited)
    Inlogkluis.toetsSchema = "melotoets"
    WebLive.gedeeld.inBeeld = true
    WebLive.gedeeld.begin("toets")
    let site = Nepsite()
    let map = FileManager.default.temporaryDirectory.appending(path: "toets-inloggen-\(UUID().uuidString)")
    let kluis = Inlogkluis(map: map, opslag: GeheugenOpslag())

    // In de kluis
    let l = try? kluis.voegToe(naam: "Winkel", adres: URL(string: "melotoets://winkel.test/login")!, gebruiker: "jij@voorbeeld.nl", wachtwoord: ww)
    check(l != nil && kluis.logins.count == 1, "login bewaard")
    check((try? kluis.voegToe(naam: "", adres: URL(string: "https://mijn.ing.nl/login")!, gebruiker: "a", wachtwoord: "b")) == nil, "bank: nooit in de kluis")
    check("\(kluis.wachtwoord(l!.id)!)" == "•••", "wachtwoord print als •••")
    check(!((try? Data(contentsOf: kluis.bestand)).map { String(decoding: $0, as: UTF8.self).contains("jij@voorbeeld.nl") } ?? true), "het bestand is versleuteld")

    func pagina(_ pad: String) async -> Webzandbak {
      let z = Webzandbak(profiel: nil, toets: (schema: "melotoets", handler: site))
      await z.zetRegels()
      try? await z.open(URL(string: "melotoets://winkel.test" + pad)!)
      return z
    }
    func uit(_ z: Webzandbak) async -> String { (try? await z.web.evaluateJavaScript("document.body.dataset.uit || ''") as? String) ?? "" }

    // Jouw woorden noemen de site niet: niet
    var z = await pagina("/login")
    Inloggen.vraagJa = { _, _ in true }
    Inlogregels.bevestig = { _ in true }
    var r = await Inloggen.metKluis(kluis, z, site: "winkel.test", aanleiding: .jouwBericht("log in op mijn account"))
    if case .niet = r { check(await uit(z) == "", "site niet genoemd: niets ingevuld") } else { check(false, "site niet genoemd: niets ingevuld") }

    // Nee op de kaart
    Inloggen.vraagJa = { _, _ in false }
    r = await Inloggen.metKluis(kluis, z, site: "winkel.test", aanleiding: .jouwBericht("log in op winkel.test"))
    if case .niet = r { check(await uit(z) == "", "nee op de kaart: niets ingevuld") } else { check(false, "nee op de kaart: niets ingevuld") }

    // Ja op de kaart, maar geen Face ID
    Inloggen.vraagJa = { _, _ in true }
    Inlogregels.bevestig = { _ in false }
    r = await Inloggen.metKluis(kluis, z, site: "winkel.test", aanleiding: .jouwBericht("log in op winkel.test"))
    if case .niet(let zin) = r { check(await uit(z) == "" && zin.contains("Face ID"), "zonder Face ID: niets ingevuld", zin) } else { check(false, "zonder Face ID: niets ingevuld") }

    // Ja en Face ID: het wachtwoord gaat rechtstreeks het veld in
    nonisolated(unsafe) var gevraagdVoor = ""
    Inlogregels.bevestig = { s in gevraagdVoor = s; return true }
    r = await Inloggen.metKluis(kluis, z, site: "winkel.test", aanleiding: .jouwBericht("log in op winkel.test"))
    if case .gelukt = r { check(true, "ja + Face ID: ingelogd") } else { check(false, "ja + Face ID: ingelogd", "\(r)") }
    check(gevraagdVoor == "winkel.test", "Face ID voor precies deze site", gevraagdVoor)
    check(await uit(z) == "jij@voorbeeld.nl|\(ww)", "gebruiker en wachtwoord in de velden")

    // Een site die erop lijkt: geen login voor dit adres
    z = Webzandbak(profiel: nil, toets: (schema: "melotoets", handler: site)); await z.zetRegels()
    try? await z.open(URL(string: "melotoets://winkel-test.test/login")!)
    r = await Inloggen.metKluis(kluis, z, site: "winkel-test.test", aanleiding: .jouwBericht("log in op winkel-test.test"))
    if case .niet = r { check(await uit(z) == "", "lijkt erop: niets ingevuld") } else { check(false, "lijkt erop: niets ingevuld") }

    // Twee logins op één site: Melo kiest niet
    _ = try? kluis.voegToe(naam: "Ander", adres: URL(string: "melotoets://winkel.test/login")!, gebruiker: "ander@voorbeeld.nl", wachtwoord: "Iets-Anders-123")
    z = await pagina("/login")
    r = await Inloggen.metKluis(kluis, z, site: "winkel.test", aanleiding: .jouwBericht("log in op winkel.test"))
    if case .niet(let zin) = r { check(zin.contains("meer dan één"), "twee logins: Melo kiest niet", zin) } else { check(false, "twee logins: Melo kiest niet") }

    // Verboden sites en Stop
    check(Inlogregels.verboden("www.paypal.com") != nil && Inlogregels.verboden("digid.nl") != nil, "PayPal en DigiD: nooit")
    kluis.wisAlles()
    check(kluis.logins.isEmpty, "Gegevens wissen: de kluis is leeg")
    WebLive.gedeeld.klaar()
    try? FileManager.default.removeItem(at: map)

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
