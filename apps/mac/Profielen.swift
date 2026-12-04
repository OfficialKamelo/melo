// Profielen op een gedeelde Mac (28 nov 2026: "gezin net zoals netflix", "dit is top"): Melo opent met "Wie ben jij?",
// en elk profiel opent met Touch ID of een eigen code. Op je eigen Mac (één profiel) verandert er niets.
// Per profiel een eigen map (Kluis.map: Over jou, gesprekken, bijlagen, taken, Mijn mappen) en een eigen Pro-bewijs en denkplek.
// Het eerste profiel ("hoofd") is wat er al was: geen verhuizing, niets kwijt.
// Wisselen = Melo opnieuw starten (alles wat geladen is hoort bij één profiel). Na ontgrendelen staat er 30 seconden een kaartje
// klaar; de nieuwe start pakt het op en gooit het weg. Zonder kaartje opent Melo dicht, met een lege map, tot je kiest.
// Dit bestand kent geen SwiftUI of LocalAuthentication, zodat het te toetsen is (toets-profielen.sh).
import Foundation
import CryptoKit

struct MeloProfiel: Codable, Equatable, Identifiable, Sendable {
  enum Slot: String, Codable, Sendable { case touchID, code }
  var id: String
  var naam: String
  var slot: Slot
  /// Bij een code: SHA-256 over zout + code, 20.000 keer. Nooit de code zelf.
  var codeHash: String?
  var zout: String?

  static let hoofdID = "hoofd"
}

enum Profielen {
  static let lijstSleutel = "profielen", actiefSleutel = "profiel.actief", kaartSleutel = "profiel.open"
  /// Wat per profiel apart staat in UserDefaults: het abonnement en waar Melo denkt. Het Pro-bewijs staat per profiel in de
  /// sleutelhanger (Zoekbewijs.swift, 29 nov).
  static let perProfiel = ["kluisNiveau", "kluisRol", "denkplek", "denkplek.model", "denkplek.server"]
  static let kaartGeldig: TimeInterval = 30

  nonisolated(unsafe) static var d: UserDefaults = .standard
  /// De gewone map van Melo (die van het hoofdprofiel).
  nonisolated(unsafe) static var basis: URL = Kluis.map
  /// Het profiel dat nu open is, of nil als Melo dicht staat ("Wie ben jij?").
  nonisolated(unsafe) private(set) static var huidig: String? = MeloProfiel.hoofdID
  /// Moet Melo eerst vragen wie je bent?
  static var moetKiezen: Bool { huidig == nil }

  static var lijst: [MeloProfiel] {
    get { (d.data(forKey: lijstSleutel)).flatMap { try? JSONDecoder().decode([MeloProfiel].self, from: $0) } ?? [] }
    set { d.set(try? JSONEncoder().encode(newValue), forKey: lijstSleutel) }
  }
  static var aan: Bool { lijst.count > 1 }

  static func map(_ id: String) -> URL {
    id == MeloProfiel.hoofdID ? basis : basis.appendingPathComponent("Profielen", isDirectory: true).appendingPathComponent(id, isDirectory: true)
  }
  static var dichtMap: URL { basis.appendingPathComponent("Profielen", isDirectory: true).appendingPathComponent("_dicht", isDirectory: true) }

  /// Bij de start, vóór Melo() iets leest (MeloApp.init).
  static func start(nu: Date = Date()) {
    // Eén persoon: niets aanraken (geen kopie, niets wissen). Zo blijft je Pro-bewijs gewoon staan.
    guard aan else { huidig = MeloProfiel.hoofdID; Kluis.map = basis; d.removeObject(forKey: actiefSleutel); return }
    bewaarActief()
    let kaart = d.dictionary(forKey: kaartSleutel)
    d.removeObject(forKey: kaartSleutel)
    if let id = kaart?["id"] as? String, let tot = kaart?["tot"] as? Double, tot > nu.timeIntervalSince1970,
       tot - nu.timeIntervalSince1970 <= kaartGeldig, lijst.contains(where: { $0.id == id }) {
      open(id)
    } else {
      dicht()
    }
  }

  /// Na Touch ID of de juiste code: het kaartje voor de volgende start.
  static func zetKaart(_ id: String, nu: Date = Date()) {
    d.set(["id": id, "tot": nu.timeIntervalSince1970 + kaartGeldig], forKey: kaartSleutel)
  }

