// Je nieuws elke ochtend (29 nov 2026: "elke ochtend een pagina met nieuws over wat ik belangrijk vind, en een paar dingen
// die ik misschien leuk vind", privé). Ontwerp: canvas Melo strakker v109, bord 14. Plan: docs/melo-ios/AUTOMATISEREN-EN-NIEUWS.md.
// Privé, zo:
// - Ophalen: Melo haalt altijd alle zeven NOS-feeds op (algemeen, binnenland, buitenland, politiek, economie, tech, sport). Dat
//   is voor iedereen precies hetzelfde verzoek. Er gaat geen onderwerp, geen zoekterm en niets over jou mee.
// - Het moment: een vast willekeurig moment per dag in het uur vóór jouw tijd, zodat het tijdstip niets zegt.
// - Kiezen: deze code, op het toestel, zonder model en zonder AI-dienst. Jouw onderwerpen gaan nergens heen.
// - Onderwerpen: die je zelf typte, plus wat Melo leerde uit je eigen nieuwsvragen ("nieuws over Ajax", twee keer). Alleen
//   de woorden, op het toestel, in Application Support (niet in iCloud).
// - De pagina staat alleen op het toestel en is na 7 dagen weg.
// Alleen Foundation: de toets draait zonder toestel (sh toets-ochtendnieuws.sh).
import Foundation

struct OchtendKop: Codable, Equatable, Hashable, Sendable {
  let titel: String
  let adres: String
  let tekst: String
  let tijd: Date?
  /// De rubriek van de feed: algemeen, binnenland, buitenland, politiek, economie, tech, sport.
  let rubriek: String
  /// De foto van het artikel uit de feed (enclosure), als die er is. 29 nov: "gebruik ook wel de foto's van het artikel".
  var foto: String? = nil
}

/// Een interesse die je kiest voordat je nieuws krijgt (29 nov: "eerst intresses kiezen etc. en dan gaat gebaseerd op die
/// intresses het news"). Een interesse past bij een kop als die uit haar rubriek komt, of als een van haar woorden erin staat.
struct NieuwsInteresse: Identifiable, Equatable, Sendable {
  let id: String
  let naam: String
  let icoon: String
  let rubriek: String?
  let woorden: [String]

