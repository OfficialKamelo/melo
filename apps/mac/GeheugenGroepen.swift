// Het nieuwe Geheugen (canvas v181, 1 dec 2026: "ja dit is top."): wat Melo weet in zes groepen met een foto, met per
// feit waar het vandaan komt, zoeken over alles en "Net geleerd". Hier alleen de regels (Foundation), zodat de toets
// (toets-geheugengroepen) ze los kan nagaan; het scherm staat in GeheugenNieuw.swift. Zelfde bestand op de Mac en de iPhone.
//
// Contract:
// - GeheugenGroep.van(tekst): de eerste groep in de volgorde werk, mensen, zo, plan, thuis waarvan een woord als heel woord in de
//   tekst staat (een woord met * erachter mag doorlopen); anders jij. Hoofdletters en accenten tellen niet.
//   plan telt ook een tijd ("19:00", "9:30") of "om 9 uur". Zo komt vóór plan: "Geen meldingen na 22:00" is een wens.
// - bronRegel(bron, datum, nu): gesprek = "Uit je chat · 24 nov", zelf = "Je zei het zelf · 24 nov", overnemen = "Uit een andere
//   AI" (zonder datum). Een datum uit een ander jaar krijgt het jaar erbij: "24 nov 2025". Maand altijd drie letters, zonder punt.
// - zoek(q, in:): de ids van feiten waar q in staat, zonder op hoofdletters of accenten te letten, in de volgorde van de lijst.
//   Een lege of alleen-spaties q geeft niets.
// - netGeleerd(feiten, n: 3): de n nieuwste (op datum), nieuwste eerst.
// - telling(feiten): per groep hoeveel; groepen zonder feiten staan er niet in.
import Foundation

enum GeheugenGroep: String, CaseIterable, Identifiable, Sendable {
  case jij, werk, mensen, plan, zo, thuis
  var id: String { rawValue }
  var naam: String {
    switch self {
    case .jij: L("Over jou", "About you")
    case .werk: L("Werk", "Work")
    case .mensen: L("Mensen", "People")
    case .plan: L("Planning", "Plans")
    case .zo: L("Zo wil je het", "How you like it")
    case .thuis: L("Thuis", "Home")
    }
  }
  /// De foto in Assets (canvas v181).
  var foto: String {
    switch self {
    case .jij: "GeheugenJij"
    case .werk: "GeheugenWerk"
    case .mensen: "GeheugenMensen"
    case .plan: "GeheugenPlan"
    case .zo: "GeheugenZo"
    case .thuis: "GeheugenThuis"
    }
  }
  /// De kleur achter de foto (hex, canvas v181).
  var hex: UInt32 {
    switch self {
    case .jij: 0xF78D4C
    case .werk: 0xEAB134
    case .mensen: 0xE55A4E
    case .plan: 0x5396E4
    case .zo: 0x8C7CD8
    case .thuis: 0x3EAE9E
    }
  }
  /// De volgorde op het scherm.
  static let opScherm: [GeheugenGroep] = [.jij, .werk, .mensen, .plan, .zo, .thuis]
  /// De volgorde waarin een feit wordt ingedeeld.
  static let indeling: [GeheugenGroep] = [.werk, .mensen, .zo, .plan, .thuis]

  var woorden: [String] {
    switch self {
    case .jij: []
    case .werk: ["werk*", "baan", "bedrijf*", "kantoor", "collega*", "klant*", "project*", "vergader*", "lancering", "deadline", "school", "studie", "studeer*",
                 "figma", "xcode", "notion", "slack", "testers", "work*", "job", "company", "office", "client*", "meeting*", "launch"]
    case .mensen: ["vriend", "vriendin", "vrienden", "moeder", "vader", "mama", "papa", "zus", "zussen", "broer", "broers", "partner", "vrouw", "man",
                   "vriendje", "vriendinnetje", "kind", "kinderen", "zoon", "dochter", "oma", "opa", "nichtje", "neefje", "tante", "oom", "buurman", "buurvrouw",
                   "tandarts", "huisarts", "dokter", "jarig", "verjaardag", "friend", "friends", "mother", "father", "mom", "dad", "sister", "brother",
                   "wife", "husband", "son", "daughter", "grandma", "grandpa", "niece", "nephew", "aunt", "uncle", "birthday"]
    case .zo: ["wil", "wilt", "liever", "graag", "liefst", "altijd", "nooit", "geen meldingen", "vraag eerst", "kort", "korte", "antwoord", "antwoorden",
               "mag", "prefer*", "always", "never", "want", "answers", "short"]
    case .plan: ["maandag", "dinsdag", "woensdag", "donderdag", "vrijdag", "zaterdag", "zondag", "morgen", "overmorgen", "volgende week",
                 "januari", "februari", "maart", "april", "mei", "juni", "juli", "augustus", "september", "oktober", "november", "december",
                 "afspraak", "afspraken", "reis", "vakantie", "etentje", "vlucht", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday",
                 "sunday", "tomorrow", "trip", "holiday", "appointment", "flight"]
    case .thuis: ["huis", "thuis", "woon*", "huur", "hypotheek", "energie", "adres", "kat", "hond", "huisdier", "tuin", "keuken", "verhuis*", "buurt",
                  "vattenfall", "eneco", "essent", "home", "house", "rent", "cat", "dog", "pet", "garden", "apartment"]
    }
  }

