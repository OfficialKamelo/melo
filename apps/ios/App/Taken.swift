// Melo-taken (Melo Pro; 22 okt: "die ai agents wil ik voor melo", zoals Instinct maar op de iPhone).
// Een taak is een doel dat Melo vasthoudt. De app kent de stappen en voert ze uit; het model vult alleen tekst in. Dat is de
// harness uit docs/melo-ios/TAKEN.md: het kleine model rekent slecht en kiest tools onbetrouwbaar (toets 22 okt), dus de app
// kiest de soort, rekent de tijden uit, zoekt de vrije tijd en kijkt het werk van het model na.
// Vier soorten: overzicht (wat staat er vandaag), inplannen (N keer iets in je vrije tijd), terugblik (je week), vraag (een
// vaste vraag op een vast moment). Eenmalig, elke dag of elke week.
// Dit bestand: de taak zelf en de stappen, zonder scherm of opslag (die staan in TakenLijst.swift), zodat toets-taken.swift
// het los kan toetsen met de echte AI. Alles op de iPhone: EventKit en de AI van Apple. Niets gaat naar Kamelo.
import Foundation
import EventKit
import FoundationModels

enum TaakSoort: String, Codable, Sendable, CaseIterable { case overzicht, inplannen, terugblik, vraag }
enum Herhaling: String, Codable, Sendable { case eenmalig, dagelijks, wekelijks }

/// Een moment dat Melo wil inplannen. Na "Zet erin" staat de afspraak in Agenda; `afspraak` is dan haar id om na te kijken.
struct Moment: Codable, Equatable, Identifiable, Sendable {
  var id = UUID()
  var titel: String
  var begin: Date
  var minuten: Int
  var afspraak: String?
}

/// Eén regel in "Wat Melo deed".
struct Logregel: Codable, Equatable, Identifiable, Sendable {
  enum Soort: String, Codable, Sendable { case gedaan, wacht, mislukt, nagekeken }
  var id = UUID()
  var tijd = Date()
  var soort: Soort
  var tekst: String
}

extension Logregel {
  init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    id = c.of(.id, UUID()); tijd = c.of(.tijd, Date()); soort = c.of(.soort, .gedaan)
    tekst = try c.decode(String.self, forKey: .tekst)
  }
}

struct Taak: Codable, Equatable, Identifiable, Sendable {
  enum Stand: String, Codable, Sendable { case gepland, bezig, wachtOpJou, klaar, mislukt }
  var id = UUID()
  /// Wat de gebruiker vroeg, in zijn eigen woorden.
  var doel: String
  var titel: String
  var soort: TaakSoort
  var herhaling: Herhaling
  var uur: Int
  var minuut: Int
  /// Bij elke week: 1 = zondag … 7 = zaterdag, zoals Calendar.
  var weekdag: Int
  var activiteit = ""
  var aantal = 1
  var minuten = 60
  /// Inplannen en terugblik: vanaf welke dag (0 = vandaag) en hoeveel dagen.
  var vanaf = 0
  var dagen = 7
  /// Soort vraag: wat Melo elke keer beantwoordt.
  var vraag = ""
  var gemaakt = Date()
  /// Wanneer de taak weer moet draaien. nil: niet meer (eenmalig en gedaan).
  var volgende: Date?
  var stand: Stand = .gepland {
    didSet { if stand == .bezig { if oldValue != .bezig { bezigSinds = Date() } } else { bezigSinds = nil } }
  }
  /// Sinds wanneer de taak bezig is (D-13). Stopt iOS de app midden in een taak, dan zet TakenLijst.laad hem na 10 minuten
  /// op mislukt; anders bleef hij voor altijd bezig en draaide een dagelijkse taak nooit meer.
  var bezigSinds: Date? = nil
  /// Wacht op jou: de momenten op de kaart en in de melding.
  var voorstel: [Moment] = []
  /// De laatste uitkomst, zoals in de melding.
  var uitkomst: String?
  var log: [Logregel] = []
  /// Welke keuze uit Automatiseringen (NieuweAutomatisering.Keuze.id) en wat je daar aanvinkte, om later te wijzigen.
  var keuze: String? = nil
  var opties: [String]? = nil
  /// Je schema bij inplannen (31 okt: "push, pull, legs"): de momenten krijgen om de beurt deze namen.
  var schema: [String]? = nil
}

/// Soepel lezen (D-02, Gedeeld/SoepelLezen.swift). Een veld dat een oudere bouw nog niet had, krijgt zijn standaard; een
/// onbekende stand (uit een nieuwere bouw) wordt gepland. Alleen zonder doel, soort of herhaling valt een taak weg (die staat
/// dan in taken.json.kapot).
extension Taak {
  init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    id = c.of(.id, UUID())
    doel = try c.decode(String.self, forKey: .doel)
    titel = c.of(.titel, doel)
    soort = try c.decode(TaakSoort.self, forKey: .soort)
    herhaling = try c.decode(Herhaling.self, forKey: .herhaling)
    uur = c.of(.uur, 8); minuut = c.of(.minuut, 0); weekdag = c.of(.weekdag, 2)
    activiteit = c.of(.activiteit, ""); aantal = c.of(.aantal, 1); minuten = c.of(.minuten, 60)
    vanaf = c.of(.vanaf, 0); dagen = c.of(.dagen, 7); vraag = c.of(.vraag, ""); gemaakt = c.of(.gemaakt, Date())
    volgende = c.misschien(.volgende); stand = c.of(.stand, .gepland); bezigSinds = c.misschien(.bezigSinds)
    voorstel = c.soepel(.voorstel) ?? []; uitkomst = c.misschien(.uitkomst); log = c.soepel(.log) ?? []
    keuze = c.misschien(.keuze); opties = c.misschien(.opties); schema = c.misschien(.schema)
  }
}

/// Een afspraak uit Agenda, alleen wat Melo nodig heeft.
struct Afspraak: Sendable, Equatable {
  var begin: Date
  var eind: Date
  var titel: String
  var heleDag = false
  /// De plek uit Agenda (voor de afspraakkaart, App/ActieKaarten.swift).
  var plek = ""
}

struct AgendaDag: Sendable {
  var dag: Date
  var afspraken: [Afspraak]
  var vrij: [DateInterval]
}

enum Taken {
  // MARK: herkennen (de app, niet het model)

