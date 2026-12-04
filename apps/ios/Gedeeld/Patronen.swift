// Patronen: Melo leert je ritme, op dit toestel (18 nov 2026, fase 1 uit KAMELO/onderzoek/reports/Patronen herkennen voor
// Melo.md; "dit is precies belangrijk", "begin fase 1"). Zoals een game weet wat je wanneer doet, maar alles blijft hier.
// - Wat Melo bewaart: per vraag alleen de soort (agenda, weer, rekeningen …) en het tijdstip. Nooit je tekst. Plus of je een
//   voorstel aannam of wegklikte. Hooguit 3.000 gebeurtenissen van de laatste 90 dagen, in Application Support (niet in iCloud).
// - Hoe: tellen, geen model (het onderzoek: voor één persoon met weinig gegevens werkt tellen per tijdvak het best). Per soort
//   en per dagtype (werkdag, weekend) een vast tijdstip: het gemiddelde op de klok en hoe vast het is (R, 0…1). Een routine
//   telt pas na minstens 3 verschillende weken, 4 keer, en R ≥ 0,6. In de eerste week geen voorstellen.
// - Voorstel: een routine waarvan het tijdstip nu nadert (15 min ervoor tot 45 min erna), die je vandaag nog niet deed, die je
//   vandaag niet wegklikte, en die je niet 2 van de laatste 3 keer wegklikte (dan 14 dagen stil). De uitleg komt uit de
//   tellingen zelf, niet uit een taalmodel.
// - Uit te zetten in Instellingen › Privacy (standaard aan); "Wis wat Melo leerde" haalt alles weg.
// Alleen Foundation: de toets draait zonder toestel (sh toets-patronen.sh).
import Foundation

enum PatroonSoort: String, Codable, CaseIterable, Sendable {
  case agenda, herinneringen, mail, weer, reizen, rekeningen, boodschappen, nieuws, pakketten, muziek, gezondheid, taken

  /// Woorden die de soort herkennen (nl, en, de), als hele woorden of woordbegin.
  var woorden: [String] {
    switch self {
    case .agenda: ["agenda", "afspraak", "afspraken", "calendar", "kalender", "termin", "vergadering", "meeting", "planning", "plan mijn"]
    case .herinneringen: ["herinner", "herinnering", "remind", "reminder", "erinner"]
    case .mail: ["mail", "e-mail", "email", "inbox", "postvak"]
    case .weer: ["het weer", "weerbericht", "weersverwachting", "regen", "regent", "weather", "rain", "wetter", "temperatuur", "zonnig"]   // "weer" alleen betekent ook "opnieuw"
    case .reizen: ["trein", "train", "zug", "ns", "bus", "tram", "metro", "route", "vertrek", "reistijd", "file", "fietsen naar", "rijden naar"]
    case .rekeningen: ["rekening", "rekeningen", "factuur", "betalen", "betaal", "bill", "invoice", "rechnung", "zahlen", "incasso"]
    case .boodschappen: ["boodschappen", "recept", "koken", "eten vanavond", "groceries", "recipe", "einkauf", "rezept", "avondeten"]
    case .nieuws: ["nieuws", "news", "nachrichten", "headlines"]
    case .pakketten: ["pakket", "pakketje", "bezorg", "package", "parcel", "paket", "postnl", "dhl"]
    case .muziek: ["muziek", "speel", "afspeellijst", "playlist", "music", "play", "musik", "spotify"]
    case .gezondheid: ["slaap", "sliep", "stappen", "sporten", "workout", "sleep", "steps", "schlaf", "schritte", "hartslag"]
    case .taken: ["taak", "taken", "todo", "to-do", "to do", "task", "aufgabe", "lijstje"]
    }
  }

