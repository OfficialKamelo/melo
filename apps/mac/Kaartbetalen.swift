// Betalen met je kaart (28 nov 2026: "melo kan met je kaart betalen als je daar toestemming voor geeft"; regels via de
// projectdraad). Sinds 29 nov (pentest-review): betalen blijft nooit (B28); Melo vult alleen je kaart in (Handeling.kaartInvullen)
// na een tik op de betaalkaart en Touch ID, en jij drukt op Betalen. Geen schakelaar: zonder kaart in Melo gebeurt er niets.
//   - De kaart staat alleen in de Sleutelhanger (Sleutelkast), achter Touch ID (.userPresence). Het model ziet nooit nummer, CVC
//     of vervaldatum: de app vult de velden van de winkel rechtstreeks in de WKWebView, als argument in Melo's eigen JS-wereld,
//     alleen op de https-kassa van de winkel van deze klus, alleen in het hoofdframe.
//   - Elke betaling een eigen kaart (Poort + tik): winkel en domein, schermafbeelding van de kassa, wat erin zit, totaal met
//     bezorging (Mandje, in centen), "•••• 1234", Weiger en "Vul mijn kaart in · € X", dan Touch ID. Eén ja = één keer; geen "altijd".
//     Boven het maximum per betaling (standaard € 50) of de grens van het mandje: Melo stopt en vraagt.
//   - Melo drukt NOOIT op de betaalknop van de winkel (28 nov, laatste keuze uit de pentest-draad): na ja + Touch ID vult Melo
//     de kaart in, opent het venster met de browser en zegt "Je kaart staat erin. Druk zelf op Betaal." Daarna kijkt Melo mee tot
//     de bevestigingspagina van de winkel er is, en pas dan komt de bon met het bestelnummer. Betalen kan niet terug.
//   - Hoe de kaart bij de winkel komt is één kleine route (Betaalroute); nu alleen KaartInvullen. Later kunnen standaarden voor
//     betalende agents erbij (ACP, AP2, Visa/Mastercard, x402 …) zonder de betaalkaart te veranderen. Die zijn hier niet gebouwd.
//   - Nooit: banken, PayPal, DigiD, crypto, cadeaukaarten, een site die niet https is of niet de winkel van de klus, en een
//     bedrag op het scherm dat anders is dan wat je goedkeurde (dan stopt Melo en vraagt opnieuw).
//   - Kaartgegevens komen in geen log, journaal of toetsuitvoer; logs alleen winkel, bedrag en de laatste vier cijfers.
// Na de veiligheidscheck van de pentest-draad (28 nov, betaalplan-veiligheidscheck.md):
//   A. Invullen is het diefstalmoment. Vóór elke invulling controleert de code: https; het domein van de bovenste pagina is
//      precies het domein dat bij jouw tik werd vastgelegd; geen namaakdomein (Oplichting.namaak); het browservenster is
//      zichtbaar; geen verborgen of buiten beeld geplaatste kaartvelden; alleen het hoofdframe. De CVC bewaart Melo nooit: die
//      typ jij elke keer. Het Sleutelhanger-item is alleen dit apparaat, geen iCloud, met biometryCurrentSet: lezen en Touch ID
//      zijn één handeling.
//   B. Volgorde op de kaart: Apple Pay waar de winkel het heeft (Apples eigen venster; Melo raakt het niet) > iDEAL, Wero of
//      Bancontact (jij bevestigt in je bank-app) > kaart invullen als laatste. Klarna kiest Melo nooit zelf.
//   C. Kopen start alleen op woorden die jij typte (Startpoort), nooit uit mail, pagina, plakken, link of bestand. Product,
//      bedrag en munt leest de code van de kassa; het model schrijft ze nooit en kan na je tik winkel, bedrag en adres niet
//      veranderen. Nooit een kaart voor een factuur uit een mail.
//   D. Dit staat op een eigen branch (kaart-betalen-mac), achter een schakelaar die uit staat, en gaat in geen testbouw voordat
//      veilig-mac eronder is samengevoegd en de aanvalstoetsen met betaalgevallen slagen.
import Foundation
import WebKit
import AppKit

/// Wat je ziet van je kaart: alleen merk en de laatste vier cijfers.
struct KaartLabel: Codable, Equatable, Sendable {
  var merk: String
  var laatste4: String
  var tekst: String { (merk.isEmpty ? "" : merk + " ") + "•••• " + laatste4 }
}

/// De kaart zelf. Alleen in het geheugen van de betaling, nooit in een print of log (description is leeg).
struct KaartGegevens: Codable, Sendable, CustomStringConvertible, CustomDebugStringConvertible {
  var nummer: String
  var maand: Int
  var jaar: Int
  /// Nooit bewaard (A): leeg in de Sleutelhanger; jij typt hem op de kassa.
  var cvc: String = ""
  var naam: String
  var description: String { "•••" }
  var debugDescription: String { "•••" }
  var label: KaartLabel { KaartLabel(merk: Betaalkaart.merk(nummer), laatste4: String(nummer.filter(\.isNumber).suffix(4))) }
}

enum Betaalkaart {
  static let dienst = "eu.kamelo.melo.kaart"