  private static func open(_ id: String) {
    huidig = id
    Kluis.map = map(id)
    try? FileManager.default.createDirectory(at: Kluis.map, withIntermediateDirectories: true)
    for k in perProfiel {
      if let v = d.object(forKey: "profiel.\(id).\(k)") { d.set(v, forKey: k) } else { d.removeObject(forKey: k) }
    }
    d.set(id, forKey: actiefSleutel)
  }

  private static func dicht() {
    huidig = nil
    Kluis.map = dichtMap
    try? FileManager.default.createDirectory(at: dichtMap, withIntermediateDirectories: true)
    for k in perProfiel { d.removeObject(forKey: k) }
    d.removeObject(forKey: actiefSleutel)
  }

  /// Wat het vorige profiel in UserDefaults had, terug in zijn eigen vakje.
  private static func bewaarActief() {
    guard let vorig = d.string(forKey: actiefSleutel) else { return }
    for k in perProfiel {
      if let v = d.object(forKey: k) { d.set(v, forKey: "profiel.\(vorig).\(k)") } else { d.removeObject(forKey: "profiel.\(vorig).\(k)") }
    }
  }

  /// Voor de eerste keer dat er een tweede profiel bijkomt: het hoofdprofiel (wat er al was) krijgt ook een naam en slot.
  static func voegToe(naam: String, slot: MeloProfiel.Slot, code: String?, hoofdNaam: String, hoofdSlot: MeloProfiel.Slot, hoofdCode: String?) -> MeloProfiel? {
    let n = naam.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !n.isEmpty, slot == .touchID || codeKlopt(code) else { return nil }
    var l = lijst
    if l.isEmpty {
      guard hoofdSlot == .touchID || codeKlopt(hoofdCode) else { return nil }
      // Wat er nu staat (jouw Pro-bewijs, je denkplek) hoort bij jou: in je eigen vakje, vóór iemand anders erbij komt.
      for k in perProfiel { if let v = d.object(forKey: k) { d.set(v, forKey: "profiel.\(MeloProfiel.hoofdID).\(k)") } }
      d.set(MeloProfiel.hoofdID, forKey: actiefSleutel)
      l.append(maak(id: MeloProfiel.hoofdID, naam: hoofdNaam.isEmpty ? "1" : hoofdNaam, slot: hoofdSlot, code: hoofdCode))
    }
    let p = maak(id: UUID().uuidString.lowercased(), naam: n, slot: slot, code: code)
    l.append(p)
    lijst = l
    return p
  }

  /// Weg uit de lijst. Het hoofdprofiel kan niet weg; de map van het profiel wordt gewist.
  static func verwijder(_ id: String) {
    guard id != MeloProfiel.hoofdID else { return }
    lijst = lijst.filter { $0.id != id }
    try? FileManager.default.removeItem(at: map(id))
    for k in perProfiel { d.removeObject(forKey: "profiel.\(id).\(k)") }
    if lijst.count == 1 { lijst = [] }   // weer één persoon: geen "Wie ben jij?" meer
  }

  static func codeKlopt(_ c: String?) -> Bool { guard let c else { return false }; return (4...8).contains(c.count) && c.allSatisfy(\.isNumber) }

  static func maak(id: String, naam: String, slot: MeloProfiel.Slot, code: String?) -> MeloProfiel {
    guard slot == .code, let code else { return MeloProfiel(id: id, naam: naam, slot: .touchID) }
    let zout = (0..<16).map { _ in String(format: "%02x", UInt8.random(in: 0...255)) }.joined()
    return MeloProfiel(id: id, naam: naam, slot: .code, codeHash: hash(code, zout), zout: zout)
  }

  static func controleer(_ p: MeloProfiel, code: String) -> Bool {
    guard p.slot == .code, let h = p.codeHash, let z = p.zout else { return false }
    return hash(code, z) == h
  }

  static func hash(_ code: String, _ zout: String) -> String {
    var data = Data((zout + code).utf8)
    for _ in 0..<20_000 { data = Data(SHA256.hash(data: data)) }
    return data.map { String(format: "%02x", $0) }.joined()
  }
}
