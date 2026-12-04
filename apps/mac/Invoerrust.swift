// Het invoerveld wacht nooit (2 dec 2026: "lange tekst in Melo plakken maakt het laggy. Zorg ervoor dat dat gewoon
// smooth werkt."). Bij elke toets deed de invoerbalk de typkaart, de zorgcheck, wekker en NS over de hele tekst, op de
// hoofddraad. Gemeten (meet-plakken.sh, -O, simulator): per toets 43 ms bij 1.000 tekens, 0,4 s bij 10.000, 3,9 s bij 100.000.
// Nu: korte tekst meteen, zoals altijd (de kaart verschijnt terwijl je typt); lange tekst pas 250 ms na de laatste wijziging,
// één keer tegelijk, buiten de hoofddraad, en alleen voor de nieuwste tekst. De uitkomst is dezelfde, alleen iets later.
// Alleen Foundation, zodat de toetsen hem los bouwen (toets-plakken.sh). Zelfde als Gedeeld/Invoerrust.swift in melo-ios, plus
// Snelvangnet voor de zorgcheck (Chat.needsCare; op de iPhone staat Snelvangnet onderaan Gedeeld/MeloGesprek.swift).
import Foundation

@MainActor final class Invoerrust {
  /// Vanaf zoveel bytes (UTF-8) is de tekst lang: dan gaat het zware werk ontdubbeld en buiten de hoofddraad. utf8.count is
  /// meteen bekend; count (hele tekens) loopt de hele tekst door.
  nonisolated static let langVanaf = 1_000
  nonisolated static func isLang(_ t: String) -> Bool { t.utf8.count >= langVanaf }
  /// Niets of alleen spaties en nieuwe regels. Zelfde als `trimmingCharacters(in: .whitespacesAndNewlines).isEmpty`, maar
  /// zonder een kopie van de tekst: het stopt bij het eerste andere teken.
  nonisolated static func leeg(_ t: String) -> Bool {
    // Eerst de bytes (spatie, tab, nieuwe regel zijn ASCII); pas bij iets anders de tekens zelf (een vaste spatie, U+2028).
    for b in t.utf8 {
      if b == 0x20 || (0x09...0x0D).contains(b) { continue }
      if b < 0x80 { return false }
      return t.unicodeScalars.allSatisfy { CharacterSet.whitespacesAndNewlines.contains($0) }
    }
    return true
  }

  private let wacht: Duration
  /// Hoe vaak het werk voor lange tekst echt draaide.
  private(set) var keer = 0
  private var versie = 0
  private var taak: Task<Void, Never>?

  init(wacht: Duration = .milliseconds(250)) { self.wacht = wacht }

  /// Het werk voor deze tekst. Kort: `werk` en `klaar` meteen. Lang: na `wacht` zonder nieuwe tekst, `werk` buiten de hoofddraad
  /// (na wat er nog liep, nooit twee tegelijk), daarna `klaar` op de hoofddraad, alleen als er intussen niets nieuws kwam.
  func plan<T: Sendable>(_ tekst: String, werk: @escaping @Sendable (String) -> T, klaar: @escaping @MainActor (T) -> Void) {
    versie += 1
    let v = versie
    let vorige = taak
    vorige?.cancel()
    guard Self.isLang(tekst) else { taak = nil; klaar(werk(tekst)); return }
    let wacht = wacht
    taak = Task { [weak self] in
      try? await Task.sleep(for: wacht)
      // Wat nog liep eerst laten eindigen: een regex is niet te onderbreken, en zo staan er nooit twee op de achtergrond.
      await vorige?.value
      guard !Task.isCancelled, let self, self.versie == v else { return }
      self.keer += 1
      let uit = await Task.detached(priority: .userInitiated) { werk(tekst) }.value
      guard self.versie == v else { return }
      klaar(uit)
    }
  }

  /// Wacht tot het geplande werk (en klaar) gedaan is.
  func rust() async {
    while let t = taak {
      await t.value
      if taak == t { taak = nil }
    }
  }

  /// Niets meer afmaken (het veld is leeg gemaakt of het gesprek is weg).
  func stop() { versie += 1; taak?.cancel() }

}

