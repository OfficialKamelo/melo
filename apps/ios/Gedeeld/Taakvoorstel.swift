// Eén onveranderlijk actievoorstel (17 nov 2026, ontwerp de maker "takenmotor van begin tot eind"). De goedkeuringskaart en de
// uitvoerder gebruiken precies hetzelfde voorstel: de kaart wordt uit `velden` gebouwd (Swift, nooit uit modeltekst), en de
// uitvoerder voert alleen uit wat in dit voorstel staat. Het model kan geen toestemming geven of vragen: het kan hooguit
// "maak_voorstel" kiezen, en de app maakt dan dit voorstel uit gecontroleerde velden (17 nov: "een webpagina kan zo'n
// label nabootsen").
//   - afdruk: SHA-256 over de vaste volgorde van alle velden, taak-ID, versie, uitvoerder, vervaltijd en eenmalige waarde.
//     Een ander tijdslot, bedrag of ontvanger is een andere afdruk, dus een nieuwe kaart.
//   - Akkoord: jouw tik, ondertekend met een apparaatsleutel (P-256). Op de iPhone een Secure Enclave-sleutel achter Face ID
//     (Akkoordsleutel.secureEnclave); in de toetsen een sleutel in het geheugen. De uitvoerder (iPhone of Mac) controleert de
//     handtekening, de vervaltijd en dat de eenmalige waarde nog niet gebruikt is.
// Alleen Foundation en CryptoKit: hetzelfde bestand in melo-ios (Gedeeld/) en melo-mac. Toets: sh toets-tafel.sh.
import Foundation
import CryptoKit
#if canImport(LocalAuthentication)
import LocalAuthentication
#endif

struct Actievoorstel: Codable, Equatable, Sendable {
  enum Soort: String, Codable, Sendable { case tafel, mail, bericht, agenda, mandje }
  let taakID: String
  let soort: Soort
  /// Elke nieuwe kaart voor dezelfde taak krijgt een hogere versie (een veranderd tijdslot: versie 2).
  let versie: Int
  /// Wie mag uitvoeren: "iphone" of "mac:<apparaat-id>".
  let uitvoerder: String
  /// Precies wat de kaart toont en de uitvoerder doet, als tekst ("restaurant", "datum", "tijd", "personen", …).
  let velden: [String: String]
  let gemaakt: Date
  let vervalt: Date
  let nonce: String
  /// De knop op de kaart, uit de velden ("Reserveer voor 2 personen").
  let knop: String

  init(taakID: String, soort: Soort, versie: Int, uitvoerder: String, velden: [String: String], knop: String,
       gemaakt: Date, geldig: TimeInterval = 600, nonce: String = UUID().uuidString) {
    self.taakID = taakID; self.soort = soort; self.versie = versie; self.uitvoerder = uitvoerder; self.velden = velden
    self.knop = knop; self.gemaakt = gemaakt; self.vervalt = gemaakt.addingTimeInterval(geldig); self.nonce = nonce
  }

  /// De vaste tekst waar de afdruk en de handtekening over gaan. Velden op sleutel gesorteerd, elk als sleutel=waarde.
  var kanoniek: Data {
    let v = velden.keys.sorted().map { "\($0)=\(velden[$0]!)" }.joined(separator: "\u{1F}")
    let s = ["melo-voorstel-1", taakID, soort.rawValue, String(versie), uitvoerder, String(Int(vervalt.timeIntervalSince1970)), nonce, knop, v]
      .joined(separator: "\u{1E}")
    return Data(s.utf8)
  }
  var afdruk: String { SHA256.hash(data: kanoniek).map { String(format: "%02x", $0) }.joined() }

  /// Dezelfde handeling, los van taak-ID, tijd en eenmalige waarde: zo vergelijkt de toets of chat en Opdrachten hetzelfde
  /// voorstel maken.
  var inhoud: [String: String] { velden.merging(["soort": soort.rawValue, "knop": knop]) { a, _ in a } }

  /// Voor de Poort (Gedeeld/Poort.swift): de kaart geeft een tik voor precies deze afdruk.
  func handeling(dienst: String, aan: [String] = []) -> Handeling {
    Handeling(soort: .versturen, dienst: dienst, doelen: [taakID], aan: aan, actie: soort.rawValue, account: uitvoerder, inhoud: afdruk,
              uitgaand: velden.keys.sorted().map { velden[$0]! }.joined(separator: "\n"))
  }
}

