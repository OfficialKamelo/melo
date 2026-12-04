// Lijsten op schijf (data-audit 5 nov, D-01, D-02, D-14). Drie regels voor elke lijst die Melo bewaart:
// - Op slot: de iPhone is op slot en het bestand is versleuteld (.completeFileProtection). Dan niets schrijven, anders zou een
//   leeg ingelezen lijst het bestand overschrijven. Opnieuw lezen na ontgrendelen (Herladen hieronder).
// - Kapot: het bestand is te lezen, maar de lijst niet. Dan verplaatst Melo het naar <naam>.kapot (een bestaande .kapot blijft
//   staan) en begint leeg. Zijn alleen een paar elementen kapot, dan blijven de goede staan en gaat een kopie naar .kapot.
// - Schrijven: atomisch, versleuteld, en daarna opnieuw "niet in de back-up" (een atomische schrijfactie zet een nieuw
//   bestand neer zonder die vlag).
// Gegevens wissen haalt de .kapot-bestanden ook weg (`wis`).
import Foundation
#if canImport(UIKit)
import UIKit
#endif

@MainActor enum Opslag {
  /// Is de iPhone open (bestanden met .completeFileProtection leesbaar)? Een toets op de Mac zet dit zelf.
  static var open: () -> Bool = {
#if canImport(UIKit)
    UIApplication.shared.isProtectedDataAvailable
#else
    true
#endif
  }

  enum Stand: Equatable {
    /// Er is nog geen bestand.
    case geen
    /// Gelezen; `weg` elementen waren niet te lezen (die staan in .kapot).
    case gelezen(weg: Int)
    /// Op slot: niets schrijven.
    case opSlot
    /// Niet te lezen: verplaatst naar .kapot, de lijst begint leeg.
    case kapot

    /// Mag de lijst nu weggeschreven worden?
    var geladen: Bool { self != .opSlot }
  }

  /// Een lijst lezen. Bij `.opSlot` is de lijst leeg en mag er niets geschreven worden.
  static func lees<T: Decodable>(_ t: T.Type, uit url: URL) -> ([T], Stand) {
    guard FileManager.default.fileExists(atPath: url.path) else { return ([], .geen) }
    let data: Data
    do { data = try Data(contentsOf: url) } catch {
      // Niet te lezen terwijl de iPhone open is: geen slot maar een kapot bestand.
      if open() { zetApart(url, verplaats: true); return ([], .kapot) }
      return ([], .opSlot)
    }
    guard let l = try? JSONDecoder().decode(SoepeleLijst<T>.self, from: data) else {
      zetApart(url, verplaats: true)
      return ([], .kapot)
    }
    if l.weg > 0 {
      print("[Opslag] \(url.lastPathComponent): \(l.weg) niet te lezen, kopie in .kapot")
      zetApart(url, verplaats: false)
    }
    return (l.lijst, .gelezen(weg: l.weg))
  }

  /// Een lijst uit oude opslag (UserDefaults), voor de overstap naar een bestand.
  static func lees<T: Decodable>(_ t: T.Type, data: Data) -> [T] {
    (try? JSONDecoder().decode(SoepeleLijst<T>.self, from: data))?.lijst ?? []
  }

  /// Wegschrijven. `versie`: met envelop (`{"versie": n, "lijst": [...]}`); nil voor bestanden die een oudere bouw ook
  /// leest, want die kent alleen een kale lijst en zou een envelop als kapot zien.
  @discardableResult static func schrijf<T: Encodable>(_ lijst: [T], naar url: URL, versie: Int? = nil,
                                                       bescherming: Data.WritingOptions = .completeFileProtection) -> Bool {
    let data: Data?
    if let versie { data = try? JSONEncoder().encode(Envelop(versie: versie, lijst: lijst)) } else { data = try? JSONEncoder().encode(lijst) }
    guard let data else { return false }
    return schrijf(data, naar: url, bescherming: bescherming)
  }

