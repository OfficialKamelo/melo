// Waar de lijsten van de Muse-functies staan (28 nov 2026, plan "Muse-functies": "oke maak het." en "alles moet erbij").
// Op de Mac versleuteld naast Over jou (AES-GCM via KluisLijst); op de iPhone met bestandsbescherming (Opslag, .complete) en
// niet in de back-up (App/MuseKluis.swift). In een toets in het geheugen. Gelijk aan melo-mac MuseOpslag.swift. Vergeet alles wist elk *.kamelo-bestand in Kluis.map, dus ook deze. Geen server, geen kopie elders.
// Alleen Foundation: de toetsen bouwen dit zonder de app.
import Foundation

final class Bewaarplek<T: Codable>: @unchecked Sendable {
  private let _lees: () -> [T]?
  private let _schrijf: ([T]) -> Bool
  /// `lees` geeft nil als het bestand er staat maar niet open kon (op slot): dan schrijft de lijst er niet overheen.
  init(lees: @escaping () -> [T]?, schrijf: @escaping ([T]) -> Bool) { _lees = lees; _schrijf = schrijf }
  func lees() -> [T]? { _lees() }
  @discardableResult func schrijf(_ l: [T]) -> Bool { _schrijf(l) }

  /// Alleen in het geheugen (toetsen, en tot MuseKluis.start de echte plek zet).
  static func geheugen(_ begin: [T] = []) -> Bewaarplek<T> {
    let doos = MuseDoos(begin)
    return Bewaarplek(lees: { doos.waarde }, schrijf: { doos.waarde = $0; return true })
  }
  /// Een plek die op slot zit (voor de toets: er mag niets overheen).
  static func opSlot() -> Bewaarplek<T> { Bewaarplek(lees: { nil }, schrijf: { _ in false }) }
}

final class MuseDoos<W>: @unchecked Sendable {
  var waarde: W
  init(_ w: W) { waarde = w }
}

/// Eén lijst met een plek: lezen bij het zetten van de plek, schrijven na elke wijziging, nooit over een lijst die op slot zat.
struct MuseLijst<T: Codable> {
  private(set) var items: [T] = []
  private(set) var opSlot = false
  var plek: Bewaarplek<T> { didSet { laad() } }
  init(plek: Bewaarplek<T> = .geheugen()) { self.plek = plek; laad() }
  mutating func laad() {
    if let l = plek.lees() { items = l; opSlot = false } else { items = []; opSlot = true }
  }
  /// Geeft terug of het bewaard is.
  @discardableResult mutating func zet(_ l: [T]) -> Bool {
    items = l
    guard !opSlot else { return false }
    return plek.schrijf(l)
  }
}

/// Vergelijken zonder hoofdletters en accenten ("Café" = "cafe", "één" = "een"), voor zoeken en dubbele herkennen.
enum Plat {
  static func tekst(_ s: String) -> String {
    s.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "nl_NL"))
  }
  /// De woorden (letters en cijfers), plat.
  static func woorden(_ s: String) -> [String] {
    tekst(s).split { !$0.isLetter && !$0.isNumber }.map(String.init)
  }
}

/// De tijd bij een rij: "Vandaag 14:02", "Gisteren 09:10", "3 nov 14:02".
enum MuseTijd {
  static func regel(_ d: Date, nu: Date = Date(), taal: String = "nl") -> String {
    let k = Calendar.current
    let uur = d.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).locale(Locale(identifier: taal)))
    if k.isDate(d, inSameDayAs: nu) { return (taal == "nl" ? "Vandaag " : "Today ") + uur }
    if let g = k.date(byAdding: .day, value: -1, to: nu), k.isDate(d, inSameDayAs: g) { return (taal == "nl" ? "Gisteren " : "Yesterday ") + uur }
    let dag = d.formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: taal)))
    return dag.replacingOccurrences(of: ".", with: "") + " " + uur
  }
}
