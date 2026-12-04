// De kluis van Melo (15 nov 2026, proef webklusjes; ontwerp KLUIS-ONTWERP.md, mockup "Melo Kluis").
// Wachtwoorden en authenticator-sleutels versleuteld op deze Mac, zodat Melo in zijn onzichtbare browser (Webzandbak.swift) zelf kan
// inloggen en verder kan met een klus, zoals facturen ophalen.
//   - Geheimen in de data protection keychain (kSecClassGenericPassword, service per soort, account = UUID van het item),
//     alleen op deze Mac, nooit in iCloud. Authenticator-sleutels alleen met Touch ID of je Mac-wachtwoord (.userPresence).
//   - De lijst (naam, site, gebruikersnaam) en het logboek: één bestand, versleuteld met AES-GCM; de sleutel staat in de keychain.
//   - Gemma ziet nooit een geheim. Alleen "login voor vattenfall.nl: ja/nee" (heeftLogin).
//   - Inloggen mag alleen als jouw eigen woorden de site noemen, of als het een schema is dat jij instelde (magInloggen). Tekst van
//     een pagina of mail telt nooit. Het citaat in het logboek komt letterlijk uit jouw bericht.
// Geen UI hier (KluisScherm.swift) en geen WebKit (KluisInvullen.swift): dit deel draait ook in de toets zonder scherm.
import Foundation
import Security
import CryptoKit
import LocalAuthentication

// MARK: - Wat er in de kluis zit

struct KluisLogin: Codable, Identifiable, Equatable, Sendable {
  var id = UUID()
  var naam: String
  /// Exacte origin: "https://mijn.vattenfall.nl" (met poort als die er is). Een site die er alleen op lijkt telt niet.
  var origin: String
  /// Andere origins die jij bij het opslaan aanvinkte (een subdomein zoals https://login.vattenfall.nl).
  var ookOp: [String] = []
  /// Inlogdiensten waar het formulier heen mag sturen, als jij ze noemde (https://login.microsoftonline.com). Leeg = alleen ookOp/origin.
  var inlogdiensten: [String] = []
  var gebruiker: String
  var heeftCode = false
  /// "Melo mag hiermee inloggen zonder te vragen". Standaard uit: bij een gewone vraag krijg je eerst een Doe het-kaart.
  /// Een schema dat jij zelf instelde voor deze site vraagt nooit (review 15 nov, H4).
  var zonderVragen = false
  var gemaakt = Date()
  var lek: Lekstatus? = nil
  var origins: [String] { [origin] + ookOp }
  var host: String { URL(string: origin)?.host(percentEncoded: false)?.lowercased() ?? "" }
  var site: String { Websessies.site(host) }
}

struct Lekstatus: Codable, Equatable, Sendable {
  var gecontroleerd: Date
  /// Hoe vaak dit wachtwoord in bekende lekken voorkomt (Pwned Passwords). 0 = niet gevonden.
  var keerGelekt: Int
  var zwak: Bool
  var hergebruikt: Bool
  var inOrde: Bool { keerGelekt == 0 && !zwak && !hergebruikt }
}

/// Waarom Melo iets met een login deed. Staat letterlijk in het logboek.
enum KluisReden: Codable, Equatable, Sendable {
  /// Jouw eigen bericht; het citaat staat er letterlijk in.
  case jeVroeg(String)
  /// Een schema dat jij instelde ("Elke maand facturen ophalen").
  case jouwSchema(String)
  /// Jij koos het in een Doe het-kaart.
  case jijKoos
  /// Jij typte het zelf (bewaard na jouw inloggen, of met de hand toegevoegd).
  case jijTypte
  /// Jij liet het zien of kopieerde het in het kluisscherm, met Touch ID.
  case jijToonde
  /// Niet ingelogd: jouw bericht vroeg er niet om.
  case nietGevraagd

  var tekst: String {
    switch self {
    case let .jeVroeg(c): WebTekst.t("Je vroeg: “\(c)”", "You asked: “\(c)”", "Du hast gefragt: „\(c)“")
    case let .jouwSchema(s): WebTekst.t("\(s) (jouw schema)", "\(s) (your schedule)", "\(s) (dein Zeitplan)")
    case .jijKoos: WebTekst.t("Jij koos het", "You chose it", "Du hast es gewählt")
    case .jijTypte: WebTekst.t("Jij typte het", "You typed it", "Du hast es eingegeben")
    case .jijToonde: WebTekst.t("Jij bekeek het met Touch ID", "You viewed it with Touch ID", "Du hast es mit Touch ID angesehen")
    case .nietGevraagd: WebTekst.t("Je bericht vroeg er niet om", "Your message didn't ask for it", "Deine Nachricht hat nicht danach gefragt")
    }
  }
}