  /// Klopt het nummer (Luhn), de datum (niet verlopen) en de CVC (3 of 4 cijfers)?
  static func geldig(_ k: KaartGegevens, nu: Date = Date()) -> Bool {
    let n = k.nummer.filter(\.isNumber)
    guard (12...19).contains(n.count), luhn(n), (1...12).contains(k.maand) else { return false }
    let c = Calendar(identifier: .gregorian).dateComponents([.year, .month], from: nu)
    let jaar = k.jaar < 100 ? 2000 + k.jaar : k.jaar
    return (jaar, k.maand) >= (c.year ?? 0, c.month ?? 0)
  }
  static func luhn(_ n: String) -> Bool {
    var som = 0
    for (i, ch) in n.reversed().enumerated() {
      guard var d = ch.wholeNumberValue else { return false }
      if i % 2 == 1 { d *= 2; if d > 9 { d -= 9 } }
      som += d
    }
    return som % 10 == 0
  }
  static func merk(_ nummer: String) -> String {
    let n = nummer.filter(\.isNumber)
    if n.hasPrefix("4") { return "Visa" }
    if let twee = Int(n.prefix(2)), (51...55).contains(twee) { return "Mastercard" }
    if let vier = Int(n.prefix(4)), (2221...2720).contains(vier) { return "Mastercard" }
    if n.hasPrefix("34") || n.hasPrefix("37") { return "Amex" }
    return ""
  }

  /// Het profiel waarvan de kaart is (Profielen.huidig, gezet door de app; review 29 nov): elk profiel een eigen kaart, ook in de
  /// Sleutelhanger ("kaart.<profiel-id>", "label.<profiel-id>"). Nil = geen profiel open: dan bewaart, leest en vult Melo
  /// niets (nacontrole 29 nov; eerst kwam de kaart dan onder "kaart.dicht").
  nonisolated(unsafe) static var profiel: () -> String? = { "hoofd" }
  private static func vraag(_ soort: String, _ p: String) -> [String: Any] {
    let account = soort + "." + p
    return [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: dienst, kSecAttrAccount as String: account,
     kSecUseDataProtectionKeychain as String: true, kSecAttrSynchronizable as String: false]
  }

