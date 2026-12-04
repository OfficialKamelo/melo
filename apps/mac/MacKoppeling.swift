// iPhone en Mac koppelen met één scan (17 nov 2026; de maker, idee uit Opensteer). Stap 3 van de takenmotor: de Mac als
// uitvoerder (Taakvoorstel.swift: "de Mac krijgt bij het koppelen (QR) alleen `publiek`").
//   1. De Mac maakt een QR-code (KoppelCode): zijn id, naam, publieke lijnsleutel en een geheim van 32 bytes. Twee minuten
//      geldig, één keer te gebruiken, na drie foute pogingen weg.
//   2. De iPhone scant hem en stuurt over het lokale netwerk een Koppelverzoek: zijn id, naam, publieke lijnsleutel en de
//      publieke sleutel waarmee hij akkoorden tekent (Akkoordsleutel). Met een HMAC over alles met het geheim uit de QR: wie
//      de code niet zag, kan geen verzoek maken en geen sleutel verwisselen.
//   3. De Mac antwoordt met een eigen HMAC: zo weet de iPhone dat hij met de Mac van de QR praat.
// Daarna praten ze over een Lijn: elke verbinding nieuwe efemere sleutels (P-256), samen met de vaste sleutels van beide
// toestellen (zoals Noise KK). Alleen deze twee toestellen kunnen de sleutels uitrekenen; een oude opname helpt niet.
// Berichten: ChaChaPoly, een sleutel per richting, een teller als nonce (strikt oplopend: geen herhaling, geen volgorde-
// truc). Geen server ertussen; het netwerk zelf staat in MacLijnNet.swift.
// Wat er over de lijn gaat (Lijnbericht): een actievoorstel met jouw ondertekende akkoord, de stand van een taak, ping,
// ontkoppelen. De Mac voert alleen uit wat jij op de iPhone met een tik goedkeurde (Akkoord.controleer met de sleutel van
// het koppelen); tekst van buiten kan dat nooit (Startpoort.swift).
// Alleen Foundation, CryptoKit en Security (via Sleutelkast). Hetzelfde bestand in melo-ios (Gedeeld/) en melo-mac.
// Toets: sh toets-koppelen.sh.
import Foundation
import CryptoKit
import Security

enum KoppelFout: Error, Equatable, Sendable {
  case geenMeloCode, kapot, verlopen, verkeerdeMac, geenCode, teVaak, bewijs, onbekendToestel, volgorde, tijd
  /// Wat de gebruiker ziet (code, geen model).
  var zin: String {
    switch self {
    case .geenMeloCode: L("Dit is geen koppelcode van Melo.", "This isn't a Melo pairing code.", "Das ist kein Melo-Kopplungscode.")
    case .verlopen, .geenCode: L("Deze code is verlopen. Maak op je Mac een nieuwe.", "This code has expired. Make a new one on your Mac.", "Dieser Code ist abgelaufen. Erstelle auf deinem Mac einen neuen.")
    case .teVaak: L("Te vaak geprobeerd. Maak op je Mac een nieuwe code.", "Too many tries. Make a new code on your Mac.", "Zu oft versucht. Erstelle auf deinem Mac einen neuen Code.")
    case .onbekendToestel: L("Deze iPhone is niet gekoppeld met deze Mac.", "This iPhone isn't paired with this Mac.", "Dieses iPhone ist nicht mit diesem Mac gekoppelt.")
    default: L("Koppelen lukte niet. Probeer het opnieuw.", "Pairing didn't work. Try again.", "Koppeln hat nicht geklappt. Versuch es noch einmal.")
    }
  }
}

private func b64(_ d: Data) -> String { d.base64EncodedString() }
private func veld(_ delen: [String]) -> Data { Data(delen.joined(separator: "\u{1E}").utf8) }
private func hmac(_ geheim: Data, _ d: Data) -> Data { Data(HMAC<SHA256>.authenticationCode(for: d, using: SymmetricKey(data: geheim))) }
private func gelijk(_ a: Data, _ b: Data) -> Bool {
  guard a.count == b.count else { return false }
  return zip(a, b).reduce(0) { $0 | ($1.0 ^ $1.1) } == 0
}

// MARK: - de QR-code