  @discardableResult static func schrijf(_ data: Data, naar url: URL, bescherming: Data.WritingOptions = .completeFileProtection) -> Bool {
    if Droog.aan, !Droog.echtPad(url) { return true }   // proef (14 nov): lijsten niet op schijf; in -opruimen de gesprekken wel (die komen terug)
    do {
      try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
      try data.write(to: url, options: [.atomic, bescherming])
      geenBackup(url)
      return true
    } catch {
      print("[Opslag] \(url.lastPathComponent) niet bewaard: \(error.localizedDescription)")
      return false
    }
  }

  /// Niet in iCloud of de back-up van de Mac. Op een map: alles erin.
  static func geenBackup(_ url: URL) {
    var u = url, v = URLResourceValues(); v.isExcludedFromBackup = true
    try? u.setResourceValues(v)
  }

  /// Het bestand en alle .kapot-kopieën ernaast weg.
  static func wis(_ url: URL) {
    try? FileManager.default.removeItem(at: url)
    let map = url.deletingLastPathComponent(), naam = url.lastPathComponent + ".kapot"
    for u in (try? FileManager.default.contentsOfDirectory(at: map, includingPropertiesForKeys: nil)) ?? [] where u.lastPathComponent.hasPrefix(naam) {
      try? FileManager.default.removeItem(at: u)
    }
  }

  /// Naar <naam>.kapot (of .kapot-<tijd> als die er al is): verplaatsen bij een kapot bestand, kopiëren als de goede
  /// elementen blijven.
  static func zetApart(_ url: URL, verplaats: Bool) {
    let fm = FileManager.default
    var doel = url.appendingPathExtension("kapot")
    if fm.fileExists(atPath: doel.path) {
      if !verplaats { return }   // er staat al een kopie van een eerdere keer
      doel = url.deletingLastPathComponent().appending(path: url.lastPathComponent + ".kapot-\(Int(Date().timeIntervalSince1970))")
    }
    do {
      if verplaats { try fm.moveItem(at: url, to: doel) } else { try fm.copyItem(at: url, to: doel) }
      geenBackup(doel)
      print("[Opslag] \(url.lastPathComponent) apart gezet als \(doel.lastPathComponent)")
    } catch { print("[Opslag] \(url.lastPathComponent) apart zetten mislukt: \(error.localizedDescription)") }
  }

  /// Eén keer van UserDefaults naar een bestand (D-14). Is er nog geen bestand, dan komt de oude lijst erin. Lukt het
  /// wegschrijven, of stond er al een bestand, dan gaat de oude sleutel weg.
  static func overstap<T: Codable>(_ t: T.Type, sleutel: String, naar url: URL, stand: Stand, lijst: inout [T],
                                   bescherming: Data.WritingOptions = .completeFileProtection) {
    let d = UserDefaults.standard
    guard stand.geladen, let oud = d.data(forKey: sleutel) else { return }
    if stand == .geen {
      lijst = lees(T.self, data: oud)
      guard schrijf(lijst, naar: url, versie: 1, bescherming: bescherming) else { return }
    }
    d.removeObject(forKey: sleutel)
  }

  /// Voor lijsten die Melo op de achtergrond nodig heeft (Voorstellen, mail): leesbaar na de eerste ontgrendeling, zoals
  /// Taken/. Met .complete zou Melo met de iPhone op slot niet meer naar botsingen of mail kijken.
  static let achtergrond: Data.WritingOptions = .completeFileProtectionUntilFirstUserAuthentication

  /// De map voor lijsten die eerst in UserDefaults stonden (D-14): versleuteld tot ontgrendelen, niet in de back-up.
  static let lijsten: URL = {
    let u = URL.applicationSupportDirectory.appending(path: "Lijsten", directoryHint: .isDirectory)
    try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
    geenBackup(u)
    return u
  }()
}

/// Een lijst met versie, zoals SoepeleLijst hem leest.
private struct Envelop<T: Encodable>: Encodable { let versie: Int; let lijst: [T] }
