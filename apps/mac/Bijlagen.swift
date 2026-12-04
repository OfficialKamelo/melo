// Bestanden bij een bewaard gesprek (8 nov 2026, af-mac; zoals ronde 1 B op de iPhone, melo-ios ronde1-herstel).
// Een bestand dat Melo maakte (Bestanden.swift) staat eerst in de tijdelijke map. Bij het bewaren van het gesprek gaat er een
// versleutelde kopie naar de map van Melo: Application Support/Melo/bijlagen/<gesprek>/<bericht>/<naam>.kamelo, met dezelfde
// sleutel als de gesprekken (Kluis, AES-GCM) en alleen voor jou te openen (600, map 700). Bij heropenen pakt Melo hem uit in
// de tijdelijke map, zodat de kaart met Bekijk en Bewaar als terug is. Staat de kopie er niet meer, dan zegt de kaart dat.
// Gesprek wissen en Vergeet alles halen de map mee weg.
import Foundation
import CryptoKit

/// Wat er van een bestand bij een bericht bewaard wordt (in gesprekken.kamelo); het bestand zelf staat in bijlagen/.
struct BewaardBestand: Codable, Equatable {
  var naam: String
  var soort: String
  var aantal: Int
}

/// Eén ding dat Melo in Agenda of Herinneringen zette, zoals het toen was: de klaar-kaart als momentopname.
/// Na heropenen staat er "In Agenda gezet op 8 nov, 12:48". Melo kijkt niet opnieuw in je agenda en voert niets opnieuw uit.
struct BewaardKlaar: Codable, Equatable {
  var soort: String
  var titel: String
  var dag: Date?
  var begin: Date?
  var minuten: Int
  var plek: String
  var gezetOp: Date
}

enum Bijlagen {
  static var map: URL { Kluis.map.appendingPathComponent("bijlagen", isDirectory: true) }
  static func map(gesprek: UUID) -> URL { map.appendingPathComponent(gesprek.uuidString, isDirectory: true) }

  /// Versleuteld bewaren. Staat er al een kopie met deze naam, dan niet opnieuw (bewaren gebeurt na elk bericht).
  @discardableResult
  static func bewaar(_ g: Bestanden.Gemaakt, gesprek: UUID, bericht: UUID, sleutel: SymmetricKey? = nil) -> BewaardBestand? {
    let b = BewaardBestand(naam: g.url.lastPathComponent, soort: g.soort.rawValue, aantal: g.aantal)
    let doel = plek(b, gesprek: gesprek, bericht: bericht)
    if FileManager.default.fileExists(atPath: doel.path) { return b }
    guard let data = try? Data(contentsOf: g.url), let k = sleutel ?? Kluis.sleutel(),
          let doos = try? AES.GCM.seal(data, using: k).combined else { return nil }
    let fm = FileManager.default
    for m in [map, map(gesprek: gesprek), doel.deletingLastPathComponent()] {
      try? fm.createDirectory(at: m, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    }
    do { try doos.write(to: doel, options: .atomic) } catch { return nil }
    try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: doel.path)
    return b
  }

  /// Uitpakken in de tijdelijke map (Bestanden.map/<bericht>/<naam>). Nil: de kopie is weg of opent niet.
  static func open(_ b: BewaardBestand, gesprek: UUID, bericht: UUID, sleutel: SymmetricKey? = nil) -> Bestanden.Gemaakt? {
    guard let soort = Bestanden.Soort(rawValue: b.soort) else { return nil }
    let tmp = Bestanden.map.appendingPathComponent(bericht.uuidString, isDirectory: true).appendingPathComponent(b.naam)
    if FileManager.default.fileExists(atPath: tmp.path) { return Bestanden.Gemaakt(url: tmp, soort: soort, aantal: b.aantal) }
    guard let d = try? Data(contentsOf: plek(b, gesprek: gesprek, bericht: bericht)), let k = sleutel ?? Kluis.sleutel(),
          let doos = try? AES.GCM.SealedBox(combined: d), let data = try? AES.GCM.open(doos, using: k) else { return nil }
    try? FileManager.default.createDirectory(at: tmp.deletingLastPathComponent(), withIntermediateDirectories: true)
    guard (try? data.write(to: tmp, options: .atomic)) != nil else { return nil }
    return Bestanden.Gemaakt(url: tmp, soort: soort, aantal: b.aantal)
  }

  /// Kopieën van berichten die niet meer in het gesprek staan, gaan weg.
  static func ruimOp(gesprek: UUID, houd berichten: Set<UUID>) {
    let fm = FileManager.default
    for u in (try? fm.contentsOfDirectory(at: map(gesprek: gesprek), includingPropertiesForKeys: nil)) ?? [] {
      if let id = UUID(uuidString: u.lastPathComponent), !berichten.contains(id) { try? fm.removeItem(at: u) }
    }
  }
  /// Na het bewaren: mappen van gesprekken die er niet meer zijn weg, en per gesprek de berichten zonder bestand.
  static func ruimOp(gesprekken: [BewaardGesprek]) {
    let ids = Set(gesprekken.map(\.id))
    for u in (try? FileManager.default.contentsOfDirectory(at: map, includingPropertiesForKeys: nil)) ?? [] {
      if let id = UUID(uuidString: u.lastPathComponent), !ids.contains(id) { try? FileManager.default.removeItem(at: u) }
    }
    for g in gesprekken { ruimOp(gesprek: g.id, houd: Set(g.berichten.compactMap { $0.bestand == nil ? nil : $0.id })) }
  }
  static func wis(gesprek: UUID) { try? FileManager.default.removeItem(at: map(gesprek: gesprek)) }
  static func wisAlles() { try? FileManager.default.removeItem(at: map) }

  /// De naam komt uit het bestand dat Melo maakte; toch nooit een pad erin.
  static func plek(_ b: BewaardBestand, gesprek: UUID, bericht: UUID) -> URL {
    let veilig = b.naam.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: "..", with: ".")
    return map(gesprek: gesprek).appendingPathComponent(bericht.uuidString, isDirectory: true).appendingPathComponent(veilig + ".kamelo")
  }
}

extension BewaardKlaar {
  init(_ v: Vorm, op: Date) {
    self.init(soort: v.soort.rawValue, titel: v.titel, dag: v.dag, begin: v.begin, minuten: v.minuten, plek: v.plek, gezetOp: op)
  }
  var vorm: Vorm? {
    guard let s = VormSoort(rawValue: soort) else { return nil }
    var v = Vorm(soort: s); v.titel = titel; v.dag = dag; v.begin = begin; v.minuten = minuten; v.plek = plek
    return v
  }
}