/// Een regex over een lange tekst, met precies dezelfde uitkomst als `firstMatch` over de hele tekst, maar snel (2 dec 2026,
/// plakken soepel: de zorgcheck kostte 3,6 s op 100.000 tekens). Elk deel van de regex (tussen de `|` bovenaan) heeft een vast stuk
/// dat in elke treffer staat ("zelfmoord", " dood"); een treffer loopt nooit over een nieuwe regel (geen `\s`, `.`, `[^…]` buiten
/// een lookaround). Dus alleen de regels met zo'n stuk, met de rest zichtbaar (transparent bounds, `$` alleen aan het echte eind).
/// Niet zeker (deel zonder vast stuk, ß/ſ/K/ﬁ in de tekst): de hele regex. Toets: toets-zorgsnel.sh.
enum Snelvangnet {
  /// De vaste stukken (kleine letters, ASCII), of nil: dan altijd de hele regex.
  struct Plan: Sendable { let stukken: [[UInt8]]? }
  nonisolated static func plan(_ patroon: String) -> Plan {
    let p = Array(patroon.unicodeScalars)
    var delen: [[Unicode.Scalar]] = [[]], diepte = 0, i = 0
    var kijk: [Bool] = []   // per open groep: is het een lookaround?
    func inKijk() -> Bool { kijk.contains(true) }
    while i < p.count {
      let c = p[i]
      if c == "\\", i + 1 < p.count {
        let n = p[i + 1]
        if !inKijk(), "sWDRvhXPNQ".unicodeScalars.contains(n) { return Plan(stukken: nil) }
        delen[delen.count - 1] += [c, n]; i += 2; continue
      }
      if c == "[" {
        var j = i + 1
        if j < p.count, p[j] == "^", !inKijk() { return Plan(stukken: nil) }
        while j < p.count, p[j] != "]" || j == i + 1 {
          if p[j] == "\\", j + 1 < p.count { if !inKijk(), "sWDRvhXPN".unicodeScalars.contains(p[j + 1]) { return Plan(stukken: nil) }; j += 1 }
          j += 1
        }
        delen[delen.count - 1] += p[i...min(j, p.count - 1)]; i = j + 1; continue
      }
      if c == "(" {
        let rest = String(String.UnicodeScalarView(p[(i + 1)...].prefix(3)))
        // Vlaggen midden in de regex ((?i), (?x), (?s), (?-i:…)) of iets onbekends: niet zeker, dan de hele regex.
        let rond = ["?=", "?!", "?<=", "?<!"].contains { rest.hasPrefix($0) }
        if rest.hasPrefix("?"), !rond, !rest.hasPrefix("?:"), !rest.hasPrefix("?>") { return Plan(stukken: nil) }
        kijk.append(rond); diepte += 1
      } else if c == ")" {
        diepte -= 1; if !kijk.isEmpty { kijk.removeLast() }
      } else if (c == "." && !inKijk()) || c == "\n" || c == "\r" { return Plan(stukken: nil) }
      if c == "|", diepte == 0 { delen.append([]); i += 1; continue }
      delen[delen.count - 1].append(c); i += 1
    }
    let stukken = delen.map(vastStuk)
    return Plan(stukken: stukken.contains(nil) ? nil : stukken.map { Array($0!.utf8) })
  }

  /// Het langste stuk gewone tekens (ASCII, minstens 3) bovenaan in een deel: dat staat in elke treffer van dat deel.
  private nonisolated static func vastStuk(_ d: [Unicode.Scalar]) -> String? {
    var runs: [String] = [], run = "", diepte = 0, i = 0
    func breek() { if !run.isEmpty { runs.append(run); run = "" } }
    while i < d.count {
      let c = d[i]
      let volgende: Unicode.Scalar? = i + 1 < d.count ? d[i + 1] : nil
      if c == "(" { breek(); diepte += 1; i += 1; continue }
      if c == ")" { breek(); diepte -= 1; i += 1; continue }
      if diepte > 0 { i += 1; continue }
      if c == "[" { breek(); i += 1; while i < d.count, d[i] != "]" { if d[i] == "\\" { i += 1 }; i += 1 }; i += 1; continue }
      if c == "{" { breek(); while i < d.count, d[i] != "}" { i += 1 }; i += 1; continue }   // {0,3}
      if c == "\\" { breek(); i += 2; if i < d.count, d[i] == "{" { while i < d.count, d[i] != "}" { i += 1 }; i += 1 }; continue }   // \p{L}
      if "^$|*+?}".unicodeScalars.contains(c) { breek(); i += 1; continue }
      // Een teken met ?, * of {0… erachter hoeft er niet te staan.
      if let v = volgende, v == "?" || v == "*" || v == "{" { breek(); i += 1; continue }
      if c.isASCII, c.value >= 0x20 { run.unicodeScalars.append(c) } else { breek() }
      if let v = volgende, v == "+" { breek() }
      i += 1
    }
    breek()
    guard let beste = runs.max(by: { $0.count < $1.count }), beste.count >= 3 else { return nil }
    return beste.lowercased()
  }