  /// De vraag die Melo voorstelt bij deze routine.
  var vraag: String {
    switch self {
    case .agenda: L("Wat staat er vandaag in mijn agenda?", "What's on my calendar today?", "Was steht heute in meinem Kalender?")
    case .herinneringen: L("Welke herinneringen heb ik vandaag?", "Which reminders do I have today?", "Welche Erinnerungen habe ich heute?")
    case .mail: L("Wat is er belangrijk in mijn mail?", "What's important in my mail?", "Was ist wichtig in meiner Mail?")
    case .weer: L("Hoe wordt het weer vandaag?", "What's the weather today?", "Wie wird das Wetter heute?")
    case .reizen: L("Hoe staat het met mijn reis?", "How's my commute looking?", "Wie sieht meine Fahrt aus?")
    case .rekeningen: L("Welke rekeningen moet ik deze week betalen?", "Which bills do I need to pay this week?", "Welche Rechnungen muss ich diese Woche bezahlen?")
    case .boodschappen: L("Wat eten we vanavond?", "What's for dinner tonight?", "Was essen wir heute Abend?")
    case .nieuws: L("Wat is het nieuws van vandaag?", "What's today's news?", "Was gibt es heute Neues?")
    case .pakketten: L("Waar is mijn pakket?", "Where's my package?", "Wo ist mein Paket?")
    case .muziek: L("Zet mijn muziek op.", "Play my music.", "Spiel meine Musik.")
    case .gezondheid: L("Hoe sliep ik vannacht?", "How did I sleep last night?", "Wie habe ich letzte Nacht geschlafen?")
    case .taken: L("Wat staat er vandaag op mijn lijst?", "What's on my list today?", "Was steht heute auf meiner Liste?")
    }
  }

  /// "naar je agenda", voor in de uitleg.
  var naar: String {
    switch self {
    case .agenda: L("naar je agenda", "about your calendar", "nach deinem Kalender")
    case .herinneringen: L("naar je herinneringen", "about your reminders", "nach deinen Erinnerungen")
    case .mail: L("naar je mail", "about your mail", "nach deiner Mail")
    case .weer: L("naar het weer", "about the weather", "nach dem Wetter")
    case .reizen: L("naar je reis", "about your trip", "nach deiner Fahrt")
    case .rekeningen: L("naar je rekeningen", "about your bills", "nach deinen Rechnungen")
    case .boodschappen: L("wat je gaat eten", "about dinner", "nach dem Essen")
    case .nieuws: L("naar het nieuws", "for the news", "nach den Nachrichten")
    case .pakketten: L("naar je pakket", "about your package", "nach deinem Paket")
    case .muziek: L("om muziek", "for music", "nach Musik")
    case .gezondheid: L("hoe je sliep", "about your sleep", "nach deinem Schlaf")
    case .taken: L("naar je lijst", "about your list", "nach deiner Liste")
    }
  }

  /// De soort van een vraag, of nil. Het eerste woord dat past, in de volgorde van de lijst hierboven.
  static func van(_ tekst: String) -> PatroonSoort? {
    let t = " " + tekst.lowercased().replacingOccurrences(of: #"[^\p{L}\p{N}\- ]"#, with: " ", options: .regularExpression) + " "
    return allCases.first { s in s.woorden.contains { w in t.contains(" " + w) } }
  }
}

struct PatroonGebeurtenis: Codable, Equatable, Sendable {
  enum Bron: String, Codable, Sendable { case vraag, aangenomen, weggeklikt }
  let soort: PatroonSoort
  let wanneer: Date
  let bron: Bron
}

struct Routine: Equatable, Sendable {
  let soort: PatroonSoort
  let werkdag: Bool
  /// Het vaste tijdstip in minuten na middernacht.
  let minuut: Int
  /// Hoe vast het tijdstip is (0…1).
  let vastheid: Double
  let keer: Int
  let weken: Int
}

struct PatroonVoorstel: Equatable, Sendable {
  let routine: Routine
  var vraag: String { routine.soort.vraag }
  /// "Op werkdagen vraag je rond 8:00 meestal naar je agenda (12 keer in 4 weken)."
  var uitleg: String {
    let tijd = String(format: "%d:%02d", routine.minuut / 60, routine.minuut % 60)
    let dag = routine.werkdag ? L("Op werkdagen", "On weekdays", "An Werktagen") : L("In het weekend", "At weekends", "Am Wochenende")
    return dag + L(" vraag je rond \(tijd) meestal \(routine.soort.naar) (\(routine.keer) keer in \(routine.weken) weken).",
                   " you usually ask \(routine.soort.naar) around \(tijd) (\(routine.keer) times in \(routine.weken) weeks).",
                   " fragst du gegen \(tijd) meistens \(routine.soort.naar) (\(routine.keer)-mal in \(routine.weken) Wochen).")
  }
}

/// Het rekenwerk, zonder opslag: makkelijk te toetsen.
enum PatroonRegels {
  static let minWeken = 3, minKeer = 4, minVastheid = 0.6
  static let maxDagen = 90.0, maxGebeurtenissen = 3_000