struct KluisRegel: Codable, Identifiable, Equatable, Sendable {
  enum Wat: String, Codable, Sendable { case ingelogd, code, bewaard, gewijzigd, getoond, gekopieerd, geweigerd, mislukt, lek }
  var id = UUID()
  var item: UUID
  var wanneer = Date()
  var wat: Wat
  /// Alleen de host (mijn.vattenfall.nl), nooit een volledig adres.
  var host: String
  var reden: KluisReden
  var titel: String {
    switch wat {
    case .ingelogd: WebTekst.t("Ingelogd bij \(host)", "Signed in to \(host)", "Bei \(host) angemeldet")
    case .code: WebTekst.t("Code ingevuld bij \(host)", "Code entered on \(host)", "Code bei \(host) eingegeben")
    case .bewaard: WebTekst.t("Login bewaard", "Login saved", "Login gespeichert")
    case .gewijzigd: WebTekst.t("Login gewijzigd", "Login changed", "Login geändert")
    case .getoond: WebTekst.t("Wachtwoord getoond", "Password shown", "Passwort angezeigt")
    case .gekopieerd: WebTekst.t("Wachtwoord gekopieerd", "Password copied", "Passwort kopiert")
    case .geweigerd: WebTekst.t("Niet ingelogd bij \(host)", "Did not sign in to \(host)", "Nicht bei \(host) angemeldet")
    case .mislukt: WebTekst.t("Inloggen bij \(host) lukte niet", "Signing in to \(host) failed", "Anmeldung bei \(host) fehlgeschlagen")
    case .lek: WebTekst.t("Wachtwoord staat in een bekend lek", "Password is in a known breach", "Passwort in einem bekannten Leck")
    }
  }
}

// MARK: - Geheimen: keychain (app) of geheugen (toets)

enum Geheimsoort: String, Sendable, CaseIterable {
  case wachtwoord, code, sleutel
  var service: String { "eu.kamelo.melo.kluis.\(rawValue)" }
}

enum KluisFout: Error, Equatable {
  case keychain(OSStatus), geenToegang, kapot, nietGevonden, verboden
}

@MainActor protocol Geheimopslag: AnyObject {
  func zet(_ waarde: Data, _ soort: Geheimsoort, _ id: UUID) throws
  /// - reden: wat Touch ID laat zien als de soort daarom vraagt (authenticator-sleutels).
  func haal(_ soort: Geheimsoort, _ id: UUID, reden: String) throws -> Data?
  func wis(_ soort: Geheimsoort, _ id: UUID)
  /// Alles van één soort weg, ook items die de lijst niet (meer) kent ("Gegevens wissen").
  func wisAlles(_ soort: Geheimsoort)
  /// Een authenticator-sleutel: vraagt Touch ID, dus niet op de hoofddraad wachten (review 15 nov, M8).
  func haalCode(_ id: UUID, reden: String) async throws -> Data?
}

/// De data protection keychain van macOS. Alleen ontgrendeld en alleen op deze Mac; nooit gesynchroniseerd.
@MainActor final class KluisSleutelhanger: Geheimopslag {
  private func basis(_ soort: Geheimsoort, _ id: UUID) -> [String: Any] {
    [kSecClass as String: kSecClassGenericPassword,
     kSecUseDataProtectionKeychain as String: true,
     kSecAttrService as String: soort.service,
     kSecAttrAccount as String: id.uuidString,
     kSecAttrSynchronizable as String: false]
  }

