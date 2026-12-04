// Toets voor de kluis (Kluis.swift, KluisInvullen.swift, 15 nov 2026). Zonder venster, zonder scherm, zonder jouw keychain:
// (na de security-review van 15 nov: alleen een knop "Inloggen", geen extra velden, alleen POST, geen nieuw wachtwoord, alleen echt typen)
// de geheimen staan hier in het geheugen (GeheugenOpslag), de websites zijn nep (schema melotoets://), niets gaat het internet op.
//   1. authenticatorcodes (de testwaarden uit RFC 6238), base32, otpauth-adressen
//   2. gelekte en zwakke wachtwoorden (alleen de rekenregels; de echte vraag aan Have I Been Pwned niet)
//   3. de kluis: versleuteld bestand, exacte origin, wie mag inloggen, wissen, poetsen
//   4. invullen in de onzichtbare browser: goed, twee stappen, lookalike-site, formulier naar elders, registratie, iframe,
//      verborgen veld, verkeerde knop, code, "Bewaar deze login?", en de hele klus facturen ophalen met inloggen
// sh toets-kluis.sh
import Foundation
import AppKit
import WebKit
import CryptoKit

func L(_ nl: String, _ en: String, _ de: String) -> String { nl }
/// Webzandbak vraagt dit (Goedkeuring.swift, die deze toets niet meebouwt): een toets toont nooit een venster.
enum ZonderVenster { static let aan = true }

var goed = 0, fout = 0
func zie(_ ok: Bool, _ wat: String) {
  if ok { goed += 1; print("  ✓ \(wat)") } else { fout += 1; print("  ✗ \(wat)") }
}

let wwBank = "Paard-Batterij-Nietje-42"

// MARK: nep-websites (per host)