  private static let tijd = try! NSRegularExpression(pattern: #"\b\d{1,2}:\d{2}\b|\bom \d{1,2}( uur)?\b|\bat \d{1,2}( ?(am|pm))?\b"#, options: [.caseInsensitive])

  /// Woorden zonder hoofdletters of accenten.
  static func woordenVan(_ t: String) -> [String] {
    t.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
      .split(whereSeparator: { !($0.isLetter || $0.isNumber) }).map(String.init)
  }
  private static func treft(_ k: String, in w: [String]) -> Bool {
    let delen = k.split(separator: " ").map(String.init)
    guard !delen.isEmpty, delen.count <= w.count else { return false }
    for i in 0...(w.count - delen.count) {
      var ok = true
      for (j, d) in delen.enumerated() {
        if d.hasSuffix("*") { if !w[i + j].hasPrefix(String(d.dropLast())) { ok = false; break } }
        else if w[i + j] != d { ok = false; break }
      }
      if ok { return true }
    }
    return false
  }

  static func van(_ tekst: String) -> GeheugenGroep {
    let w = woordenVan(tekst)
    for g in indeling {
      if g.woorden.contains(where: { treft($0, in: w) }) { return g }
      if g == .plan, tijd.firstMatch(in: tekst, range: NSRange(tekst.startIndex..., in: tekst)) != nil { return .plan }
    }
    return .jij
  }

  // MARK: bron

  private static let maanden = ["jan", "feb", "mrt", "apr", "mei", "jun", "jul", "aug", "sep", "okt", "nov", "dec"]
  private static let maandenEn = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
  static func datum(_ d: Date, nu: Date, kalender: Calendar = .current) -> String {
    let c = kalender.dateComponents([.day, .month, .year], from: d)
    let jaar = kalender.component(.year, from: nu)
    let m = (c.month ?? 1) - 1
    let maand = L(maanden[m], maandenEn[m])
    return "\(c.day ?? 1) \(maand)" + (c.year != jaar ? " \(c.year ?? jaar)" : "")
  }
  static func bronRegel(_ b: Bron, datum d: Date, nu: Date = Date(), kalender: Calendar = .current) -> String {
    switch b {
    case .gesprek: L("Uit je chat", "From your chat") + " · " + datum(d, nu: nu, kalender: kalender)
    case .zelf: L("Je zei het zelf", "You said it yourself") + " · " + datum(d, nu: nu, kalender: kalender)
    case .overnemen: L("Uit een andere AI", "From another AI")
    }
  }

  // MARK: zoeken en tellen

  static func zoek(_ q: String, in feiten: [(id: UUID, tekst: String)]) -> [UUID] {
    let v = q.trimmingCharacters(in: .whitespacesAndNewlines).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    guard !v.isEmpty else { return [] }
    return feiten.filter { $0.tekst.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).contains(v) }.map(\.id)
  }
  static func netGeleerd(_ feiten: [(id: UUID, datum: Date)], n: Int = 3) -> [UUID] {
    Array(feiten.sorted { $0.datum > $1.datum }.prefix(max(0, n))).map(\.id)
  }
  static func telling(_ teksten: [String]) -> [GeheugenGroep: Int] {
    var t: [GeheugenGroep: Int] = [:]
    for x in teksten { t[van(x), default: 0] += 1 }
    return t
  }
}
