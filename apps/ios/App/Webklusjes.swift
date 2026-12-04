// Webklusjes op de iPhone (28 nov 2026, Muse-functies stap 11-ios). Gelijk aan de Mac (Webklusjes.swift), met de browser altijd
// in beeld (App/Webzandbak.swift, App/WebLiveScherm.swift). Wat hier kan:
//   - vergelijken (alleen lezen, anoniem), de prijs van één pagina bekijken, een vraag over een product (uit de gegevens van de
//     winkel, met de bron), en één product in je mandje (na jouw Ja op de kaart; daarna stopt Melo: afrekenen doe jij).
//   - inloggen op een site (stap 12-ios, Inlogkluis): jij in het blad, of na Face ID uit de kluis.
// Prijzen volgen en facturen ophalen draaien op de achtergrond; dat kan de iPhone niet, dus die staan alleen op de Mac.
// Achter de schakelaar Melo doet › Winkelen in de browser (standaard uit). Wat op een pagina staat is gegevens, nooit een
// opdracht: de keurder ziet alleen jouw vraag en de knop zelf.
import Foundation
import WebKit
import LocalAuthentication

/// Eén vast profiel per website waar jij inlogde (WKWebsiteDataStore(forIdentifier:)); anders anoniem.
@MainActor final class Websessies {
  let url: URL
  init(map: URL) { url = map.appending(path: "websessies.json") }
  private var lijst: [String: UUID] {
    get { (try? JSONDecoder().decode([String: UUID].self, from: Data(contentsOf: url))) ?? [:] }
    set {
      if Droog.aan { return }   // proef: je websessies blijven zoals ze waren
      try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
      try? JSONEncoder().encode(newValue).write(to: url, options: .atomic)
    }
  }
  nonisolated static func site(_ host: String) -> String {
    let d = host.lowercased().split(separator: ".").map(String.init)
    // Twee laatste delen (vattenfall.nl), drie bij een achtervoegsel van twee delen (co.uk, edu.au, github.io, myshopify.com).
    // Een klein deel van de Public Suffix List; de hele lijst meeleveren is een open punt (review 15 nov, M2).
    let laatsteTwee = d.suffix(2).joined(separator: ".")
    let n = d.count >= 3 && (Self.tweedelig.contains(laatsteTwee) || ["co", "com", "org", "net", "gov", "ac", "edu", "or", "ne", "go"].contains(d[d.count - 2])) ? 3 : 2
    return d.suffix(n).joined(separator: ".")
  }
  nonisolated static let tweedelig: Set<String> = ["github.io", "gitlab.io", "myshopify.com", "herokuapp.com", "vercel.app", "netlify.app", "pages.dev",
                                        "workers.dev", "blogspot.com", "wordpress.com", "azurewebsites.net", "cloudfront.net", "appspot.com",
                                        "firebaseapp.com", "web.app", "fly.dev", "onrender.com", "wixsite.com", "squarespace.com", "webflow.io"]
  func profiel(_ host: String) -> UUID? { lijst[Self.site(host)] }
  func maak(_ host: String) -> UUID {
    if let p = profiel(host) { return p }
    let p = UUID(); var l = lijst; l[Self.site(host)] = p; lijst = l; return p
  }
  /// Uitloggen: het profiel en alles erin weg.
  func vergeet(_ host: String) async {
    guard let p = profiel(host) else { return }
    try? await WKWebsiteDataStore.remove(forIdentifier: p)
    var l = lijst; l[Self.site(host)] = nil; lijst = l
  }
  var sites: [String] { lijst.keys.sorted() }
}

enum Prijswacht {
  static func titel(_ p: Webpagina) -> String {
    var t = p.h1.isEmpty ? p.titel : p.h1
    if let d = p.ld.first?.data(using: .utf8), let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let n = j["name"] as? String, !n.isEmpty { t = n }
    t = Webkeurder.zonderAdressen(t).replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
    return String(t.prefix(90))
  }

}