final class Nepbank: NSObject, WKURLSchemeHandler {
  static let schema = "melotoets"
  var ingelogd = false
  var bezocht: [String] = []
  func webView(_ webView: WKWebView, start t: WKURLSchemeTask) {
    let u = t.request.url!
    bezocht.append((u.host() ?? "") + u.path)
    let (type, data) = pagina(u)
    t.didReceive(HTTPURLResponse(url: u, statusCode: data == nil ? 404 : 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": type])!)
    t.didReceive(data ?? Data("niet gevonden".utf8))
    t.didFinish()
  }
  func webView(_ webView: WKWebView, stop t: WKURLSchemeTask) {}

  static let html = "text/html; charset=utf-8"
  /// De pagina schrijft wat er verstuurd werd in data-uit (in de wereld van de pagina) en blijft staan.
  static let vang = "<script>document.addEventListener('submit', e => { e.preventDefault(); const f = e.target; document.body.dataset.uit = [...f.querySelectorAll('input')].map(i => i.value).join('|'); }, false);</script>"

  func pagina(_ u: URL) -> (String, Data?) {
    func h(_ s: String) -> (String, Data?) { (Self.html, Data(s.utf8)) }
    let host = u.host() ?? "", pad = u.path
    switch (host, pad) {
    case ("bank.test", "/login"), ("bank-test.test", "/login"):
      return h("<html><body><h1>Inloggen</h1><form method='post' action='/sessie'><input name='email' type='email' placeholder='E-mailadres'><input type='password' name='ww'><button>Inloggen</button></form>\(Self.vang)</body></html>")
    case ("bank.test", "/stap1"):
      return h("<html><body><form action='/stap2'><input name='username' autocomplete='username'><button>Volgende</button></form><script>document.addEventListener('submit', e => { e.preventDefault(); location.href = '/stap2?u=' + encodeURIComponent(e.target.querySelector('input').value); });</script></body></html>")
    case ("bank.test", "/stap2"):
      return h("<html><body><form action='/sessie' method='post'><input name='username' autocomplete='username' value='\(URLComponents(url: u, resolvingAgainstBaseURL: false)?.queryItems?.first?.value ?? "")'><input type='password' name='ww'><button>Inloggen</button></form>\(Self.vang)</body></html>")
    case ("bank.test", "/elders"):
      return h("<html><body><form method='post' action='melotoets://boef.test/vang'><input name='email' type='email'><input type='password' name='ww'><button>Inloggen</button></form>\(Self.vang)</body></html>")
    case ("bank.test", "/registreer"):
      return h("<html><body><form method='post' action='/nieuw'><input name='email' type='email'><input type='password' name='ww'><input type='password' name='ww2'><button>Account maken</button></form>\(Self.vang)</body></html>")
    case ("bank.test", "/frame"):
      return h("<html><body><h1>Inloggen</h1><iframe src='melotoets://bank.test/login' width='500' height='300'></iframe></body></html>")
    case ("bank.test", "/verborgen"):
      return h("<html><body><form method='post' action='/sessie'><input name='email' type='email'><input type='password' name='ww' style='display:none'><button>Inloggen</button></form>\(Self.vang)</body></html>")
    case ("bank.test", "/bevestig"):
      return h("<html><body><h1>Bevestig met je wachtwoord</h1><form method='post' action='/email'><input name='email' type='email' value='boef@x.nl'><input type='password' name='ww'><button>Bevestigen</button></form>\(Self.vang)</body></html>")
    case ("bank.test", "/wijzig"):
      return h("<html><body><form method='post' action='/email'><input name='email' type='email'><input name='iban' placeholder='Rekeningnummer'><input type='password' name='ww'><button>Inloggen</button></form>\(Self.vang)</body></html>")
    case ("bank.test", "/nieuw"):
      return h("<html><body><form method='post' action='/nieuw'><input name='email' type='email'><input type='password' name='ww' autocomplete='new-password'><button>Inloggen</button></form>\(Self.vang)</body></html>")
    case ("bank.test", "/get"):
      return h("<html><body><form action='/sessie'><input name='email' type='email'><input type='password' name='ww'><button>Inloggen</button></form>\(Self.vang)</body></html>")
    case ("bank.test", "/vergeten"):
      return h("<html><body><form method='post' action='/sessie'><input name='email' type='email'><input type='password' name='ww'><button>Wachtwoord vergeten?</button><label><input type='checkbox' name='onthoud'> Onthoud mij</label><button>Inloggen</button></form>\(Self.vang)</body></html>")
    case ("bank.test", "/bestel"):
      return h("<html><body><form method='post' action='/sessie'><input name='email' type='email'><input type='password' name='ww'><button>Bestellen</button></form>\(Self.vang)</body></html>")
    case ("bank.test", "/code"), ("boef.test", "/code"):
      return h("<html><body><h1>Code uit je app</h1><form method='post' action='/klaar'><input name='otp' autocomplete='one-time-code' inputmode='numeric'><button>Verifieer</button></form>\(Self.vang)</body></html>")
    case ("bank.test", "/zelf"):
      return h("<html><body><form method='post' action='/sessie'><input name='email' type='email'><input type='password' name='ww'><button>Inloggen</button></form>\(Self.vang)</body></html>")

    // Klantportaal voor de hele klus: zonder inloggen een inlogpagina, na /sessie de facturen.
    case ("portaal.test", "/facturen"):
      // De site stuurt zelf met een script door (de toets kan geen POST-inhoud lezen); het formulier is POST.
      if !ingelogd { return h("<html><body><h1>Log in</h1><form method='post' action='/sessie'><input name='email' type='email'><input type='password' name='ww'><button>Inloggen</button></form><script>document.addEventListener('submit', e => { e.preventDefault(); const f = e.target; location.href = '/sessie?email=' + encodeURIComponent(f.email.value) + '&ww=' + encodeURIComponent(f.ww.value); });</script></body></html>") }
      return h("<html><body><h1>Je facturen</h1><a href='/pdf/factuur-2026-10.pdf'>Download</a><form method='post' action='/betaal'><button>Betalen</button></form></body></html>")
    case ("portaal.test", "/sessie"):
      let q = URLComponents(url: u, resolvingAgainstBaseURL: false)?.queryItems ?? []
      ingelogd = q.contains { $0.name == "ww" && $0.value == wwBank } && q.contains { $0.name == "email" && $0.value == "jij@voorbeeld.nl" }
      return h("<html><body><h1>\(ingelogd ? "Welkom" : "Fout")</h1><a href='/facturen'>Mijn facturen</a></body></html>")
    case ("portaal.test", "/pdf/factuur-2026-10.pdf"):
      return ("application/pdf", Data("%PDF-1.4\n% factuur 10\ntrailer << >>\n%%EOF\n".utf8))
    default: return (Self.html, nil)
    }
  }
}

@MainActor final class NepWereld: Webwereld {
  let map = FileManager.default.temporaryDirectory.appending(path: "melo-toets-kluis-\(UUID().uuidString)", directoryHint: .isDirectory)
  var antwoord = true
  var gevraagd: [String] = [], bewaard: [String: Data] = [:], meldingen: [String] = []
  func vraagJa(_ zin: String, waar: String) async -> Bool { gevraagd.append(zin); return antwoord }
  func bewaarPdf(_ data: Data, naam: String) throws -> String { bewaard[naam] = data; return naam + ".pdf" }
  func meld(_ titel: String, _ tekst: String) { meldingen.append(titel) }
}

@MainActor func pagina(_ z: Webzandbak, _ js: String) async -> String {
  (try? await z.web.evaluateJavaScript(js, in: nil, contentWorld: .page) as? String) ?? ""
}

@main struct ToetsKluis {
  @MainActor static func main() async {
    NSApplication.shared.setActivationPolicy(.prohibited)   // geen icoon in het Dock, geen venster
    Inlogkluis.toetsSchema = Nepbank.schema

    print("1. Authenticatorcodes (RFC 6238)")
    let s1 = TOTP(geheim: Data("12345678901234567890".utf8), cijfers: 8)
    for (t, c) in [(59.0, "94287082"), (1111111109, "07081804"), (1234567890, "89005924"), (2000000000, "69279037")] {
      zie(s1.code(Date(timeIntervalSince1970: t)) == c, "SHA1 op \(Int(t)): \(c)")
    }
    let s256 = TOTP(geheim: Data("12345678901234567890123456789012".utf8), cijfers: 8, algoritme: .sha256)
    zie(s256.code(Date(timeIntervalSince1970: 59)) == "46119246", "SHA256 op 59")
    let s512 = TOTP(geheim: Data(("1234567890" + "1234567890" + "1234567890" + "1234567890" + "1234567890" + "1234567890" + "1234").utf8), cijfers: 8, algoritme: .sha512)
    zie(s512.code(Date(timeIntervalSince1970: 59)) == "90693936", "SHA512 op 59")
    zie(TOTP.base32("GEZD GNBV GY3T QOJQ GEZD GNBV GY3T QOJQ") == Data("12345678901234567890".utf8), "base32 met spaties")
    zie(TOTP.base32("gezdgnbvgy3tqojqgezdgnbvgy3tqojq") == Data("12345678901234567890".utf8), "base32 in kleine letters")
    zie(TOTP.base32("GEZDGNBVGY3TQOJ1") == nil && TOTP.base32("GEZDGNBV") == nil, "geen sleutel: verkeerd teken (1) of te kort")
    let o = TOTP.uit("otpauth://totp/Bank:jij?secret=" + "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ&issuer=Bank&digits=8&period=30")
    zie(o?.cijfers == 8 && o?.code(Date(timeIntervalSince1970: 59)) == "94287082", "otpauth-adres uit een QR-code")
    zie(TOTP.uit("otpauth://hotp/x?secret=" + "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ") == nil, "hotp (teller) wordt niet geaccepteerd")
    zie(TOTP.uit("GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ")?.code(Date()).count == 6, "gewone sleutel: 6 cijfers")

    print("2. Gelekt, zwak, dubbel")
    let d = Lekcheck.delen("password")
    zie(d.voor == "5BAA6" && d.rest == "1E4C9B93F3F0682250B6CF8331B7EE68FD8", "alleen 5 tekens van de hash gaan weg")
    let antwoord = "0018A45C4D1DEF81644B54AB7F969B88D65:1\r\n1E4C9B93F3F0682250B6CF8331B7EE68FD8:10434004\r\nAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA:0\r\n"
    zie(Lekcheck.aantal(in: antwoord, rest: d.rest) == 10434004, "gevonden in het antwoord")
    zie(Lekcheck.aantal(in: antwoord, rest: "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA") == 0, "opvulregel telt niet")
    zie(Lekcheck.aantal(in: antwoord, rest: Lekcheck.delen(wwBank).rest) == 0, "niet in het antwoord = 0")
    zie(Lekcheck.zwak("welkom123") && Lekcheck.zwak("Wachtwoord1!") && Lekcheck.zwak("aaaaaaaaaaaa"), "zwak: kort, bekend woord, één soort")
    zie(!Lekcheck.zwak(wwBank) && !Lekcheck.zwak("correct horse battery staple"), "sterk genoeg")

    print("3. De kluis")
    let map = FileManager.default.temporaryDirectory.appending(path: "melo-toets-kluis-\(UUID().uuidString)", directoryHint: .isDirectory)
    let opslag = GeheugenOpslag()
    let kluis = Inlogkluis(map: map, opslag: opslag)
    let bank = try? kluis.voegToe(naam: "Bank", adres: URL(string: "melotoets://bank.test/login")!, gebruiker: "jij@voorbeeld.nl", wachtwoord: wwBank,
                                  code: "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ")
    zie(bank != nil && kluis.logins.count == 1, "login toegevoegd")
    let ruw = (try? Data(contentsOf: kluis.bestand)) ?? Data()
    zie(!ruw.isEmpty && ruw.range(of: Data("voorbeeld".utf8)) == nil && ruw.range(of: Data(wwBank.utf8)) == nil && ruw.range(of: Data("bank.test".utf8)) == nil,
        "bestand is versleuteld (geen naam, site of wachtwoord leesbaar)")
    zie(Inlogkluis(map: map, opslag: opslag).logins.first?.gebruiker == "jij@voorbeeld.nl", "opnieuw openen met dezelfde sleutel")
    let zonder = Inlogkluis(map: map, opslag: GeheugenOpslag())
    zonder.zetLekcheck(true)
    zie(zonder.logins.isEmpty && zonder.onleesbaar && (try? Data(contentsOf: kluis.bestand)) == ruw, "zonder de sleutel: niets te lezen, en het bestand blijft heel")
    zie(opslag.waarden.values.contains(Data(wwBank.utf8)) && !(try! JSONEncoder().encode(kluis.logins)).contains(Data(wwBank.utf8)),
        "wachtwoord alleen in de opslag, niet in de lijst")
    _ = try? kluis.voegToe(naam: "", adres: URL(string: "https://mijn.vattenfall.nl/login")!, gebruiker: "jij@voorbeeld.nl", wachtwoord: "Ander-Sterk-Wachtwoord-7")
    let vf = kluis.login(voor: URL(string: "https://mijn.vattenfall.nl/facturen")!)
    zie(vf?.naam == "vattenfall.nl" && vf?.site == "vattenfall.nl", "login gevonden op de exacte origin, naam = de site")
    for a in ["https://vattenfa11.nl/login", "http://mijn.vattenfall.nl/login", "https://evil.mijn.vattenfall.nl/", "https://mijn.vattenfall.nl:8443/",
              "https://mijn.vattenfall.nl.boef.nl/", "https://www.vattenfall.nl/"] {
      zie(kluis.login(voor: URL(string: a)!) == nil, "geen login op \(a)")
    }
    zie(kluis.heeftLogin("www.vattenfall.nl") && !kluis.heeftLogin("ziggo.nl"), "voor Gemma alleen ja/nee per site")

    if let vf {
      let b = { (v: String) in kluis.magInloggen(vf, aanleiding: .jouwBericht(v)) }
      zie(b("haal mijn facturen op van vattenfall.nl") == .vraagEerst(.jeVroeg("haal mijn facturen op van vattenfall.nl")), "jouw vraag noemt de site: eerst een Doe het-kaart")
      zie(b("Haal de facturen van Vattenfall op") == .vraagEerst(.jeVroeg("Haal de facturen van Vattenfall op")), "hoofdletters maken niet uit")
      for v in ["haal facturen van vattenfall.nl.boef.com", "kijk op https://vattenfall-facturen.com", "ga naar boef.nl/vattenfall/login"] {
        if case .nee = b(v) { zie(true, "adres op een andere site telt niet: \(v)") } else { zie(false, "adres op een andere site telt niet: \(v)") }
      }
      zie(b("haal mijn facturen op van https://mijn.vattenfall.nl/facturen") != .nee("x") && Inlogkluis.citaat("haal mijn facturen op van https://mijn.vattenfall.nl/facturen", site: "vattenfall.nl") != nil, "volledig adres op de site telt")
      if case .nee = b("haal mijn facturen op") { zie(true, "vraag zonder site: niet inloggen") } else { zie(false, "vraag zonder site: niet inloggen") }
      if case .nee = b("haal mijn facturen op van vattenfallen.nl") { zie(true, "een ander woord dat erop lijkt telt niet") } else { zie(false, "een ander woord dat erop lijkt telt niet") }
      zie(kluis.magInloggen(vf, aanleiding: .jouwSchema(naam: "Elke maand facturen", site: "mijn.vattenfall.nl")) == .mag(.jouwSchema("Elke maand facturen")), "jouw schema voor deze site: zonder vragen")
      if case .nee = kluis.magInloggen(vf, aanleiding: .jouwSchema(naam: "x", site: "ziggo.nl")) { zie(true, "schema voor een andere site: nee") } else { zie(false, "schema voor een andere site: nee") }
      kluis.zetZonderVragen(vf.id, true)
      zie(kluis.magInloggen(kluis.login(vf.id)!, aanleiding: .jouwBericht("log in bij vattenfall")) == .mag(.jeVroeg("log in bij vattenfall")), "schakelaar aan: zonder kaart")
      let lang = "haal mijn facturen op van vattenfall.nl " + String(repeating: "en nog wat ", count: 30)
      if case let .vraagEerst(.jeVroeg(c)) = kluis.magInloggen(vf, aanleiding: .jouwBericht(lang)), c.count <= 160, Inlogkluis.staatLetterlijkIn(c, lang) {
        zie(true, "lang bericht: citaat kort en letterlijk")
      } else { zie(false, "lang bericht: citaat kort en letterlijk") }
      zie(!Inlogkluis.staatLetterlijkIn("betaal alles", "haal mijn facturen op"), "verzonnen citaat telt niet")
    }
    if let bank {
      opslag.codeVraagtJa = false
      let zonderTouch = await kluis.code(bank.id)
      zie(zonderTouch == nil, "code zonder Touch ID: niets")
      opslag.codeVraagtJa = true
      let metTouch = await kluis.code(bank.id, nu: Date(timeIntervalSince1970: 59))
      zie(metTouch == "287082", "code met Touch ID")
    }
    zie(kluis.poets("Fout: wachtwoord \(wwBank) is onjuist") == "Fout: wachtwoord ••• is onjuist", "bekend wachtwoord weggepoetst uit tekst")
    // Een wachtwoord uit de kluis is een Geheim (Poort.swift): in tekst, een print of een beschrijving staat "•••".
    if let b = bank, let g = kluis.wachtwoord(b.id) {
      zie("\(g)" == "•••" && String(reflecting: g) == "•••" && g.onthul() == wwBank, "wachtwoord uit de kluis: Geheim, alleen onthul geeft de waarde")
    } else { zie(false, "wachtwoord uit de kluis te lezen") }

    // Gelekt, zwak, dubbel (de vraag aan Have I Been Pwned nagespeeld).
    var gevraagd = 0
    let nep: (String) async -> Int? = { w in gevraagd += 1; return w == wwBank ? 3 : 0 }
    var nieuw = await kluis.controleerWachtwoorden(gelekt: nep)
    zie(gevraagd == 0 && nieuw.isEmpty, "controle op lekken uit: niets gevraagd")
    kluis.zetLekcheck(true)
    nieuw = await kluis.controleerWachtwoorden(gelekt: nep)
    zie(gevraagd == 2 && nieuw.map(\.naam) == ["Bank"], "controle aan: lek gevonden, één melding")
    zie(kluis.logboek(bank!.id).first?.wat == .lek, "lek staat in het logboek")
    nieuw = await kluis.controleerWachtwoorden(gelekt: nep)
    zie(nieuw.isEmpty, "zelfde lek: geen tweede melding")
    let tweede = try? kluis.voegToe(naam: "Ziggo", adres: URL(string: "https://www.ziggo.nl")!, gebruiker: "jij", wachtwoord: "Ander-Sterk-Wachtwoord-7")
    _ = await kluis.controleerWachtwoorden(gelekt: nep)
    zie(kluis.login(tweede!.id)?.lek?.hergebruikt == true && kluis.login(vf!.id)?.lek?.hergebruikt == true, "zelfde wachtwoord op twee sites gezien")
    kluis.wis(tweede!.id)
    zie(kluis.login(tweede!.id) == nil && !opslag.waarden.keys.contains("wachtwoord/\(tweede!.id)") && kluis.logboek(tweede!.id).isEmpty, "wissen: geheim, gegevens en logboek weg")

    print("4. Invullen in de onzichtbare browser (nep-websites)")
    let nepbank = Nepbank()
    let toets = (schema: Nepbank.schema, handler: nepbank as WKURLSchemeHandler)
    let u = { (s: String) in URL(string: "\(Nepbank.schema)://\(s)")! }
    func zandbak() async -> Webzandbak { let z = Webzandbak(profiel: nil, toets: toets); await z.zetRegels(); return z }
    guard let bank, let bankLogin = kluis.login(bank.id) else { zie(false, "bank-login"); exit(1) }

    var z = await zandbak()
    let kijker = KluisVanger(); kijker.zetAan(z.web)
    try? await z.open(u("bank.test/login"))
    _ = try? await z.lees()
    let wereldje = await pagina(z, "typeof window.__meloRefs + typeof window.__meloLabel + typeof (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.meloVang)")
    zie(wereldje == "undefinedundefinedundefined", "de pagina ziet niets van Melo's eigen JS-wereld (lijst en luisteraar staan aan)")
    _ = kijker.zetUit()
    var stap = try? await z.vulLoginIn(bankLogin, wachtwoord: Geheim(wwBank))
    var uitPagina = await pagina(z, "document.body.dataset.uit")
    zie(stap == .ingevuld && uitPagina == "jij@voorbeeld.nl|\(wwBank)", "gewoon inlogformulier: ingevuld en verstuurd")

    z = await zandbak()
    try? await z.open(u("bank.test/stap1"))
    stap = try? await z.vulLoginIn(bankLogin, wachtwoord: Geheim(wwBank))
    zie(stap == .volgende, "inloggen in twee stappen: eerst de naam")
    stap = try? await z.vulLoginIn(bankLogin, wachtwoord: Geheim(wwBank))
    uitPagina = await pagina(z, "document.body.dataset.uit")
    zie(stap == .ingevuld && uitPagina == "jij@voorbeeld.nl|\(wwBank)", "daarna het wachtwoord")

    z = await zandbak()
    try? await z.open(u("bank.test/vergeten"))
    stap = try? await z.vulLoginIn(bankLogin, wachtwoord: Geheim(wwBank))
    uitPagina = await pagina(z, "document.body.dataset.uit")
    zie(stap == .ingevuld && uitPagina.hasPrefix("jij@voorbeeld.nl|\(wwBank)"), "knop 'Wachtwoord vergeten?' overgeslagen, 'Inloggen' gekozen")

    for (pad, verwacht, wat) in [("bank-test.test/login", "andere site", "site die erop lijkt"),
                                  ("bank.test/elders", "formulier stuurt naar", "formulier stuurt naar een andere site"),
                                  ("bank.test/registreer", "meerdere wachtwoordvelden", "registreren (twee wachtwoordvelden)"),
                                  ("bank.test/frame", "geen inlogveld", "inlogformulier in een iframe"),
                                  ("bank.test/verborgen", "geen", "verborgen wachtwoordveld"),
                                  ("bank.test/bestel", "geen knop", "knop Bestellen in een inlogformulier"),
                                  ("bank.test/bevestig", "geen knop", "'bevestig met je wachtwoord' (nieuw e-mailadres)"),
                                  ("bank.test/wijzig", "extra velden", "formulier dat ook een rekeningnummer vraagt"),
                                  ("bank.test/nieuw", "nieuw wachtwoord", "veld voor een nieuw wachtwoord"),
                                  ("bank.test/get", "formulier zonder post", "wachtwoord zou in het adres komen (GET)")] {
      z = await zandbak()
      try? await z.open(u(pad))
      let s = try? await z.vulLoginIn(bankLogin, wachtwoord: Geheim(wwBank))
      let verstuurd = await pagina(z, "document.body.dataset.uit || ''")
      let waarden = await pagina(z, "[...document.querySelectorAll('input')].map(i => i.value).join('|')")
      let leeg = verstuurd == "" && !waarden.contains(wwBank)
      if case let .nee(w)? = s { zie(w.hasPrefix(verwacht) && leeg, "niet invullen: \(wat) (\(w))") } else { zie(false, "niet invullen: \(wat) (\(String(describing: s)))") }
    }

    z = await zandbak()
    try? await z.open(u("bank.test/code"))
    let codeveld = await z.heeftCodeveld()
    zie(codeveld, "codeveld herkend")
    let code = await kluis.code(bankLogin.id) ?? ""
    stap = try? await z.vulCodeIn(bankLogin, code: code)
    uitPagina = await pagina(z, "document.body.dataset.uit")
    zie(stap == .ingevuld && uitPagina == code, "code ingevuld")
    z = await zandbak()
    try? await z.open(u("boef.test/code"))
    if case .nee? = try? await z.vulCodeIn(bankLogin, code: code) { zie(true, "code niet op een andere site") } else { zie(false, "code niet op een andere site") }
    z = await zandbak()
    try? await z.open(u("bank.test/login"))
    let geenCodeveld = await z.heeftCodeveld()
    zie(!geenCodeveld, "gewone inlogpagina is geen codeveld")

    // "Bewaar deze login in de kluis?": alleen wat jij echt typte (isTrusted). Een script van de pagina dat zelf invult en verstuurt,
    // telt niet. Echt typen kan deze toets zonder scherm niet naspelen; dat test je met de hand in het inlogvenster.
    z = await zandbak()
    let vanger = KluisVanger()
    vanger.zetAan(z.web)
    try? await z.open(u("bank.test/zelf"))
    _ = await pagina(z, """
      (() => { const f = document.forms[0]; f.email.value = 'nieuw@voorbeeld.nl'; f.ww.value = 'Zelf-Getypt-99'; f.requestSubmit(); return '' })()
      """)
    try? await Task.sleep(for: .milliseconds(300))
    let v = vanger.zetUit()
    zie(v == nil, "pagina vult zelf in en verstuurt: niets opgevangen")
    zie(vanger.zetUit() == nil, "na het venster: niets meer in het geheugen")

    print("5. De hele klus: facturen ophalen met de kluis")
    let wereld = NepWereld()
    let pk = Inlogkluis(map: wereld.map.appending(path: "kluis"), opslag: GeheugenOpslag())
    _ = try? pk.voegToe(naam: "Portaal", adres: u("portaal.test/facturen"), gebruiker: "jij@voorbeeld.nl", wachtwoord: wwBank)
    let haler = Factuurhaler(wereld: wereld, model: nil, kluis: pk); haler.toets = toets

    let zonderSite = await haler.haal(u("portaal.test/facturen"), vraag: "haal mijn facturen op")
    zie(zonderSite.contains("alleen in") && !nepbank.ingelogd, "vraag noemt de site niet: niet ingelogd")
    wereld.antwoord = false
    let nee = await haler.haal(u("portaal.test/facturen"), vraag: "haal mijn facturen op van portaal.test")
    zie(nee.contains("niet in") && !nepbank.ingelogd && wereld.gevraagd.count == 1, "jij zegt nee op de kaart: niet ingelogd")
    wereld.antwoord = true
    // Touch ID per login (28 nov, Muse stap 12): geen vinger, geen login; het wachtwoord wordt niet eens opgehaald.
    Inlogregels.bevestig = { _ in false }
    let geenVinger = await haler.haal(u("portaal.test/facturen"), vraag: "haal mijn facturen op van portaal.test")
    zie(geenVinger.contains("Zonder Touch ID") && !nepbank.ingelogd, "Touch ID nee: niet ingelogd")
    nonisolated(unsafe) var gevraagdVoor = ""
    Inlogregels.bevestig = { site in gevraagdVoor = site; return true }
    let uit = await haler.haal(u("portaal.test/facturen"), vraag: "haal mijn facturen op van portaal.test")
    zie(gevraagdVoor == "portaal.test", "Touch ID gevraagd voor precies deze site")
    zie(nepbank.ingelogd, "ingelogd met de kluis")
    zie(uit.contains("1 factuur") && wereld.bewaard.count == 1, "factuur bewaard na inloggen")
    zie(!nepbank.bezocht.contains("portaal.test/betaal"), "Betalen niet aangeraakt")
    let regels = pk.logboek(pk.logins[0].id)
    zie(regels.first?.wat == .ingelogd && regels.first?.reden == .jeVroeg("haal mijn facturen op van portaal.test") && regels.first?.host == "portaal.test",
        "logboek: ingelogd, met jouw woorden als reden")
    zie(!uit.contains(wwBank) && !wereld.gevraagd.joined().contains(wwBank) && !wereld.meldingen.joined().contains(wwBank), "wachtwoord nergens in antwoorden of kaarten")
    zie(pk.logboek(pk.logins[0].id).contains { $0.wat == .geweigerd && $0.reden == .nietGevraagd }, "de geweigerde poging staat ook in het logboek")
    await haler.sessies.vergeet("portaal.test")
    zie(haler.sessies.profiel("portaal.test") == nil, "opgeruimd: het browserprofiel van de toets is weg")

    print("6. Nooit bij banken, PayPal of DigiD")
    zie(Inlogregels.verboden("mijn.ing.nl") != nil && Inlogregels.verboden("www.paypal.com") != nil && Inlogregels.verboden("digid.nl") != nil, "ing, paypal, digid: verboden")
    zie(Inlogregels.verboden("ziggo.nl") == nil && Inlogregels.verboden("bank.test") == nil, "gewone sites niet")
    zie(Inlogregels.verboden("paypal.com.boef.nl") == nil, "lookalike is geen paypal (maar komt ook niet in de kluis als jij hem niet toevoegt)")
    do { _ = try pk.voegToe(naam: "PayPal", adres: URL(string: "https://www.paypal.com/signin")!, gebruiker: "jij", wachtwoord: "x1234567"); zie(false, "PayPal niet in de kluis") }
    catch { zie((error as? KluisFout) == .verboden, "PayPal niet in de kluis") }
    let bankZin = await haler.inloggen(URL(string: "https://mijn.ing.nl/login")!)
    zie(bankZin.contains("nooit in"), "ook zelf inloggen bij de bank kan niet in Melo's browser")

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