  private static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }
  private static let weekdagen = "maandag|dinsdag|woensdag|donderdag|vrijdag|zaterdag|zondag|monday|tuesday|wednesday|thursday|friday|saturday|sunday|montag|dienstag|mittwoch|donnerstag|freitag|samstag|sonntag"
  /// "elke ochtend", "iedere zondag", "every morning", "jeden Morgen", "dagelijks", "weekly".
  static let herhaal = try! NSRegularExpression(pattern: "(?<!\\p{L})(elke|iedere|ieder|every|each|jeden|jede|jedes)\\s+(dag|ochtend|morgen|middag|avond|week|werkdag|day|morning|afternoon|evening|night|week|weekday|tag|mittag|abend|woche|werktag|\(weekdagen))|(?<!\\p{L})(dagelijks|wekelijks|daily|weekly|täglich|wöchentlich)(?!\\p{L})", options: [.caseInsensitive])
  static let week = try! NSRegularExpression(pattern: "(?<!\\p{L})(elke|iedere|ieder|every|each|jeden|jede|jedes)\\s+(week|woche|\(weekdagen))|(?<!\\p{L})(wekelijks|weekly|wöchentlich)(?!\\p{L})", options: [.caseInsensitive])
  /// "drie keer", "3x", "twice", "dreimal".
  static let keer = try! NSRegularExpression(pattern: "(?<!\\p{L})(\\d|een|één|twee|drie|vier|vijf|zes|zeven|one|two|three|four|five|six|seven|ein|zwei|drei|vier|fünf|sechs|sieben)\\s*(x|keer|maal|times|mal)(?!\\p{L})|(?<!\\p{L})(twice|thrice|einmal|zweimal|dreimal|viermal|fünfmal)(?!\\p{L})", options: [.caseInsensitive])
  /// "waar ik tijd heb", "in my free time", "wenn ich Zeit habe".
  static let vrijeTijd = try! NSRegularExpression(pattern: "(waar|wanneer|als) ik tijd heb|(mijn|m'n) vrije tijd|tijd vrij|when i('m| am) free|when i have time|my free time|free (time|slot)|wenn ich zeit habe|wo ich zeit habe|meiner freizeit|freie zeit", options: [.caseInsensitive])
  // Hele woorden (8 nov): "trag" stond ook in "Vertrag", en "Ich arbeite … mit einem unbefristeten Vertrag. Mein Chef hat mich
  // fristlos gekündigt, weil ich einmal zu spät war. Darf er das?" werd een taak "Gekündigt einplanen" (evaluatieset, V02).
  static let planWoord = try! NSRegularExpression(pattern: "(?<!\\p{L})(plan\\p{L}*|schedul\\p{L}*|einplanen|planen|trag|zet|put|book|agenda|kalender|calendar|zoek\\p{L}*|find|such\\p{L}*)(?!\\p{L})", options: [.caseInsensitive])
  static let expliciet = try! NSRegularExpression(pattern: "(maak|nieuwe|geef melo) (een )?taak|(new|create a|give melo a) task|neue aufgabe", options: [.caseInsensitive])
  static let terugblikWoorden = try! NSRegularExpression(pattern: "terugblik|vooruitblik|wat (heb ik|ik) .{0,25}(gepland|gedaan|staan|heb)|wat staat er .{0,15}(deze|komende|volgende) week|weekoverzicht|(komende|volgende|deze) week|(this|next|coming) week|look back|week ahead|what i('ve| have) (planned|done)|what'?s (planned|on) (this|next) week|weekly review|rückblick|was (ich|habe ich|hab ich) .{0,30}(geplant|gemacht|vor)|(kommende|nächste|diese) woche|was steht .{0,15}(diese|nächste|kommende) woche|wochenüberblick", options: [.caseInsensitive])
  /// "dagoverzicht" stond er niet in (simulator 27 okt): "geef me elke ochtend om 8 een dagoverzicht" werd een vaste vraag, en
  /// het model verzon een dag ("06:00 Ontwaak…") zonder in de agenda te kijken.
  static let overzichtWoorden = try! NSRegularExpression(pattern: "wat staat er|wat heb ik|agenda|kalender|planning|calendar|schedule|what'?s on|what do i have|was steht|was habe ich|termine|dagoverzicht|overzicht van (mijn|de|m'n) dag|mijn dag|daily overview|day overview|overview of my day|my day|tagesüberblick|tagesübersicht|mein tag|meinen tag", options: [.caseInsensitive])

  /// Is dit een taak (iets dat Melo vasthoudt en later of in stappen doet), en geen gewone vraag?
  static func isTaak(_ t: String) -> Bool {
    treft(expliciet, t) || treft(herhaal, t) || ((treft(keer, t) || treft(vrijeTijd, t)) && (treft(planWoord, t) || treft(vrijeTijd, t)))
  }

  static func soort(_ t: String) -> TaakSoort {
    if treft(keer, t) || treft(vrijeTijd, t) { return .inplannen }
    if treft(terugblikWoorden, t) { return .terugblik }
    if treft(overzichtWoorden, t) { return .overzicht }
    return .vraag
  }

  static func herhaling(_ t: String) -> Herhaling { treft(week, t) ? .wekelijks : treft(herhaal, t) ? .dagelijks : .eenmalig }

  /// Het uur en de minuut uit de tekst ("om 7:30", "at 7 pm", "um 19 Uhr", "7.30"), anders uit het dagdeel ("elke avond").
  static func tijd(_ t: String, soort: TaakSoort) -> (Int, Int) {
    let s = t.lowercased()
    func eerste(_ p: String) -> [String]? {
      guard let r = try? NSRegularExpression(pattern: p, options: [.caseInsensitive]),
            let m = r.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) else { return nil }
      return (0..<m.numberOfRanges).map { i in Range(m.range(at: i), in: s).map { String(s[$0]) } ?? "" }
    }
    let pm = s.range(of: "(?<!\\p{L})(pm|p\\.m\\.)(?!\\p{L})", options: .regularExpression) != nil
    if let g = eerste("(?<![\\d:.])([01]?\\d|2[0-3])[:.]([0-5]\\d)(?!\\d)"), let u = Int(g[1]), let m = Int(g[2]) { return (pm && u < 12 ? u + 12 : u, m) }
    if let g = eerste("(?<!\\p{L})(om|at|um|rond|around|gegen)\\s+([01]?\\d|2[0-3])(?![\\d:.])"), let u = Int(g[2]) { return (pm && u < 12 ? u + 12 : u, 0) }
    if let g = eerste("(?<!\\d)([01]?\\d|2[0-3])\\s*(uur|uhr|o'?clock|am|pm)(?!\\p{L})"), let u = Int(g[1]) { return (pm && u < 12 ? u + 12 : u, 0) }
    if s.range(of: "ochtend|morgens|(?<!\\p{L})morgen(?!\\p{L})|morning|früh", options: .regularExpression) != nil,
       s.range(of: "elke morgen|iedere morgen|jeden morgen|ochtend|morning|früh|morgens", options: .regularExpression) != nil { return (7, 30) }
    if s.range(of: "middag|afternoon|mittag", options: .regularExpression) != nil { return (12, 30) }
    if s.range(of: "avond|evening|tonight|night|abend", options: .regularExpression) != nil { return (19, 0) }
    switch soort {
    case .overzicht: return (7, 30)
    case .terugblik: return (19, 0)
    case .inplannen, .vraag: return (8, 0)
    }
  }

  /// 1 = zondag … 7 = zaterdag. Geen dag in de tekst: zondag voor een terugblik, anders maandag.
  static func weekdag(_ t: String, soort: TaakSoort) -> Int {
    let s = t.lowercased()
    let namen: [[String]] = [["zondag", "sunday", "sonntag"], ["maandag", "monday", "montag"], ["dinsdag", "tuesday", "dienstag"],
                             ["woensdag", "wednesday", "mittwoch"], ["donderdag", "thursday", "donnerstag"],
                             ["vrijdag", "friday", "freitag"], ["zaterdag", "saturday", "samstag"]]
    for (i, n) in namen.enumerated() where n.contains(where: { s.contains($0) }) { return i + 1 }
    return soort == .terugblik ? 1 : 2
  }

  /// "drie keer" → 3. Niets gevonden: 1.
  static func aantal(_ t: String) -> Int {
    let s = t.lowercased()
    let woorden: [String: Int] = ["een": 1, "één": 1, "one": 1, "ein": 1, "einmal": 1, "twee": 2, "two": 2, "zwei": 2, "twice": 2, "zweimal": 2,
                                  "drie": 3, "three": 3, "drei": 3, "thrice": 3, "dreimal": 3, "vier": 4, "four": 4, "viermal": 4,
                                  "vijf": 5, "five": 5, "fünf": 5, "fünfmal": 5, "zes": 6, "six": 6, "sechs": 6, "zeven": 7, "seven": 7, "sieben": 7]
    guard let m = keer.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)), let r = Range(m.range, in: s) else {
      // "three workouts", "drie sportmomenten": het eerste telwoord (geen lidwoord "een", geen tijd als "7:30").
      for (w, n) in woorden where n > 1 && s.range(of: "(?<!\\p{L})" + w + "(?!\\p{L})", options: .regularExpression) != nil { return n }
      if let r = s.range(of: "(?<![\\d:.])[2-7](?![\\d:.])(?!\\s*(uur|uhr|o'?clock|am|pm))", options: .regularExpression), let n = Int(s[r]) { return n }
      return 1
    }
    let stuk = String(s[r])
    if let n = stuk.first(where: \.isNumber).flatMap({ Int(String($0)) }) { return max(1, min(n, 7)) }
    for (w, n) in woorden where stuk.range(of: "(?<!\\p{L})" + w + "(?!\\p{L})", options: .regularExpression) != nil { return n }
    return 1
  }

  /// "een half uur" → 30, "45 minuten" → 45, "anderhalf uur" → 90. Niets: een uur.
  static func minuten(_ t: String) -> Int {
    let s = t.lowercased()
    if s.range(of: "anderhalf uur|an hour and a half|1[.,]5 (uur|hours?|stunden)|eineinhalb stunden|anderthalb stunden", options: .regularExpression) != nil { return 90 }
    if s.range(of: "half uur|half an hour|halbe stunde", options: .regularExpression) != nil { return 30 }
    if let r = s.range(of: "(\\d{1,3})\\s*(min|minuten|minutes|mins)(?!\\p{L})", options: .regularExpression),
       let n = Int(s[r].prefix(while: \.isNumber)) { return max(15, min(n, 240)) }
    if let r = s.range(of: "(\\d)\\s*(uur|hours?|stunden?)(?!\\p{L})", options: .regularExpression),
       let n = Int(s[r].prefix(while: \.isNumber)) { return max(15, min(n * 60, 240)) }
    return 60
  }

  /// Welke dagen: "deze week" (tot en met zondag), "volgende week" (maandag tot en met zondag), anders zeven dagen vanaf vandaag.
  static func periode(_ t: String, nu: Date = Date()) -> (vanaf: Int, dagen: Int) {
    let s = t.lowercased(), k = Calendar.current
    let wd = k.component(.weekday, from: nu)            // 1 = zondag
    let totZondag = (8 - wd) % 7                         // zondag: 0
    if s.range(of: "volgende week|next week|nächste woche|naechste woche|komende week", options: .regularExpression) != nil {
      return (totZondag + 1, 7)
    }
    if s.range(of: "deze week|this week|diese woche", options: .regularExpression) != nil { return (0, totZondag + 1) }
    return (0, 7)
  }

  // MARK: van doel naar taak

  /// Wat het model invult. Geen voorbeelden in de @Guide-teksten: het kleine model neemt ze letterlijk over (22 okt).
  @Generable struct Invulling {
    @Guide(description: "A short name for this task in the user's language, two or three words")
    var titel: String
    @Guide(description: "Only if the user wants to schedule an activity: that activity in one or two words in the user's language, as a noun or the base form of the verb. Otherwise empty")
    var activiteit: String
  }

  /// De route (2 dec): de app zet hier Klusroute.lijn neer (App/AltijdKluis.swift); los, zodat de toetsen zonder de app bouwen.
  /// Met Melo Cloud of je eigen AI een lijn: dan doet dat model het, nooit het model op dit toestel; nil: het model op dit toestel.
  nonisolated(unsafe) static var lijn: @Sendable () -> (@Sendable (String, String) async throws -> String)? = { nil }

  /// De woorden van het model, via de gekozen route (Klusroute, 2 dec): met Melo Cloud of je eigen AI als JSON van dat model,
  /// anders het model van Apple. Nil: de app vult de standaardwoorden in.
  @MainActor static func invulling(_ doel: String) async -> Invulling? {
    let instructies = L(
      "Je vult een taak in voor Melo, een assistent op de iPhone. Gebruik alleen woorden uit het verzoek van de gebruiker. Schrijf in het Nederlands.",
      "You fill in a task for Melo, an assistant on the iPhone. Only use words from the user's request. Write in English.",
      "Du füllst eine Aufgabe für Melo aus, einen Assistenten auf dem iPhone. Nutze nur Wörter aus der Bitte des Nutzers. Schreib auf Deutsch.")
    if let l = lijn() {
      guard let a = try? await l(instructies + " Reply with only JSON: {\"titel\": a short name for this task, two or three words, \"activiteit\": only if the user wants to schedule an activity, that activity in one or two words as a noun or the base form of the verb, otherwise empty}.", doel),
            let b = a.firstIndex(of: "{"), let e = a.lastIndex(of: "}"), b < e,
            let j = (try? JSONSerialization.jsonObject(with: Data(a[b...e].utf8))) as? [String: Any] else { return nil }
      return Invulling(titel: j["titel"] as? String ?? "", activiteit: j["activiteit"] as? String ?? "")
    }
    return try? await LanguageModelSession(instructions: instructies)
      .respond(to: doel, generating: Invulling.self, options: GenerationOptions(temperature: 0.2)).content
  }

  /// Maakt van een doel een taak. De app kiest soort, tijd, dag, aantal en duur; het model alleen de woorden.
  @MainActor static func maak(_ doel: String, nu: Date = Date()) async -> Taak {
    let soort = soort(doel), herhaling = herhaling(doel), (u, m) = tijd(doel, soort: soort), p = periode(doel, nu: nu)
    var t = Taak(doel: doel, titel: standaardTitel(soort), soort: soort, herhaling: herhaling, uur: u, minuut: m, weekdag: weekdag(doel, soort: soort))
    t.aantal = soort == .inplannen ? aantal(doel) : 1
    t.minuten = minuten(doel)
    t.vanaf = p.vanaf; t.dagen = p.dagen
    if soort == .terugblik && herhaling == .wekelijks { t.vanaf = 1; t.dagen = 7 }   // zondagavond: de week die komt
    if let i = await invulling(doel) {
      let titel = i.titel.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
      let act = i.activiteit.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
      // "Schedule workouts": het werkwoord van het verzoek eraf.
      let woorden = act.split(separator: " ").map(String.init)
      let zonderPlan = woorden.count > 1 && treft(planWoord, woorden[0]) ? woorden.dropFirst().joined(separator: " ") : act
      if soort == .inplannen, !zonderPlan.isEmpty, zonderPlan.count <= 30 { t.activiteit = zonderPlan.prefix(1).uppercased() + zonderPlan.dropFirst() }
      if soort == .vraag, !titel.isEmpty, titel.count <= 32 { t.titel = titel }
    }
    if soort == .inplannen {
      if t.activiteit.isEmpty { t.activiteit = activiteitUit(doel) ?? L("Tijd voor jezelf", "Time for you", "Zeit für dich") }
      t.titel = t.activiteit + " " + L("inplannen", "scheduling", "einplanen")
    }
    // De vaste vraag: de woorden van de gebruiker zonder het moment, niet die van het model (dat schreef soms in een andere
    // taal, toets 22 okt).
    if soort == .vraag { t.vraag = String(zonderMoment(doel).prefix(200)) }
    t.volgende = volgende(t, na: nu)
    return t
  }

  /// De vaste vraag zonder het wanneer: "Geef me elke avond om 22 uur een tip" → "Geef me een tip". Anders antwoordt Melo
  /// elke avond over de planning in plaats van met de tip (toets 22 okt).
  static func zonderMoment(_ t: String) -> String {
    var s = t
    let delen = ["(?<!\\p{L})(elke|iedere|ieder|every|each|jeden|jede|jedes)\\s+\\p{L}+", "(?<!\\p{L})(dagelijks|wekelijks|daily|weekly|täglich|wöchentlich)(?!\\p{L})",
                 "(?<!\\p{L})(om|at|um|rond|around|gegen)\\s+\\d{1,2}([:.]\\d{2})?(\\s*(uur|uhr|o'?clock|am|pm|p\\.m\\.|a\\.m\\.))?", "(?<!\\d)\\d{1,2}[:.]\\d{2}(?!\\d)"]
    for p in delen { s = s.replacingOccurrences(of: p, with: " ", options: [.regularExpression, .caseInsensitive]) }
    s = s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
      .replacingOccurrences(of: "\\s+([,.:;!?])", with: "$1", options: .regularExpression)
      .trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ":,;-–")))
    guard s.count >= 4 else { return t }
    return s.prefix(1).uppercased() + s.dropFirst()
  }

  /// Zonder model: het woord na "keer" of "x" ("drie keer sporten").
  static func activiteitUit(_ t: String) -> String? {
    guard let m = keer.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), let r = Range(m.range, in: t) else { return nil }
    let stop: Set<String> = ["per", "in", "op", "a", "de", "het", "een", "an", "the", "die", "der", "das", "pro", "deze", "this", "diese", "week", "woche", "voor", "for", "für", "naar", "to", "zu", "gaan", "go", "ein", "eine", "uur", "hour", "stunde"]
    let woord = t[r.upperBound...].split(whereSeparator: { !$0.isLetter }).map(String.init).first { !stop.contains($0.lowercased()) && $0.count > 2 }
    return woord.map { $0.prefix(1).uppercased() + $0.dropFirst() }
  }

  static func standaardTitel(_ s: TaakSoort) -> String {
    switch s {
    case .overzicht: L("Dagoverzicht", "Daily overview", "Tagesüberblick")
    case .inplannen: L("Inplannen", "Scheduling", "Einplanen")
    case .terugblik: L("Weekoverzicht", "Week overview", "Wochenüberblick")
    case .vraag: L("Vaste vraag", "Regular question", "Feste Frage")
    }
  }

  /// Het volgende moment na `nu`. Eenmalig: nil (de app doet hem meteen).
  static func volgende(_ t: Taak, na nu: Date) -> Date? {
    var c = DateComponents(); c.hour = t.uur; c.minute = t.minuut; c.second = 0
    switch t.herhaling {
    case .eenmalig: return nil
    case .dagelijks: break
    case .wekelijks: c.weekday = t.weekdag
    }
    // Tien minuten terug zoeken: anders sloeg een tik om 07:03 de verschoven beurt van 07:07 van vandaag over.
    var na = nu.addingTimeInterval(-600)
    for _ in 0..<3 {
      guard let d = Calendar.current.nextDate(after: na, matching: c, matchingPolicy: .nextTime) else { return nil }
      let m = d.addingTimeInterval(spreiding(op: d))
      if m > nu { return m }
      na = d
    }
    return nil
  }

  /// 0 tot 10 minuten later, vast per toestel en per dag (schaal 29 nov): zo vragen niet alle gebruikers om 07:00 tegelijk.
  static func spreiding(op dag: Date, zaad: UInt64 = Taken.toestelZaad) -> TimeInterval {
    let d = Calendar.current.ordinality(of: .day, in: .era, for: dag) ?? 0
    var x = zaad ^ (UInt64(truncatingIfNeeded: d) &* 0x9E3779B97F4A7C15)
    x ^= x >> 33; x = x &* 0xff51afd7ed558ccd; x ^= x >> 33
    return TimeInterval(x % 600)
  }
  static var toestelZaad: UInt64 {
    let k = "melo.spreiding"
    if let s = UserDefaults.standard.string(forKey: k), let z = UInt64(s) { return z }
    let z = UInt64.random(in: 1...UInt64.max); UserDefaults.standard.set(String(z), forKey: k); return z
  }

  /// Vanaf wanneer het volgende moment telt na een run. Een run tot 10 minuten vóór het geplande moment (doeWatKlaarStaat)
  /// was dat moment: anders deed Melo het om 17:25 en om 17:30 nog eens (18 nov). Nu doen ruim ervoor telt niet mee.
  static func naRun(_ t: Taak, nu: Date = Date()) -> Date {
    guard let v = t.volgende, v > nu, v <= nu.addingTimeInterval(10 * 60) else { return nu }
    return v
  }

  /// "Elke dag om 07:30", "Elke zondag om 19:00", "Eenmalig".
  static func wanneer(_ t: Taak) -> String {
    let tijd = String(format: "%02d:%02d", t.uur, t.minuut)
    switch t.herhaling {
    case .eenmalig: return L("Eenmalig", "Once", "Einmalig")
    case .dagelijks: return L("Elke dag om \(tijd)", "Every day at \(tijd)", "Jeden Tag um \(tijd)")
    case .wekelijks:
      let f = DateFormatter(); f.locale = MeloTaal.nu.locale
      let dag = f.weekdaySymbols[(t.weekdag - 1 + 7) % 7]
      return L("Elke \(dag) om \(tijd)", "Every \(dag) at \(tijd)", "Jeden \(dag) um \(tijd)")
    }
  }

  /// Wat Melo gaat doen, in stappen, voor de kaart.
  static func stappen(_ t: Taak) -> [String] {
    switch t.soort {
    case .overzicht: return [L("Kijkt in je agenda", "Checks your calendar", "Schaut in deinen Kalender"),
                             L("Vat je dag samen en kijkt dat na", "Sums up your day and checks it", "Fasst deinen Tag zusammen und prüft das"),
                             L("Stuurt je een melding", "Sends you a notification", "Schickt dir eine Mitteilung")]
    case .inplannen: return [L("Zoekt vrije tijd in je agenda", "Finds free time in your calendar", "Sucht freie Zeit in deinem Kalender")]
                         + ((t.schema ?? []).isEmpty ? [] : [L("Om de beurt: ", "Taking turns: ", "Abwechselnd: ") + (t.schema ?? []).joined(separator: ", ")]) + [
                             L("Kiest \(t.aantal) \(t.aantal == 1 ? "moment" : "momenten") van \(t.minuten) min", "Picks \(t.aantal) \(t.aantal == 1 ? "slot" : "slots") of \(t.minuten) min", "Wählt \(t.aantal) \(t.aantal == 1 ? "Termin" : "Termine") à \(t.minuten) Min."),
                             L("Vraagt jou eerst", "Asks you first", "Fragt dich zuerst"),
                             L("Kijkt na of ze in Agenda staan", "Checks they’re in Calendar", "Prüft, ob sie im Kalender stehen")]
    case .terugblik: return [L("Kijkt wat er die week staat", "Checks what’s on that week", "Schaut, was in der Woche ansteht"),
                             L("Vat het samen en kijkt dat na", "Sums it up and checks it", "Fasst es zusammen und prüft das"),
                             L("Stuurt je een melding", "Sends you a notification", "Schickt dir eine Mitteilung")]
    case .vraag: return [L("Beantwoordt: ", "Answers: ", "Beantwortet: ") + t.vraag,
                         L("Stuurt je een melding", "Sends you a notification", "Schickt dir eine Mitteilung")]
    }
  }

  // MARK: agenda

  static func uur(_ d: Date) -> String {
    let c = Calendar.current.dateComponents([.hour, .minute], from: d)
    return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
  }

  /// De vrije stukken tussen 8:00 en 22:00 (vanaf `nu` als dat later is), tussen de afspraken door.
  static func vrij(_ afspraken: [Afspraak], dag: Date, nu: Date) -> [DateInterval] {
    let k = Calendar.current
    guard let van0 = k.date(bySettingHour: 8, minute: 0, second: 0, of: dag),
          let tot = k.date(bySettingHour: 22, minute: 0, second: 0, of: dag) else { return [] }
    var vanaf = max(van0, nu)
    var uit: [DateInterval] = []
    for a in afspraken.filter({ !$0.heleDag }).sorted(by: { $0.begin < $1.begin }) {
      guard a.eind > vanaf else { continue }
      if a.begin > vanaf { uit.append(DateInterval(start: vanaf, end: min(a.begin, tot))) }
      vanaf = max(vanaf, a.eind)
    }
    if tot > vanaf { uit.append(DateInterval(start: vanaf, end: tot)) }
    return uit.filter { $0.duration >= 15 * 60 }
  }

  /// De agenda van `dagen` dagen vanaf dag `vanaf` (0 = vandaag). Vraagt één keer leestoegang.
  nonisolated static func lees(vanaf: Int, dagen: Int, nu: Date = Date()) async throws -> [AgendaDag] {
    let winkel = EKEventStore()
    guard await Voorvraag.mag(.agenda), try await winkel.requestFullAccessToEvents() else { throw Plannen.Fout.geenToegang }
    let k = Calendar.current
    return (vanaf..<(vanaf + max(1, min(dagen, 14)))).compactMap { d in
      guard let dag = k.date(byAdding: .day, value: d, to: k.startOfDay(for: nu)), let morgen = k.date(byAdding: .day, value: 1, to: dag) else { return nil }
      let a = (Droog.nep ? [] : winkel.events(matching: winkel.predicateForEvents(withStart: dag, end: morgen, calendars: nil))).compactMap { e -> Afspraak? in
        guard let b = e.startDate, let ei = e.endDate else { return nil }
        return Afspraak(begin: b, eind: ei, titel: e.title ?? "", heleDag: e.isAllDay, plek: e.location ?? "")
      }.sorted { $0.begin < $1.begin }
      return AgendaDag(dag: dag, afspraken: a, vrij: vrij(a, dag: dag, nu: nu))
    }
  }

  /// Kiest `aantal` momenten van `minuten` in de vrije tijd, verspreid over de dagen; per dag hooguit één. Liefst tussen 18:00
  /// en 20:00 (na het werk), anders het eerste vrije kwartier. Het model rekent hier niet mee.
  static func kies(aantal: Int, minuten: Int, uit dagen: [AgendaDag]) -> [Date] {
    let k = Calendar.current, duur = TimeInterval(minuten * 60)
    func opKwartier(_ d: Date) -> Date {
      let m = k.component(.minute, from: d), s = k.component(.second, from: d)
      let erbij = (15 - m % 15) % 15
      return k.date(byAdding: .second, value: erbij * 60 - s, to: d) ?? d
    }
    let kandidaten: [Date] = dagen.compactMap { dag in
      for blok in dag.vrij {
        var s = max(blok.start, k.date(bySettingHour: 18, minute: 0, second: 0, of: dag.dag) ?? blok.start)
        s = opKwartier(s)
        if let laatst = k.date(bySettingHour: 20, minute: 0, second: 0, of: dag.dag), s <= laatst, s.addingTimeInterval(duur) <= blok.end { return s }
      }
      for blok in dag.vrij {
        let s = opKwartier(blok.start)
        if s.addingTimeInterval(duur) <= blok.end { return s }
      }
      return nil
    }
    guard aantal < kandidaten.count else { return kandidaten }
    if aantal <= 1 { return Array(kandidaten.prefix(1)) }
    let n = kandidaten.count - 1
    return (0..<aantal).map { kandidaten[Int((Double($0) * Double(n) / Double(aantal - 1)).rounded())] }
  }

  /// Een regel per dag voor het model en voor het nakijken.
  static func gegevens(_ dagen: [AgendaDag]) -> String {
    let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.dateFormat = "EEEE d MMMM"
    return dagen.map { d in
      let bezet = d.afspraken.map { $0.heleDag ? L("hele dag ", "all day ", "ganztägig ") + $0.titel : "\(uur($0.begin))–\(uur($0.eind)) \($0.titel)" }
      return f.string(from: d.dag) + ": " + (bezet.isEmpty ? L("niets gepland", "nothing planned", "nichts geplant") : bezet.joined(separator: "; "))
    }.joined(separator: "\n")
  }

  /// Zonder model: een korte, ware samenvatting. Ook de terugval als het model iets zegt dat niet in de agenda staat.
  static func zelf(_ dagen: [AgendaDag], soort: TaakSoort, morgen: Bool = false) -> String {
    if soort == .overzicht, let d = dagen.first {
      let a = d.afspraken
      if a.isEmpty { return morgen ? L("Je agenda is morgen leeg.", "Your calendar is empty tomorrow.", "Dein Kalender ist morgen leer.")
                                   : L("Je agenda is vandaag leeg.", "Your calendar is empty today.", "Dein Kalender ist heute leer.") }
      let eerste = a.first { !$0.heleDag }
      var s = morgen
        ? L("Morgen \(a.count == 1 ? "1 afspraak" : "\(a.count) afspraken").", "Tomorrow: \(a.count) \(a.count == 1 ? "event" : "events").", "Morgen \(a.count) \(a.count == 1 ? "Termin" : "Termine").")
        : L("Vandaag \(a.count == 1 ? "1 afspraak" : "\(a.count) afspraken").", "Today: \(a.count) \(a.count == 1 ? "event" : "events").", "Heute \(a.count) \(a.count == 1 ? "Termin" : "Termine").")
      if let e = eerste { s += " " + L("De eerste om \(uur(e.begin)): \(e.titel).", "First at \(uur(e.begin)): \(e.titel).", "Der erste um \(uur(e.begin)): \(e.titel).") }
      if let v = d.vrij.first(where: { $0.duration >= 3600 }) {
        s += " " + L("Vrij van \(uur(v.start)) tot \(uur(v.end)).", "Free from \(uur(v.start)) to \(uur(v.end)).", "Frei von \(uur(v.start)) bis \(uur(v.end)).")
      }
      return s
    }
    let n = dagen.reduce(0) { $0 + $1.afspraken.count }
    if n == 0 { return L("Er staat die week nog niets in je agenda.", "Nothing is in your calendar for that week yet.", "In der Woche steht noch nichts in deinem Kalender.") }
    let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.dateFormat = "EEEE"
    let druk = dagen.max { $0.afspraken.count < $1.afspraken.count }!
    let rustig = dagen.filter { $0.afspraken.isEmpty }.map { f.string(from: $0.dag) }
    var s = L("\(n) \(n == 1 ? "afspraak" : "afspraken") die week. Drukste dag: \(f.string(from: druk.dag)).",
              "\(n) \(n == 1 ? "event" : "events") that week. Busiest day: \(f.string(from: druk.dag)).",
              "\(n) \(n == 1 ? "Termin" : "Termine") in der Woche. Vollster Tag: \(f.string(from: druk.dag)).")
    if !rustig.isEmpty { s += " " + L("Niets gepland op ", "Nothing on ", "Nichts geplant am ") + rustig.prefix(3).joined(separator: ", ") + "." }
    return s
  }

  /// Nakijken (zoals Instinct "hallucination detection before acting"): elke tijd in de samenvatting moet in de agenda
  /// staan, en de samenvatting mag niet leeg of lang zijn. Zo niet, dan de samenvatting van de app zelf.
  static func klopt(_ s: String, met dagen: [AgendaDag]) -> Bool {
    let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
    guard t.count >= 8, t.count <= 420 else { return false }
    var bekend = Set<Int>()
    let k = Calendar.current
    func minuut(_ d: Date) -> Int { k.component(.hour, from: d) * 60 + k.component(.minute, from: d) }
    for d in dagen {
      for a in d.afspraken where !a.heleDag { bekend.insert(minuut(a.begin)); bekend.insert(minuut(a.eind)) }
      for v in d.vrij { bekend.insert(minuut(v.start)); bekend.insert(minuut(v.end)) }
    }
    // "6:30 PM", "9 AM": eerst naar 24 uur, dan nakijken zoals de rest.
    let ampm = try! NSRegularExpression(pattern: "(?<!\\d)(1[0-2]|0?[1-9])(?:[:.]([0-5]\\d))?\\s*(am|pm|a\\.m\\.|p\\.m\\.)", options: [.caseInsensitive])
    for m in ampm.matches(in: t, range: NSRange(t.startIndex..., in: t)) {
      guard let a = Range(m.range(at: 1), in: t), let p = Range(m.range(at: 3), in: t), var u = Int(t[a]) else { continue }
      let mi = Range(m.range(at: 2), in: t).flatMap { Int(t[$0]) } ?? 0
      if t[p].lowercased().hasPrefix("p") { u = u % 12 + 12 } else { u = u % 12 }
      if !bekend.contains(u * 60 + mi) { return false }
    }
    let r = try! NSRegularExpression(pattern: "(?<!\\d)([01]?\\d|2[0-3])[:.]([0-5]\\d)(?!\\d)(?!\\s*(am|pm|a\\.m\\.|p\\.m\\.))", options: [.caseInsensitive])
    for m in r.matches(in: t, range: NSRange(t.startIndex..., in: t)) {
      guard let a = Range(m.range(at: 1), in: t), let b = Range(m.range(at: 2), in: t), let u = Int(t[a]), let mi = Int(t[b]) else { continue }
      if !bekend.contains(u * 60 + mi) { return false }
    }
    // In de ik-vorm ("Vandaag werk ik", "mijn vrienden"): het model praat alsof het zijn eigen agenda is, en voegt dan dingen
    // toe (toets 22 okt). Melo spreekt jou aan.
    if t.range(of: "(?<!\\p{L})(ik|mijn|m'n|i|my|i'm|i’m|i've|ich|mein|meine|meinen|meinem|meiner)(?!\\p{L})", options: [.regularExpression, .caseInsensitive]) != nil { return false }
    // Dagen: elke genoemde dag hoort bij de taak, en een dag die "vrij", "rustig" of "niets" heet is ook echt leeg. Het model
    // schreef "vrijdag een hele dag vrij" terwijl er werk en een verjaardag stonden (toets 22 okt). Per zin en per komma.
    let f = DateFormatter(); f.locale = MeloTaal.nu.locale
    let namen = f.weekdaySymbols.map { $0.lowercased() }                  // 0 = zondag
    let erin = Set(dagen.map { k.component(.weekday, from: $0.dag) - 1 })
    let leeg = Set(dagen.filter { $0.afspraken.isEmpty }.map { k.component(.weekday, from: $0.dag) - 1 })
    let vrijWoord = "(?<!\\p{L})(vrij|rustig|niets|niks|leeg|free|quiet|nothing|empty|off|frei|ruhig|nichts|leer)(?!\\p{L})"
    for deel in t.lowercased().split(whereSeparator: { ".;!?,".contains($0) }) {
      let zin = String(deel)
      let genoemd = namen.indices.filter { zin.range(of: "(?<!\\p{L})" + namen[$0], options: .regularExpression) != nil }
      if genoemd.contains(where: { !erin.contains($0) }) { return false }
      if zin.range(of: vrijWoord, options: .regularExpression) != nil, genoemd.contains(where: { !leeg.contains($0) }) { return false }
    }
    // Geen afspraken, maar het model noemt er wel een: verzonnen.
    if dagen.allSatisfy({ $0.afspraken.isEmpty }) && t.range(of: "(?<!\\d)\\d{1,2}[:.]\\d{2}", options: .regularExpression) != nil { return false }
    return true
  }

  /// De laatste samenvatting van het model die niet klopte (toets-taken.swift laat hem zien).
  @MainActor static var afgekeurd: String?

  /// De samenvatting van het model, nagekeken. `eigen`: de app schreef hem zelf, omdat die van het model niet klopte.
  /// `morgen`: het overzicht van morgen ("Klaar voor morgen", 31 okt), anders van vandaag.
  @MainActor static func vat(_ dagen: [AgendaDag], soort: TaakSoort, morgen: Bool = false) async -> (tekst: String, eigen: Bool) {
    let opdracht = soort == .overzicht && morgen
      ? L("Vat deze agenda van de gebruiker voor morgen samen in 1 tot 3 korte, vriendelijke zinnen. Noem de belangrijkste afspraken met hun tijd en waar tijd vrij is. Begin met: Morgen heb je",
          "Sum up the user's calendar for tomorrow in 1 to 3 short, friendly sentences. Name the main events with their time and where there is free time. Start with: Tomorrow you have",
          "Fasse den morgigen Kalender des Nutzers in 1 bis 3 kurzen, freundlichen Sätzen zusammen. Nenne die wichtigsten Termine mit Uhrzeit und wo Zeit frei ist. Beginne mit: Morgen hast du")
      : soort == .overzicht
      ? L("Vat deze agenda van de gebruiker voor vandaag samen in 1 tot 3 korte, vriendelijke zinnen. Noem de belangrijkste afspraken met hun tijd en waar tijd vrij is. Begin met: Je hebt vandaag",
          "Sum up the user's calendar for today in 1 to 3 short, friendly sentences. Name the main events with their time and where there is free time. Start with: Today you have",
          "Fasse den heutigen Kalender des Nutzers in 1 bis 3 kurzen, freundlichen Sätzen zusammen. Nenne die wichtigsten Termine mit Uhrzeit und wo Zeit frei ist. Beginne mit: Heute hast du")
      : L("Vat de week van de gebruiker samen in 2 tot 3 korte, vriendelijke zinnen: wat er staat en welke dagen rustig zijn. Begin met: Deze week heb je",
          "Sum up the user's week in 2 to 3 short, friendly sentences: what's planned and which days are quiet. Start with: This week you have",
          "Fasse die Woche des Nutzers in 2 bis 3 kurzen, freundlichen Sätzen zusammen: was ansteht und welche Tage ruhig sind. Beginne mit: Diese Woche hast du")
    let regels = gegevens(dagen) + (soort == .overzicht
      ? "\n" + L("Vrij: ", "Free: ", "Frei: ") + (dagen.first?.vrij.filter { $0.duration >= 3600 }.map { "\(uur($0.start))–\(uur($0.end))" }.joined(separator: ", ") ?? "-")
      : "")
    let instructies = L(
      "Je bent Melo. Je schrijft in het Nederlands, als een vriend, en spreekt de gebruiker aan met je: het is zijn agenda, niet de jouwe. Noem afspraken met hun naam zoals ze in de lijst staan en alleen tijden uit de lijst. Voeg niets toe: geen mensen, plekken of redenen. Geen opsommingstekens.",
      "You are Melo. You write in English, like a friend, and address the user as you: it is their calendar, not yours. Name events exactly as they are in the list and only use times from the list. Add nothing: no people, places or reasons. No bullet points.",
      "Du bist Melo. Du schreibst auf Deutsch, wie ein Freund, und sprichst den Nutzer mit du an: es ist sein Kalender, nicht deiner. Nenne Termine so, wie sie in der Liste stehen, und nur Zeiten aus der Liste. Füge nichts hinzu: keine Personen, Orte oder Gründe. Keine Aufzählungszeichen.")
    // Via de gekozen route (Klusroute, 2 dec); daarna dezelfde controle (klopt) en anders de eigen zinnen van de app.
    let antwoord: String?
    if let l = lijn() { antwoord = try? await l(instructies, opdracht + "\n\n" + regels) }
    else { antwoord = try? await LanguageModelSession(instructions: instructies).respond(to: opdracht + "\n\n" + regels, options: GenerationOptions(temperature: 0.3, maximumResponseTokens: 160)).content }
    if let a = antwoord?.trimmingCharacters(in: .whitespacesAndNewlines), !a.isEmpty {
      if klopt(a, met: dagen) { return (a.trimmingCharacters(in: .whitespacesAndNewlines), false) }
      afgekeurd = a
    }
    return (zelf(dagen, soort: soort, morgen: morgen), true)
  }

  /// Zet de momenten in Agenda (pas na jouw tik) en geeft ze terug met het id van de afspraak.
  nonisolated static func zetErin(_ momenten: [Moment]) async throws -> [Moment] {
    // De poort (16 nov): ook iets nieuws zetten gaat langs je regels ("plan niets na 22:00") en de proef. Plannen mag zonder tik.
    switch Poort.mag(Handeling(soort: .plannen, dienst: "agenda", wanneer: momenten.map { DateInterval(start: $0.begin, duration: Double(max(5, $0.minuten)) * 60) }, actie: "zetErin"), nil) {
    case .nee(let z): throw Plannen.Geweigerd(zin: z)
    case .nep: return momenten
    case .ja: break
    }
    if Droog.nep { return momenten }
    let winkel = EKEventStore()
    guard await Voorvraag.mag(.agenda), try await winkel.requestFullAccessToEvents() else { throw Plannen.Fout.geenToegang }
    var uit: [(Moment, EKEvent)] = []
    for m in momenten {
      let e = EKEvent(eventStore: winkel)
      e.title = m.titel
      e.startDate = m.begin
      e.endDate = m.begin.addingTimeInterval(TimeInterval(m.minuten * 60))
      e.calendar = AgendaKiezer.kalender(AgendaKiezer.voor(titel: m.titel, winkel: winkel)?.id, in: winkel, anders: winkel.defaultCalendarForNewEvents)
      try winkel.save(e, span: .thisEvent, commit: false)
      uit.append((m, e))
    }
    try winkel.commit()
    for (_, e) in uit { Meteen.opname?.voeg(e, in: winkel); Meteen.journaal?.voeg(e, in: winkel); Droog.noteer(.afspraak, e.eventIdentifier ?? "") }
    return uit.map { var m = $0.0; m.afspraak = $0.1.eventIdentifier; return m }
  }

  /// Nakijken na "Zet erin": staat elke afspraak echt in Agenda, op die tijd? Leest met een verse winkel, niet uit het geheugen.
  nonisolated static func kijkNa(_ momenten: [Moment]) async -> Int {
    let winkel = EKEventStore()
    guard await Voorvraag.mag(.agenda), (try? await winkel.requestFullAccessToEvents()) == true else { return 0 }
    return momenten.filter { m in
      guard let id = m.afspraak, let e = (Droog.nep ? nil : winkel.event(withIdentifier: id)), let b = e.startDate else { return false }
      return abs(b.timeIntervalSince(m.begin)) < 60 && e.title == m.titel
    }.count
  }

  /// De vaste vraag, met dezelfde regels als de chat (113, huisarts, nacontrole): via Gesprek, zonder Over jou.
  /// Recepten en plekken als tekst: de app zet hier Ingang.kaartenAlsTekst in (App.swift); zo bouwt de toets zonder Intenties.
  nonisolated(unsafe) static var receptOfPlek: @MainActor (String) async -> String? = { _ in nil }

  @MainActor static func beantwoord(_ vraag: String) async -> String {
    // Een recept of plek: de echte receptroute (zoeken en lezen), zoals in de chat en via Siri; het model verzon hier een recept
    // met 100 gram knoflook (5 nov).
    if let k = await receptOfPlek(vraag) { return k }
    let g = Gesprek(instructies: MeloRegels.instructiesApp)
    // Zo lang als in de chat (700 tokens): met de standaard (220) stopte het recept bij "3." (5 nov).
    g.opties = MeloRegels.optiesApp
    g.schrijfstijl = true
    // De nacontroles van de chat: geen verzonnen acties, de huisarts bij somberheid die al weken duurt.
    g.bijstellen = { a in MeloRegels.metHuisarts(Schrijfstijl.zonderHuisartsblok(MeloRegels.zonderValseActie(a, vraag: vraag), vraag: vraag), vraag: vraag) }
    g.stel(vraag)
    while g.bezig { try? await Task.sleep(for: .milliseconds(100)) }
    return g.berichten.last { !$0.ik }?.tekst ?? MeloRegels.mislukt
  }
}