@MainActor final class Webklusjes {
  /// Staat het aan? Standaard uit (Instellingen › Melo doet).
  static let sleutel = "webklusjes"
  static var aan: Bool { UserDefaults.standard.bool(forKey: sleutel) }
  static let gedeeld = Webklusjes()
  /// Waar de lijst met profielen per site staat (de app zet Opslag.lijsten in start(); de toets een tijdelijke map).
  nonisolated(unsafe) static var map = FileManager.default.temporaryDirectory
  lazy var sessies = Websessies(map: Self.map)
  lazy var winkel = Winkelhulp(toets: nil)

  /// Kan de iPhone deze klus?
  static func kan(_ o: Webopdracht) -> Bool {
    switch o {
    case .vergelijk, .inMandje, .productvraag, .prijsBekijken, .inloggen, .welkeSite: true
    case .prijsVolgen, .gevolgdePrijzen, .stopVolgen, .facturenOphalen: false
    }
  }
  static let alleenMac = WebTekst.t("Prijzen volgen en facturen ophalen doet Melo op de Mac: de iPhone laat Melo niet op de achtergrond in een browser werken.",
                                    "Watching prices and fetching invoices happens on the Mac: the iPhone doesn't let Melo work in a browser in the background.",
                                    "Preise beobachten und Rechnungen holen macht Melo auf dem Mac.")

  func doe(_ o: Webopdracht, vraag: String) async -> String {
    guard Self.kan(o) else { return Self.alleenMac }
    if case .welkeSite(let z) = o { return z }
    WebLive.gedeeld.begin(vraag)
    let a = await doeZelf(o, vraag: vraag)
    // Na In mijn mandje blijft de browser in beeld: jij gaat zelf naar de kassa (Melo betaalt nooit).
    var houdOpen = false
    if case .inMandje = o, WebLive.gedeeld.stand == .bezig, winkel.mandjeBrowser != nil { houdOpen = true }
    let stand = WebLive.gedeeld.stand
    WebLive.gedeeld.klaar(houdOpen: houdOpen)
    switch stand {
    case .gestopt: return WebTekst.t("Gestopt. Melo deed niets meer op de site.", "Stopped. Melo did nothing more on the site.", "Gestoppt.")
    case .gepauzeerd: return WebTekst.t("Melo stond stil omdat de app op de achtergrond ging. Vraag het opnieuw om verder te gaan.", "Melo paused because the app went to the background. Ask again to continue.", "Melo hat pausiert.")
    default: return a
    }
  }

  private func doeZelf(_ o: Webopdracht, vraag: String) async -> String {
    switch o {
    case let .vergelijk(us): return await winkel.vergelijk(us)
    case let .inMandje(u): return await winkel.inMandje(u)
    case let .productvraag(u, vraag): return await winkel.productvraag(u, vraag)
    case let .prijsBekijken(u): return await winkel.prijs(u)
    case let .inloggen(u): return await Inloggen.gedeeld.log(in: u, sessies: sessies, vraag: vraag)
    default: return Self.alleenMac
    }
  }
}

@MainActor final class Winkelhulp {
  var toets: (schema: String, handler: WKURLSchemeHandler)?
  /// De browser waarin het mandje staat: blijft open zodat jij hem kunt overnemen (Open browser).
  private(set) var mandjeBrowser: Webzandbak?
  /// De vraag om je Ja: de kaart (WebklusjesApp zet hem op Goedkeuring); zonder kaart: nee. In de toets een eigen antwoord.
  nonisolated(unsafe) static var vraagJa: @MainActor (_ waar: String, _ wat: String, _ ja: String, _ h: Handeling) async -> Toestemming? = { _, _, _, _ in nil }
  init(toets: (schema: String, handler: WKURLSchemeHandler)?) { self.toets = toets }

