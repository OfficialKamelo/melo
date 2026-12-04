// Goed of slecht onder een antwoord van Melo (28 okt 2026: "onder ieder bericht … kopieer, goed of slecht, geluid,
// deel, opnieuw"). Je oordeel blijft op dit apparaat: Melo stuurt het nergens heen en leert er niets van. Het is voor jou,
// zodat je ziet wat goed ging. Hetzelfde bestand in melo-ios (Gedeeld/) en melo-mac, behalve de opslag: op de iPhone sinds
// 5 nov in een bestand dat niet in de back-up gaat (data-audit D-14, App/Opslag.swift); het begin van elk antwoord stond in
// UserDefaults, en die gaan mee in de back-up.
import Foundation
import Combine

@MainActor final class Oordelen: ObservableObject {
  static let gedeeld = Oordelen()
  private static let sleutel = "meloOordelen"
  /// Zoveel oordelen blijven bewaard; oudere vallen eraf.
  static let maximum = 500
  @Published private(set) var lijst: [String: Bool] = [:]
  private var volgorde: [String] = []

  /// Eén oordeel in het bestand, in volgorde (oudste eerst).
  struct Regel: Codable { var tekst: String; var goed: Bool }
  private static let bestand = Opslag.lijsten.appending(path: "oordelen.json")
  private var geladen = false

  private init() { herlaadAlsNodig() }

  /// Lezen, en één keer de oude oordelen uit UserDefaults overzetten. Op slot: false, en dan schrijft Melo niets.
  @discardableResult func herlaadAlsNodig() -> Bool {
    guard !geladen else { return true }
    var (r, stand) = Opslag.lees(Regel.self, uit: Self.bestand)
    guard stand.geladen else { return false }
    let d = UserDefaults.standard
    if let oud = d.dictionary(forKey: Self.sleutel) as? [String: Bool] {
      if stand == .geen {
        r = (d.stringArray(forKey: Self.sleutel + "Volgorde") ?? Array(oud.keys)).compactMap { k in oud[k].map { Regel(tekst: k, goed: $0) } }
      }
      if stand != .geen || Opslag.schrijf(r, naar: Self.bestand, versie: 1) {
        d.removeObject(forKey: Self.sleutel); d.removeObject(forKey: Self.sleutel + "Volgorde")
      }
    }
    lijst = Dictionary(r.map { ($0.tekst, $0.goed) }, uniquingKeysWith: { _, b in b })
    volgorde = r.map(\.tekst).filter { lijst[$0] != nil }
    geladen = true
    return true
  }

  /// Het antwoord zelf is de sleutel (het begin ervan): een bericht heeft na opnieuw openen een nieuwe id.
  nonisolated static func sleutel(_ tekst: String) -> String { String(tekst.trimmingCharacters(in: .whitespacesAndNewlines).prefix(160)) }

  func oordeel(_ tekst: String) -> Bool? { lijst[Self.sleutel(tekst)] }

  /// Gegevens wissen (App/GegevensWissen.swift).
  func wisAlles() {
    lijst = [:]; volgorde = []; geladen = true
    UserDefaults.standard.removeObject(forKey: Self.sleutel)
    UserDefaults.standard.removeObject(forKey: Self.sleutel + "Volgorde")
    Opslag.wis(Self.bestand)
  }

  /// Nog een keer op hetzelfde duimpje: weer weg.
  func zet(_ tekst: String, goed: Bool) {
    guard herlaadAlsNodig() else { return }
    let k = Self.sleutel(tekst)
    if lijst[k] == goed { lijst[k] = nil; volgorde.removeAll { $0 == k } }
    else {
      lijst[k] = goed; volgorde.removeAll { $0 == k }; volgorde.append(k)
      while volgorde.count > Self.maximum { lijst[volgorde.removeFirst()] = nil }
    }
    Opslag.schrijf(volgorde.compactMap { k in lijst[k].map { Regel(tekst: k, goed: $0) } }, naar: Self.bestand, versie: 1)
  }
}
