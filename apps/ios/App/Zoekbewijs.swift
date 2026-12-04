// Het zoekbewijs van Melo Pro (wa.kamelo.eu) in de sleutelhanger, niet meer in UserDefaults (29 nov, pen test: een token in een
// plist kan elk proces van deze gebruiker lezen en komt mee in back-ups). Per profiel een eigen plek. Het oude bewijs in
// UserDefaults verhuist één keer en is daarna weg. Zelfde bestand op de iPhone (App/) en de Mac.
import Foundation
import Security
import CryptoKit

enum Zoekbewijs {
  /// Waar het bewijs staat: de sleutelhanger, of in de toetsen een woordenboek.
  final class Opslag: @unchecked Sendable {
    var lees: (String) -> String?
    var schrijf: (String, String?) -> Void
    init(lees: @escaping (String) -> String?, schrijf: @escaping (String, String?) -> Void) { self.lees = lees; self.schrijf = schrijf }
  }
  static let dienst = "eu.kamelo.melo.zoekbewijs"
  nonisolated(unsafe) static var opslag = Opslag(lees: sleutelhangerLees, schrijf: sleutelhangerSchrijf)
  /// Het profiel dat nu open is (Mac: Profielen.huidig). Nil: Melo staat dicht, dan is er geen bewijs.
  nonisolated(unsafe) static var profiel: () -> String? = { "hoofd" }
  nonisolated(unsafe) static var d: UserDefaults = .standard
  static let oudeSleutel = "zoekbewijs"

  static var waarde: String? {
    get { profiel().flatMap { opslag.lees($0) } }
    set { if let p = profiel() { opslag.schrijf(p, newValue?.isEmpty == true ? nil : newValue) } }
  }
  static var heeft: Bool { waarde != nil }

  /// Bij de start: het oude bewijs uit UserDefaults (en per profiel "profiel.<id>.zoekbewijs") naar de sleutelhanger, en weg.
  /// oudVan: van wie het losse oude bewijs was (op de Mac het profiel dat het laatst open was).
  static func verhuis(oudVan: String? = nil, profielen: [String] = []) {
    if let oud = d.string(forKey: oudeSleutel) {
      if let p = oudVan ?? profiel(), opslag.lees(p) == nil { opslag.schrijf(p, oud) }
      d.removeObject(forKey: oudeSleutel)
    }
    for id in profielen {
      let k = "profiel.\(id).\(oudeSleutel)"
      if let oud = d.string(forKey: k) { if opslag.lees(id) == nil { opslag.schrijf(id, oud) }; d.removeObject(forKey: k) }
    }
  }

  /// Kwam het huidige bewijs van WhatsApp (wa.kamelo.eu /post)? Dan mag WhatsApp het ook weer wissen; een bewijs van de
  /// TestFlight-proef, de relay of de test-Pro niet (review 2 dec: elke WhatsApp-ronde zonder bewijs wiste de proef).
  /// We onthouden alleen een vingerafdruk (SHA-256) van het WhatsApp-bewijs, nooit het bewijs zelf: zo weten we ook of het
  /// daarna door een ander bewijs vervangen is.
  private static func vanWhatsAppSleutel(_ p: String) -> String { "zoekbewijsVanWhatsApp.\(p)" }
  private static func vingerafdruk(_ b: String) -> String { SHA256.hash(data: Data(b.utf8)).map { String(format: "%02x", $0) }.joined() }
  static func zetVanWhatsApp(_ b: String?) {
    guard let p = profiel() else { return }
    if let b, !b.isEmpty {
      waarde = b
      d.set(vingerafdruk(b), forKey: vanWhatsAppSleutel(p))
    } else { wisVanWhatsApp() }
  }
  static func wisVanWhatsApp() {
    guard let p = profiel(), let v = d.string(forKey: vanWhatsAppSleutel(p)) else { return }
    if let nu = waarde, vingerafdruk(nu) == v { waarde = nil }
    d.removeObject(forKey: vanWhatsAppSleutel(p))
  }
  /// Een bewijs van elders (TestFlight, de test-Pro).
  static func zetVanElders(_ b: String?) { waarde = b }

  /// Waarom de TestFlight-proef geen bewijs gaf ("vol" of "proef-voorbij"), per profiel; nil als er geen reden is.
  private static func redenSleutel(_ p: String) -> String { "testflightReden.\(p)" }
  static var proefReden: String? { profiel().flatMap { d.string(forKey: redenSleutel($0)) } }
  static func bewaarProefReden(_ r: String?) {
    guard let p = profiel() else { return }
    if let r, !r.isEmpty { d.set(r, forKey: redenSleutel(p)) } else { d.removeObject(forKey: redenSleutel(p)) }
  }

  /// De test-Pro van de testfase (29 nov: "doe dit maar voor nu en we zetten het uit als we uit de testfase zijn"):
  /// test-pro.mjs legt het bewijs één keer neer in Application Support/testpro.eenmalig; de app zet het in de sleutelhanger en
  /// wist het bestand meteen. Alleen in een testbouw (Debug of de bouw voor Robin's eigen toestellen), nooit in de uitgave.
  static func leesTestPro() {
#if DEBUG || MELO_ALTIJD_KLUIS
    guard let map = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: false) else { return }
    let f = map.appendingPathComponent("testpro.eenmalig")
    guard let d = try? Data(contentsOf: f) else { return }
    try? FileManager.default.removeItem(at: f)
    let b = String(decoding: d, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    if b.range(of: "^[0-9a-f]{48}$", options: .regularExpression) != nil { zetVanElders(b) }
#endif
  }

  private static func vraag(_ account: String) -> [String: Any] {
    var q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: dienst, kSecAttrAccount as String: account]
#if os(macOS)
    // 2 dec (popup "Melo wil gebruikmaken van de vertrouwelijke informatie in eu.kamelo.melo.zoekbewijs"): de oude
    // sleutelhanger van de Mac koppelt een item aan de handtekening van de bouw, dus elke nieuwe bouw vroeg om je wachtwoord.
    // De data protection keychain hangt aan het team (zoals DenkplekSleutels en Connectors): geen vraag meer. Het oude item
    // lezen we bewust niet (dat zou de vraag weer geven); KluisToegang haalt bij de start een vers bewijs.
    q[kSecUseDataProtectionKeychain as String] = true
#endif
    return q
  }
  private static func sleutelhangerLees(_ account: String) -> String? {
    var q = vraag(account); q[kSecReturnData as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitOne
    var uit: AnyObject?
    guard SecItemCopyMatching(q as CFDictionary, &uit) == errSecSuccess, let data = uit as? Data else { return nil }
    return String(data: data, encoding: .utf8)
  }
  private static func sleutelhangerSchrijf(_ account: String, _ waarde: String?) {
    SecItemDelete(vraag(account) as CFDictionary)
    guard let waarde else { return }
    var q = vraag(account)
    q[kSecValueData as String] = Data(waarde.utf8)
    q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    SecItemAdd(q as CFDictionary, nil)
  }
}

// De TestFlight-proef (30 nov) staat sinds 2 dec in KluisToegang.swift, samen met het abonnement (Zoekbewijs.haalTestFlight).