  func vergelijk(_ us: [URL]) async -> String {
    var rijen: [Productregel] = []
    var mislukt: [String] = []
    for u in us {
      let z = Webzandbak(profiel: nil, toets: toets)
      defer { z.ruimOp() }
      await z.zetRegels()
      guard (try? await z.open(u)) != nil, let p = try? await z.lees() else { mislukt.append(u.host() ?? u.absoluteString); continue }
      let b = Winkelregels.beoordeling(p.ld)
      rijen.append(Productregel(naam: Prijswacht.titel(p), winkel: Websessies.site(u.host() ?? ""), prijs: Prijslezer.prijs(p), score: b?.score, aantal: b?.aantal, adres: u.absoluteString))
      Webopdracht.laatsteProduct = (u, Prijswacht.titel(p), Date())
      if WebLive.gedeeld.stand == .gestopt { break }
    }
    let t = Winkelregels.tekst(rijen)
    return mislukt.isEmpty ? t : t + "\n\n" + WebTekst.t("Niet te lezen: \(mislukt.joined(separator: ", ")).", "Couldn't read: \(mislukt.joined(separator: ", ")).", "Nicht lesbar: \(mislukt.joined(separator: ", ")).")
  }

  /// Een productvraag: anoniem lezen, antwoord alleen uit de gegevens van de winkel, met de bron (stap 18).
  func productvraag(_ u: URL, _ vraag: String) async -> String {
    let z = Webzandbak(profiel: nil, toets: toets)
    defer { z.ruimOp() }
    await z.zetRegels()
    guard (try? await z.open(u)) != nil, let p = try? await z.lees() else { return WebTekst.t("Ik kon \(u.host() ?? "de pagina") niet openen.", "I couldn't open \(u.host() ?? "the page").", "Konnte nicht öffnen.") }
    Webopdracht.laatsteProduct = (u, Prijswacht.titel(p), Date())
    let a = Productbron.antwoord(vraag, op: p)
    return a.tekst + "\n\n" + a.bron
  }

  /// De prijs van één pagina (alleen lezen, anoniem).
  func prijs(_ u: URL) async -> String {
    let z = Webzandbak(profiel: nil, toets: toets)
    defer { z.ruimOp() }
    await z.zetRegels()
    guard (try? await z.open(u)) != nil, let p = try? await z.lees() else { return WebTekst.t("Ik kon \(u.host() ?? "de pagina") niet openen.", "I couldn't open \(u.host() ?? "the page").", "Konnte nicht öffnen.") }
    Webopdracht.laatsteProduct = (u, Prijswacht.titel(p), Date())
    guard let pr = Prijslezer.prijs(p) else { return WebTekst.t("Ik zie op \(p.host) geen duidelijke prijs.", "I don't see a clear price on \(p.host).", "Kein klarer Preis.") }
    return WebTekst.t("\(Prijswacht.titel(p)) kost nu \(pr.tekst) bij \(p.host).", "\(Prijswacht.titel(p)) now costs \(pr.tekst) at \(p.host).", "\(Prijswacht.titel(p)) kostet jetzt \(pr.tekst).")
  }

