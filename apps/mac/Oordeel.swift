// Goed of slecht onder een antwoord van Melo (28 okt 2026: "onder ieder bericht … kopieer, goed of slecht, geluid,
// deel, opnieuw"). Je oordeel blijft op dit apparaat: Melo stuurt het nergens heen en leert er niets van. Het is voor jou,
// zodat je ziet wat goed ging. Hetzelfde bestand in melo-ios (Gedeeld/) en melo-mac.
import Foundation
import Combine

@MainActor final class Oordelen: ObservableObject {
  static let gedeeld = Oordelen()
  private static let sleutel = "meloOordelen"
  /// Zoveel oordelen blijven bewaard; oudere vallen eraf.
  static let maximum = 500
  @Published private(set) var lijst: [String: Bool]
  private var volgorde: [String]

  private init() {
    let l = UserDefaults.standard.dictionary(forKey: Self.sleutel) as? [String: Bool] ?? [:]
    lijst = l
    volgorde = UserDefaults.standard.stringArray(forKey: Self.sleutel + "Volgorde") ?? Array(l.keys)
  }

  /// Het antwoord zelf is de sleutel (het begin ervan): een bericht heeft na opnieuw openen een nieuwe id.
  nonisolated static func sleutel(_ tekst: String) -> String { String(tekst.trimmingCharacters(in: .whitespacesAndNewlines).prefix(160)) }

  func oordeel(_ tekst: String) -> Bool? { lijst[Self.sleutel(tekst)] }

  /// Delete data (GegevensWissen.swift): alle duimpjes weg.
  func wisAlles() {
    lijst = [:]; volgorde = []
    UserDefaults.standard.removeObject(forKey: Self.sleutel)
    UserDefaults.standard.removeObject(forKey: Self.sleutel + "Volgorde")
  }

  /// Nog een keer op hetzelfde duimpje: weer weg.
  func zet(_ tekst: String, goed: Bool) {
    let k = Self.sleutel(tekst)
    if lijst[k] == goed { lijst[k] = nil; volgorde.removeAll { $0 == k } }
    else {
      lijst[k] = goed; volgorde.removeAll { $0 == k }; volgorde.append(k)
      while volgorde.count > Self.maximum { lijst[volgorde.removeFirst()] = nil }
    }
    UserDefaults.standard.set(lijst, forKey: Self.sleutel)
    UserDefaults.standard.set(volgorde, forKey: Self.sleutel + "Volgorde")
  }
}
