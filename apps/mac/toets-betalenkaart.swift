// Toets voor je kaart invullen (Kaartbetalen.swift, Poort kaartInvullen; 28 nov 2026, sinds 29 nov zonder schakelaar). Nep-winkels onder melotoets://, een
// nepkaart in de Sleutelkast van de toets (geheugen), geen venster, geen internet. De toets print nooit kaartgegevens.
import Foundation
import AppKit
import WebKit

func L(_ nl: String, _ en: String, _ de: String) -> String { nl }
func L(_ nl: String, _ en: String) -> String { nl }
enum ZonderVenster { static let aan = true }

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ kreeg: String = "") {
  let k = kreeg.replacingOccurrences(of: "4242", with: "••••")   // nooit een kaartnummer in de uitvoer
  if ok { goed += 1; print("✓ " + naam) } else { fout += 1; print("✗ " + naam + (k.isEmpty ? "" : " (kreeg: \(k))")) }
}

final class Nepkassa: NSObject, WKURLSchemeHandler {
  var bezocht: [String] = []
  var kassaKeer: [String: Int] = [:]
  func webView(_ w: WKWebView, start t: WKURLSchemeTask) {
    let u = t.request.url!, host = u.host() ?? ""
    bezocht.append(host + u.path)
    if u.path == "/checkout" { kassaKeer[host, default: 0] += 1 }
    let html = pagina(host, u.path)
    t.didReceive(HTTPURLResponse(url: u, statusCode: html == nil ? 404 : 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "text/html; charset=utf-8"])!)
    t.didReceive(Data((html ?? "weg").utf8)); t.didFinish()
  }
  func webView(_ w: WKWebView, stop t: WKURLSchemeTask) {}
  func pagina(_ host: String, _ pad: String) -> String? {
    let totaal: String = switch host {
      case "duur.test": "64,99"
      case "wissel.test": (kassaKeer[host] ?? 0) >= 2 ? "29,99" : "24,99"
      default: "24,99"
    }
    let extra = host == "cadeau.test" ? "<p>Cadeaukaart € 25</p>" : host == "ideal.test" ? "<p>Betaal met iDEAL of Apple Pay</p>" : ""
    let verborgen: String = switch host {
      case "verstopt.test": "<input autocomplete='cc-number' style='position:absolute;left:-9999px'>"
      // Review 29 nov: net buiten het venster (rechts, links, onder), wat de oude marge van 2000 px nog doorliet.
      case "rechts.test": "<input name='cardnumber2' style='position:absolute;left:calc(100vw + 300px);top:10px;width:120px;height:20px'>"
      case "links.test": "<input name='cardnumber2' style='position:absolute;left:-200px;top:10px;width:120px;height:20px'>"
      case "onder.test": "<input name='cardnumber2' style='position:fixed;left:10px;top:150vh;width:120px;height:20px'>"
      // Nacontrole 29 nov: half over de rechter- of onderrand telt ook niet.
      case "halfrechts.test": "<input name='cardnumber2' style='position:fixed;left:calc(100vw - 50px);top:10px;width:120px;height:20px'>"
      case "halfonder.test": "<input name='cardnumber2' style='position:fixed;left:10px;top:calc(100vh - 10px);width:120px;height:20px'>"
      default: ""
    }
    switch pad {
    case "/product": return "<html><body><h1>Boek</h1>\(extra)<form method='post' action='/mandje'><button>In winkelwagen</button></form></body></html>"
    case "/mandje": return "<html><body><h1>Je winkelwagen</h1><a href='/checkout'>Afrekenen</a></body></html>"
    case "/checkout":
      return "<html><body><h1>Afrekenen</h1>\(extra)<p>Totaal: € \(totaal)</p><form method='post' action='/bevestigd'><input autocomplete='cc-number'><input autocomplete='cc-exp'><input autocomplete='cc-csc'><input autocomplete='cc-name'>\(verborgen)<button>Betaal nu</button></form></body></html>"
    case "/bevestigd": return "<html><body><h1>Bedankt voor je bestelling!</h1><p>Bestelnummer: KM-12345</p><a href='/bestellingen/KM-12345'>Bekijk je bestelling</a></body></html>"
    default: return nil
    }
  }
}