  func inMandje(_ u: URL) async -> String {
    // Het mandje in het profiel van de site als je daar inlogde (stap 12-ios), anders anoniem.
    let z = Webzandbak(profiel: Webklusjes.gedeeld.sessies.profiel(u.host() ?? ""), toets: toets)
    mandjeBrowser = z
    await z.zetRegels()
    guard (try? await z.open(u)) != nil, let p = try? await z.lees() else {
      return WebTekst.t("Ik kon \(u.host() ?? "de pagina") niet openen.", "I couldn't open \(u.host() ?? "the page").", "Ich konnte \(u.host() ?? "die Seite") nicht öffnen.")
    }
    if Winkelregels.bijKassa(p) { return Winkelregels.kassaZin }
    Webopdracht.laatsteProduct = (u, Prijswacht.titel(p), Date())
    guard let knop = Winkelregels.mandjeKnop(p) else {
      return WebTekst.t("Ik zie geen knop om dit in je mandje te leggen. Misschien moet je eerst een maat of kleur kiezen.", "I don't see a button to add this to your basket. You may need to pick a size or colour first.", "Ich sehe keinen Knopf für den Warenkorb.")
    }
    let titel = Prijswacht.titel(p), waar = p.host.isEmpty ? (u.host() ?? "") : p.host
    let h = Handeling(soort: .wijzigen, dienst: "web", doelen: [waar], actie: "inMandje", account: waar, inhoud: Poort.afdruk(titel))
    let wat = WebTekst.t("\(titel) in je mandje leggen. Afrekenen doe jij.", "Add \(titel) to your basket. You do the checkout.", "\(titel) in den Warenkorb legen.")
    guard let t = await Self.vraagJa(waar, wat, WebTekst.t("Ja, in mijn mandje", "Yes, add to basket", "Ja, in den Warenkorb"), h) else { return WebTekst.t("Goed, ik leg niets in je mandje.", "OK, I won't add anything.", "Gut, ich lege nichts in den Warenkorb.") }
    switch Poort.mag(h, t) {
    case .nee(let z): return z
    case .nep: return WebTekst.t("Proef: ik deed alsof.", "Test: I pretended.", "Test.") + " " + Winkelregels.kassaZin
    case .ja: break
    }
    do { try await z.klik(knop.ref, op: p) } catch {
      return WebTekst.t("Het lukte niet om op \"\(knop.label)\" te klikken.", "Clicking \"\(knop.label)\" didn't work.", "Klicken hat nicht geklappt.")
    }
    // Hier stopt Melo altijd, ook als de site naar de kassa springt.
    return WebTekst.t("\(titel) ligt in je mandje bij \(waar).", "\(titel) is in your basket at \(waar).", "\(titel) liegt im Warenkorb bei \(waar).") + " " + Winkelregels.kassaZin
  }
}


// MARK: - Inloggen (stap 11-ios: jij logt in in het blad; stap 12-ios: met de kluis na Face ID)

/// Nooit bij banken, PayPal of DigiD (gelijk aan Inlogregels in melo-mac Kluis.swift).
enum Inlogregels {
  static let verbodenSites: Set<String> = [
    "digid.nl", "mijn.overheid.nl", "paypal.com", "paypal.me", "ideal.nl", "ing.nl", "ing.com", "abnamro.nl", "rabobank.nl", "rabobank.com",
    "asnbank.nl", "snsbank.nl", "regiobank.nl", "triodos.nl", "bunq.com", "knab.nl", "revolut.com", "n26.com", "vanlanschot.nl",
    "deutsche-bank.de", "sparkasse.de", "commerzbank.de", "kbc.be", "belfius.be", "bnpparibasfortis.be", "argenta.be", "itsme-id.com",
    "wise.com", "americanexpress.com", "icscards.nl", "klarna.com", "mollie.com", "stripe.com", "adyen.com", "coinbase.com", "bitvavo.com", "binance.com",
  ]
  static func verboden(_ host: String) -> String? {
    let h = host.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
    guard !h.isEmpty, verbodenSites.contains(where: { h == $0 || h.hasSuffix("." + $0) }) else { return nil }
    return WebTekst.t("Bij banken, PayPal en DigiD logt Melo nooit in. Dat doe je zelf.", "Melo never signs in to banks, PayPal or DigiD. You do that yourself.",
                      "Bei Banken, PayPal und DigiD meldet sich Melo nie an. Das machst du selbst.")
  }

  /// Face ID (of je toegangscode) voor deze ene login. Een toets heeft geen gezicht en zegt ja. Een minuut niemand: nee.
  nonisolated(unsafe) static var bevestig: @MainActor (_ site: String) async -> Bool = { site in
    if Sleutelkast.inToets { return true }
    nonisolated(unsafe) let c = LAContext()   // Swift 6: alleen in deze twee taken, daarna weg
    let reden = WebTekst.t("Melo wil inloggen bij \(site)", "Melo wants to sign in to \(site)", "Melo möchte sich bei \(site) anmelden")
    return await withTaskGroup(of: Bool.self) { g in
      g.addTask { (try? await c.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reden)) ?? false }
      g.addTask { try? await Task.sleep(for: .seconds(60)); c.invalidate(); return false }
      let uit = await g.next() ?? false
      g.cancelAll()
      return uit
    }
  }
}