  func zet(_ waarde: Data, _ soort: Geheimsoort, _ id: UUID) throws {
    // Eerst bijwerken: mislukt toevoegen kan zo nooit het oude geheim kosten (review 15 nov, H5b).
    if soort != .code {
      let s = Sleutelkast.werkBij(basis(soort, id) as CFDictionary, [kSecValueData as String: waarde] as CFDictionary)
      if s == errSecSuccess { return }
      guard s == errSecItemNotFound else { throw KluisFout.keychain(s) }
    } else {
      wis(soort, id)
    }
    var q = basis(soort, id)
    q[kSecValueData as String] = waarde
    q[kSecAttrLabel as String] = "Melo-kluis"
    if soort == .code {
      // Authenticator-sleutels: Touch ID of Mac-wachtwoord bij elk gebruik (review 15 nov, H5).
      var e: Unmanaged<CFError>?
      guard let ac = SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleWhenUnlockedThisDeviceOnly, .userPresence, &e) else {
        throw KluisFout.geenToegang
      }
      q[kSecAttrAccessControl as String] = ac
    } else {
      q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
    }
    let s = Sleutelkast.voegToe(q as CFDictionary, nil)
    guard s == errSecSuccess else { throw KluisFout.keychain(s) }
  }

  func haal(_ soort: Geheimsoort, _ id: UUID, reden: String) throws -> Data? {
    var q = basis(soort, id)
    q[kSecReturnData as String] = true
    q[kSecMatchLimit as String] = kSecMatchLimitOne
    if soort == .code {
      let c = LAContext(); c.localizedReason = reden
      q[kSecUseAuthenticationContext as String] = c
    }
    var uit: CFTypeRef?
    let s = Sleutelkast.kopieer(q as CFDictionary, &uit)
    if s == errSecItemNotFound { return nil }
    if s == errSecUserCanceled || s == errSecAuthFailed || s == errSecInteractionNotAllowed { throw KluisFout.geenToegang }
    guard s == errSecSuccess else { throw KluisFout.keychain(s) }
    return uit as? Data
  }

  func wis(_ soort: Geheimsoort, _ id: UUID) {
    Sleutelkast.wis(basis(soort, id) as CFDictionary)
  }

  func wisAlles(_ soort: Geheimsoort) {
    Sleutelkast.wis([kSecClass as String: kSecClassGenericPassword, kSecUseDataProtectionKeychain as String: true,
                   kSecAttrService as String: soort.service] as CFDictionary)
  }

  func haalCode(_ id: UUID, reden: String) async throws -> Data? {
    var q = basis(.code, id)
    q[kSecReturnData as String] = true
    q[kSecMatchLimit as String] = kSecMatchLimitOne
    let c = LAContext(); c.localizedReason = reden
    q[kSecUseAuthenticationContext as String] = c
    nonisolated(unsafe) let vraag = q
    let (s, d): (OSStatus, Data?) = await Task.detached {
      var uit: CFTypeRef?
      let s = Sleutelkast.kopieer(vraag as CFDictionary, &uit)
      return (s, uit as? Data)
    }.value
    if s == errSecItemNotFound { return nil }
    if s == errSecUserCanceled || s == errSecAuthFailed || s == errSecInteractionNotAllowed { throw KluisFout.geenToegang }
    guard s == errSecSuccess else { throw KluisFout.keychain(s) }
    return d
  }
}

/// Voor de toets: alles in het geheugen. `codeVraagtJa` speelt Touch ID na.
@MainActor final class GeheugenOpslag: Geheimopslag {
  var waarden: [String: Data] = [:]
  var codeVraagtJa = true
  func zet(_ waarde: Data, _ soort: Geheimsoort, _ id: UUID) throws { waarden["\(soort.rawValue)/\(id)"] = waarde }
  func haal(_ soort: Geheimsoort, _ id: UUID, reden: String) throws -> Data? {
    if soort == .code && !codeVraagtJa { throw KluisFout.geenToegang }
    return waarden["\(soort.rawValue)/\(id)"]
  }
  func wis(_ soort: Geheimsoort, _ id: UUID) { waarden["\(soort.rawValue)/\(id)"] = nil }
  func wisAlles(_ soort: Geheimsoort) { waarden = waarden.filter { !$0.key.hasPrefix(soort.rawValue + "/") } }
  func haalCode(_ id: UUID, reden: String) async throws -> Data? { try haal(.code, id, reden: reden) }
}

// MARK: - De kluis

@MainActor final class Inlogkluis {
  struct Inhoud: Codable { var logins: [KluisLogin] = []; var logboek: [KluisRegel] = []; var lekcheck = false }

  let map: URL
  let opslag: any Geheimopslag
  private(set) var inhoud = Inhoud()
  static let maxRegels = 2000
  /// Vaste plek van de sleutel voor het bestand (UUID van nullen).
  private static let bestandsleutelID = UUID(uuidString: "00000000-0000-0000-0000-000000000000")!

  /// Kon het bestand niet gelezen worden (keychain op slot, kapot bestand)? Dan schrijft de kluis niets, zodat een tijdelijke fout
  /// nooit je lijst leeg maakt (review 15 nov, H5a). Opnieuw proberen: probeerOpnieuw().
  private(set) var onleesbaar = false

  init(map: URL, opslag: any Geheimopslag) {
    self.map = map; self.opslag = opslag
    probeerOpnieuw()
  }

  func probeerOpnieuw() {
    do { inhoud = try lees(); onleesbaar = false } catch { inhoud = Inhoud(); onleesbaar = true; print("[kluis] niet te lezen: \(type(of: error))") }
  }

  var bestand: URL { map.appending(path: "kluis.bin") }

  // MARK: versleuteld bestand

  private func sleutel() throws -> SymmetricKey {
    if let d = try opslag.haal(.sleutel, Self.bestandsleutelID, reden: "") {
      guard d.count == 32 else { throw KluisFout.kapot }
      return SymmetricKey(data: d)
    }
    // Een nieuwe sleutel alleen als er nog geen bestand is; anders zou het oude bestand nooit meer te lezen zijn.
    guard !FileManager.default.fileExists(atPath: bestand.path) else { throw KluisFout.nietGevonden }
    let k = SymmetricKey(size: .bits256)
    try opslag.zet(k.withUnsafeBytes { Data($0) }, .sleutel, Self.bestandsleutelID)
    return k
  }

