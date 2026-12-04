// Meerdere opdrachten in één zin (31 okt 2026, de maker over de actieknop: "dat je meerdere dingen kan doen tegelijk"). Regels,
// geen model: alleen splitsen als elk deel iets is wat de app zelf doet. Gebruikt door Vraag Melo (Intenties.swift).
// Los van Intenties.swift, zodat de toets het zonder de rest van de app kan bouwen.
import Foundation

enum Opdrachten {
  /// "A en B", "A; B", "A, dan B", of op aparte regels: de losse opdrachten, als elk deel iets is wat de app zelf doet
  /// (wekker, of een zekere kaart: afspraak, herinnering, lijst). Anders nil, en gaat de hele zin zoals hij is: "boodschappen:
  /// melk en eieren" blijft één lijst, en een gewone vraag met "en" blijft één vraag.
  static let scheiding = try! NSRegularExpression(pattern: #"\s*(?:\n|;|,?\s+(?:en (?:daarna|dan|ook)|en|daarna|dan|and then|and also|and|then|und dann|und auch|und|dann)\s+)\s*"#, options: [.caseInsensitive])
  static func delen(_ t: String, nu: Date = Date()) -> [String]? {
    let r = NSRange(t.startIndex..., in: t)
    var stukken: [String] = [], vanaf = t.startIndex
    for m in scheiding.matches(in: t, range: r) {
      guard let g = Range(m.range, in: t) else { continue }
      stukken.append(String(t[vanaf..<g.lowerBound])); vanaf = g.upperBound
    }
    stukken.append(String(t[vanaf...]))
    let d = stukken.map { $0.trimmingCharacters(in: .whitespacesAndNewlines.union(.init(charactersIn: ".,"))) }.filter { !$0.isEmpty }
    guard d.count >= 2, d.count <= 6, d.allSatisfy({ doetZelf($0, nu: nu) }) else { return nil }
    return d
  }
  static func doetZelf(_ t: String, nu: Date = Date()) -> Bool {
    if case .op = Wekker.herken(t, nu: nu) { return true }
    guard let v = Vormen.herken(t, nu: nu) else { return false }
    return v.zeker && v.soort != .som
  }
}