  /// Tekens die bij hoofdletterongevoelig zoeken (hele case folding) ASCII-letters kunnen worden: dan de hele regex.
  private nonisolated static func vouwtNaarASCII(_ s: Unicode.Scalar) -> Bool {
    switch s.value { case 0x00DF, 0x0130, 0x0149, 0x017F, 0x01F0, 0x1E96...0x1E9A, 0x1E9E, 0x212A, 0xFB00...0xFB06: true; default: false }
  }
  private nonisolated static let slot = NSLock()
  private nonisolated(unsafe) static var plannen: [ObjectIdentifier: Plan] = [:]
  private nonisolated(unsafe) static var laatst: [ObjectIdentifier: [(tekst: String, treft: Bool)]] = [:]

  /// Zelfde uitkomst als `r.firstMatch(in: t, range: alles) != nil`.
  nonisolated static func treft(_ r: NSRegularExpression, _ t: String) -> Bool {
    var t = t
    t.makeContiguousUTF8()
    let alles = NSRange(t.startIndex..., in: t)
    guard t.utf8.count >= 1_000 else { return r.firstMatch(in: t, range: alles) != nil }
    slot.lock(); let plan = plannen[ObjectIdentifier(r)] ?? Snelvangnet.plan(r.pattern); plannen[ObjectIdentifier(r)] = plan; slot.unlock()
    guard let stukken = plan.stukken, !t.unicodeScalars.contains(where: vouwtNaarASCII) else {
      return r.firstMatch(in: t, range: alles) != nil
    }
    // De tekst in kleine letters (alleen ASCII), dan elk vast stuk zoeken; per gevonden stuk de regel eromheen.
    var b = Array(t.utf8)
    for k in b.indices where b[k] >= 0x41 && b[k] <= 0x5A { b[k] += 0x20 }
    var regels: [Range<Int>] = [], gezien = Set<Int>()
    b.withUnsafeBytes { tekst in
      guard let basis = tekst.baseAddress else { return }
      for s in stukken {
        s.withUnsafeBytes { stuk in
          var vanaf = 0
          while vanaf < tekst.count, let w = memmem(basis + vanaf, tekst.count - vanaf, stuk.baseAddress!, stuk.count) {
            let plek = basis.distance(to: UnsafeRawPointer(w))
            var begin = plek, eind = plek
            while begin > 0, tekst[begin - 1] != 0x0A { begin -= 1 }
            while eind < tekst.count, tekst[eind] != 0x0A { eind += 1 }
            if gezien.insert(begin).inserted { regels.append(begin..<min(eind + 1, tekst.count)) }
            vanaf = max(eind, plek + 1)
          }
        }
      }
    }
    let u = t.utf8
    for regel in regels.sorted(by: { $0.lowerBound < $1.lowerBound }) {
      let van = u.index(u.startIndex, offsetBy: regel.lowerBound), tot = u.index(u.startIndex, offsetBy: regel.upperBound)
      if r.firstMatch(in: t, options: [.withTransparentBounds, .withoutAnchoringBounds], range: NSRange(van..<tot, in: t)) != nil { return true }
    }
    return false
  }
  /// Met geheugen voor de laatste vier lange teksten (per regex): de chat vraagt het per bericht vaak, ook voor de getrimde vorm.
  nonisolated static func onthouden(_ r: NSRegularExpression, _ t: String) -> Bool {
    slot.lock(); let l = laatst[ObjectIdentifier(r)]; slot.unlock()
    if let eerder = l?.last(where: { $0.tekst == t }) { return eerder.treft }
    let uit = treft(r, t)
    guard t.utf8.count >= 200 else { return uit }   // vanaf 200 tekens onthouden: één regex kost dan al ms
    slot.lock(); laatst[ObjectIdentifier(r), default: []] = Array(((laatst[ObjectIdentifier(r)] ?? []) + [(t, uit)]).suffix(4)); slot.unlock()
    return uit
  }
  /// Al bekend zonder te rekenen? Korte tekst altijd (meteen uitgerekend); lange tekst alleen als hij net is uitgerekend.
  nonisolated static func bekend(_ r: NSRegularExpression, _ t: String) -> Bool? {
    if t.utf8.count < 1_000 { return onthouden(r, t) }
    slot.lock(); let l = laatst[ObjectIdentifier(r)]; slot.unlock()
    return l?.last(where: { $0.tekst == t })?.treft
  }
  /// Uitrekenen buiten de hoofddraad (bij versturen: het bericht staat al in beeld, het antwoord wacht hierop).
  nonisolated static func vooraf(_ r: NSRegularExpression, _ t: String) async -> Bool {
    await Task.detached(priority: .userInitiated) { onthouden(r, t) }.value
  }
}