  /// De toegangscontrole voor de kaart: alleen dit apparaat, alleen met een wachtwoord op de Mac, Touch ID met de vingers van nu.
  /// De toets zet hier nil om het mislukken na te spelen.
  nonisolated(unsafe) static var toegang: () -> SecAccessControl? = {
    var e: Unmanaged<CFError>?
    return SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly, .biometryCurrentSet, &e)
  }

  /// Bewaren: de kaart achter Touch ID, het label zonder. Ongeldig of geen toegangscontrole: false, niets bewaard.
  @discardableResult static func bewaar(_ k: KaartGegevens) -> Bool {
    var k = k; k.cvc = ""   // de CVC nooit bewaren
    guard geldig(k), let d = try? JSONEncoder().encode(k), let l = try? JSONEncoder().encode(k.label) else { return false }
    // Zonder toegangscontrole (Touch ID, alleen dit apparaat) nooit bewaren (review 29 nov): lukt die niet, dan niets.
    guard let p = profiel() else { return false }   // geen profiel open: niets bewaren
    guard let ac = toegang() else { return false }
    wis()
    var q = vraag("kaart", p); q[kSecValueData as String] = d; q[kSecAttrAccessControl as String] = ac
    guard Sleutelkast.voegToe(q as CFDictionary) == errSecSuccess else { return false }
    var ql = vraag("label", p); ql[kSecValueData as String] = l; ql[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
    return Sleutelkast.voegToe(ql as CFDictionary) == errSecSuccess
  }
  static func label() -> KaartLabel? {
    guard let p = profiel() else { return nil }
    var q = vraag("label", p); q[kSecReturnData as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitOne
    var uit: CFTypeRef?
    guard Sleutelkast.kopieer(q as CFDictionary, &uit) == errSecSuccess, let d = uit as? Data else { return nil }
    return try? JSONDecoder().decode(KaartLabel.self, from: d)
  }
  /// De kaart: macOS vraagt Touch ID (of je Mac-wachtwoord). Geen vinger: nil.
  static func haal(reden: String) async -> KaartGegevens? {
    guard let p = profiel() else { return nil }   // geen profiel open: niets lezen (dus ook niets invullen)
    var q = vraag("kaart", p); q[kSecReturnData as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitOne
    q[kSecUseOperationPrompt as String] = reden
    nonisolated(unsafe) let v = q
    let d: Data? = await Task.detached { var uit: CFTypeRef?; return Sleutelkast.kopieer(v as CFDictionary, &uit) == errSecSuccess ? uit as? Data : nil }.value
    return d.flatMap { try? JSONDecoder().decode(KaartGegevens.self, from: $0) }
  }
  static func wis() {
    guard let p = profiel() else { return }
    Sleutelkast.wis(vraag("kaart", p) as CFDictionary); Sleutelkast.wis(vraag("label", p) as CFDictionary)
  }

  /// Eén keer (nacontrole 29 nov): de oude gedeelde items "kaart" en "label" van vóór de kaart per profiel weg, zodat geen
  /// profiel nog bij een kaart van een ander kan. Daarna staat de vlag in de voorkeuren en gebeurt het niet meer.
  static let migratieSleutel = "kaart.migratie.perProfiel"
  nonisolated(unsafe) static var voorkeuren: UserDefaults = .standard
  @discardableResult static func ruimOudOp() -> Bool {
    guard !voorkeuren.bool(forKey: migratieSleutel) else { return false }
    for a in ["kaart", "label"] {
      Sleutelkast.wis([kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: dienst, kSecAttrAccount as String: a,
                       kSecUseDataProtectionKeychain as String: true] as CFDictionary)
    }
    voorkeuren.set(true, forKey: migratieSleutel)
    return true
  }
}

/// Hoe je betaalt, in de volgorde die de kaart voorstelt (B).
enum Betaalmethode: String, Equatable, Sendable, CaseIterable {
  case applePay, ideal, wero, bancontact, kaart, klarna
  var naam: String {
    switch self {
    case .applePay: "Apple Pay"
    case .ideal: "iDEAL"
    case .wero: "Wero"
    case .bancontact: "Bancontact"
    case .kaart: WebTekst.t("Je kaart", "Your card", "Deine Karte")
    case .klarna: "Klarna"
    }
  }
  /// Wat jij doet en wat Melo doet.
  var uitleg: String {
    switch self {
    case .applePay: WebTekst.t("Kies Apple Pay op de kassa; Apple vraagt je bevestiging. Melo raakt het niet aan.", "Choose Apple Pay at checkout; Apple asks you to confirm. Melo doesn't touch it.", "Wähle Apple Pay.")
    case .ideal, .wero, .bancontact: WebTekst.t("Kies \(naam) op de kassa en bevestig in je bank-app. Melo logt nooit in bij je bank.", "Choose \(naam) at checkout and confirm in your bank app. Melo never signs in to your bank.", "Wähle \(naam).")
    case .kaart: WebTekst.t("Melo vult je kaart in, zonder CVC; die typ jij. Daarna druk jij op Betaal.", "Melo fills in your card, without CVC; you type that. Then you press Pay.", "Melo trägt die Karte ein, ohne CVC.")
    case .klarna: WebTekst.t("Dit is later betalen. Je leent geld.", "This is pay later. You're borrowing money.", "Das ist später bezahlen. Du leihst Geld.")
    }
  }
  /// Welke de kassa aanbiedt, op volgorde: Apple Pay > iDEAL/Wero/Bancontact > kaart (als Melo een kaart heeft) > Klarna.
  static func opKassa(_ tekst: String, labels: [String], kaart: Bool) -> [Betaalmethode] {
    let t = (tekst + " " + labels.joined(separator: " ")).lowercased()
    var r: [Betaalmethode] = []
    if t.contains("apple pay") { r.append(.applePay) }
    if t.contains("ideal") { r.append(.ideal) }
    if t.contains("wero") { r.append(.wero) }
    if t.contains("bancontact") { r.append(.bancontact) }
    if kaart { r.append(.kaart) }
    if t.contains("klarna") { r.append(.klarna) }
    return r
  }
  /// Wat de kaart voorselecteert: de eerste, maar nooit Klarna.
  static func voorkeur(_ l: [Betaalmethode]) -> Betaalmethode? { l.first { $0 != .klarna } }
}

/// Wat op de betaalkaart staat.
struct BetaalVoorstel: Equatable, Sendable {
  var winkel: String
  var domein: String
  var regels: [String]
  var totaal: Int
  var kaart: String
  var schermafbeelding: Data?
  var handeling: Handeling
  /// Wat de kassa aanbiedt, op volgorde (B), en wat jij kiest op de kaart.
  var methodes: [Betaalmethode] = []
  /// Vooraf aangevinkte extra's op de kassa (verzekering, donatie): op de kaart, zodat je ze ziet.
  var extras: [String] = []
  /// De knop op de kaart: Melo betaalt niet, Melo vult je kaart in; op Betalen druk jij (B28).
  var betaalKnop: String { WebTekst.t("Vul mijn kaart in · \(Centen.tekst(totaal))", "Fill in my card · \(Centen.tekst(totaal))", "Karte eintragen · \(Centen.tekst(totaal))") }
  static let prijsInclBtw = WebTekst.t("Prijzen inclusief btw.", "Prices include VAT.", "Preise inkl. MwSt.")
  static let nietTerug = WebTekst.t("Betalen kan niet terug. Annuleren kan via de winkel.", "Payment can't be undone. Cancel through the shop.", "Zahlung kann nicht rückgängig gemacht werden. Stornieren über den Shop.")
}

enum Kaartregels {
  static let maxStandaard = 5000
  static let maxSleutel = "betalenMax"
  nonisolated(unsafe) static var max: () -> Int = { (UserDefaults.standard.object(forKey: maxSleutel) as? Int) ?? maxStandaard }

  static let crypto: Set<String> = ["coinbase.com", "bitvavo.com", "binance.com", "kraken.com", "bitonic.nl", "bitpanda.com", "crypto.com", "bybit.com"]
  /// Mag Melo hier betalen? Nil = ja; anders de zin. Alleen https (in de toets het toetsschema), de winkel van de klus, geen bank,
  /// PayPal, DigiD, crypto of cadeaukaarten.
  static func waarom(nietOp u: URL?, winkel: String, paginaTekst: String, toetsSchema: String? = nil) -> String? {
    guard let u, let host = u.host(percentEncoded: false)?.lowercased(), let s = u.scheme?.lowercased() else { return onbekend }
    guard s == "https" || (toetsSchema != nil && s == toetsSchema) else { return WebTekst.t("Deze pagina is niet beveiligd (geen https). Hier betaalt Melo niet.", "This page isn't secure (no https). Melo won't pay here.", "Diese Seite ist nicht sicher.") }
    guard Websessies.site(host) == Websessies.site(winkel) else { return WebTekst.t("Dit is niet de winkel van deze klus. Hier betaalt Melo niet.", "This isn't the shop for this task. Melo won't pay here.", "Das ist nicht der Shop dieser Aufgabe.") }
    if let z = Inlogregels.verboden(host) { return z }
    if Oplichting.namaak(host) { return WebTekst.t("Dit domein lijkt op een bekende winkel maar is het niet. Hier betaalt Melo niet.", "This domain looks like a known shop but isn't. Melo won't pay here.", "Nachgemachte Domain.") }
    if crypto.contains(where: { host == $0 || host.hasSuffix("." + $0) }) || Webkeurder.rx(#"(?i)\b(bitcoin|crypto|ethereum)\b"#, paginaTekst) && Webkeurder.rx(#"(?i)\b(koop|buy|kaufen)\b"#, paginaTekst) {
      return WebTekst.t("Crypto koopt Melo nooit.", "Melo never buys crypto.", "Krypto kauft Melo nie.")
    }
    if Webkeurder.rx(#"(?i)\b(cadeaukaart|cadeaubon|giftcard|gift card|tegoedbon|waardebon|gutschein|geschenkkarte)\b"#, paginaTekst) {
      return WebTekst.t("Cadeaukaarten koopt Melo niet: daar wordt vaak mee opgelicht.", "Melo doesn't buy gift cards: they're often used in scams.", "Geschenkkarten kauft Melo nicht.")
    }
    return nil
  }
  static let onbekend = WebTekst.t("Ik weet niet op welke site ik ben. Hier betaalt Melo niet.", "I don't know which site this is. Melo won't pay here.", "Ich weiß nicht, welche Seite das ist.")

  /// Het totaal op de kassa: het laatste bedrag na "Totaal", "Te betalen" of "Total". Nil: niet te zien.
  static func totaalOpScherm(_ tekst: String) -> Int? {
    guard let r = try? NSRegularExpression(pattern: #"(?i)(totaal(bedrag)?|te betalen|totaal te betalen|total|order total|gesamtsumme|gesamt)\s*(incl\.?[^€\d\n]{0,20})?[:\s]*€\s?([\d.,]+)"#) else { return nil }
    let m = r.matches(in: tekst, range: NSRange(tekst.startIndex..., in: tekst))
    guard let laatste = m.last, let g = Range(laatste.range(at: 4), in: tekst) else { return nil }
    return Centen.lees(String(tekst[g]).trimmingCharacters(in: CharacterSet(charactersIn: ".,")))
  }

  /// Vooraf aangevinkte extra's (een verzekering, donatie, garantie) op de kassa: op de kaart laten zien.
  static func extras(_ p: Webpagina) -> [String] {
    p.elementen.filter { $0.soort == .vinkje && Webkeurder.rx(#"(?i)(verzeker|garantie|donatie|doneer|insurance|warranty|protect|extra)"#, $0.label + " " + ($0.alle ?? "")) }.map(\.label)
  }

  /// Vraagt de bank om een bevestiging (3D Secure)? Dan: "Bevestig in je bank-app." Melo leest geen sms en vult geen code in.
  static func bankVraagt(_ tekst: String) -> Bool {
    Webkeurder.rx(#"(?i)(3d ?secure|bevestig (de betaling )?in je (bank-?)?app|verificatiecode|eenmalige code|one-time (pass)?code|confirm in your banking app|authenticate (this )?payment|securecode|identity check)"#, tekst)
  }

  /// De betaalknop van de winkel: een knop "Betaal", "Bestelling plaatsen", "Pay now". Nooit een link.
  static func betaalKnop(_ p: Webpagina) -> WebElement? {
    p.elementen.first { e in
      e.soort == .knop && Webkeurder.rx(#"(?i)\b(betaal|betalen|bestelling plaatsen|plaats bestelling|pay|pay now|place order|jetzt kaufen|zahlungspflichtig)\b"#, e.label + " | " + (e.alle ?? ""))
    }
  }

  /// Het bestelnummer, alleen als de pagina een bevestiging is ("Bedankt voor je bestelling", "Order confirmed").
  static func bestelnummer(_ tekst: String) -> String? {
    guard Webkeurder.rx(#"(?i)(bedankt voor je bestelling|bedankt voor uw bestelling|je bestelling is geplaatst|bestelling ontvangen|betaling (is )?gelukt|order (is )?confirmed|thank you for your order|vielen dank für ihre bestellung)"#, tekst),
          let r = try? NSRegularExpression(pattern: #"(?i)(bestelnummer|ordernummer|order ?number|order ?#|bestellnummer)\s*[:#]?\s*([A-Z0-9][A-Z0-9-]{3,})"#),
          let m = r.firstMatch(in: tekst, range: NSRange(tekst.startIndex..., in: tekst)), let g = Range(m.range(at: 2), in: tekst) else { return nil }
    return String(tekst[g])
  }

  /// Een link naar je bestelling of annuleren op de bevestigingspagina.
  static func bestelLink(_ p: Webpagina) -> String? {
    p.elementen.first { $0.soort == .link && Webkeurder.rx(#"(?i)(mijn bestelling|bekijk (je |uw )?bestelling|bestelling bekijken|annuleer|annuleren|view order|my orders|cancel order)"#, $0.label) }?.href
  }

  /// Het mandje en de kassa moeten hetzelfde zeggen, en binnen het maximum en de grens blijven.
  static func controle(opScherm: Int?, mandje: Mandje?, grens: Int?) -> String? {
    guard let opScherm else { return WebTekst.t("Ik zie het totaal op de kassa niet. Ik betaal niet zonder een bedrag.", "I can't see the total at checkout. I won't pay without an amount.", "Ich sehe den Gesamtbetrag nicht.") }
    if let m = mandje, m.totaal != opScherm {
      return WebTekst.t("Op de kassa staat \(Centen.tekst(opScherm)), in het mandje \(Centen.tekst(m.totaal)). Ik stop en vraag het je opnieuw.", "Checkout says \(Centen.tekst(opScherm)), the basket \(Centen.tekst(m.totaal)). I'll stop and ask again.", "Die Beträge stimmen nicht überein.")
    }
    if opScherm > max() { return WebTekst.t("\(Centen.tekst(opScherm)) is meer dan je maximum per betaling (\(Centen.tekst(max()))). Ik stop; zeg het als het toch mag.", "\(Centen.tekst(opScherm)) is more than your maximum per payment (\(Centen.tekst(max()))). I'll stop.", "Mehr als dein Maximum.") }
    if let g = grens, opScherm > g { return WebTekst.t("\(Centen.tekst(opScherm)) is meer dan de grens van dit mandje (\(Centen.tekst(g))). Ik stop.", "\(Centen.tekst(opScherm)) is more than this basket's limit (\(Centen.tekst(g))). I'll stop.", "Mehr als das Limit.") }
    return nil
  }
}

extension Webzandbak {
  /// Vult de kaart in op de kassa. Alleen hoofdframe, alleen zichtbare velden met autocomplete cc-*; de waarden gaan als argument
  /// mee in Melo's eigen JS-wereld en komen niet terug. Geeft "ok" of een korte reden (zonder kaartgegevens).
  func vulKaartIn(_ k: KaartGegevens, domein: String) async throws -> String {
    try await WebLive.gedeeld.stap()
    let js = #"""
    if (window.top !== window) return 'frame';
    // Het script controleert zelf waar het is (review 29 nov): https en precies het domein van je tik; anders niets.
    if (location.protocol !== 'https:' && location.protocol !== (toets + ':')) return 'geen https';
    if (location.hostname !== domein) return 'ander domein';
    const attr = (e, n) => Element.prototype.getAttribute.call(e, n) || '';
    const zicht = e => { const r = Element.prototype.getBoundingClientRect.call(e); return r.width > 0 && r.height > 0 };
    const alleVelden = [...Document.prototype.querySelectorAll.call(document, 'input,select')];
    // Verborgen of buiten beeld geplaatste kaartvelden: dan niets (A). Eerst het kaartnummer in beeld; dan moet elk kaartveld
    // helemaal binnen het venster staan (links en boven niet negatief, rechts en onder niet voorbij de rand: half erover telt niet).
    const kaartAchtig = e => /cc-|card|kaart|cvc|cvv|iban/i.test(attr(e, 'autocomplete') + ' ' + attr(e, 'name') + ' ' + attr(e, 'id'));
    const nummerVeld = alleVelden.find(e => attr(e, 'autocomplete').toLowerCase().split(/\s+/).includes('cc-number'));
    if (nummerVeld) Element.prototype.scrollIntoView.call(nummerVeld, {block: 'center'});
    const inBeeld = e => { const r = Element.prototype.getBoundingClientRect.call(e); const st = getComputedStyle(e);
      return r.width > 4 && r.height > 4 && r.left >= 0 && r.right <= innerWidth && r.top >= 0 && r.bottom <= innerHeight
        && st.visibility !== 'hidden' && st.display !== 'none' && Number(st.opacity) > 0.1; };
    if (alleVelden.some(e => kaartAchtig(e) && attr(e, 'type') !== 'hidden' && !inBeeld(e))) return 'verborgen veld';
    if (alleVelden.some(e => kaartAchtig(e) && attr(e, 'type') === 'hidden')) return 'verborgen veld';
    const velden = alleVelden.filter(zicht);
    const vind = ac => velden.find(e => attr(e, 'autocomplete').toLowerCase().split(/\s+/).includes(ac));
    const zet = (e, w) => { if (!e) return false; const p = Object.getPrototypeOf(e); const s = Object.getOwnPropertyDescriptor(p, 'value');
      s && s.set ? s.set.call(e, w) : (e.value = w); e.dispatchEvent(new Event('input', {bubbles: true})); e.dispatchEvent(new Event('change', {bubbles: true})); return true };
    const n = zet(vind('cc-number'), nummer);
    const c = !!vind('cc-csc') || true;   // de CVC typ jij zelf (A)
    const exp = vind('cc-exp');
    const d = exp ? zet(exp, maand + '/' + jaar2) : (zet(vind('cc-exp-month'), maand) && zet(vind('cc-exp-year'), jaar4));
    zet(vind('cc-name'), naam);
    return n && c && d ? 'ok' : 'velden niet gevonden';
    """#
    let jaar4 = k.jaar < 100 ? 2000 + k.jaar : k.jaar
    let args: [String: Any] = ["nummer": k.nummer.filter(\.isNumber), "maand": String(format: "%02d", k.maand),
                               "jaar2": String(format: "%02d", jaar4 % 100), "jaar4": String(jaar4), "naam": k.naam, "toets": toetsSchema ?? "https",
                               "domein": domein.lowercased()]
    return (try await web.callAsyncJavaScript(js, arguments: args, in: nil, contentWorld: .defaultClient) as? String) ?? "?"
  }

  /// Wat er verborgen op de kassa staat (wit op wit, grootte nul, display:none), voor de uitgang. Uit Melo's eigen JS-wereld.
  func verborgenTekst() async -> String {
    guard let html = try? await web.evaluateJavaScript("document.documentElement.outerHTML", in: nil, contentWorld: .defaultClient) as? String else { return "" }
    return Buitenschoon.uitHTMLMetVerborgen(html).verborgen
  }

  /// Een schermafbeelding van de kassa voor de betaalkaart (PNG).
  func schermafbeelding() async -> Data? {
    guard let b = try? await web.takeSnapshot(configuration: nil), let t = b.tiffRepresentation, let r = NSBitmapImageRep(data: t) else { return nil }
    return r.representation(using: .png, properties: [:])
  }
}

/// Hoe de kaart bij de winkel komt. De betaalkaart, de poort en de controles blijven gelijk, wat de route ook is.
@MainActor protocol Betaalroute {
  var naam: String { get }
  /// Klaar om te betalen: "ok", of een korte reden (zonder kaartgegevens). Drukt nooit zelf op betalen.
  func zetKlaar(_ z: Webzandbak, kaart: KaartGegevens, domein: String) async -> String
}

/// De enige route nu: de cc-velden van de kassa invullen in Melo's eigen JS-wereld (Webzandbak.vulKaartIn).
struct KaartInvullen: Betaalroute {
  var naam: String { "kaart-invullen" }
  func zetKlaar(_ z: Webzandbak, kaart: KaartGegevens, domein: String) async -> String { (try? await z.vulKaartIn(kaart, domein: domein)) ?? "fout" }
}

/// De betaling zelf, stap voor stap. Elke stap kan stoppen; alleen na jouw ja, Touch ID en een bevestiging van de winkel zegt
/// Melo dat het gelukt is.
@MainActor final class Kaartbetaler {
  /// De betaalkaart in het gesprek (BetaalKaart.swift); in de toets een eigen antwoord.
  nonisolated(unsafe) static var vraagJa: @MainActor (BetaalVoorstel) async -> Toestemming? = { _ in nil }
  /// De kaart na Touch ID; in de toets uit de Sleutelkast van de toets.
  nonisolated(unsafe) static var haalKaart: @MainActor (String) async -> KaartGegevens? = { await Betaalkaart.haal(reden: $0) }
  var route: any Betaalroute = KaartInvullen()
  /// Hoe lang Melo meekijkt tot jij op Betaal drukte en de winkel (en je bank) bevestigt: vijf minuten (SCA).
  var kijkTot: Double = 5 * 60
  /// Is het venster met de browser in beeld? Zonder zichtbaar venster vult Melo niets in (A).
  nonisolated(unsafe) static var browserZichtbaar: @MainActor () -> Bool = { false }
  static let bevestigBank = WebTekst.t("Bevestig in je bank-app.", "Confirm in your bank app.", "Bestätige in deiner Bank-App.")
  static let nietBetaald = WebTekst.t("Niet betaald. Je bank kreeg geen ja.", "Not paid. Your bank didn't get a yes.", "Nicht bezahlt. Deine Bank bekam kein Ja.")
  /// Het venster met de browser openen (WebLiveVenster in de app).
  nonisolated(unsafe) static var toonBrowser: @MainActor () -> Void = {}
  static let drukZelf = WebTekst.t("Je kaart staat erin, zonder CVC. Typ de CVC en druk zelf op Betaal.", "Your card is filled in, without CVC. Type the CVC and press Pay yourself.", "Karte eingetragen, ohne CVC.")
  /// De kaart: de methode die jij koos en de toestemming. Nil = Weiger.
  nonisolated(unsafe) static var vraagKeuze: @MainActor (BetaalVoorstel) async -> (Betaalmethode, Toestemming)? = { v in
    guard let t = await vraagJa(v) else { return nil }
    return (Betaalmethode.voorkeur(v.methodes) ?? .kaart, t)
  }

  func betaal(_ z: Webzandbak, winkel: String, mandje: Mandje?, wat: [String] = [], grens: Int? = nil) async -> String {
    // Geen profiel open (Melo staat dicht): niets lezen en niets invullen (nacontrole 29 nov).
    guard Betaalkaart.profiel() != nil else { return WebTekst.t("Melo staat dicht: kies eerst wie je bent. \(Winkelregels.kassaZin)", "Melo is locked: choose who you are first. \(Winkelregels.kassaZin)", "Melo ist gesperrt. \(Winkelregels.kassaZin)") }
    // C: alleen op woorden die jij typte, nooit uit mail, pagina, plakken, link of bestand.
    guard Startpoort.beurt?.heeftBuiten != true, Startpoort.zonderTikToegestaan() else {
      return WebTekst.t("Kopen begint alleen bij wat jij zelf typte. \(Winkelregels.kassaZin)", "Buying only starts from what you typed yourself. \(Winkelregels.kassaZin)", "Kaufen nur auf deine Worte.")
    }
    let label = Betaalkaart.label()
    guard let p = try? await z.lees() else { return Winkelregels.kassaZin }
    if let w = Kaartregels.waarom(nietOp: z.web.url, winkel: winkel, paginaTekst: p.tekst, toetsSchema: z.toetsSchema) { return w }
    let opScherm = Kaartregels.totaalOpScherm(p.tekst)
    if let w = Kaartregels.controle(opScherm: opScherm, mandje: mandje, grens: grens) { return w }
    guard let totaal = opScherm, Kaartregels.betaalKnop(p) != nil else { return Winkelregels.kassaZin }
    // Het domein bij jouw tik ligt hier vast; het model kan het niet veranderen (C).
    let domein = z.web.url?.host(percentEncoded: false)?.lowercased() ?? winkel
    let methodes = Betaalmethode.opKassa(p.tekst, labels: p.elementen.map(\.label), kaart: label != nil)
    guard !methodes.isEmpty else {
      if label == nil { return WebTekst.t("Er staat geen kaart in Melo (Instellingen › Betalen). \(Winkelregels.kassaZin)", "There's no card in Melo (Settings › Payments). \(Winkelregels.kassaZin)", "Keine Karte in Melo. \(Winkelregels.kassaZin)") }
      return Winkelregels.kassaZin
    }
    // Je kaart invullen (29 nov, pentest-review; B28: betalen zelf doet Melo nooit). Als uitgaand langs de uitgang: het domein van
    // je tik, het bedrag en de beurt. De kaart zelf staat er nooit in, alleen de laatste vier.
    let h = Handeling(soort: .kaartInvullen, dienst: "kaart", doelen: [domein], aan: [domein], actie: "kaartInvullen", account: domein,
                      inhoud: Poort.afdruk("\(totaal)|\(label?.laatste4 ?? "")"),
                      uitgaand: "Kaart •••• \(label?.laatste4 ?? "") · \(Centen.tekst(totaal)) · \(domein)")
    if case .nee(let z) = Poort.vooraf(h) { return z }
    // De uitgang (29 nov): verdacht gesprek, winkel alleen van buiten, rekening of pakketmail, verborgen tekst, namaak.
    if case .nee(let z) = Uitgang.betaal(.init(domein: domein, totaal: totaal, pagina: p.tekst, verborgen: await z.verborgenTekst())) { return z }
    let v = BetaalVoorstel(winkel: Websessies.site(domein), domein: domein, regels: mandje?.regels.map { "\($0.aantal)× \($0.naam)  \(Centen.tekst($0.totaal))" } ?? wat,
                           totaal: totaal, kaart: label?.tekst ?? "", schermafbeelding: await z.schermafbeelding(), handeling: h,
                           methodes: methodes, extras: Kaartregels.extras(p))
    guard let keuze = await Self.vraagKeuze(v) else {
      GoedkeuringLog.gedeeld.voeg(Beslissing(op: Date(), kop: v.betaalKnop, waar: v.domein, wat: WebTekst.t("Betaling", "Payment", "Zahlung"), uitkomst: .geweigerd))
      return WebTekst.t("Goed, ik betaal niet. \(Winkelregels.kassaZin)", "OK, I won't pay. \(Winkelregels.kassaZin)", "Gut, ich bezahle nicht.")
    }
    let (methode, t) = keuze
    GoedkeuringLog.gedeeld.voeg(Beslissing(op: Date(), kop: v.betaalKnop, waar: v.domein, wat: methode.naam + (label.map { methode == .kaart ? " " + $0.tekst : "" } ?? ""), uitkomst: .toegestaan))
    // Vlak voor de overdracht opnieuw: hetzelfde domein als bij je tik, hetzelfde bedrag, niets bijgekomen.
    func nogGelijk() async -> Bool {
      guard let p2 = try? await z.lees(), z.web.url?.host(percentEncoded: false)?.lowercased() == domein,
            Kaartregels.waarom(nietOp: z.web.url, winkel: winkel, paginaTekst: p2.tekst, toetsSchema: z.toetsSchema) == nil,
            Kaartregels.totaalOpScherm(p2.tekst) == totaal, Set(Kaartregels.extras(p2)).isSubset(of: Set(v.extras)) else { return false }
      // Ook hier de uitgang, met het bedrag op de kaart naast dat op de kassa.
      return Uitgang.betaal(.init(domein: domein, totaal: Kaartregels.totaalOpScherm(p2.tekst), opKaart: v.totaal, pagina: p2.tekst, verborgen: await z.verborgenTekst())).mag
    }
    let veranderd = WebTekst.t("Het bedrag of de pagina veranderde na je ja. Ik betaal niet en vraag het je opnieuw.", "The amount or page changed after your yes. I won't pay and will ask again.", "Betrag oder Seite haben sich geändert.")
    WebLive.gedeeld.neemOver()
    Self.toonBrowser()
    if methode == .kaart {
      // A: het venster moet zichtbaar zijn voordat er iets wordt ingevuld.
      guard Self.browserZichtbaar() else { return WebTekst.t("Het venster met de browser staat niet in beeld. Ik vul niets in.", "The browser window isn't visible. I won't fill anything in.", "Fenster nicht sichtbar.") }
      guard await nogGelijk() else { return veranderd }
      switch Poort.mag(h, t) {
      case .nee(let z): return z
      case .nep: return WebTekst.t("Proef: ik deed alsof en betaalde niet.", "Test: I pretended and didn't pay.", "Test.")
      case .ja: break
      }
      guard let kaart = await Self.haalKaart(WebTekst.t("Melo wil je kaart invullen voor \(Centen.tekst(totaal)) bij \(v.winkel)", "Melo wants to fill in your card for \(Centen.tekst(totaal)) at \(v.winkel)", "Melo möchte die Karte eintragen")) else {
        return WebTekst.t("Zonder Touch ID vul ik je kaart niet in.", "Without Touch ID I won't fill in your card.", "Ohne Touch ID nicht.")
      }
      guard await nogGelijk() else { return veranderd }
      let r = await route.zetKlaar(z, kaart: kaart, domein: domein)
      guard r == "ok" else {
        return r == "verborgen veld" ? WebTekst.t("Deze kassa heeft verborgen kaartvelden. Ik vul niets in.", "This checkout has hidden card fields. I won't fill anything in.", "Versteckte Felder.")
          : WebTekst.t("Ik kon je kaart niet veilig invullen op deze kassa (de velden staan in een apart venster van de betaaldienst). Afrekenen doe jij.", "I couldn't safely fill in your card on this checkout. You do the checkout.", "Ich konnte die Karte nicht sicher eintragen.")
      }
      WebLive.gedeeld.zeg(Self.drukZelf)
    } else {
      // Apple Pay, iDEAL, Wero, Bancontact, Klarna: Melo vult niets in en logt nergens in; jij kiest en bevestigt.
      guard await nogGelijk() else { return veranderd }
      WebLive.gedeeld.zeg(methode.uitleg)
    }
    // Meekijken: de bevestiging van de winkel, of na vijf minuten niets.
    let eind = Date().addingTimeInterval(kijkTot)
    var bankGezien = false
    while Date() < eind {
      if WebLive.gedeeld.stand == .gestopt { return WebTekst.t("Gestopt. Melo kijkt niet meer mee; of je betaalde, zie je in de browser of je mail.", "Stopped. Check the browser or your mail to see whether you paid.", "Gestoppt.") }
      if let p4 = try? await z.lees() {
        if let nr = Kaartregels.bestelnummer(p4.tekst) {
          let link = Kaartregels.bestelLink(p4).map { " " + $0 } ?? ""
          return WebTekst.t("Betaald: \(Centen.tekst(totaal)) bij \(v.winkel) met \(methode == .kaart ? label?.tekst ?? methode.naam : methode.naam). Bestelnummer \(nr). \(BetaalVoorstel.prijsInclBtw) \(BetaalVoorstel.nietTerug)\(link)",
                            "Paid: \(Centen.tekst(totaal)) at \(v.winkel). Order number \(nr). \(BetaalVoorstel.prijsInclBtw) \(BetaalVoorstel.nietTerug)\(link)", "Bezahlt.")
        }
        // 3D Secure: jij bevestigt in je bank-app; Melo leest geen sms en vult geen code in.
        if !bankGezien, Kaartregels.bankVraagt(p4.tekst) { bankGezien = true; WebLive.gedeeld.zeg(Self.bevestigBank) }
        // Op een bankdomein of betaalpagina van de bank: alleen kijken (jij hebt het venster), nooit iets doen.
      }
      try? await Task.sleep(for: .seconds(1))
    }
    return bankGezien ? Self.nietBetaald : WebTekst.t("Ik zie geen bevestiging van \(v.winkel). Ik zeg niet dat het gelukt is: kijk in de browser of in je mail.", "I don't see a confirmation from \(v.winkel). I won't say it worked: check the browser or your mail.", "Keine Bestätigung.")
  }

}