  private func lees() throws -> Inhoud {
    guard FileManager.default.fileExists(atPath: bestand.path) else { return Inhoud() }
    let box = try AES.GCM.SealedBox(combined: Data(contentsOf: bestand))
    let d = try AES.GCM.open(box, using: sleutel())
    return try JSONDecoder().decode(Inhoud.self, from: d)
  }

  private func bewaar() {
    guard !onleesbaar else { print("[kluis] niet bewaard: het bestand was niet te lezen"); return }
    do {
      try FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
      let d = try JSONEncoder().encode(inhoud)
      guard let c = try AES.GCM.seal(d, using: sleutel()).combined else { throw KluisFout.kapot }
      try c.write(to: bestand, options: [.atomic, .completeFileProtection])
    } catch { print("[kluis] bewaren mislukt: \(type(of: error))") }
  }

  // MARK: lijst

  var logins: [KluisLogin] { inhoud.logins.sorted { $0.naam.localizedCaseInsensitiveCompare($1.naam) == .orderedAscending } }
  func login(_ id: UUID) -> KluisLogin? { inhoud.logins.first { $0.id == id } }
  func logboek(_ id: UUID) -> [KluisRegel] { inhoud.logboek.filter { $0.item == id }.sorted { $0.wanneer > $1.wanneer } }

  /// Voor Gemma: alleen ja of nee, nooit een naam of geheim.
  func heeftLogin(_ host: String) -> Bool { inhoud.logins.contains { $0.site == Websessies.site(host) } }

  /// De login voor deze pagina: exacte origin, of een origin die jij aanvinkte. "vattenfa11.nl" telt niet.
  func login(voor url: URL) -> KluisLogin? {
    let l = logins(voor: url)
    return l.count == 1 ? l[0] : nil
  }
  /// Twee accounts op één site: Melo kiest niet zelf (review 15 nov, L16).
  func logins(voor url: URL) -> [KluisLogin] {
    guard let o = Self.origin(url) else { return [] }
    return inhoud.logins.filter { $0.origins.contains(o) }
  }
  /// Alle logins van dezelfde site (voor de klus: "haal mijn facturen op van vattenfall.nl" mag de login van mijn.vattenfall.nl).
  func logins(site: String) -> [KluisLogin] { inhoud.logins.filter { $0.site == site } }

  @discardableResult
  func voegToe(naam: String, adres: URL, gebruiker: String, wachtwoord: String, code: String? = nil,
               ookOp: [String] = [], inlogdiensten: [String] = [], reden: KluisReden = .jijTypte) throws -> KluisLogin {
    guard !onleesbaar else { throw KluisFout.geenToegang }
    guard let o = Self.origin(adres) else { throw KluisFout.kapot }
    // Banken, PayPal en DigiD nooit in de kluis (28 nov, Muse stap 12, Inlogregels).
    if Inlogregels.verboden(adres.host() ?? "") != nil { throw KluisFout.verboden }
    if let code, !code.isEmpty, TOTP.uit(code) == nil { throw KluisFout.kapot }
    // Dezelfde site en gebruiker: bijwerken in plaats van een tweede.
    if var l = inhoud.logins.first(where: { $0.origin == o && $0.gebruiker == gebruiker }) {
      try opslag.zet(Data(wachtwoord.utf8), .wachtwoord, l.id)
      if let code, !code.isEmpty { try opslag.zet(Data(code.utf8), .code, l.id); l.heeftCode = true }
      l.lek = nil
      vervang(l)
      log(l, .gewijzigd, host: l.host, reden: reden)
      return l
    }
    var l = KluisLogin(naam: naam.isEmpty ? Websessies.site(adres.host() ?? "") : naam, origin: o,
                       ookOp: ookOp.compactMap { URL(string: $0).flatMap { Self.origin($0) } }.filter { $0 != o },
                       inlogdiensten: inlogdiensten.compactMap { URL(string: $0).flatMap { Self.origin($0) } }, gebruiker: gebruiker)
    try opslag.zet(Data(wachtwoord.utf8), .wachtwoord, l.id)
    if let code, !code.isEmpty { try opslag.zet(Data(code.utf8), .code, l.id); l.heeftCode = true }
    inhoud.logins.append(l)
    log(l, .bewaard, host: l.host, reden: reden)
    return l
  }

  func vervang(_ l: KluisLogin) {
    guard let i = inhoud.logins.firstIndex(where: { $0.id == l.id }) else { return }
    inhoud.logins[i] = l; bewaar()
  }

  func zetZonderVragen(_ id: UUID, _ aan: Bool) {
    guard var l = login(id) else { return }
    l.zonderVragen = aan; vervang(l)
  }

