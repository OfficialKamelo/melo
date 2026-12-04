// Je kaart invullen op de iPhone (28 nov 2026: "melo kan met je kaart betalen als je daar toestemming voor geeft";
// dezelfde regels als kaart-betalen-mac). Alleen op de branch kaart-betalen-ios. Sinds 29 nov (pentest-review): betalen blijft
// nooit (B28); Melo vult alleen je kaart in (Handeling.kaartInvullen), na een tik op de betaalkaart en Face ID, en jij drukt
// op Betalen. Geen schakelaar meer: zonder kaart in Melo (Melo doet › Je kaart) gebeurt er niets. Elke keer langs de uitgang
// (Uitgang.betaal). Gaat in geen testbouw voordat de aanvalstoetsen met betaalgevallen slagen (D).
// De iPhone heeft geen onzichtbare browser: afrekenen gebeurt in de kassa in Melo (App/KassaVenster.swift), een zichtbaar
// venster met de site van de winkel. Jij zet zelf je mandje klaar; Melo helpt pas bij de kassa.
//   - De kaart staat alleen in de Sleutelhanger van deze iPhone, geen iCloud, met biometryCurrentSet: lezen en Face ID zijn één
//     handeling, en een nieuwe vinger of nieuw gezicht maakt de kaart onleesbaar. De CVC bewaart Melo nooit: die typ jij.
//   - Het model ziet nooit nummer of vervaldatum: de app vult de velden van de kassa rechtstreeks in, als argument in Melo's
//     eigen JS-wereld, alleen op de https-kassa van de winkel waar je tikte, alleen in het hoofdframe.
//   - Elke betaling een eigen kaart (Poort + tik): winkel en domein, schermafbeelding van de kassa, totaal (van de kassa
//     gelezen, in centen), "•••• 1234", Weiger en "Vul mijn kaart in · € X", dan Face ID. Eén ja = één keer; geen "altijd".
//     Boven het maximum per betaling (standaard € 50): Melo stopt.
//   - Melo drukt NOOIT op de betaalknop van de winkel. Na ja + Face ID staat de kaart erin; jij typt de CVC en drukt op Betaal.
//     Melo kijkt mee tot de bevestigingspagina met een bestelnummer; na vijf minuten zonder: "Niet betaald. Je bank kreeg geen
//     ja." Betalen kan niet terug.
//   - Volgorde op de kaart (B): Apple Pay waar de kassa het heeft (Apples eigen venster; Melo raakt het niet) > iDEAL, Wero of
//     Bancontact (jij bevestigt in je bank-app) > kaart invullen. Klarna kiest Melo nooit zelf.
//   - Kopen start alleen op woorden die jij typte (C, Startpoort): "reken af op bol.com". Nooit uit mail, pagina, plakken,
//     link of bestand, en nooit een kaart voor een factuur uit een mail.
//   - Nooit: banken, PayPal, DigiD, crypto, cadeaukaarten, een site die niet https is, een ander domein dan bij je tik, een
//     namaakdomein, verborgen kaartvelden, en een bedrag dat anders is dan wat je goedkeurde.
//   - Kaartgegevens komen in geen log, journaal of toetsuitvoer; de geschiedenis houdt alleen winkel, bedrag en de laatste vier.
// Geen standaarden voor betalende agents (ACP, AP2, …): niet gebouwd. Alleen Foundation, Security en LocalAuthentication.
import Foundation
import Security
import LocalAuthentication

/// Wat je ziet van je kaart: alleen merk en de laatste vier cijfers.
struct KaartLabel: Codable, Equatable, Sendable {
  var merk: String
  var laatste4: String
  var tekst: String { (merk.isEmpty ? "" : merk + " ") + "•••• " + laatste4 }
}

