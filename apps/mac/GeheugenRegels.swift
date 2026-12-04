// Geheugen dat klopt (1 dec 2026: "geheugen is super belangrijk dus dit moet echt goed werken", "maak geen fouten").
// Drie regels, los van het scherm zodat de toets ze kan nagaan (toets-geheugenregels). Zelfde bestand op de Mac en de iPhone.
//
// Contract:
// - nietOnthouden(tekst): waar als je in je bericht vraagt dit niet te onthouden ("onthoud dit niet", "niet onthouden",
//   "vergeet dit meteen", "don't remember this", "do not save this", "nicht merken"). Hoofdletters en accenten tellen niet.
//   Een vraag óver onthouden ("wat onthoud je niet?", "Wat gebeurt er als ik zeg: niet onthouden?") telt niet; een verzoek als
//   vraag ("Kun je dit niet onthouden?") telt wel.
// - einde(tekst, geleerd:, kalender:): de dag waarop iets tijdgebonden voorbij is (het einde van die dag), als er een datum of
//   weekdag in staat: "zaterdag 19:00" (de eerstvolgende zaterdag na geleerd, of dezelfde dag), "12 januari" (in het jaar van
//   geleerd, of het jaar erna als die dag al voorbij was), "morgen", "overmorgen", "vandaag". Anders nil. Een verjaardag
//   ("jarig op 3 mei") of iets dat elk jaar of elke week is ("elke maandag", "iedere week") is nooit voorbij: nil. Een datum met
//   jaartal die al voorbij was toen Melo het leerde, een dag die niet bestaat ("31 februari") en een weekdag als naam (direct na
//   heet, heten, bij, named, called: "heet Zondag") ook: nil. Hoofdletters tellen niet ("Dinner on Saturday" is een dag).
// - isVoorbij(tekst, geleerd:, nu:, kalender:): einde bestaat en ligt vóór nu.
// - vragen(eerder:, bevestigd:, nu:, dagen: 14): de ids van vervangen feiten van de afgelopen `dagen` dagen die je nog niet
//   bevestigde: dan vraagt Melo "Klopt dit nog?" in plaats van stil over te schrijven. Nieuwste eerst.
import Foundation

enum GeheugenRegels {
  // MARK: niet onthouden