  /// Een item wissen: geheimen, metadata en logboek weg (de websitesessie wist Websessies.vergeet).
  func wis(_ id: UUID) {
    for s in [Geheimsoort.wachtwoord, .code] { opslag.wis(s, id) }
    inhoud.logins.removeAll { $0.id == id }
    inhoud.logboek.removeAll { $0.item == id }
    bewaar()
  }

  /// "Gegevens wissen" in Instellingen: de hele kluis.
  func wisAlles() {
    for s in Geheimsoort.allCases { opslag.wisAlles(s) }
    inhoud = Inhoud(); onleesbaar = false
    try? FileManager.default.removeItem(at: bestand)
  }

  func log(_ l: KluisLogin, _ wat: KluisRegel.Wat, host: String, reden: KluisReden) {
    inhoud.logboek.append(KluisRegel(item: l.id, wat: wat, host: host, reden: reden))
    if inhoud.logboek.count > Self.maxRegels { inhoud.logboek.removeFirst(inhoud.logboek.count - Self.maxRegels) }
    bewaar()
  }

  // MARK: geheimen (alleen voor de code die invult of het kluisscherm na Touch ID; nooit naar het model of een log)

  /// Een Geheim (Poort.swift), geen tekst: in een prompt, log of print staat "•••". Alleen KluisInvullen.vulLoginIn haalt de
  /// waarde eruit voor het veld, en het kluisscherm na Touch ID (tonen, kopiëren).
  func wachtwoord(_ id: UUID) -> Geheim? {
    (try? opslag.haal(.wachtwoord, id, reden: "")).flatMap { String(data: $0, encoding: .utf8) }.map(Geheim.init)
  }

  /// De authenticatorcode van nu. Vraagt Touch ID (of je Mac-wachtwoord); 's nachts zonder jou lukt dat niet: nil.
  func code(_ id: UUID, nu: Date = Date()) async -> String? {
    guard let l = login(id), l.heeftCode else { return nil }
    let reden = WebTekst.t("Melo wil de code voor \(l.site) invullen", "Melo wants to enter the code for \(l.site)", "Melo möchte den Code für \(l.site) eingeben")
    guard let d = try? await opslag.haalCode(id, reden: reden), let s = String(data: d, encoding: .utf8), let t = TOTP.uit(s) else { return nil }
    return t.code(nu)
  }

  /// Haalt bekende wachtwoorden uit tekst die Melo terugleest (pagina, foutmelding) voordat die ergens heen gaat.
  func poets(_ tekst: String) -> String { Self.poets(tekst, met: geheimen()) }
  /// Alle wachtwoorden één keer uit de keychain, voor een hele klus (niet per regel opnieuw). Alleen in het geheugen van die klus.
  func geheimen() -> [Geheim] { inhoud.logins.compactMap { wachtwoord($0.id) }.filter { $0.tekens >= 4 } }
  static func poets(_ tekst: String, met geheimen: [Geheim]) -> String {
    geheimen.reduce(tekst) { $1.poets($0) }
  }

  // MARK: mag Melo inloggen?

  enum Aanleiding: Equatable, Sendable {
    /// Het bericht dat jij zelf typte of insprak in dit gesprek. Nooit tekst van een pagina, mail, bestand of eerdere uitvoer van Melo.
    case jouwBericht(String)
    /// Een schema dat jij instelde, met de site waarvoor het geldt.
    case jouwSchema(naam: String, site: String)
  }

  enum Besluit: Equatable, Sendable {
    case mag(KluisReden)
    /// Mag, maar eerst een Doe het-kaart.
    case vraagEerst(KluisReden)
    case nee(String)
  }

  /// Controle in code (het model beslist dit niet). Jouw woorden moeten de site noemen; het citaat moet er letterlijk in staan.
  func magInloggen(_ l: KluisLogin, aanleiding: Aanleiding) -> Besluit {
    if let z = Inlogregels.verboden(l.host) { return .nee(z) }
    switch aanleiding {
    case let .jouwSchema(naam, site):
      return Websessies.site(site) == l.site ? .mag(.jouwSchema(naam)) : .nee("schema voor een andere site")
    case let .jouwBericht(b):
      guard let c = Self.citaat(b, site: l.site) else { return .nee("je bericht noemt \(l.site) niet") }
      guard Self.staatLetterlijkIn(c, b) else { return .nee("citaat niet letterlijk") }
      return l.zonderVragen ? .mag(.jeVroeg(c)) : .vraagEerst(.jeVroeg(c))
    }
  }