  /// Werkdag volgens de kalender van het toestel (zaterdag en zondag zijn weekend).
  static func werkdag(_ d: Date, _ k: Calendar) -> Bool { !k.isDateInWeekend(d) }
  static func minuut(_ d: Date, _ k: Calendar) -> Int { let c = k.dateComponents([.hour, .minute], from: d); return (c.hour ?? 0) * 60 + (c.minute ?? 0) }

  /// Gemiddelde op de klok en hoe dicht de tijden erbij liggen (circulaire statistiek: 23:50 en 0:10 liggen naast elkaar).
  static func klok(_ minuten: [Int]) -> (minuut: Int, vastheid: Double) {
    guard !minuten.isEmpty else { return (0, 0) }
    let hoeken = minuten.map { Double($0) / 1_440 * 2 * .pi }
    let x = hoeken.map(cos).reduce(0, +) / Double(hoeken.count), y = hoeken.map(sin).reduce(0, +) / Double(hoeken.count)
    var gem = atan2(y, x); if gem < 0 { gem += 2 * .pi }
    return (Int((gem / (2 * .pi) * 1_440).rounded()) % 1_440, (x * x + y * y).squareRoot())
  }

  /// De routines uit je vragen (alleen bron .vraag en .aangenomen tellen als "je deed het").
  static func routines(_ g: [PatroonGebeurtenis], nu: Date, kalender k: Calendar = .current) -> [Routine] {
    let recent = g.filter { $0.bron != .weggeklikt && $0.wanneer <= nu && nu.timeIntervalSince($0.wanneer) <= maxDagen * 86_400 }
    var uit: [Routine] = []
    for soort in PatroonSoort.allCases {
      for wd in [true, false] {
        let deze = recent.filter { $0.soort == soort && werkdag($0.wanneer, k) == wd }
        // Eén keer per dag telt: drie keer agenda op één ochtend is één ochtend.
        var perDag: [DateComponents: Date] = [:]
        for e in deze { let d = k.dateComponents([.year, .month, .day], from: e.wanneer); if perDag[d] == nil || e.wanneer < perDag[d]! { perDag[d] = e.wanneer } }
        let dagen = Array(perDag.values)
        let weken = Set(dagen.map { k.dateComponents([.yearForWeekOfYear, .weekOfYear], from: $0) }).count
        guard dagen.count >= minKeer, weken >= minWeken else { continue }
        let (m, r) = klok(dagen.map { minuut($0, k) })
        guard r >= minVastheid else { continue }
        uit.append(Routine(soort: soort, werkdag: wd, minuut: m, vastheid: r, keer: dagen.count, weken: weken))
      }
    }
    return uit.sorted { $0.vastheid * Double($0.keer) > $1.vastheid * Double($1.keer) }
  }

