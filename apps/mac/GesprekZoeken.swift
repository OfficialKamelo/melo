// Zoeken in al je gesprekken (28 nov 2026, Muse-functies stap 2). Over de gesprekken die Melo al ontsleuteld in het geheugen
// heeft (Gesprekken.swift): er komt geen zoekindex of platte tekst op schijf. Zonder hoofdletters en accenten ("cafe" vindt
// "Café", "een" vindt "één"). Elk woord van de vraag moet in hetzelfde bericht staan; een hele zin gaat eerst.
// Per treffer: het gesprek, het bericht, een stukje tekst rond de vondst en de datum. Hooguit drie per gesprek, nieuwste gesprek eerst.
import Foundation

struct ZoekTreffer: Identifiable, Equatable, Sendable {
  var id: String { "\(gesprek)#\(bericht)" }
  let gesprek: UUID
  let titel: String
  /// Index van het bericht in het gesprek; -1 = alleen de titel trof.
  let bericht: Int
  let vanMij: Bool
  /// Het stukje tekst, met … als er iets af is.
  let stukje: String
  /// Waar de vondst in `stukje` staat (voor vet), in tekens.
  let vondst: Range<Int>?
  let datum: Date
}

enum GesprekZoeken {
  struct Bron: Sendable {
    var id: UUID
    var titel: String
    var datum: Date
    var berichten: [(me: Bool, tekst: String)]
  }
  static let opties: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive, .widthInsensitive]
  static let perGesprek = 3

  static func woorden(_ q: String) -> [String] {
    q.split { $0.isWhitespace || $0 == "," }.map(String.init).filter { !$0.isEmpty }
  }

  /// Lege vraag: niets (de zijbalk toont dan gewoon de gesprekken).
  static func zoek(_ q: String, in bronnen: [Bron], max: Int = 60) -> [ZoekTreffer] {
    let zin = q.trimmingCharacters(in: .whitespacesAndNewlines)
    let w = woorden(zin)
    guard !w.isEmpty else { return [] }
    var uit: [ZoekTreffer] = []
    for b in bronnen.sorted(by: { $0.datum > $1.datum }) {
      var hier: [ZoekTreffer] = []
      for (i, m) in b.berichten.enumerated() where hier.count < perGesprek {
        guard let r = treft(zin, w, in: m.tekst) else { continue }
        let (s, v) = stukje(m.tekst, rond: r)
        hier.append(ZoekTreffer(gesprek: b.id, titel: b.titel, bericht: i, vanMij: m.me, stukje: s, vondst: v, datum: b.datum))
      }
      if hier.isEmpty, treft(zin, w, in: b.titel) != nil {
        let eerste = b.berichten.first?.tekst ?? ""
        hier.append(ZoekTreffer(gesprek: b.id, titel: b.titel, bericht: -1, vanMij: true, stukje: stukje(eerste, rond: nil).0, vondst: nil, datum: b.datum))
      }
      uit += hier
      if uit.count >= max { break }
    }
    return Array(uit.prefix(max))
  }

  /// Waar de vraag in de tekst staat: eerst de hele zin, anders het eerste woord als alle woorden erin staan.
  static func treft(_ zin: String, _ w: [String], in tekst: String) -> Range<String.Index>? {
    if let r = tekst.range(of: zin, options: opties) { return r }
    guard w.count > 1 else { return nil }
    var eerste: Range<String.Index>?
    for x in w {
      guard let r = tekst.range(of: x, options: opties) else { return nil }
      if eerste == nil || r.lowerBound < eerste!.lowerBound { eerste = r }
    }
    return eerste
  }

  /// Een stukje van hooguit ~120 tekens rond de vondst, op woordgrenzen, op één regel.
  static func stukje(_ tekst: String, rond r: Range<String.Index>?, voor: Int = 40, totaal: Int = 120) -> (String, Range<Int>?) {
    let plat = tekst.replacingOccurrences(of: "\n", with: " ")
    guard let r else {
      let s = plat.count > totaal ? String(plat.prefix(totaal)).trimmingCharacters(in: .whitespaces) + "…" : plat
      return (s, nil)
    }
    let start = tekst.distance(from: tekst.startIndex, to: r.lowerBound), lengte = tekst.distance(from: r.lowerBound, to: r.upperBound)
    let tekens = Array(plat)
    var van = max(0, start - voor)
    if van > 0 { while van < start, tekens[van - 1] != " " { van += 1 } }
    var tot = min(tekens.count, max(start + lengte, van + totaal))
    if tot < tekens.count { while tot > start + lengte, tekens[tot - 1] != " " { tot -= 1 } }
    var s = String(tekens[van..<tot]).trimmingCharacters(in: .whitespaces)
    let weg = String(tekens[van..<tot]).prefix { $0 == " " }.count
    var v = (start - van - weg)..<(start - van - weg + lengte)
    if van > 0 { s = "…" + s; v = (v.lowerBound + 1)..<(v.upperBound + 1) }
    if tot < tekens.count { s += "…" }
    return (s, v)
  }
}