  /// Het stuk van jouw bericht dat de site noemt (als woord: "vattenfall" of "vattenfall.nl"), hooguit 160 tekens. Nil = noemt hem niet.
  static func citaat(_ bericht: String, site: String) -> String? {
    // Staat er een adres in je bericht, dan moet dat adres op deze site staan ("vattenfall.nl.boef.com" telt niet).
    // Zonder adres: de naam als los woord, buiten adressen (review 15 nov, L11).
    let hosts = Self.hosts(in: bericht)
    if !hosts.isEmpty {
      guard hosts.contains(where: { Websessies.site($0) == site }) else { return nil }
    } else {
      let naam = site.split(separator: ".").first.map(String.init) ?? site
      guard naam.count >= 2 else { return nil }
      let woord = "(?<![\\p{L}\\p{N}.-])" + NSRegularExpression.escapedPattern(for: naam) + "(?![\\p{L}\\p{N}]|[.-][\\p{L}\\p{N}])"
      guard Webkeurder.zonderAdressen(bericht).range(of: woord, options: [.regularExpression, .caseInsensitive]) != nil else { return nil }
    }
    let schoon = bericht.trimmingCharacters(in: .whitespacesAndNewlines)
    return schoon.count <= 160 ? schoon : String(schoon.prefix(157)) + "…"
  }

  /// Elke naam met een punt die eruitziet als een adres ("vattenfall.nl", "https://mijn.vattenfall.nl/x"), als host.
  static func hosts(in v: String) -> [String] {
    guard let rx = try? NSRegularExpression(pattern: #"(?<![\p{L}\p{N}@.-])(?:https?://)?([\p{L}\p{N}-]+(?:\.[\p{L}\p{N}-]+)*\.[\p{L}][\p{L}\p{N}-]+)"#) else { return [] }
    return rx.matches(in: v, range: NSRange(v.startIndex..., in: v)).compactMap { m in
      Range(m.range(at: 1), in: v).map { String(v[$0]).lowercased() }
    }
  }

  static func staatLetterlijkIn(_ citaat: String, _ bericht: String) -> Bool {
    let c = citaat.hasSuffix("…") ? String(citaat.dropLast()) : citaat
    return !c.isEmpty && bericht.contains(c)
  }

  // MARK: hulp

  /// "https://mijn.vattenfall.nl" (poort alleen als die afwijkt). Alleen https; in de toets ook het toetsschema.
  static func origin(_ u: URL, toetsSchema: String? = Inlogkluis.toetsSchema) -> String? {
    guard let s = u.scheme?.lowercased(), s == "https" || s == toetsSchema, let h = u.host(percentEncoded: false)?.lowercased(), !h.isEmpty else { return nil }
    if let p = u.port, !(s == "https" && p == 443) { return "\(s)://\(h):\(p)" }
    return "\(s)://\(h)"
  }
  /// Alleen de toets zet dit.
  nonisolated(unsafe) static var toetsSchema: String? = nil
}

// MARK: - Authenticatorcodes (RFC 6238)

struct TOTP: Equatable, Sendable {
  enum Algoritme: String, Sendable { case sha1 = "SHA1", sha256 = "SHA256", sha512 = "SHA512" }
  var geheim: Data
  var cijfers = 6
  var periode = 30
  var algoritme = Algoritme.sha1

  /// Uit een sleutel ("JBSW Y3DP EHPK 3PXP") of een otpauth://totp/…?secret=… adres (de QR-code van de site).
  static func uit(_ s: String) -> TOTP? {
    let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
    if t.lowercased().hasPrefix("otpauth://") {
      guard let c = URLComponents(string: t), c.host?.lowercased() == "totp" else { return nil }
      let q = Dictionary((c.queryItems ?? []).map { ($0.name.lowercased(), $0.value ?? "") }, uniquingKeysWith: { a, _ in a })
      guard let g = q["secret"].flatMap(base32) else { return nil }
      var o = TOTP(geheim: g)
      if let d = q["digits"].flatMap(Int.init), (6...8).contains(d) { o.cijfers = d }
      if let p = q["period"].flatMap(Int.init), (10...120).contains(p) { o.periode = p }
      if let a = q["algorithm"].flatMap({ Algoritme(rawValue: $0.uppercased()) }) { o.algoritme = a }
      return o
    }
    return base32(t).map { TOTP(geheim: $0) }
  }

  func code(_ tijd: Date) -> String {
    var teller = UInt64(max(0, tijd.timeIntervalSince1970) / Double(periode)).bigEndian
    let bericht = withUnsafeBytes(of: &teller) { Data($0) }
    let k = SymmetricKey(data: geheim)
    let h: [UInt8]
    switch algoritme {
    case .sha1: h = Array(HMAC<Insecure.SHA1>.authenticationCode(for: bericht, using: k))
    case .sha256: h = Array(HMAC<SHA256>.authenticationCode(for: bericht, using: k))
    case .sha512: h = Array(HMAC<SHA512>.authenticationCode(for: bericht, using: k))
    }
    let o = Int(h[h.count - 1] & 0x0f)
    let n = (UInt32(h[o] & 0x7f) << 24) | (UInt32(h[o + 1]) << 16) | (UInt32(h[o + 2]) << 8) | UInt32(h[o + 3])
    var m: UInt32 = 1; for _ in 0..<cijfers { m *= 10 }
    let s = String(n % m)
    return String(repeating: "0", count: cijfers - s.count) + s
  }