  /// Het voorstel voor nu, of nil.
  static func voorstel(_ g: [PatroonGebeurtenis], nu: Date, kalender k: Calendar = .current) -> PatroonVoorstel? {
    let g = g.filter { $0.wanneer <= nu }   // alleen wat al gebeurde
    // Eerste week: alleen kijken.
    guard let eerste = g.map(\.wanneer).min(), nu.timeIntervalSince(eerste) >= 7 * 86_400 else { return nil }
    let wd = werkdag(nu, k), nuMin = minuut(nu, k)
    for r in routines(g, nu: nu, kalender: k) where r.werkdag == wd {
      var verschil = nuMin - r.minuut
      if verschil > 720 { verschil -= 1_440 } else if verschil < -720 { verschil += 1_440 }
      guard (-15...45).contains(verschil) else { continue }
      let vandaag = g.filter { $0.soort == r.soort && k.isDate($0.wanneer, inSameDayAs: nu) }
      // Vandaag al gedaan of al weggeklikt: niet nog eens.
      guard !vandaag.contains(where: { $0.bron != .vraag || abs(minuut($0.wanneer, k) - r.minuut) <= 90 }) else { continue }
      // Twee van de laatste drie voorstellen weggeklikt: 14 dagen stil.
      let antwoorden = g.filter { $0.soort == r.soort && $0.bron != .vraag }.sorted { $0.wanneer > $1.wanneer }.prefix(3)
      if antwoorden.filter({ $0.bron == .weggeklikt }).count >= 2,
         let laatste = antwoorden.first(where: { $0.bron == .weggeklikt }), nu.timeIntervalSince(laatste.wanneer) < 14 * 86_400 { continue }
      return PatroonVoorstel(routine: r)
    }
    return nil
  }

  /// Bijhouden: oud en te veel eruit.
  static func bijgewerkt(_ g: [PatroonGebeurtenis], nu: Date) -> [PatroonGebeurtenis] {
    Array(g.filter { nu.timeIntervalSince($0.wanneer) <= maxDagen * 86_400 }.suffix(maxGebeurtenissen))
  }
}

/// De opslag op het toestel. Eén gedeelde lijst, bewaard als JSON in Application Support/Melo.
@MainActor final class Patronen: ObservableObject {
  static let gedeeld = Patronen()
  nonisolated static let instelling = "patronenAan"
  /// Standaard aan; uit in Instellingen › Privacy.
  nonisolated static var aan: Bool { UserDefaults.standard.object(forKey: instelling) as? Bool ?? true }

  @Published private(set) var voorstel: PatroonVoorstel?
  private var lijst: [PatroonGebeurtenis]

  nonisolated static var bestand: URL { URL.applicationSupportDirectory.appending(path: "Melo/patronen.json") }

  private init() {
    lijst = (try? Data(contentsOf: Self.bestand)).flatMap { try? JSONDecoder().decode([PatroonGebeurtenis].self, from: $0) } ?? []
  }

  /// Je stelde een vraag (alleen je eigen woorden, getypt of gezegd). Alleen de soort en het tijdstip gaan in de lijst.
  func zag(_ tekst: String, nu: Date = Date()) {
    guard Self.aan, let s = PatroonSoort.van(tekst) else { return }
    voegToe(PatroonGebeurtenis(soort: s, wanneer: nu, bron: .vraag))
  }
  func aangenomen(_ v: PatroonVoorstel) { voegToe(PatroonGebeurtenis(soort: v.routine.soort, wanneer: Date(), bron: .aangenomen)) }
  func weggeklikt(_ v: PatroonVoorstel) { voegToe(PatroonGebeurtenis(soort: v.routine.soort, wanneer: Date(), bron: .weggeklikt)) }

  /// Opnieuw kijken of er nu een voorstel is (bij het openen van het startscherm).
  func ververs(nu: Date = Date()) { voorstel = Self.aan ? PatroonRegels.voorstel(lijst, nu: nu) : nil }

  /// Alles weg (Instellingen › Privacy › Wis wat Melo leerde, en Gegevens wissen).
  func wis() {
    lijst = []; voorstel = nil
    if Droog.aan { return }   // proef: alleen in het geheugen
    try? FileManager.default.removeItem(at: Self.bestand)
  }

  private func voegToe(_ e: PatroonGebeurtenis) {
    lijst = PatroonRegels.bijgewerkt(lijst + [e], nu: e.wanneer)
    ververs(nu: e.wanneer)
    if Droog.aan { return }   // proef: alleen in het geheugen
    let l = lijst, b = Self.bestand
    Task.detached(priority: .utility) {
      try? FileManager.default.createDirectory(at: b.deletingLastPathComponent(), withIntermediateDirectories: true)
      try? JSONEncoder().encode(l).write(to: b, options: [.atomic, .completeFileProtection])
    }
  }
}