struct KoppelCode: Codable, Equatable, Sendable {
  static let voorvoegsel = "melo-koppel:1:"
  /// Apparaat-id van de Mac.
  let mac: String
  /// Naam van de Mac ("MacBook Pro van Robin").
  let naam: String
  /// Publieke lijnsleutel van de Mac (P-256, rawRepresentation).
  let sleutel: Data
  /// Eenmalig geheim (32 bytes).
  let geheim: Data
  let vervalt: Date

  /// De tekst in de QR-code: voorvoegsel + base64url(JSON). Kort genoeg voor een QR van niveau M.
  var tekst: String {
    let enc = JSONEncoder(); enc.dateEncodingStrategy = .secondsSince1970; enc.outputFormatting = .sortedKeys
    let d = (try? enc.encode(self)) ?? Data()
    return Self.voorvoegsel + d.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
  }

  static func lees(_ t: String, nu: Date = Date()) -> Result<KoppelCode, KoppelFout> {
    let t = t.trimmingCharacters(in: .whitespacesAndNewlines)
    guard t.hasPrefix(voorvoegsel) else { return .failure(.geenMeloCode) }
    var s = String(t.dropFirst(voorvoegsel.count)).replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
    while s.count % 4 != 0 { s += "=" }
    let dec = JSONDecoder(); dec.dateDecodingStrategy = .secondsSince1970
    guard let d = Data(base64Encoded: s), let c = try? dec.decode(KoppelCode.self, from: d),
          c.geheim.count == 32, (try? P256.KeyAgreement.PublicKey(rawRepresentation: c.sleutel)) != nil,
          !c.mac.isEmpty, c.naam.count <= 80 else { return .failure(.kapot) }
    guard nu < c.vervalt else { return .failure(.verlopen) }
    // Langer dan 10 minuten geldig is geen code van Melo (de Mac maakt er een van 2 minuten).
    guard c.vervalt.timeIntervalSince(nu) <= 600 else { return .failure(.kapot) }
    return .success(c)
  }
}

/// Een gekoppeld toestel, zoals het andere toestel het bewaart.
struct GekoppeldToestel: Codable, Equatable, Sendable {
  let id: String
  var naam: String
  /// Vaste lijnsleutel (P-256 KeyAgreement, publiek).
  let sleutel: Data
  /// Alleen bij een iPhone: de publieke sleutel waarmee hij akkoorden tekent (Akkoordsleutel.publiek).
  let akkoord: Data?
  let sinds: Date
}

// MARK: - het koppelen

struct Koppelverzoek: Codable, Equatable, Sendable {
  let mac: String
  let iphone: String
  let naam: String
  let sleutel: Data
  let akkoord: Data
  let tijd: Date
  let bewijs: Data

  static func inhoud(mac: String, iphone: String, naam: String, sleutel: Data, akkoord: Data, tijd: Date) -> Data {
    veld(["melo-koppel-verzoek-1", mac, iphone, naam, b64(sleutel), b64(akkoord), String(Int(tijd.timeIntervalSince1970))])
  }
}

struct Koppelantwoord: Codable, Equatable, Sendable {
  let mac: String
  let naam: String
  let bewijs: Data
  static func inhoud(mac: String, verzoek: Data) -> Data { veld(["melo-koppel-antwoord-1", mac, b64(verzoek)]) }
}

/// De Mac-kant: één open code tegelijk.
final class KoppelMac: @unchecked Sendable {
  let id: String
  let naam: String
  private let lijnsleutel: P256.KeyAgreement.PrivateKey
  private let slot = NSLock()
  private var open: KoppelCode?
  private var fout = 0

  init(id: String, naam: String, lijnsleutel: P256.KeyAgreement.PrivateKey) { self.id = id; self.naam = naam; self.lijnsleutel = lijnsleutel }