  /// RFC 4648 base32, hoofdletters of kleine letters, spaties en streepjes mogen, opvulling (=) mag.
  static func base32(_ s: String) -> Data? {
    let abc = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567")
    let tekens = s.uppercased().filter { !" -=".contains($0) }
    guard tekens.count >= 16 else { return nil }   // minder dan 80 bits is geen echte sleutel
    var bits: UInt64 = 0, aantal = 0
    var uit = Data()
    for c in tekens {
      guard let i = abc.firstIndex(of: c) else { return nil }
      bits = (bits << 5) | UInt64(i); aantal += 5
      if aantal >= 8 { aantal -= 8; uit.append(UInt8((bits >> UInt64(aantal)) & 0xff)) }
    }
    return uit
  }
}

// MARK: - Gelekte, zwakke en dubbele wachtwoorden

enum Lekcheck {
  /// Pwned Passwords met k-anonimiteit: alleen de eerste 5 tekens van de SHA-1 gaan weg; de vergelijking gebeurt op deze Mac.
  static let adres = "https://api.pwnedpasswords.com/range/"

  static func delen(_ wachtwoord: String) -> (voor: String, rest: String) {
    let h = Insecure.SHA1.hash(data: Data(wachtwoord.utf8)).map { String(format: "%02X", $0) }.joined()
    return (String(h.prefix(5)), String(h.dropFirst(5)))
  }

  /// Het antwoord ("SUFFIX:AANTAL" per regel) doorzoeken. Opvulregels (aantal 0) tellen niet.
  static func aantal(in antwoord: String, rest: String) -> Int {
    for regel in antwoord.split(whereSeparator: \.isNewline) {
      let d = regel.split(separator: ":")
      guard d.count == 2 else { continue }
      if d[0].trimmingCharacters(in: .whitespaces).uppercased() == rest.uppercased() {
        return Int(d[1].trimmingCharacters(in: .whitespaces)) ?? 0
      }
    }
    return 0
  }

  /// Nil = niet gelukt (geen internet); dan blijft de vorige uitkomst staan.
  static func keerGelekt(_ wachtwoord: String) async -> Int? {
    let (voor, rest) = delen(wachtwoord)
    guard let u = URL(string: adres + voor) else { return nil }
    var r = URLRequest(url: u, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
    r.setValue("true", forHTTPHeaderField: "Add-Padding")   // elk antwoord even groot: wie meekijkt leert niets uit de grootte
    r.setValue("Melo", forHTTPHeaderField: "User-Agent")
    let sessie = URLSession(configuration: .ephemeral)
    guard let (d, a) = try? await sessie.data(for: r), (a as? HTTPURLResponse)?.statusCode == 200, let s = String(data: d, encoding: .utf8) else { return nil }
    return aantal(in: s, rest: rest)
  }

  /// Zwak: korter dan 10 tekens, één soort teken, of een bekend rijtje. Op deze Mac, zonder internet.
  static func zwak(_ w: String) -> Bool {
    if w.count < 10 { return true }
    let soorten = [w.contains(where: \.isLowercase), w.contains(where: \.isUppercase), w.contains(where: \.isNumber),
                   w.contains { !$0.isLetter && !$0.isNumber }].filter { $0 }.count
    if soorten < 2 && w.count < 16 { return true }
    let l = w.lowercased()
    return ["123456", "qwerty", "wachtwoord", "password", "welkom", "azerty", "000000", "111111", "abc123", "iloveyou"].contains { l.contains($0) }
      && w.count < 16
  }
}

extension Inlogkluis {
  /// Staat de controle op lekken aan? Standaard uit: er gaat een stukje (5 tekens van een hash) naar Have I Been Pwned.
  var lekcheckAan: Bool { inhoud.lekcheck }
  func zetLekcheck(_ aan: Bool) { inhoud.lekcheck = aan; bewaar() }