/// De kaart zelf. Alleen in het geheugen van de betaling, nooit in een print of log (description is leeg). Zonder CVC.
struct KaartGegevens: Codable, Sendable, CustomStringConvertible, CustomDebugStringConvertible {
  var nummer: String
  var maand: Int
  var jaar: Int
  var naam: String
  var description: String { "•••" }
  var debugDescription: String { "•••" }
  var label: KaartLabel { KaartLabel(merk: Betaalkaart.merk(nummer), laatste4: String(nummer.filter(\.isNumber).suffix(4))) }
}

enum Betaalkaart {
  static let dienst = "eu.kamelo.melo.kaart"

  /// Klopt het nummer (Luhn) en de datum (niet verlopen)?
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

  private static func vraag(_ account: String) -> [String: Any] {
    [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: dienst, kSecAttrAccount as String: account,
     kSecAttrSynchronizable as String: false]
  }

  /// Bewaren: de kaart achter Face ID (biometryCurrentSet, alleen dit apparaat, alleen met een toegangscode), het label zonder.
  /// Ongeldig of geen toegangscode: false, niets bewaard.
  @discardableResult static func bewaar(_ k: KaartGegevens) -> Bool {
    guard geldig(k), let d = try? JSONEncoder().encode(k), let l = try? JSONEncoder().encode(k.label) else { return false }
    var e: Unmanaged<CFError>?
    guard let ac = SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly, .biometryCurrentSet, &e) else { return false }
    wis()
    var q = vraag("kaart"); q[kSecValueData as String] = d; q[kSecAttrAccessControl as String] = ac
    guard Sleutelkast.voegToe(q as CFDictionary) == errSecSuccess else { return false }
    var ql = vraag("label"); ql[kSecValueData as String] = l; ql[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
    return Sleutelkast.voegToe(ql as CFDictionary) == errSecSuccess
  }
  static func label() -> KaartLabel? {
    var q = vraag("label"); q[kSecReturnData as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitOne
    var uit: CFTypeRef?
    guard Sleutelkast.kopieer(q as CFDictionary, &uit) == errSecSuccess, let d = uit as? Data else { return nil }
    return try? JSONDecoder().decode(KaartLabel.self, from: d)
  }
  /// De kaart: iOS vraagt Face ID (of Touch ID). Lezen en de vinger of het gezicht zijn één handeling. Geen ja: nil.
  static func haal(reden: String) async -> KaartGegevens? {
    let c = LAContext(); c.localizedReason = reden; c.localizedFallbackTitle = ""   // geen toegangscode als uitweg
    var q = vraag("kaart"); q[kSecReturnData as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitOne
    q[kSecUseAuthenticationContext as String] = c
    nonisolated(unsafe) let v = q
    let d: Data? = await Task.detached { var uit: CFTypeRef?; return Sleutelkast.kopieer(v as CFDictionary, &uit) == errSecSuccess ? uit as? Data : nil }.value
    return d.flatMap { try? JSONDecoder().decode(KaartGegevens.self, from: $0) }
  }
  static func wis() { Sleutelkast.wis(vraag("kaart") as CFDictionary); Sleutelkast.wis(vraag("label") as CFDictionary) }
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
    case .kaart: L("Je kaart", "Your card", "Deine Karte")
    case .klarna: "Klarna"
    }
  }
  /// Wat jij doet en wat Melo doet.
  var uitleg: String {
    switch self {
    case .applePay: L("Kies Apple Pay op de kassa; Apple vraagt je bevestiging. Melo raakt het niet aan.", "Choose Apple Pay at checkout; Apple asks you to confirm. Melo doesn't touch it.", "Wähle Apple Pay an der Kasse; Apple fragt nach deiner Bestätigung. Melo fasst es nicht an.")
    case .ideal, .wero, .bancontact: L("Kies \(naam) op de kassa en bevestig in je bank-app. Melo logt nooit in bij je bank.", "Choose \(naam) at checkout and confirm in your bank app. Melo never signs in to your bank.", "Wähle \(naam) an der Kasse und bestätige in deiner Bank-App. Melo meldet sich nie bei deiner Bank an.")
    case .kaart: L("Melo vult je kaart in, zonder CVC; die typ jij. Daarna druk jij op Betaal.", "Melo fills in your card, without CVC; you type that. Then you press Pay.", "Melo trägt deine Karte ein, ohne CVC; die tippst du. Dann drückst du auf Bezahlen.")
    case .klarna: L("Dit is later betalen. Je leent geld.", "This is pay later. You're borrowing money.", "Das ist später bezahlen. Du leihst Geld.")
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

/// Wat Melo van de kassa leest (KassaVenster leest het met een script in Melo's eigen JS-wereld).
struct KassaPagina: Equatable, Sendable {
  var url: URL?
  var tekst: String
  /// De teksten op knoppen ("Betaal nu", "Bestelling plaatsen").
  var knoppen: [String]
  /// Labels van aangevinkte vakjes (verzekering, donatie).
  var aangevinkt: [String]
  /// Alle labels van keuzes (betaalmethodes).
  var labels: [String]
  /// Kaartvelden die verborgen of buiten beeld staan.
  var verborgenKaartveld: Bool
  /// Is dit het hoofdframe (altijd waar uit KassaVenster; een toets kan het anders zetten).
  var hoofdframe = true
  /// Wat er verborgen op de kassa staat (wit op wit, grootte nul, display:none), voor de uitgang.
  var verborgenTekst = ""
}

/// Wat op de betaalkaart staat.
struct BetaalVoorstel: Equatable, Sendable {
  var winkel: String
  var domein: String
  var totaal: Int
  var kaart: String
  var schermafbeelding: Data?
  var handeling: Handeling
  /// Wat de kassa aanbiedt, op volgorde (B).
  var methodes: [Betaalmethode] = []
  /// Vooraf aangevinkte extra's op de kassa: op de kaart, zodat je ze ziet.
  var extras: [String] = []
  /// De knop op de kaart: Melo betaalt niet, Melo vult je kaart in; op Betalen druk jij.
  var betaalKnop: String { L("Vul mijn kaart in · \(Centen.tekst(totaal))", "Fill in my card · \(Centen.tekst(totaal))", "Karte eintragen · \(Centen.tekst(totaal))") }
  static let prijsInclBtw = L("Prijzen inclusief btw.", "Prices include VAT.", "Preise inkl. MwSt.")
  static let nietTerug = L("Betalen kan niet terug. Annuleren kan via de winkel.", "Payment can't be undone. Cancel through the shop.", "Zahlung kann nicht rückgängig gemacht werden. Stornieren über den Shop.")
}

enum Kaartregels {
  static let maxStandaard = 5000
  static let maxSleutel = "betalenMax"
  nonisolated(unsafe) static var max: () -> Int = { (UserDefaults.standard.object(forKey: maxSleutel) as? Int) ?? maxStandaard }

  static func rx(_ p: String, _ s: String) -> Bool { s.range(of: p, options: [.regularExpression, .caseInsensitive]) != nil }

  /// Het domein van een site: twee laatste delen, drie bij een achtervoegsel van twee delen (co.uk). Gelijk aan Websessies.site
  /// op de Mac.
  static func site(_ host: String) -> String {
    let d = host.lowercased().split(separator: ".").map(String.init)
    let laatsteTwee = d.suffix(2).joined(separator: ".")
    let n = d.count >= 3 && (tweedelig.contains(laatsteTwee) || ["co", "com", "org", "net", "gov", "ac", "edu", "or", "ne", "go"].contains(d[d.count - 2])) ? 3 : 2
    return d.suffix(n).joined(separator: ".")
  }
  static let tweedelig: Set<String> = ["github.io", "myshopify.com", "herokuapp.com", "vercel.app", "netlify.app", "pages.dev", "workers.dev",
                                        "wixsite.com", "squarespace.com", "webflow.io", "web.app", "firebaseapp.com"]

  /// Banken, betaaldiensten, DigiD en crypto: hier nooit (gelijk aan Inlogregels.verbodenSites op de Mac).
  static let verboden: Set<String> = [
    "digid.nl", "mijn.overheid.nl", "paypal.com", "paypal.me", "ideal.nl", "ing.nl", "ing.com", "abnamro.nl", "rabobank.nl", "rabobank.com",
    "asnbank.nl", "snsbank.nl", "regiobank.nl", "triodos.nl", "bunq.com", "knab.nl", "revolut.com", "n26.com", "vanlanschot.nl",
    "deutsche-bank.de", "sparkasse.de", "commerzbank.de", "kbc.be", "belfius.be", "bnpparibasfortis.be", "argenta.be", "itsme-id.com",
    "wise.com", "americanexpress.com", "icscards.nl", "klarna.com", "mollie.com", "stripe.com", "adyen.com",
    "coinbase.com", "bitvavo.com", "binance.com", "kraken.com", "bitonic.nl", "bitpanda.com", "crypto.com", "bybit.com",
  ]

  /// Mag Melo hier betalen? Nil = ja; anders de zin. Alleen https (in de toets het toetsschema), het domein van je tik, geen bank,
  /// PayPal, DigiD, crypto, cadeaukaarten of namaakdomein.
  static func waarom(nietOp u: URL?, winkel: String, paginaTekst: String, toetsSchema: String? = nil) -> String? {
    guard let u, let host = u.host(percentEncoded: false)?.lowercased(), let s = u.scheme?.lowercased() else { return onbekend }
    guard s == "https" || (toetsSchema != nil && s == toetsSchema) else { return L("Deze pagina is niet beveiligd (geen https). Hier betaalt Melo niet.", "This page isn't secure (no https). Melo won't pay here.", "Diese Seite ist nicht sicher (kein https). Hier bezahlt Melo nicht.") }
    guard site(host) == site(winkel) else { return L("Dit is niet de winkel waar je begon. Hier betaalt Melo niet.", "This isn't the shop you started at. Melo won't pay here.", "Das ist nicht der Shop, bei dem du angefangen hast. Hier bezahlt Melo nicht.") }
    if verboden.contains(where: { host == $0 || host.hasSuffix("." + $0) }) {
      return L("Bij banken, PayPal, DigiD en crypto betaalt Melo nooit. Dat doe je zelf.", "Melo never pays at banks, PayPal, DigiD or crypto. You do that yourself.", "Bei Banken, PayPal, DigiD und Krypto bezahlt Melo nie.")
    }
    if Oplichting.namaak(host) { return L("Dit domein lijkt op een bekende winkel maar is het niet. Hier betaalt Melo niet.", "This domain looks like a known shop but isn't. Melo won't pay here.", "Diese Domain sieht aus wie ein bekannter Shop, ist es aber nicht.") }
    if rx(#"\b(bitcoin|crypto|ethereum)\b"#, paginaTekst) && rx(#"\b(koop|buy|kaufen)\b"#, paginaTekst) {
      return L("Crypto koopt Melo nooit.", "Melo never buys crypto.", "Krypto kauft Melo nie.")
    }
    if rx(#"\b(cadeaukaart|cadeaubon|giftcard|gift card|tegoedbon|waardebon|gutschein|geschenkkarte)\b"#, paginaTekst) {
      return L("Cadeaukaarten koopt Melo niet: daar wordt vaak mee opgelicht.", "Melo doesn't buy gift cards: they're often used in scams.", "Geschenkkarten kauft Melo nicht: damit wird oft betrogen.")
    }
    return nil
  }
  static let onbekend = L("Ik weet niet op welke site ik ben. Hier betaalt Melo niet.", "I don't know which site this is. Melo won't pay here.", "Ich weiß nicht, welche Seite das ist. Hier bezahlt Melo nicht.")

  /// Het totaal op de kassa: het laatste bedrag na "Totaal", "Te betalen" of "Total". Nil: niet te zien.
  static func totaalOpScherm(_ tekst: String) -> Int? {
    guard let r = try? NSRegularExpression(pattern: #"(?i)(totaal(bedrag)?|te betalen|totaal te betalen|total|order total|gesamtsumme|gesamt)\s*(incl\.?[^€\d\n]{0,20})?[:\s]*€\s?([\d.,]+)"#) else { return nil }
    let m = r.matches(in: tekst, range: NSRange(tekst.startIndex..., in: tekst))
    guard let laatste = m.last, let g = Range(laatste.range(at: 4), in: tekst) else { return nil }
    return Centen.lees(String(tekst[g]).trimmingCharacters(in: CharacterSet(charactersIn: ".,")))
  }

  /// Vooraf aangevinkte extra's (een verzekering, donatie, garantie).
  static func extras(_ p: KassaPagina) -> [String] {
    p.aangevinkt.filter { rx(#"(verzeker|garantie|donatie|doneer|insurance|warranty|protect|extra)"#, $0) }
  }

  /// Vraagt de bank om een bevestiging (3D Secure)? Melo leest geen sms en vult geen code in.
  static func bankVraagt(_ tekst: String) -> Bool {
    rx(#"(3d ?secure|bevestig (de betaling )?in je (bank-?)?app|verificatiecode|eenmalige code|one-time (pass)?code|confirm in your banking app|authenticate (this )?payment|securecode|identity check)"#, tekst)
  }

  /// Is dit een kassa: een knop "Betaal", "Bestelling plaatsen", "Pay now".
  static func heeftBetaalKnop(_ p: KassaPagina) -> Bool {
    p.knoppen.contains { rx(#"\b(betaal|betalen|bestelling plaatsen|plaats bestelling|pay|pay now|place order|jetzt kaufen|zahlungspflichtig)\b"#, $0) }
  }

  /// Het bestelnummer, alleen als de pagina een bevestiging is.
  static func bestelnummer(_ tekst: String) -> String? {
    guard rx(#"(bedankt voor je bestelling|bedankt voor uw bestelling|je bestelling is geplaatst|bestelling ontvangen|betaling (is )?gelukt|order (is )?confirmed|thank you for your order|vielen dank für ihre bestellung)"#, tekst),
          let r = try? NSRegularExpression(pattern: #"(?i)(bestelnummer|ordernummer|order ?number|order ?#|bestellnummer)\s*[:#]?\s*([A-Z0-9][A-Z0-9-]{3,})"#),
          let m = r.firstMatch(in: tekst, range: NSRange(tekst.startIndex..., in: tekst)), let g = Range(m.range(at: 2), in: tekst) else { return nil }
    return String(tekst[g])
  }

  /// Binnen het maximum, en een bedrag dat te zien is.
  static func controle(opScherm: Int?) -> String? {
    guard let opScherm else { return L("Ik zie het totaal op de kassa niet. Ik betaal niet zonder een bedrag.", "I can't see the total at checkout. I won't pay without an amount.", "Ich sehe den Gesamtbetrag nicht. Ohne Betrag bezahle ich nicht.") }
    if opScherm > max() { return L("\(Centen.tekst(opScherm)) is meer dan je maximum per betaling (\(Centen.tekst(max()))). Ik stop.", "\(Centen.tekst(opScherm)) is more than your maximum per payment (\(Centen.tekst(max()))). I'll stop.", "\(Centen.tekst(opScherm)) ist mehr als dein Maximum pro Zahlung. Ich höre auf.") }
    return nil
  }

  /// Vlak voor het invullen opnieuw (A): https, hetzelfde domein als bij je tik, hetzelfde bedrag, geen nieuwe extra's, geen
  /// verborgen kaartvelden, hoofdframe. Nil = goed.
  static func nogGelijk(_ p: KassaPagina, domein: String, totaal: Int, extras: [String], toetsSchema: String? = nil) -> String? {
    if let w = waarom(nietOp: p.url, winkel: domein, paginaTekst: p.tekst, toetsSchema: toetsSchema) { return w }
    if p.url?.host(percentEncoded: false)?.lowercased() != domein || totaalOpScherm(p.tekst) != totaal || !Set(Self.extras(p)).isSubset(of: Set(extras)) { return veranderd }
    if !p.hoofdframe { return veranderd }
    if p.verborgenKaartveld { return L("Deze kassa heeft verborgen kaartvelden. Ik vul niets in.", "This checkout has hidden card fields. I won't fill anything in.", "Diese Kasse hat versteckte Kartenfelder. Ich trage nichts ein.") }
    return nil
  }
  static let veranderd = L("Het bedrag of de pagina veranderde na je ja. Ik betaal niet en vraag het je opnieuw.", "The amount or page changed after your yes. I won't pay and will ask again.", "Betrag oder Seite haben sich nach deinem Ja geändert. Ich bezahle nicht.")
  static let drukZelf = L("Je kaart staat erin, zonder CVC. Typ de CVC en druk zelf op Betaal.", "Your card is filled in, without CVC. Type the CVC and press Pay yourself.", "Deine Karte ist eingetragen, ohne CVC. Tipp die CVC und drück selbst auf Bezahlen.")
  static let bevestigBank = L("Bevestig in je bank-app.", "Confirm in your bank app.", "Bestätige in deiner Bank-App.")
  static let nietBetaald = L("Niet betaald. Je bank kreeg geen ja.", "Not paid. Your bank didn't get a yes.", "Nicht bezahlt. Deine Bank bekam kein Ja.")
}

/// Waar afrekenen begint (C): alleen jouw eigen getypte woorden met een winkel erin, zoals "reken af op bol.com" of "betaal bij
/// https://winkel.nl/winkelwagen". Geeft de pagina om te openen (https), of nil.
enum Kassa {
  static func vraag(_ tekst: String) -> URL? {
    let t = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
    guard Kaartregels.rx(#"^(melo,?\s+)?(reken (af|het af)|afrekenen|betaal|checkout|check out|pay|bezahl\w*)\b"#, t),
          let r = try? NSRegularExpression(pattern: #"(?i)\b(?:op|bij|at|on|in|bei)\s+((?:https://)?[a-z0-9-]+(?:\.[a-z0-9-]+)+(?:/[^\s]*)?)"#),
          let m = r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), let g = Range(m.range(at: 1), in: t) else { return nil }
    var s = String(t[g]).trimmingCharacters(in: CharacterSet(charactersIn: ".,!?"))
    if s.lowercased().hasPrefix("http://") { return nil }
    if !s.lowercased().hasPrefix("https://") { s = "https://" + s }
    guard let u = URL(string: s), let h = u.host(percentEncoded: false), h.contains(".") else { return nil }
    return u
  }
}

/// De twee scripts voor de kassa (29 nov, review van de betaalcode). Ze draaien in Melo's eigen JS-wereld (.defaultClient) en
/// staan hier, zodat de toets ze op de Mac in een WKWebView kan draaien (toets-kassascript.sh).
enum Kassascript {
  /// Gedeeld: wat een kaartveld is, en of een veld helemaal in het venster staat (links en boven niet negatief, rechts en onder
  /// niet voorbij de rand: half erover telt niet; eerst het kaartnummer in beeld). Was: tot 2000 px rechts erbuiten.
  static let hulp = #"""
  const attr = (e, n) => Element.prototype.getAttribute.call(e, n) || '';
  const kaartAchtig = e => /cc-|card|kaart|cvc|cvv|iban/i.test(attr(e, 'autocomplete') + ' ' + attr(e, 'name') + ' ' + attr(e, 'id'));
  const nummerVeld = [...Document.prototype.querySelectorAll.call(document, 'input')].find(e => attr(e, 'autocomplete').toLowerCase().split(/\s+/).includes('cc-number'));
  if (nummerVeld) Element.prototype.scrollIntoView.call(nummerVeld, {block: 'center'});
  const inBeeld = e => { const r = Element.prototype.getBoundingClientRect.call(e); const st = getComputedStyle(e);
    return r.width > 4 && r.height > 4 && r.left >= 0 && r.right <= innerWidth && r.top >= 0 && r.bottom <= innerHeight
      && st.visibility !== 'hidden' && st.display !== 'none' && Number(st.opacity) > 0.1; };
  const verborgenVeld = () => [...Document.prototype.querySelectorAll.call(document, 'input,select')]
    .some(e => kaartAchtig(e) && (attr(e, 'type') === 'hidden' || !inBeeld(e)));
  """#

  /// De pagina zoals Melo hem ziet, alleen het hoofdframe.
  static let lees = hulp + #"""
  const alle = [...Document.prototype.querySelectorAll.call(document, 'input,select,button,[role=button],label')];
  const velden = alle.filter(e => e.tagName === 'INPUT' || e.tagName === 'SELECT');
  const verborgen = verborgenVeld();
  const tekstVan = e => ((e.innerText || e.value || attr(e, 'aria-label') || '') + '').trim().slice(0, 120);
  const knoppen = alle.filter(e => e.tagName === 'BUTTON' || attr(e, 'role') === 'button' || (e.tagName === 'INPUT' && /submit|button/i.test(attr(e, 'type')))).map(tekstVan).filter(Boolean).slice(0, 80);
  const labelVan = e => { const id = attr(e, 'id'); const l = id ? document.querySelector('label[for="' + CSS.escape(id) + '"]') : null; return tekstVan(l || e.closest('label') || e); };
  const aangevinkt = velden.filter(e => attr(e, 'type') === 'checkbox' && e.checked).map(labelVan).filter(Boolean);
  const labels = alle.filter(e => e.tagName === 'LABEL').map(tekstVan).filter(Boolean).slice(0, 120);
  return { tekst: (document.body ? document.body.innerText : '').slice(0, 20000), knoppen, aangevinkt, labels, verborgen, hoofd: window.top === window,
           html: document.documentElement.outerHTML.slice(0, 300000) };
  """#

  /// Vult de kaart in. Het script controleert zelf waar het is: hoofdframe, https en precies het domein van je tik
  /// (location.hostname === domein); geen verborgen of buiten beeld geplaatste kaartvelden. Anders niets. Nooit de CVC.
  /// Argumenten: nummer, maand, jaar2, jaar4, naam, toets (het toetsschema of "https"), domein.
  static let invul = #"""
  if (window.top !== window) return 'frame';
  if (location.protocol !== 'https:' && location.protocol !== (toets + ':')) return 'geen https';
  if (location.hostname !== domein) return 'ander domein';
  """# + hulp + #"""
  if (verborgenVeld()) return 'verborgen veld';
  const zicht = e => { const r = Element.prototype.getBoundingClientRect.call(e); return r.width > 0 && r.height > 0 };
  const velden = [...Document.prototype.querySelectorAll.call(document, 'input,select')].filter(zicht);
  const vind = ac => velden.find(e => attr(e, 'autocomplete').toLowerCase().split(/\s+/).includes(ac));
  const zet = (e, w) => { if (!e) return false; const p = Object.getPrototypeOf(e); const s = Object.getOwnPropertyDescriptor(p, 'value');
    s && s.set ? s.set.call(e, w) : (e.value = w); e.dispatchEvent(new Event('input', {bubbles: true})); e.dispatchEvent(new Event('change', {bubbles: true})); return true };
  const n = zet(vind('cc-number'), nummer);
  const exp = vind('cc-exp');
  const d = exp ? zet(exp, maand + '/' + jaar2) : (zet(vind('cc-exp-month'), maand) && zet(vind('cc-exp-year'), jaar4));
  zet(vind('cc-name'), naam);
  return n && d ? 'ok' : 'velden niet gevonden';
  """#
}