  /// De interesses van bord 14 in het canvas (Melo strakker v113). "Nieuws uit je buurt" heet hier Nederland: Melo weet niet
  /// waar je woont en vraagt dat ook niet. Weer zonder het woord "weer" (dat is ook "opnieuw": "treinen rijden weer").
  static var alle: [NieuwsInteresse] { [
    .init(id: "tech", naam: L("Tech", "Tech", "Technik"), icoon: "cpu", rubriek: "tech", woorden: ["apple", "google", "microsoft", "smartphone", "chip", "app"]),
    .init(id: "ai", naam: "AI", icoon: "sparkles", rubriek: nil, woorden: ["ai", "kunstmatige intelligentie", "chatgpt", "openai", "chatbot", "algoritme"]),
    .init(id: "privacy", naam: "Privacy", icoon: "lock", rubriek: nil, woorden: ["privacy", "persoonsgegevens", "datalek", "hack", "hackers", "autoriteit persoonsgegevens", "spionage"]),
    .init(id: "ondernemen", naam: L("Ondernemen", "Business", "Unternehmen"), icoon: "briefcase", rubriek: nil, woorden: ["ondernemer", "ondernemers", "bedrijf", "start-up", "startup", "mkb", "faillissement", "overname"]),
    .init(id: "geld", naam: L("Geld", "Money", "Geld"), icoon: "eurosign", rubriek: "economie", woorden: ["beurs", "rente", "inflatie", "belasting", "huizenprijs", "salaris", "pensioen"]),
    .init(id: "wetenschap", naam: L("Wetenschap", "Science", "Wissenschaft"), icoon: "atom", rubriek: nil, woorden: ["wetenschap", "onderzoekers", "wetenschappers", "ruimte", "nasa", "esa", "ontdekt"]),
    .init(id: "gezondheid", naam: L("Gezondheid", "Health", "Gesundheit"), icoon: "heart", rubriek: nil, woorden: ["ziekenhuis", "zorg", "gezondheid", "virus", "griep", "huisarts", "medicijn", "rivm"]),
    .init(id: "sport", naam: L("Sport", "Sport", "Sport"), icoon: "sportscourt", rubriek: "sport", woorden: []),
    .init(id: "voetbal", naam: L("Voetbal", "Football", "Fußball"), icoon: "soccerball", rubriek: nil, woorden: ["voetbal", "eredivisie", "ajax", "psv", "feyenoord", "oranje", "champions league", "knvb"]),
    .init(id: "muziek", naam: L("Muziek", "Music", "Musik"), icoon: "music.note", rubriek: nil, woorden: ["muziek", "zanger", "zangeres", "concert", "album", "festival", "band"]),
    .init(id: "film", naam: L("Film en series", "Film and series", "Film und Serien"), icoon: "film", rubriek: nil, woorden: ["film", "serie", "netflix", "bioscoop", "acteur", "actrice", "oscar"]),
    .init(id: "gaming", naam: "Gaming", icoon: "gamecontroller", rubriek: nil, woorden: ["game", "games", "gaming", "playstation", "nintendo", "xbox", "esports"]),
    .init(id: "eten", naam: L("Eten", "Food", "Essen"), icoon: "fork.knife", rubriek: nil, woorden: ["eten", "restaurant", "voedsel", "boodschappen", "supermarkt", "recept"]),
    .init(id: "reizen", naam: L("Reizen", "Travel", "Reisen"), icoon: "airplane", rubriek: nil, woorden: ["schiphol", "vakantie", "vlucht", "vluchten", "toerisme", "ns", "trein", "treinen"]),
    .init(id: "mode", naam: L("Mode", "Fashion", "Mode"), icoon: "tshirt", rubriek: nil, woorden: ["mode", "kleding", "modeontwerper", "fashion"]),
    .init(id: "politiek", naam: L("Politiek", "Politics", "Politik"), icoon: "building.columns", rubriek: "politiek", woorden: ["kabinet", "minister", "tweede kamer", "verkiezing", "premier"]),
    .init(id: "nederland", naam: L("Nederland", "The Netherlands", "Niederlande"), icoon: "house", rubriek: "binnenland", woorden: []),
    .init(id: "weer", naam: L("Weer", "Weather", "Wetter"), icoon: "cloud.sun", rubriek: nil, woorden: ["knmi", "weerbericht", "storm", "code oranje", "code geel", "hitte", "sneeuw", "regen"]),
  ] }

  static func van(_ ids: [String]) -> [NieuwsInteresse] { alle.filter { ids.contains($0.id) } }

  /// Hoe goed past deze kop: 3 voor de rubriek, 2 voor een woord in de kop, 1 voor een woord in de uitleg.
  func score(_ k: OchtendKop) -> Int {
    if let r = rubriek, r == k.rubriek { return 3 }
    if woorden.contains(where: { OchtendRegels.treft($0, in: k.titel) }) { return 2 }
    if woorden.contains(where: { OchtendRegels.treft($0, in: k.tekst) }) { return 1 }
    return 0
  }
}

struct OchtendItem: Codable, Equatable, Sendable, Identifiable {
  let kop: OchtendKop
  /// Waarom Melo dit koos: "Over Ajax", "Bovenaan bij de NOS", "Iets anders: tech".
  let waarom: String
  var id: String { kop.adres }
}

struct OchtendPagina: Codable, Equatable, Sendable {
  let gemaakt: Date
  let voorJou: [OchtendItem]
  let misschien: [OchtendItem]
  /// 3 dec ("er is toch veeeel meer nieuws… hoe maken we het dat mensen gwn al het belangrijke nieuws zien"): eerst het
  /// belangrijkste van vandaag voor iedereen, dan per rubriek. Nil in een pagina van vóór 3 dec.
  var belangrijk: [OchtendItem]? = nil
  struct Blok: Codable, Equatable, Sendable { let rubriek: String; let items: [OchtendItem] }
  var perRubriek: [Blok]? = nil
  var leeg: Bool { voorJou.isEmpty && misschien.isEmpty && (belangrijk ?? []).isEmpty }
  var alles: [OchtendItem] { (belangrijk ?? []) + voorJou + misschien + (perRubriek ?? []).flatMap(\.items) }
}