  /// Alle logins nakijken: zwak en dubbel altijd (op deze Mac), gelekt alleen als de controle aan staat.
  /// Geeft de logins terug die nieuw een probleem hebben, voor een melding.
  @discardableResult
  func controleerWachtwoorden(gelekt: (String) async -> Int? = Lekcheck.keerGelekt) async -> [KluisLogin] {
    var nieuw: [KluisLogin] = []
    let alle = inhoud.logins.compactMap { l in wachtwoord(l.id).map { (l, $0.onthul()) } }   // alleen op deze Mac (zwak, dubbel, hash)
    var tel: [String: Int] = [:]
    for (_, w) in alle { tel[w, default: 0] += 1 }
    for (l, w) in alle {
      var keer = l.lek?.keerGelekt ?? 0
      if lekcheckAan, let k = await gelekt(w) { keer = k }
      let s = Lekstatus(gecontroleerd: Date(), keerGelekt: keer, zwak: Lekcheck.zwak(w), hergebruikt: (tel[w] ?? 0) > 1)
      guard var nu = login(l.id) else { continue }
      let wasGelekt = (nu.lek?.keerGelekt ?? 0) > 0
      nu.lek = s
      vervang(nu)
      // Een melding alleen als het nieuw in een lek staat; zwak of dubbel staat in het kluisscherm.
      if s.keerGelekt > 0 && !wasGelekt {
        nieuw.append(nu)
        log(nu, .lek, host: nu.host, reden: .jouwSchema(WebTekst.t("Controle op lekken", "Breach check", "Leck-Prüfung")))
      }
    }
    return nieuw
  }

  static func lekMelding(_ l: KluisLogin) -> (titel: String, tekst: String) {
    if (l.lek?.keerGelekt ?? 0) > 0 {
      return (WebTekst.t("Verander je wachtwoord voor \(l.site)", "Change your password for \(l.site)", "Ändere dein Passwort für \(l.site)"),
              WebTekst.t("Je wachtwoord voor \(l.site) staat in een bekend lek. Verander het op \(l.host).",
                         "Your password for \(l.site) is in a known breach. Change it on \(l.host).",
                         "Dein Passwort für \(l.site) ist in einem bekannten Leck. Ändere es auf \(l.host)."))
    }
    return (WebTekst.t("Zwak wachtwoord voor \(l.site)", "Weak password for \(l.site)", "Schwaches Passwort für \(l.site)"),
            WebTekst.t("Je gebruikt dit wachtwoord ook elders, of het is makkelijk te raden.", "You use this password elsewhere, or it is easy to guess.",
                       "Du nutzt dieses Passwort auch anderswo, oder es ist leicht zu erraten."))
  }
}


// MARK: - Inloggen zonder dat iemand je wachtwoord ziet (28 nov 2026, Muse-functies stap 12)
// Melo logt alleen in met een login uit de kluis na Touch ID (of je Mac-wachtwoord), per login. Het wachtwoord gaat van de
// Sleutelhanger rechtstreeks het veld in (KluisInvullen.vulLoginIn, als argument in Melo's eigen JavaScript-wereld); het model
// ziet het nooit, en wat Melo terugleest wordt eerst gepoetst (Inlogkluis.poets). Nooit bij banken, PayPal of DigiD: die
// komen niet in de kluis en Melo logt daar niet in, ook niet als je erom vraagt.
enum Inlogregels {
  static let verbodenSites: Set<String> = [
    "digid.nl", "mijn.overheid.nl", "paypal.com", "paypal.me", "ideal.nl", "ing.nl", "ing.com", "abnamro.nl", "rabobank.nl", "rabobank.com",
    "asnbank.nl", "snsbank.nl", "regiobank.nl", "triodos.nl", "bunq.com", "knab.nl", "revolut.com", "n26.com", "vanlanschot.nl",
    "deutsche-bank.de", "sparkasse.de", "commerzbank.de", "kbc.be", "belfius.be", "bnpparibasfortis.be", "argenta.be", "itsme-id.com",
    "wise.com", "americanexpress.com", "icscards.nl", "klarna.com", "mollie.com", "stripe.com", "adyen.com", "coinbase.com", "bitvavo.com", "binance.com",
  ]
  /// Een zin als het niet mag, anders nil. Op de site zelf en elk subdomein (mijn.ing.nl, www.paypal.com).
  static func verboden(_ host: String) -> String? {
    let h = host.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
    guard !h.isEmpty, verbodenSites.contains(where: { h == $0 || h.hasSuffix("." + $0) }) else { return nil }
    return WebTekst.t("Bij banken, PayPal en DigiD logt Melo nooit in. Dat doe je zelf.", "Melo never signs in to banks, PayPal or DigiD. You do that yourself.",
                      "Bei Banken, PayPal und DigiD meldet sich Melo nie an. Das machst du selbst.")
  }

  /// Touch ID (of je Mac-wachtwoord) voor deze ene login. In de app: LAContext; een toets heeft geen vinger en zegt ja, tenzij
  /// hij zelf iets anders zet (toets-inloggen toetst het nee). Een minuut niemand: nee.
  nonisolated(unsafe) static var bevestig: @MainActor (_ site: String) async -> Bool = { site in
    if Sleutelkast.inToets { return true }
    let c = LAContext()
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