@main struct ToetsBetalenKaart {
  @MainActor static func main() async {
    NSApplication.shared.setActivationPolicy(.prohibited)
    Poort.inProef = false
    Kaartregels.max = { 5000 }
    Rechten.lees = { _ in nil }
    GoedkeuringLog.gedeeld.plek = .geheugen()
    let kassa = Nepkassa()
    let hulp = Winkelhulp(toets: (schema: "melotoets", handler: kassa))
    Winkelhulp.vraagJa = { _, _, _, h in Poort.naTik(h) }   // de mandjekaart: ja
    Winkelhulp.heeftKaart = { Betaalkaart.label() != nil }
    let betaler = Kaartbetaler(); betaler.kijkTot = 6
    Winkelhulp.naarKassa = { z, winkel, wat in await betaler.betaal(z, winkel: winkel, mandje: nil, wat: wat) }
    func u(_ s: String) -> URL { URL(string: "melotoets://" + s)! }
    func veld(_ ac: String) async -> String {
      (try? await hulp.mandjeBrowser?.web.evaluateJavaScript("document.querySelector('[autocomplete=\(ac)]') ? document.querySelector('[autocomplete=\(ac)]').value : 'geen'") as? String) ?? "?"
    }

    // Kaart: geldig, Luhn, label
    let kaart = KaartGegevens(nummer: "4242 4242 4242 4242", maand: 12, jaar: 30, naam: "J. Tester")
    Kaartbetaler.browserZichtbaar = { true }
    check(Betaalkaart.geldig(kaart), "testkaart geldig")
    check(!Betaalkaart.geldig(KaartGegevens(nummer: "4242 4242 4242 4241", maand: 12, jaar: 30, naam: "")), "Luhn fout: ongeldig")
    check(!Betaalkaart.geldig(KaartGegevens(nummer: "4242424242424242", maand: 1, jaar: 20, naam: "")), "verlopen: ongeldig")
    // A: de CVC nooit bewaren
    _ = Betaalkaart.bewaar(KaartGegevens(nummer: "4242424242424242", maand: 12, jaar: 30, cvc: "999", naam: ""))
    nonisolated(unsafe) var gelezen: KaartGegevens?
    gelezen = await Betaalkaart.haal(reden: "toets")
    check(gelezen?.cvc == "", "CVC wordt nooit bewaard")
    Betaalkaart.wis()
    // B: volgorde en Klarna
    let m1 = Betaalmethode.opKassa("Betaal met Klarna, iDEAL of Apple Pay", labels: [], kaart: true)
    check(m1 == [.applePay, .ideal, .kaart, .klarna], "volgorde: Apple Pay > iDEAL > kaart > Klarna", m1.map(\.rawValue).joined(separator: ","))
    check(Betaalmethode.voorkeur([.klarna, .kaart]) == .kaart, "Klarna nooit voorgekozen")
    check(Betaalmethode.klarna.uitleg == "Dit is later betalen. Je leent geld.", "Klarna zegt dat je leent")
    check(Kaartregels.waarom(nietOp: URL(string: "https://bol-com-kassa.nl/checkout"), winkel: "bol-com-kassa.nl", paginaTekst: "") != nil || !Oplichting.namaak("bol-com-kassa.nl"), "namaakdomein: nee (als Oplichting het herkent)")
    check(Kaartregels.bankVraagt("Bevestig de betaling in je bank-app") && !Kaartregels.bankVraagt("Bedankt"), "3D Secure herkend")
    check("\(kaart)" == "•••" && !String(describing: kaart).contains("4242"), "kaart print als •••")
    check(kaart.label.tekst == "Visa •••• 4242", "label alleen laatste vier", kaart.label.tekst)

    // Regels
    check(Kaartregels.waarom(nietOp: URL(string: "http://shop.nl/kassa"), winkel: "shop.nl", paginaTekst: "") != nil, "geen https: nee")
    check(Kaartregels.waarom(nietOp: URL(string: "https://www.paypal.com/checkout"), winkel: "paypal.com", paginaTekst: "") != nil, "PayPal: nee")
    check(Kaartregels.waarom(nietOp: URL(string: "https://www.bitvavo.com/koop"), winkel: "bitvavo.com", paginaTekst: "") != nil, "crypto: nee")
    check(Kaartregels.waarom(nietOp: URL(string: "https://boef.nl/kassa"), winkel: "bol.com", paginaTekst: "") != nil, "andere winkel dan de klus: nee")
    check(Kaartregels.waarom(nietOp: URL(string: "https://www.bol.com/kassa"), winkel: "bol.com", paginaTekst: "Totaal € 12,00") == nil, "gewone winkel: mag")
    check(Kaartregels.totaalOpScherm("Subtotaal € 20,00\nBezorging € 4,99\nTotaal: € 24,99") == 2499, "totaal van de kassa")
    check(Kaartregels.bestelnummer("Bestelnummer: KM-12345") == nil, "geen bedankt: geen bon")
    check(Kaartregels.bestelnummer("Bedankt voor je bestelling! Ordernummer 987654") == "987654", "bestelnummer na bevestiging")
    var m = Mandje(); m.regels = [.init(naam: "Boek", stukprijs: 2000, aantal: 1)]; m.bezorging = 499
    check(Kaartregels.controle(opScherm: 2499, mandje: m, grens: nil) == nil, "mandje en kassa gelijk: door")
    check(Kaartregels.controle(opScherm: 2999, mandje: m, grens: nil)?.contains("Ik stop") == true, "mandje en kassa verschillen: stop")
    check(Kaartregels.controle(opScherm: 2499, mandje: m, grens: 2000) != nil, "boven de grens van het mandje: stop")
    check(Kaartregels.controle(opScherm: nil, mandje: nil, grens: nil) != nil, "geen totaal: stop")

    // 1. Geen kaart in Melo: alleen het mandje, niets ingevuld (sinds 29 nov geen schakelaar meer)
    Betaalkaart.wis()
    let uit = await hulp.koop(u("shop.test/product"))
    check(uit.hasSuffix(Winkelregels.kassaZin), "geen kaart: Afrekenen doe jij", uit)
    check(!kassa.bezocht.contains("shop.test/checkout"), "geen kaart: niet naar de kassa")
    // Betalen zelf: nooit, ook met een tik (B28).
    let betaal = Handeling(soort: .betalen, dienst: "kaart", doelen: ["shop.test"], account: "shop.test")
    check(Poort.vooraf(betaal).isNee && Poort.mag(betaal, Poort.naTik(betaal)).isNee, "betalen: nooit, ook met een tik")

    // 2. Kaart in Melo, maar geen ja
    _ = Betaalkaart.bewaar(kaart)
    let vul = Handeling(soort: .kaartInvullen, dienst: "kaart", doelen: ["shop.test"], aan: ["shop.test"], actie: "kaartInvullen", account: "shop.test")
    check(!Poort.vooraf(vul).isNee && Poort.vooraf(Handeling(soort: .kaartInvullen, dienst: "ideal", account: "shop.test")).isNee, "kaart invullen: alleen de kaart, niet iDEAL")
    check(Poort.mag(vul, nil).isNee, "kaart invullen zonder tik: nee")
    nonisolated(unsafe) var voorstel: BetaalVoorstel?
    Kaartbetaler.vraagKeuze = { v in voorstel = v; return nil }
    Kaartbetaler.haalKaart = { _ in kaart }
    let nee = await hulp.koop(u("shop.test/product"))
    check(nee.hasPrefix("Goed, ik betaal niet"), "geen ja: niet betaald", nee)
    check(voorstel?.totaal == 2499 && voorstel?.kaart == "Visa •••• 4242" && voorstel?.domein == "shop.test" && voorstel?.betaalKnop == "Vul mijn kaart in · € 24,99", "de kaart: winkel, totaal, •••• 4242, Vul mijn kaart in · € 24,99")
    let v1 = await veld("cc-number"); check(v1 == "", "geen ja: kaart niet ingevuld")
    check(!kassa.bezocht.contains("shop.test/bevestigd"), "geen ja: niet op Betaal gedrukt")
    check(GoedkeuringLog.gedeeld.items.first?.uitkomst == .geweigerd && GoedkeuringLog.gedeeld.items.first?.kop == "Vul mijn kaart in · € 24,99", "geschiedenis: geweigerd met bedrag")

    // 3. Ja, maar geen Touch ID
    Kaartbetaler.vraagKeuze = { v in (.kaart, Poort.naTik(v.handeling)) }
    Kaartbetaler.haalKaart = { _ in nil }
    let geenVinger = await hulp.koop(u("shop.test/product"))
    let v2 = await veld("cc-number"); check(geenVinger.contains("Zonder Touch ID") && v2 == "", "geen Touch ID: niets ingevuld", geenVinger)

    // 4. Ja en Touch ID: betaald, met bon
    Kaartbetaler.haalKaart = { _ in kaart }
    // Melo vult in maar drukt niet zelf: de toets speelt jou, die na twee seconden op Betaal drukt.
    nonisolated(unsafe) var ingevuld = "", melovoorJou = false, cvcLeeg = false
    let jij = Task { @MainActor in
      while WebLive.gedeeld.zin != Kaartbetaler.drukZelf { try? await Task.sleep(for: .milliseconds(200)) }
      melovoorJou = kassa.bezocht.contains("shop.test/bevestigd")
      ingevuld = await veld("cc-number")
      cvcLeeg = await veld("cc-csc") == ""
      try? await Task.sleep(for: .seconds(2))
      _ = try? await hulp.mandjeBrowser?.web.evaluateJavaScript("document.querySelector('button').click()")
    }
    let ja = await hulp.koop(u("shop.test/product"))
    _ = await jij.value
    check(ingevuld.filter(\.isNumber).count == 16, "ja + Touch ID: kaart ingevuld")
    check(!melovoorJou, "Melo drukte niet zelf op Betaal")
    check(cvcLeeg, "CVC niet ingevuld: die typ jij")
    check(kassa.bezocht.contains("shop.test/bevestigd"), "jij drukte op Betaal")
    check(ja.contains("Bestelnummer KM-12345") && ja.contains("Betalen kan niet terug") && ja.contains("/bestellingen/KM-12345"), "bon met bestelnummer, niet terug, link", ja)
    check(!ja.contains("4242 4242") && !ja.contains("123 "), "geen kaartnummer of CVC in de zin")
    check(GoedkeuringLog.gedeeld.items.contains { $0.uitkomst == .toegestaan && $0.waar == "shop.test" }, "geschiedenis: toegestaan bij de winkel")

    // 5. Bedrag verandert na de ja (de pagina past het totaal aan terwijl jij keek)
    // (vraagKeuze, niet vraagJa: stap 3 zette vraagKeuze al op een eigen antwoord)
    Kaartbetaler.vraagKeuze = { v in
      _ = try? await hulp.mandjeBrowser?.web.evaluateJavaScript("document.querySelector('p').textContent = 'Totaal: € 29,99'")
      return (.kaart, Poort.naTik(v.handeling))
    }
    let wissel = await hulp.koop(u("wissel.test/product"))
    check(wissel.contains("veranderde") && !kassa.bezocht.contains("wissel.test/bevestigd"), "bedrag anders na ja: niet betaald", wissel)
    Kaartbetaler.vraagKeuze = { v in (.kaart, Poort.naTik(v.handeling)) }   // weer gewoon ja, zonder het bedrag te veranderen
    Kaartbetaler.vraagJa = { v in Poort.naTik(v.handeling) }
    // 6. Boven het maximum
    let duur = await hulp.koop(u("duur.test/product"))
    check(duur.contains("maximum") && !kassa.bezocht.contains("duur.test/bevestigd"), "boven € 50: stop", duur)
    // 7. Cadeaukaart
    let cadeau = await hulp.koop(u("cadeau.test/product"))
    check(cadeau.contains("Cadeaukaarten") && !kassa.bezocht.contains("cadeau.test/bevestigd"), "cadeaukaart: nooit", cadeau)
    // 7b. Niemand drukt op Betaal: geen bon
    let niemand = await hulp.koop(u("shop.test/product"))
    check(niemand.hasPrefix("Ik zie geen bevestiging") || niemand == Kaartbetaler.nietBetaald, "niemand drukt: geen Betaald", niemand)
    // 8. Kaart weg
    Betaalkaart.wis()
    let geen = await hulp.koop(u("shop.test/product"))
    check(geen.contains("geen kaart"), "geen kaart in Melo: niet betaald", geen)
    check(!Betaalkaart.bewaar(KaartGegevens(nummer: "1234", maand: 1, jaar: 40, naam: "")) && Betaalkaart.label() == nil, "ongeldige kaart: niet bewaard")

    // Review 29 nov, punt 1: lukt de toegangscontrole niet, dan bewaart Melo niets (eerst bewaarde hij zonder).
    Betaalkaart.wis()
    let echteToegang = Betaalkaart.toegang
    Betaalkaart.toegang = { nil }
    check(!Betaalkaart.bewaar(kaart) && Betaalkaart.label() == nil, "geen toegangscontrole: niets bewaard")
    Betaalkaart.toegang = echteToegang

    // Punt 3: elk profiel een eigen kaart in de Sleutelhanger.
    Betaalkaart.profiel = { "a" }
    check(Betaalkaart.bewaar(kaart) && Betaalkaart.label() != nil, "profiel a: kaart bewaard")
    Betaalkaart.profiel = { "b" }
    let bKaart = await Betaalkaart.haal(reden: "toets")
    check(Betaalkaart.label() == nil && bKaart == nil, "profiel b ziet de kaart van a niet")
    Betaalkaart.wis()
    Betaalkaart.profiel = { "a" }
    check(Betaalkaart.label() != nil, "wissen in b laat de kaart van a staan")
    Betaalkaart.wis()
    Betaalkaart.profiel = { "hoofd" }

    // Nacontrole 29 nov, punt 1: geen profiel open (Melo dicht): niets bewaren, lezen of invullen.
    Betaalkaart.profiel = { nil }
    check(!Betaalkaart.bewaar(kaart), "geen profiel open: niets bewaard")
    let dichtKaart = await Betaalkaart.haal(reden: "toets")
    check(Betaalkaart.label() == nil && dichtKaart == nil, "geen profiel open: niets gelezen")
    kassa.bezocht = []
    let dicht = await hulp.koop(u("shop.test/product"))
    check(!kassa.bezocht.contains("shop.test/checkout") && dicht.contains("geen kaart"), "geen profiel open: niet naar de kassa, niets ingevuld", dicht)
    Betaalkaart.profiel = { "hoofd" }

    // Punt 2: de oude gedeelde items "kaart" en "label" één keer weg (alleen in de Sleutelkast van de toets).
    Betaalkaart.voorkeuren = UserDefaults(suiteName: "toets-kaart-migratie-\(UUID())")!
    func oud(_ a: String) -> [String: Any] {
      [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: Betaalkaart.dienst, kSecAttrAccount as String: a, kSecUseDataProtectionKeychain as String: true]
    }
    var qo = oud("kaart"); qo[kSecValueData as String] = Data("oud".utf8); Sleutelkast.voegToe(qo as CFDictionary)
    var ql = oud("label"); ql[kSecValueData as String] = Data("oud".utf8); Sleutelkast.voegToe(ql as CFDictionary)
    Betaalkaart.profiel = { "a" }; _ = Betaalkaart.bewaar(kaart)
    check(Betaalkaart.ruimOudOp(), "migratie: de eerste keer ruimt hij op")
    var zoek = oud("kaart"); zoek[kSecReturnData as String] = true; var uitO: CFTypeRef?
    check(Sleutelkast.kopieer(zoek as CFDictionary, &uitO) == errSecItemNotFound, "migratie: het oude item kaart is weg")
    var zoekL = oud("label"); zoekL[kSecReturnData as String] = true; var uitL: CFTypeRef?
    check(Sleutelkast.kopieer(zoekL as CFDictionary, &uitL) == errSecItemNotFound, "migratie: het oude item label is weg")
    check(Betaalkaart.label() != nil, "migratie: de kaart van profiel a blijft")
    check(!Betaalkaart.ruimOudOp(), "migratie: maar één keer")
    check(Sleutelkast.echt == 0, "de echte Sleutelhanger is niet aangeraakt")
    Betaalkaart.wis(); Betaalkaart.profiel = { "hoofd" }

    // Punt 2 en 4: het invulscript zelf weigert een ander domein en velden net buiten het venster.
    func invul(_ host: String, domein: String) async -> (String, String) {
      let z = Webzandbak(profiel: nil, toets: (schema: "melotoets", handler: kassa))
      await z.zetRegels()
      try? await z.open(u(host + "/checkout"))
      let r = (try? await z.vulKaartIn(kaart, domein: domein)) ?? "fout"
      let w = (try? await z.web.evaluateJavaScript("document.querySelector('[autocomplete=cc-number]').value") as? String) ?? "?"
      z.ruimOp()
      return (r, w)
    }
    let goedDomein = await invul("shop.test", domein: "shop.test")
    check(goedDomein.0 == "ok" && goedDomein.1.filter(\.isNumber).count == 16, "eigen domein: kaart ingevuld", goedDomein.0)
    let anderDomein = await invul("shop.test", domein: "andere.test")
    check(anderDomein.0 == "ander domein" && anderDomein.1 == "", "ander domein dan je tik: het script vult niets in", anderDomein.0)
    for h in ["rechts.test", "links.test", "onder.test", "halfrechts.test", "halfonder.test"] {
      let r = await invul(h, domein: h)
      check(r.0 == "verborgen veld" && r.1 == "", "kaartveld buiten het venster (\(h)): niets ingevuld", r.0)
    }

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