  private static let nietZinnen = ["onthoud dit niet", "onthoud dat niet", "niet onthouden", "onthoud het niet", "vergeet dit meteen",
                                   "vergeet dat meteen", "sla dit niet op", "niet opslaan", "don't remember this", "dont remember this",
                                   "do not remember this", "don't save this", "do not save this", "don't store this", "forget this right away",
                                   "nicht merken", "merk dir das nicht", "nicht speichern"]
  static func nietOnthouden(_ t: String) -> Bool {
    let v = " " + t.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).replacingOccurrences(of: "’", with: "'")
      .split(whereSeparator: { $0.isWhitespace }).joined(separator: " ") + " "
    let vraagwoorden = ["wat", "hoe", "waarom", "wanneer", "what", "how", "why", "when", "was", "wie", "warum", "wann"]
    return nietZinnen.contains { z in
      guard let r = v.range(of: z) else { return false }
      // Een vraag erover is geen verzoek: een vraagwoord vlak ervoor ("wat onthoud je niet?"), of de zin begint met een vraagwoord
      // en eindigt op een vraagteken ("Wat gebeurt er als ik zeg: niet onthouden?"). "Kun je dit niet onthouden?" is wel een verzoek.
      let voor = v[..<r.lowerBound].split(separator: " ").suffix(2).joined(separator: " ")
      if vraagwoorden.contains(where: { voor.hasSuffix($0) }) { return false }
      let zinBegin = v[..<r.lowerBound].split(whereSeparator: { ".!?\n".contains($0) }).last.map(String.init) ?? String(v[..<r.lowerBound])
      let eerste = zinBegin.split(separator: " ").first.map(String.init) ?? ""
      let rest = v[r.upperBound...]
      let vraag = (rest.split(whereSeparator: { ".!\n".contains($0) }).first ?? "").contains("?")
      return !(vraag && vraagwoorden.contains(eerste))
    }
  }

  // MARK: tijdgebonden

  private static let weekdagen: [(String, Int)] = [("zondag", 1), ("maandag", 2), ("dinsdag", 3), ("woensdag", 4), ("donderdag", 5), ("vrijdag", 6), ("zaterdag", 7),
                                                   ("sunday", 1), ("monday", 2), ("tuesday", 3), ("wednesday", 4), ("thursday", 5), ("friday", 6), ("saturday", 7)]
  private static let maanden: [(String, Int)] = [("januari", 1), ("februari", 2), ("maart", 3), ("april", 4), ("mei", 5), ("juni", 6), ("juli", 7), ("augustus", 8),
                                                 ("september", 9), ("oktober", 10), ("november", 11), ("december", 12),
                                                 ("january", 1), ("february", 2), ("march", 3), ("may", 5), ("june", 6), ("july", 7), ("august", 8),
                                                 ("october", 10)]
  private static let altijd = ["jarig", "verjaardag", "birthday", "elke", "iedere", "every", "elk jaar", "wekelijks", "weekly", "dagelijks", "daily", "jaarlijks"]

  static func einde(_ tekst: String, geleerd: Date, kalender k: Calendar = .current) -> Date? {
    let w = tekst.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).split(whereSeparator: { !($0.isLetter || $0.isNumber) }).map(String.init)
    guard !w.isEmpty, !altijd.contains(where: { a in a.contains(" ") ? w.joined(separator: " ").contains(a) : w.contains(a) }) else { return nil }
    let dag = k.startOfDay(for: geleerd)
    func eind(_ d: Date) -> Date? { k.date(byAdding: DateComponents(day: 1, second: -1), to: k.startOfDay(for: d)) }
    // "12 januari", "3 mei 2027"
    for (i, x) in w.enumerated() {
      if let m = maanden.first(where: { $0.0 == x })?.1, i > 0, let d = Int(w[i - 1]), (1...31).contains(d) {
        var c = k.dateComponents([.year], from: geleerd); c.month = m; c.day = d
        if i + 1 < w.count, let j = Int(w[i + 1]), (2000...2100).contains(j) {
          // Een jaartal in het verleden ("getrouwd op 3 mei 2020") is geen plan: niet tijdgebonden.
          guard j >= k.component(.year, from: geleerd) else { return nil }
          c.year = j
          guard let datum = k.date(from: c), k.component(.day, from: datum) == d, datum >= dag else { return nil }   // al voorbij toen je het zei: geen plan
          return eind(datum)
        }
        // Een dag die niet bestaat ("31 februari") is geen datum.
        guard var datum = k.date(from: c), k.component(.day, from: datum) == d else { return nil }
        if datum < dag, let volgend = k.date(byAdding: .year, value: 1, to: datum) { datum = volgend }
        return eind(datum)
      }
    }
    if w.contains("overmorgen") { return k.date(byAdding: .day, value: 2, to: dag).flatMap(eind) }
    if w.contains("morgen") || w.contains("tomorrow") { return k.date(byAdding: .day, value: 1, to: dag).flatMap(eind) }
    if w.contains("vandaag") || w.contains("today") || w.contains("vanavond") || w.contains("tonight") { return eind(dag) }
    // Een weekdag als naam ("Je zus heet Zondag", "werkt bij Maandag BV") is geen dag: direct na heet/heten/bij/named/called.
    let alsDag = { (naam: String) -> Bool in
      w.enumerated().contains { i, o in o == naam && !(i > 0 && ["heet", "heten", "bij", "named", "called"].contains(w[i - 1])) }
    }
    if let wd = weekdagen.first(where: { w.contains($0.0) && alsDag($0.0) })?.1 {
      let nu = k.component(.weekday, from: dag)
      let verschil = (wd - nu + 7) % 7
      return k.date(byAdding: .day, value: verschil, to: dag).flatMap(eind)
    }
    return nil
  }

  static func isVoorbij(_ tekst: String, geleerd: Date, nu: Date = Date(), kalender: Calendar = .current) -> Bool {
    einde(tekst, geleerd: geleerd, kalender: kalender).map { $0 < nu } ?? false
  }

  // MARK: klopt dit nog?

  static func vragen(eerder: [(id: UUID, op: Date?)], bevestigd: Set<UUID>, nu: Date = Date(), dagen: Int = 14) -> [UUID] {
    let grens = nu.addingTimeInterval(-Double(dagen) * 86400)
    return eerder.compactMap { e in e.op.flatMap { $0 >= grens && $0 <= nu && !bevestigd.contains(e.id) ? (e.id, $0) : nil } }
      .sorted { $0.1 > $1.1 }.map(\.0)
  }
}

/// Welke vervangingen je al bevestigde ("Klopt"), zodat Melo het niet opnieuw vraagt. Alleen ids, geen tekst.
enum GeheugenBevestigd {
  static let sleutel = "melo.geheugen.bevestigd"
  static var alle: Set<UUID> { Set((UserDefaults.standard.stringArray(forKey: sleutel) ?? []).compactMap(UUID.init(uuidString:))) }
  static func voegToe(_ id: UUID) {
    var s = (UserDefaults.standard.stringArray(forKey: sleutel) ?? [])
    guard !s.contains(id.uuidString) else { return }
    s.append(id.uuidString)
    UserDefaults.standard.set(Array(s.suffix(500)), forKey: sleutel)
  }
}