/// Jouw tik op de kaart, ondertekend.
struct Akkoord: Codable, Equatable, Sendable {
  let afdruk: String
  let taakID: String
  let uitvoerder: String
  let vervalt: Date
  let nonce: String
  let handtekening: Data

  static func bericht(afdruk: String, taakID: String, uitvoerder: String, vervalt: Date, nonce: String) -> Data {
    Data(["melo-akkoord-1", afdruk, taakID, uitvoerder, String(Int(vervalt.timeIntervalSince1970)), nonce].joined(separator: "\u{1E}").utf8)
  }
  var bericht: Data { Self.bericht(afdruk: afdruk, taakID: taakID, uitvoerder: uitvoerder, vervalt: vervalt, nonce: nonce) }

  enum Oordeel: Equatable, Sendable { case goed, anderVoorstel, verlopen, alGebruikt, handtekening, andereUitvoerder }

  /// Controle door de uitvoerder: dit akkoord hoort bij precies dit voorstel, is nog geldig, voor deze uitvoerder, en de
  /// handtekening klopt met de publieke sleutel van het gekoppelde toestel.
  func controleer(_ v: Actievoorstel, publiek: Data, uitvoerder ik: String, nu: Date, gebruikt: Set<String>) -> Oordeel {
    guard afdruk == v.afdruk, taakID == v.taakID, nonce == v.nonce, vervalt == v.vervalt else { return .anderVoorstel }
    guard uitvoerder == v.uitvoerder, uitvoerder == ik else { return .andereUitvoerder }
    guard nu < vervalt else { return .verlopen }
    guard !gebruikt.contains(nonce) else { return .alGebruikt }
    guard let k = try? P256.Signing.PublicKey(rawRepresentation: publiek),
          let s = try? P256.Signing.ECDSASignature(rawRepresentation: handtekening), k.isValidSignature(s, for: bericht) else { return .handtekening }
    return .goed
  }
}

/// De apparaatsleutel die een akkoord ondertekent.
protocol Akkoordsleutel: Sendable {
  var publiek: Data { get }
  func onderteken(_ d: Data) throws -> Data
}

extension Akkoordsleutel {
  /// Alleen aanroepen vanuit de knop van de kaart, op jouw tik (net als Poort.naTik).
  func akkoord(op v: Actievoorstel) throws -> Akkoord {
    let b = Akkoord.bericht(afdruk: v.afdruk, taakID: v.taakID, uitvoerder: v.uitvoerder, vervalt: v.vervalt, nonce: v.nonce)
    return Akkoord(afdruk: v.afdruk, taakID: v.taakID, uitvoerder: v.uitvoerder, vervalt: v.vervalt, nonce: v.nonce, handtekening: try onderteken(b))
  }
}

/// Een sleutel in het geheugen: toetsen, en de iPhone die zelf uitvoert (de tik en de uitvoering in dezelfde app).
struct GeheugenSleutel: Akkoordsleutel {
  let sleutel = P256.Signing.PrivateKey()
  var publiek: Data { sleutel.publicKey.rawRepresentation }
  func onderteken(_ d: Data) throws -> Data { try sleutel.signature(for: d).rawRepresentation }
}

#if canImport(LocalAuthentication) && !os(watchOS)
/// Voor een Mac als uitvoerder: een Secure Enclave-sleutel die alleen na Face ID of Touch ID tekent. De sleutel verlaat het
/// toestel nooit; de Mac krijgt bij het koppelen (QR) alleen `publiek`. `bewaard`: dataRepresentation uit de Sleutelhanger.
/// Nog niet in gebruik in de app (de Mac-koppeling is stap 3); toetsen gebruiken GeheugenSleutel.
struct SecureEnclaveSleutel: Akkoordsleutel, @unchecked Sendable {
  let sleutel: SecureEnclave.P256.Signing.PrivateKey
  init(bewaard: Data? = nil) throws {
    var fout: Unmanaged<CFError>?
    guard let toegang = SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleWhenUnlockedThisDeviceOnly, [.privateKeyUsage, .biometryCurrentSet], &fout) else {
      throw fout!.takeRetainedValue() as Error
    }
    sleutel = try bewaard.map { try SecureEnclave.P256.Signing.PrivateKey(dataRepresentation: $0, authenticationContext: LAContext()) }
      ?? SecureEnclave.P256.Signing.PrivateKey(accessControl: toegang)
  }
  var publiek: Data { sleutel.publicKey.rawRepresentation }
  func onderteken(_ d: Data) throws -> Data { try sleutel.signature(for: d).rawRepresentation }
}
#endif