@MainActor final class Inloggen {
  static let gedeeld = Inloggen()
  /// De kluis (stap 12-ios): de app zet Inlogkluis.gedeeld in start(); de toets een kluis in het geheugen.
  var kluis: Inlogkluis?
  /// "Doe het" op de kaart (de app: Goedkeuring); zonder kaart: nee.
  nonisolated(unsafe) static var vraagJa: @MainActor (_ zin: String, _ waar: String) async -> Bool = { _, _ in false }

  /// "Log in op https://…": de site in het blad, in een eigen profiel voor die site (los van Safari).
  ///  1. Staat er precies één login voor deze pagina in de kluis en noemen jouw eigen woorden de site: eerst de kaart (tenzij jij
  ///     "zonder vragen" aanzette), dan Face ID voor deze ene login, dan vult de code het wachtwoord rechtstreeks in (het model
  ///     ziet het nooit). Eén poging.
  ///  2. Anders log jij zelf in, in het blad (Melo leest niet mee), en tik je op Geef terug. Daarna: "Bewaar deze login in de
  ///     kluis?" (alleen wat jij typte, op een https-pagina van dezelfde site).
  func log(in url: URL, sessies: Websessies, vraag: String) async -> String {
    let host = url.host() ?? ""
    if let z = Inlogregels.verboden(host) { return z }
    let site = Websessies.site(host)
    let z = Webzandbak(profiel: sessies.maak(host), toets: nil)
    await z.zetRegels()
    let vanger = KluisVanger()
    vanger.zetAan(z.web)
    do { try await z.open(url) } catch { _ = vanger.zetUit(); return WebTekst.t("Ik kon \(host) niet openen.", "I couldn't open \(host).", "Konnte \(host) nicht öffnen.") }
    var eerst: String?
    if let kluis, let u = z.web.url, !kluis.logins(voor: u).isEmpty {
      switch await Self.metKluis(kluis, z, site: site, aanleiding: .jouwBericht(vraag)) {
      case let .gelukt(l, reden):
        _ = vanger.zetUit()
        kluis.log(l, .ingelogd, host: l.host, reden: reden)
        return WebTekst.t("Ingelogd bij \(site) met je login uit de kluis, na Face ID. Melo zag je wachtwoord niet.", "Signed in to \(site) with your login from the vault, after Face ID. Melo never saw your password.",
                          "Bei \(site) mit deinem Login aus dem Tresor angemeldet, nach Face ID.")
      case let .niet(zin): eerst = zin
      }
    }
    // Jij rijdt: Melo wacht tot je Geef terug tikt of stopt.
    WebLive.gedeeld.neemOver()
    var n = 0
    while WebLive.gedeeld.stand == .overgenomen, n < 3000 { try? await Task.sleep(for: .milliseconds(300)); n += 1 }
    let v = vanger.zetUit()
    guard WebLive.gedeeld.stand == .bezig else { return (eerst.map { $0 + " " } ?? "") + WebTekst.t("Niet ingelogd.", "Not signed in.", "Nicht angemeldet.") }
    if let kluis, let v, let o = URL(string: v.origin), Websessies.site(o.host() ?? "") == site, !v.wachtwoord.isLeeg, !v.gebruiker.isEmpty,
       await Self.vraagJa(WebTekst.t("De login van \(v.gebruiker) voor \(o.host() ?? "") bewaren in de kluis? Dan kan Melo voortaan inloggen, na Face ID.",
                                     "Save the login of \(v.gebruiker) for \(o.host() ?? "") in the vault? Then Melo can sign in, after Face ID.",
                                     "Das Login von \(v.gebruiker) für \(o.host() ?? "") im Tresor speichern?"), o.host() ?? site) {
      _ = try? kluis.voegToe(naam: "", adres: o, gebruiker: v.gebruiker, wachtwoord: v.wachtwoord.onthul(), reden: .jijTypte)   // naar de Sleutelhanger, nergens anders
    }
    return WebTekst.t("Klaar. Je sessie bij \(site) staat in Melo's eigen browser, los van Safari.", "Done. Your session with \(site) is in Melo's own browser, separate from Safari.",
                      "Fertig. Deine Sitzung bei \(site) ist in Melos eigenem Browser.")
  }