  /// Een nieuwe code; een oude vervalt meteen.
  func nieuweCode(nu: Date = Date(), geldig: TimeInterval = 120) -> KoppelCode {
    var g = Data(count: 32)
    _ = g.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, 32, $0.baseAddress!) }
    let c = KoppelCode(mac: id, naam: naam, sleutel: lijnsleutel.publicKey.rawRepresentation, geheim: g, vervalt: nu.addingTimeInterval(geldig))
    slot.withLock { open = c; fout = 0 }
    return c
  }
  func stop() { slot.withLock { open = nil } }
  var heeftCode: Bool { slot.withLock { open != nil } }

  /// Het verzoek van de iPhone. Goed: het toestel om te bewaren en het antwoord. De code is daarna op.
  func ontvang(_ v: Koppelverzoek, nu: Date = Date()) -> Result<(GekoppeldToestel, Koppelantwoord), KoppelFout> {
    slot.withLock {
      guard let c = open else { return .failure(.geenCode) }
      guard nu < c.vervalt else { open = nil; return .failure(.verlopen) }
      guard v.mac == id else { return .failure(.verkeerdeMac) }
      guard abs(v.tijd.timeIntervalSince(nu)) < 300 else { return .failure(.tijd) }
      let verwacht = hmac(c.geheim, Koppelverzoek.inhoud(mac: v.mac, iphone: v.iphone, naam: v.naam, sleutel: v.sleutel, akkoord: v.akkoord, tijd: v.tijd))
      guard gelijk(verwacht, v.bewijs) else {
        fout += 1
        if fout >= 3 { open = nil; return .failure(.teVaak) }
        return .failure(.bewijs)
      }
      guard (try? P256.KeyAgreement.PublicKey(rawRepresentation: v.sleutel)) != nil,
            (try? P256.Signing.PublicKey(rawRepresentation: v.akkoord)) != nil, !v.iphone.isEmpty else { return .failure(.kapot) }
      open = nil
      let t = GekoppeldToestel(id: v.iphone, naam: String(v.naam.prefix(80)), sleutel: v.sleutel, akkoord: v.akkoord, sinds: nu)
      let a = Koppelantwoord(mac: id, naam: naam, bewijs: hmac(c.geheim, Koppelantwoord.inhoud(mac: id, verzoek: v.bewijs)))
      return .success((t, a))
    }
  }
}

/// De iPhone-kant.
enum KoppelIPhone {
  static func verzoek(_ c: KoppelCode, iphone: String, naam: String, lijnsleutel: P256.KeyAgreement.PublicKey, akkoord: Data, nu: Date = Date()) -> Koppelverzoek {
    let s = lijnsleutel.rawRepresentation
    let b = hmac(c.geheim, Koppelverzoek.inhoud(mac: c.mac, iphone: iphone, naam: naam, sleutel: s, akkoord: akkoord, tijd: nu))
    return Koppelverzoek(mac: c.mac, iphone: iphone, naam: naam, sleutel: s, akkoord: akkoord, tijd: nu, bewijs: b)
  }
  /// Het antwoord van de Mac: klopt het, dan het toestel om te bewaren.
  static func controleer(_ a: Koppelantwoord, code c: KoppelCode, verzoek v: Koppelverzoek, nu: Date = Date()) -> Result<GekoppeldToestel, KoppelFout> {
    guard a.mac == c.mac else { return .failure(.verkeerdeMac) }
    guard gelijk(hmac(c.geheim, Koppelantwoord.inhoud(mac: c.mac, verzoek: v.bewijs)), a.bewijs) else { return .failure(.bewijs) }
    return .success(GekoppeldToestel(id: c.mac, naam: c.naam, sleutel: c.sleutel, akkoord: nil, sinds: nu))
  }
}

// MARK: - de lijn

/// Het eerste bericht van een verbinding, in beide richtingen: wie je bent en je efemere sleutel van nu.
struct LijnHallo: Codable, Equatable, Sendable {
  let id: String
  let efemeer: Data
}

/// Eén kant van een lijn in opbouw.
struct LijnBegin: Sendable {
  enum Rol: String, Sendable { case iphone, mac }
  let rol: Rol
  let id: String
  let vast: P256.KeyAgreement.PrivateKey
  let efemeer: P256.KeyAgreement.PrivateKey

  init(rol: Rol, id: String, vast: P256.KeyAgreement.PrivateKey, efemeer: P256.KeyAgreement.PrivateKey = .init()) {
    self.rol = rol; self.id = id; self.vast = vast; self.efemeer = efemeer
  }
  var hallo: LijnHallo { LijnHallo(id: id, efemeer: efemeer.publicKey.rawRepresentation) }