/// Jouw onderwerpen: wat je zelf toevoegde en wat Melo leerde (woord → hoe vaak je erom vroeg).
struct NieuwsOnderwerpen: Codable, Equatable, Sendable {
  var eigen: [String] = []
  var geleerd: [String: Int] = [:]
  /// Uit een nieuwsvraag die je zelf stelde telt een woord pas mee na 2 keer.
  static let minGeleerd = 2
  var actief: [String] {
    var gezien = Set<String>()
    return (eigen + geleerd.filter { $0.value >= Self.minGeleerd }.keys.sorted()).map { $0.lowercased() }.filter { gezien.insert($0).inserted }
  }
  /// Geleerd, nog niet zelf toegevoegd: voor "Melo leerde" in Aanpassen.
  var alleenGeleerd: [String] {
    let e = Set(eigen.map { $0.lowercased() })
    return geleerd.filter { $0.value >= Self.minGeleerd && !e.contains($0.key) }.keys.sorted()
  }
}

enum OchtendRegels {
  static let rubrieken = ["algemeen", "binnenland", "buitenland", "politiek", "economie", "tech", "sport"]
  static let maxVoorJou = 6, maxMisschien = 0, maxBelangrijk = 5, maxPerRubriek = 3
  static let bewaarDagen = 7.0

  static func rubriekNaam(_ r: String) -> String {
    switch r {
    case "binnenland": L("binnenland", "the Netherlands", "Inland")
    case "buitenland": L("buitenland", "world", "Ausland")
    case "politiek": L("politiek", "politics", "Politik")
    case "economie": L("economie", "business", "Wirtschaft")
    case "tech": L("tech", "tech", "Technik")
    case "sport": L("sport", "sport", "Sport")
    default: L("algemeen", "general", "Allgemein")
    }
  }