  enum Inlogpoging: Equatable { case gelukt(KluisLogin, KluisReden), niet(String) }

  /// Inloggen met de login uit de kluis op de pagina waar de browser nu staat (gelijk aan Factuurhaler.inloggenMetKluis op de Mac).
  static func metKluis(_ kluis: Inlogkluis, _ z: Webzandbak, site: String, aanleiding: Inlogkluis.Aanleiding) async -> Inlogpoging {
    if let u = z.web.url, kluis.logins(voor: u).count > 1 {
      return .niet(WebTekst.t("Je hebt meer dan één login voor \(u.host() ?? site) in de kluis. Ik kies niet zelf: log zelf in.", "You have more than one login for \(u.host() ?? site) in the vault. I won't pick one: sign in yourself.", "Mehr als ein Login im Tresor."))
    }
    guard let u = z.web.url, let l = kluis.login(voor: u) else {
      return .niet(WebTekst.t("Ik heb geen login voor precies dit adres in de kluis.", "I have no login for exactly this address in the vault.", "Kein Login für genau diese Adresse."))
    }
    var reden: KluisReden
    switch kluis.magInloggen(l, aanleiding: aanleiding) {
    case .nee:
      kluis.log(l, .geweigerd, host: l.host, reden: .nietGevraagd)
      return .niet(WebTekst.t("Ik log alleen in bij \(l.site) als jij daar zelf om vraagt.", "I only sign in to \(l.site) when you ask for it yourself.", "Nur wenn du selbst darum bittest."))
    case let .mag(r): reden = r
    case let .vraagEerst(r):
      guard await vraagJa(WebTekst.t("Inloggen bij \(l.host) met je login uit de kluis (\(l.gebruiker))?", "Sign in to \(l.host) with your login from the vault (\(l.gebruiker))?",
                                     "Bei \(l.host) mit deinem Login aus dem Tresor anmelden (\(l.gebruiker))?"), l.host) else {
        return .niet(WebTekst.t("Oké, ik log niet in met de kluis.", "OK, I won't sign in with the vault.", "Okay, nicht mit dem Tresor."))
      }
      reden = r
    }
    // Face ID per login: pas daarna komt het wachtwoord uit de Sleutelhanger.
    guard await Inlogregels.bevestig(l.site) else {
      kluis.log(l, .geweigerd, host: l.host, reden: .nietGevraagd)
      return .niet(WebTekst.t("Zonder Face ID log ik niet in bij \(l.site).", "Without Face ID I won't sign in to \(l.site).", "Ohne Face ID melde ich mich nicht an."))
    }
    guard let w = kluis.wachtwoord(l.id) else { return .niet(WebTekst.t("Ik kon je wachtwoord voor \(l.site) niet uit de kluis halen.", "I couldn't get your password for \(l.site) from the vault.", "Passwort nicht im Tresor.")) }
    var stap = (try? await z.vulLoginIn(l, wachtwoord: w)) ?? .nee("javascript")
    if stap == .volgende { stap = (try? await z.vulLoginIn(l, wachtwoord: w)) ?? .nee("javascript") }
    guard stap == .ingevuld else {
      return .niet(WebTekst.t("Ik kon niet veilig inloggen op deze pagina van \(l.site). Log zelf in.", "I couldn't safely sign in on this page of \(l.site). Sign in yourself.", "Nicht sicher anmelden."))
    }
    if await z.heeftCodeveld() {
      guard l.heeftCode, let c = await kluis.code(l.id), (try? await z.vulCodeIn(l, code: c)) == .ingevuld else {
        return .niet(WebTekst.t("\(l.site) vraagt een code. Vul hem zelf in.", "\(l.site) asks for a code. Enter it yourself.", "\(l.site) fragt nach einem Code."))
      }
      kluis.log(l, .code, host: l.host, reden: reden)
    }
    return .gelukt(l, reden)
  }
}