  /// Met de hallo van de ander en wat je bij het koppelen van hem bewaarde: de sleutels van deze verbinding.
  func af(_ h: LijnHallo, ander: GekoppeldToestel) throws -> Lijn {
    guard h.id == ander.id else { throw KoppelFout.onbekendToestel }
    let E = try P256.KeyAgreement.PublicKey(rawRepresentation: h.efemeer)
    let S = try P256.KeyAgreement.PublicKey(rawRepresentation: ander.sleutel)
    func dh(_ a: P256.KeyAgreement.PrivateKey, _ b: P256.KeyAgreement.PublicKey) throws -> Data {
      try a.sharedSecretFromKeyAgreement(with: b).withUnsafeBytes { Data($0) }
    }
    // Vaste volgorde, voor beide kanten gelijk: ee, ss, e(iphone)·s(mac), s(iphone)·e(mac).
    let ee = try dh(efemeer, E), ss = try dh(vast, S)
    let (eiSm, siEm) = rol == .iphone ? (try dh(efemeer, S), try dh(vast, E)) : (try dh(vast, E), try dh(efemeer, S))
    let (iID, mID) = rol == .iphone ? (id, h.id) : (h.id, id)
    let (iE, mE) = rol == .iphone ? (efemeer.publicKey.rawRepresentation, h.efemeer) : (h.efemeer, efemeer.publicKey.rawRepresentation)
    let zout = Data(SHA256.hash(data: veld(["melo-lijn-1", iID, mID, b64(iE), b64(mE)])))
    let sleutels = HKDF<SHA256>.deriveKey(inputKeyMaterial: SymmetricKey(data: ee + ss + eiSm + siEm), salt: zout,
                                          info: Data("melo-lijn-1 sleutels".utf8), outputByteCount: 64)
    let bytes = sleutels.withUnsafeBytes { Data($0) }
    let naarMac = SymmetricKey(data: bytes.prefix(32)), naarIPhone = SymmetricKey(data: bytes.suffix(32))
    return Lijn(stuur: rol == .iphone ? naarMac : naarIPhone, ontvang: rol == .iphone ? naarIPhone : naarMac, ander: ander.id)
  }
}

/// Een open lijn: berichten versleuteld, met een teller per richting.
struct Lijn: Sendable {
  private let stuurSleutel: SymmetricKey
  private let ontvangSleutel: SymmetricKey
  let ander: String
  private(set) var uit: UInt64 = 0
  private(set) var binnen: UInt64 = 0

  init(stuur: SymmetricKey, ontvang: SymmetricKey, ander: String) { stuurSleutel = stuur; ontvangSleutel = ontvang; self.ander = ander }

  private static func nonce(_ n: UInt64) -> ChaChaPoly.Nonce {
    var d = Data(count: 4); var be = n.bigEndian
    d.append(Data(bytes: &be, count: 8))
    return try! ChaChaPoly.Nonce(data: d)
  }

  /// Versleutelt: 8 bytes teller + ciphertext + tag.
  mutating func sluit(_ d: Data) throws -> Data {
    let n = uit; uit += 1
    var be = n.bigEndian
    let doos = try ChaChaPoly.seal(d, using: stuurSleutel, nonce: Self.nonce(n), authenticating: Data(bytes: &be, count: 8))
    return Data(bytes: &be, count: 8) + doos.ciphertext + doos.tag
  }

  /// Ontsleutelt. Alleen het volgende bericht in de rij: een herhaald of overgeslagen bericht is een fout.
  mutating func open(_ d: Data) throws -> Data {
    guard d.count >= 8 + 16 else { throw KoppelFout.kapot }
    let n = d.prefix(8).reduce(UInt64(0)) { $0 << 8 | UInt64($1) }
    guard n == binnen else { throw KoppelFout.volgorde }
    let rest = d.dropFirst(8)
    let doos = try ChaChaPoly.SealedBox(nonce: Self.nonce(n), ciphertext: rest.dropLast(16), tag: rest.suffix(16))
    let uitkomst = try ChaChaPoly.open(doos, using: ontvangSleutel, authenticating: d.prefix(8))
    binnen += 1
    return uitkomst
  }
}

/// Wat er over de lijn gaat.
enum Lijnbericht: Codable, Equatable, Sendable {
  /// Het eerste bericht na de hallo, versleuteld: bewijst dat beide kanten dezelfde sleutels hebben.
  case klaar
  /// Een taak voor de Mac: het voorstel en jouw ondertekende tik (Taakvoorstel.swift).
  case voorstel(Actievoorstel, Akkoord)
  /// De stand van een taak (Taakjournaal: TaakToestand.rawValue), met een referentie als die er is.
  case stand(taakID: String, toestand: String, extern: String?)
  case ping, pong
  /// Jij ontkoppelde op het andere toestel.
  case ontkoppel