  /// Telt een woord als heel woord (of woordbegin vanaf 5 letters: "verkiezing" in "verkiezingen")?
  static func treft(_ woord: String, in tekst: String) -> Bool {
    let w = NSRegularExpression.escapedPattern(for: woord.lowercased())
    let staart = woord.count >= 5 ? #"\p{L}*"# : ""
    return tekst.range(of: #"(?<![\p{L}\p{N}])"# + w + staart + #"(?![\p{L}\p{N}])"#, options: [.regularExpression, .caseInsensitive]) != nil
  }

  /// De pagina: eerst wat over jouw onderwerpen gaat (kop telt dubbel), aangevuld met het bovenste algemene nieuws; daarna
  /// twee dingen uit een rubriek waar je nog niets uit kreeg. Alleen koppen van de laatste 24 uur, elk adres één keer.
  static func kies(_ koppen: [OchtendKop], interesses: [NieuwsInteresse] = [], onderwerpen: [String], nu: Date) -> OchtendPagina {
    var gezien = Set<String>()
    let vers = koppen.filter { k in (k.tijd.map { nu.timeIntervalSince($0) <= 24 * 3600 && $0 <= nu.addingTimeInterval(3600) } ?? true) && gezien.insert(k.adres).inserted }
    func nieuwer(_ a: OchtendKop, _ b: OchtendKop) -> Bool { (a.tijd ?? .distantPast) > (b.tijd ?? .distantPast) }
    var scores: [(OchtendKop, Int, String)] = []
    for k in vers {
      var s = 0, over = ""
      // Je eigen onderwerpen tellen zwaarder dan een interesse (die is breder).
      for o in onderwerpen where !o.isEmpty {
        let t = treft(o, in: k.titel) ? 4 : treft(o, in: k.tekst) ? 2 : 0
        if t > 0, over.isEmpty { over = L("Over \(o)", "About \(o)", "Über \(o)") }
        s += t
      }
      for i in interesses {
        let t = i.score(k)
        if t > 0, over.isEmpty { over = i.naam }
        s += t
      }
      if s > 0 { scores.append((k, s, over)) }
    }
    scores.sort { $0.1 != $1.1 ? $0.1 > $1.1 : nieuwer($0.0, $1.0) }
    // 1. Het belangrijkste van vandaag, voor iedereen: bovenaan het algemene nieuws van de NOS (3 dec).
    let belangrijk = vers.filter { $0.rubriek == "algemeen" }.sorted(by: nieuwer).prefix(maxBelangrijk)
      .map { OchtendItem(kop: $0, waarom: L("Bovenaan bij de NOS", "Top of the NOS news", "Oben bei der NOS")) }
    var gekozen = Set(belangrijk.map(\.kop.adres))
    // 2. Voor jou: je onderwerpen en interesses, zonder wat al bij het belangrijkste staat.
    let voor: [OchtendItem] = scores.filter { !gekozen.contains($0.0.adres) }.prefix(maxVoorJou).map { k, _, o in OchtendItem(kop: k, waarom: o) }
    for v in voor { gekozen.insert(v.kop.adres) }
    // Misschien interessant: uit een rubriek die nog niet op de pagina staat, één per rubriek, het nieuwste.
    var rubriekenAl = Set(voor.map(\.kop.rubriek))
    var mis: [OchtendItem] = []
    for k in vers.filter({ !gekozen.contains($0.adres) && $0.rubriek != "algemeen" }).sorted(by: nieuwer) where mis.count < maxMisschien {
      guard !rubriekenAl.contains(k.rubriek) else { continue }
      rubriekenAl.insert(k.rubriek); gekozen.insert(k.adres)
      mis.append(OchtendItem(kop: k, waarom: L("Iets anders: \(rubriekNaam(k.rubriek))", "Something different: \(rubriekNaam(k.rubriek))", "Mal was anderes: \(rubriekNaam(k.rubriek))")))
    }
    // 3. Per rubriek: de nieuwste die nog niet op de pagina staan, zodat je ook ziet wat buiten je interesses speelt.
    for k in mis { gekozen.insert(k.kop.adres) }
    var blokken: [OchtendPagina.Blok] = []
    for r in rubrieken where r != "algemeen" {
      let items = vers.filter { $0.rubriek == r && !gekozen.contains($0.adres) }.sorted(by: nieuwer).prefix(maxPerRubriek)
        .map { OchtendItem(kop: $0, waarom: rubriekNaam(r).prefix(1).uppercased() + rubriekNaam(r).dropFirst()) }
      for i in items { gekozen.insert(i.kop.adres) }
      if !items.isEmpty { blokken.append(.init(rubriek: r, items: Array(items))) }
    }
    return OchtendPagina(gemaakt: nu, voorJou: voor, misschien: mis, belangrijk: Array(belangrijk), perRubriek: blokken)
  }

  /// Wanneer Melo vandaag ophaalt: een vast willekeurig moment in de 55 minuten vóór jouw tijd. `zaad` is per toestel willekeurig
  /// (bij de eerste keer gekozen), zodat het moment per dag anders is maar bij herhaald kijken gelijk blijft.
  static func ophaalMoment(dag: Date, minuut: Int, zaad: UInt64, kalender k: Calendar = .current) -> Date {
    let begin = k.startOfDay(for: dag)
    let dagNr = UInt64(max(0, Int(begin.timeIntervalSince1970 / 86_400)))
    var x = zaad &+ dagNr &* 0x9E37_79B9_7F4A_7C15
    x = (x ^ (x >> 30)) &* 0xBF58_476D_1CE4_E5B9; x = (x ^ (x >> 27)) &* 0x94D0_49BB_1331_11EB; x ^= x >> 31
    let vooraf = Int(x % 56)   // 0…55 minuten
    return begin.addingTimeInterval(TimeInterval((minuut - vooraf) * 60))
  }

  /// Moet Melo nu de pagina maken? Aan, het ophaalmoment is voorbij, en er is nog geen pagina van vandaag.
  static func nuMaken(aan: Bool, nu: Date, minuut: Int, zaad: UInt64, laatste: Date?, kalender k: Calendar = .current) -> Bool {
    guard aan else { return false }
    if let l = laatste, k.isDate(l, inSameDayAs: nu) { return false }
    return nu >= ophaalMoment(dag: nu, minuut: minuut, zaad: zaad, kalender: k)
  }

  /// Het eerstvolgende ophaalmoment (voor de achtergrond).
  static func volgende(aan: Bool, nu: Date, minuut: Int, zaad: UInt64, laatste: Date?, kalender k: Calendar = .current) -> Date? {
    guard aan else { return nil }
    let vandaag = ophaalMoment(dag: nu, minuut: minuut, zaad: zaad, kalender: k)
    if vandaag > nu, !(laatste.map { k.isDate($0, inSameDayAs: nu) } ?? false) { return vandaag }
    return ophaalMoment(dag: k.date(byAdding: .day, value: 1, to: nu)!, minuut: minuut, zaad: zaad, kalender: k)
  }

  /// Een woord uit je nieuwsvraag dat Melo mag leren: minstens 3 letters, geen getal.
  static func leerbaar(_ w: String) -> Bool { w.count >= 3 && w.rangeOfCharacter(from: .letters) != nil }
}