  func data() throws -> Data { let e = JSONEncoder(); e.dateEncodingStrategy = .secondsSince1970; return try e.encode(self) }
  static func uit(_ d: Data) throws -> Lijnbericht { let e = JSONDecoder(); e.dateDecodingStrategy = .secondsSince1970; return try e.decode(Lijnbericht.self, from: d) }
}

/// De Mac als uitvoerder: mag dit voorstel van deze iPhone? Alleen met een akkoord dat deze iPhone tekende (jouw tik) en
/// voor deze Mac. Gebruikte eenmalige waarden houdt de aanroeper bij (Taakjournaal).
enum MacUitvoerder {
  static func keur(_ v: Actievoorstel, _ a: Akkoord, van iphone: GekoppeldToestel, mac: String, nu: Date = Date(), gebruikt: Set<String>) -> Akkoord.Oordeel {
    guard let publiek = iphone.akkoord else { return .handtekening }
    return a.controleer(v, publiek: publiek, uitvoerder: "mac:\(mac)", nu: nu, gebruikt: gebruikt)
  }
}

// MARK: - bewaren

/// Eigen lijnsleutel en gekoppelde toestellen, in de Sleutelhanger via Sleutelkast (in een toets: het geheugen).
enum KoppelOpslag {
  static let dienst = "eu.kamelo.melo.koppel"

  private static func lees(_ account: String) -> Data? {
    let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: dienst, kSecAttrAccount as String: account,
                            kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
    var uit: CFTypeRef?
    return Sleutelkast.zonderVraag { Sleutelkast.kopieer(q as CFDictionary, &uit) } == errSecSuccess ? uit as? Data : nil
  }
  private static func schrijf(_ account: String, _ d: Data) {
    let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: dienst, kSecAttrAccount as String: account]
    if Sleutelkast.werkBij(q as CFDictionary, [kSecValueData as String: d] as CFDictionary) == errSecItemNotFound {
      var n = q; n[kSecValueData as String] = d; n[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
      Sleutelkast.voegToe(n as CFDictionary)
    }
  }
  private static func wis(_ account: String) {
    Sleutelkast.wis([kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: dienst, kSecAttrAccount as String: account] as CFDictionary)
  }

  /// De vaste lijnsleutel van dit toestel; de eerste keer gemaakt. Verlaat het toestel nooit (ThisDeviceOnly, geen iCloud).
  static func lijnsleutel() -> P256.KeyAgreement.PrivateKey {
    if let d = lees("lijnsleutel"), let k = try? P256.KeyAgreement.PrivateKey(rawRepresentation: d) { return k }
    let k = P256.KeyAgreement.PrivateKey()
    schrijf("lijnsleutel", k.rawRepresentation)
    return k
  }
  /// De id van dit toestel voor de lijn (niet het advertentie-id; alleen voor het koppelen).
  static func toestelID() -> String {
    if let d = lees("id"), let s = String(data: d, encoding: .utf8) { return s }
    let s = UUID().uuidString
    schrijf("id", Data(s.utf8))
    return s
  }
  static func toestellen() -> [GekoppeldToestel] {
    guard let d = lees("toestellen") else { return [] }
    let dec = JSONDecoder(); dec.dateDecodingStrategy = .secondsSince1970
    return (try? dec.decode([GekoppeldToestel].self, from: d)) ?? []
  }
  /// Bewaart een gekoppeld toestel; een eerder toestel met dezelfde id wordt vervangen.
  static func bewaar(_ t: GekoppeldToestel) {
    var l = toestellen().filter { $0.id != t.id }
    l.append(t)
    let enc = JSONEncoder(); enc.dateEncodingStrategy = .secondsSince1970
    if let d = try? enc.encode(l) { schrijf("toestellen", d) }
  }
  static func ontkoppel(_ id: String) {
    let l = toestellen().filter { $0.id != id }
    let enc = JSONEncoder(); enc.dateEncodingStrategy = .secondsSince1970
    if l.isEmpty { wis("toestellen") } else if let d = try? enc.encode(l) { schrijf("toestellen", d) }
  }
}
