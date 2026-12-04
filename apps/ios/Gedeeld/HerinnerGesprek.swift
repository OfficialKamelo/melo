// HerinnerGesprek.swift — herinneringen als echt heen-en-weer (17 nov: "melo moet interactief met herinneringen kunnen
// werken"). Alleen Foundation, zodat toets-herinner.sh het zonder simulator en zonder model kan toetsen.
// - Wat ontbreekt wordt gevraagd, niet geraden: geen titel → "Waaraan?", geen tijd → "Wanneer?" met keuzes. Nooit stil
//   "Vandaag · Hele dag".
// - Een titel die alleen opvulling is ("ergens aan", "iets", "het") is geen titel.
// - Vervolg op een open kaart past die kaart aan: "maak het 9 uur", "nee morgen", "ook om 8 uur" (een tweede).
// - Iets doen met wat er al staat: "verzet die naar vrijdag", "haal hem weg", "wat moet ik nog doen vandaag".
// De zinnen zelf (met L()) en de kaarten staan in de app (App/Chat.swift, App/Plannen.swift); hier alleen de logica.
import Foundation

/// Een tijd uit een zin: een dag, een uur, of iets als "over een uur". Alles optioneel.
struct Tijdstuk: Equatable, Sendable {
  /// Begin van de dag ("morgen", "vrijdag").
  var dag: Date?
  var uur: Int?
  var minuut = 0
  /// "over een uur", "in 30 minutes": een vast moment.
  var absoluut: Date?
  var leeg: Bool { dag == nil && uur == nil && absoluut == nil }
  /// Weet het een moment (met uur), of alleen een dag?
  var heeftTijd: Bool { uur != nil || absoluut != nil }

  /// Het moment: met een uur op die dag (vandaag als er geen dag is; morgen als dat uur vandaag al voorbij is), of het
  /// vaste moment. Alleen een dag: nil (dan vraagt Melo hoe laat).
  func moment(nu: Date, k: Calendar = .current) -> Date? {
    if let a = absoluut { return a }
    guard let uur else { return nil }
    let basis = dag ?? k.startOfDay(for: nu)
    guard var d = k.date(bySettingHour: uur, minute: minuut, second: 0, of: basis) else { return nil }
    if dag == nil, d <= nu { d = k.date(byAdding: .day, value: 1, to: d) ?? d }
    return d
  }

  /// Een bestaand moment aangepast: een nieuwe dag houdt het uur, een nieuw uur houdt de dag ("nee morgen", "maak het 9 uur").
  func pas(op oud: Date, nu: Date, k: Calendar = .current) -> Date {
    if let a = absoluut { return a }
    let dagDeel = dag ?? k.startOfDay(for: oud)
    let u = uur ?? k.component(.hour, from: oud)
    let m = uur == nil ? k.component(.minute, from: oud) : minuut
    return k.date(bySettingHour: u, minute: m, second: 0, of: dagDeel) ?? oud
  }
}

/// Een herinnering in wording.
struct HerinnerConcept: Equatable, Sendable {
  var titel: String?
  var tijd = Tijdstuk()
  /// Je koos zelf "Hele dag" (alleen een dag, geen melding op een tijd). Nooit vanzelf.
  var heleDag = false
}

enum HerinnerGesprek {
  /// Wat Melo nu nodig heeft.
  enum Stap: Equatable { case vraagTitel, vraagWanneer, vraagHoeLaat, kaart(titel: String, begin: Date, metTijd: Bool) }
  /// Waar Melo op wacht na een vraag.
  enum Wacht: Equatable, Sendable { case titel, wanneer }

  static func stap(_ c: HerinnerConcept, nu: Date) -> Stap {
    guard let t = c.titel, !opvulling(t) else { return .vraagTitel }
    if let m = c.tijd.moment(nu: nu) { return .kaart(titel: t, begin: m, metTijd: true) }
    if c.heleDag, let d = c.tijd.dag { return .kaart(titel: t, begin: d, metTijd: false) }
    return c.tijd.dag == nil ? .vraagWanneer : .vraagHoeLaat
  }

  // MARK: opvulling

  /// Woorden die samen geen onderwerp zijn: "ergens aan", "iets", "het", "something", leeg.
  static let opvulWoorden: Set<String> = [
    "ergens", "aan", "iets", "het", "dat", "dit", "wat", "eraan", "daaraan", "er", "me", "mij", "om", "te", "even", "nog", "een", "ding",
    "dingetje", "something", "anything", "it", "that", "this", "about", "to", "of", "thing", "etwas", "daran", "an", "es", "das",
  ]
  static func opvulling(_ titel: String) -> Bool {
    let woorden = titel.lowercased().components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }
    return woorden.allSatisfy { opvulWoorden.contains($0) }
  }

  // MARK: herkennen

  /// "herinner me …", "remind me …", "erinnere mich …": wat erachter staat, of nil als het geen herinneringsvraag is.
  static let voor = try! NSRegularExpression(pattern: #"^\s*(?:kun je |kan je |wil je |can you |please )?(?:herinner (?:me|mij)(?: eraan)?|remind me|erinnere? mich(?: daran)?|zet (?:een )?herinnering|maak (?:een )?herinnering|set (?:a )?reminder)\b(?:\s+(?:aan|om|dat|te|to|about|that|of|an|zu|dass|voor|for))?"#, options: [.caseInsensitive])
  static func vraagNaHerinnering(_ t: String) -> String? {
    let ns = t as NSString
    guard let m = voor.firstMatch(in: t, range: NSRange(location: 0, length: ns.length)) else { return nil }
    return ns.substring(from: m.range.upperBound).trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
  }

  /// Een nieuwe vraag: titel en tijd uit wat erachter staat ("herinner me morgen om 9 aan de huur").
  static func concept(uit rest: String, nu: Date) -> HerinnerConcept {
    let (tijd, over) = leesTijd(rest, nu: nu)
    return HerinnerConcept(titel: titel(over), tijd: tijd)
  }

  /// Wat overblijft als titel: zonder "aan de", "om", "te", met een hoofdletter. Opvulling of leeg: nil.
  static func titel(_ s: String) -> String? {
    var t = s.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
    // "om water te drinken" → "water drinken".
    if t.lowercased().hasPrefix("om "), t.lowercased().contains(" te ") { t = String(t.dropFirst(3)).replacingOccurrences(of: " te ", with: " ") }
    for voor in ["aan de ", "aan het ", "aan ", "om ", "dat ik ", "dat ", "te ", "to ", "about the ", "about ", "that ", "an die ", "an den ", "an das ", "an ", "zu "] where t.lowercased().hasPrefix(voor) {
      t = String(t.dropFirst(voor.count)); break
    }
    for lidwoord in ["de ", "het ", "een ", "the ", "a ", "die ", "der ", "das "] where t.lowercased().hasPrefix(lidwoord) && t.count > lidwoord.count + 1 {
      t = String(t.dropFirst(lidwoord.count)); break
    }
    for achter in [" aan", " te", " doen"] where t.lowercased().hasSuffix(achter) && t.count > achter.count + 2 { t = String(t.dropLast(achter.count)) }
    t = t.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
    guard !t.isEmpty, !opvulling(t) else { return nil }
    return t.prefix(1).uppercased() + t.dropFirst()
  }

  /// Een antwoord op "Waaraan?" of "Wanneer?" (getypt of een keuze): vult aan wat ontbrak. "Vuilnis buiten zetten, vanavond
  /// 20:00" vult beide.
  static func vul(_ t: String, in c: HerinnerConcept, wacht: Wacht, nu: Date) -> HerinnerConcept {
    var c = c
    let (tijd, over) = leesTijd(t, nu: nu)
    if !tijd.leeg { c.tijd = samen(c.tijd, tijd) }
    if heleDagWoord(t) { c.heleDag = true; if c.tijd.dag == nil { c.tijd.dag = Calendar.current.startOfDay(for: nu) } }
    if wacht == .titel || c.titel == nil, let nieuw = titel(zonderHeleDag(over)) { c.titel = nieuw }
    return c
  }

  static func samen(_ a: Tijdstuk, _ b: Tijdstuk) -> Tijdstuk {
    if b.absoluut != nil { return b }
    var r = a
    if let d = b.dag { r.dag = d }
    if let u = b.uur { r.uur = u; r.minuut = b.minuut; r.absoluut = nil }
    return r
  }

  static func heleDagWoord(_ t: String) -> Bool {
    let k = t.lowercased(); return k.contains("hele dag") || k.contains("all day") || k.contains("ganztägig")
  }
  static func zonderHeleDag(_ t: String) -> String {
    t.replacingOccurrences(of: #"(?i)\b(de )?hele dag\b|\ball day\b|\bganztägig\b"#, with: "", options: .regularExpression)
  }

  // MARK: vervolg op een open kaart

  enum Vervolg: Equatable { case wijzig(Tijdstuk), voegToe(Tijdstuk), titel(String) }

  /// "maak het 9 uur", "nee morgen", "liever vrijdag", "ook om 8 uur", "noem het tandarts". Nil: geen vervolg, een nieuwe vraag.
  static func vervolg(_ t: String, nu: Date) -> Vervolg? {
    let k = t.lowercased().trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
    if let r = k.range(of: #"^(?:nee,? )?(?:noem (?:het|hem)|het heet|call it|rename it to)\s+"#, options: .regularExpression) {
      let rest = String(t.trimmingCharacters(in: .whitespacesAndNewlines)[r.upperBound...])
      return titel(rest).map(Vervolg.titel)
    }
    let ook = k.range(of: #"^(?:en )?(?:ook|also|and also|auch)\b"#, options: .regularExpression) != nil
    let (tijd, over) = leesTijd(k, nu: nu)
    guard !tijd.leeg else { return nil }
    // Alleen tijdwoorden en zulke vulwoorden: dan is het een aanpassing, geen nieuwe herinnering.
    let vul: Set<String> = ["nee", "nope", "no", "maak", "make", "het", "er", "hem", "it", "maar", "toch", "liever", "dan", "op", "om", "at",
                             "van", "ook", "also", "and", "en", "naar", "to", "zet", "verzet", "doe", "is", "beter", "graag", "please", "auch", "lieber"]
    let woorden = over.components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }
    guard woorden.allSatisfy({ vul.contains($0) }) else { return nil }
    return ook ? .voegToe(tijd) : .wijzig(tijd)
  }

  // MARK: wat er al staat

  enum Bestaand: Equatable { case verzet(Tijdstuk), weg, vandaag }
  /// "verzet die naar vrijdag", "zet hem op 9 uur", "haal hem weg", "wat moet ik nog doen vandaag".
  static func bestaand(_ t: String, nu: Date) -> Bestaand? {
    let k = t.lowercased().trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
    if k.range(of: #"^(?:haal|gooi|doe|zet)\s+(?:die|hem|het|deze|dat)\s+(?:weg|eruit|uit)$|^(?:verwijder|wis)\s+(?:die|hem|het|deze|dat)(?: herinnering)?$|^(?:delete|remove)\s+(?:it|that|this)$"#, options: .regularExpression) != nil {
      return .weg
    }
    if k.range(of: #"^wat (?:moet|heb) ik (?:nog )?(?:te doen|doen)(?: vandaag)?$|^wat staat er (?:nog )?(?:vandaag )?op (?:mijn|m'n) (?:lijst|lijstje)(?: vandaag)?$|^what(?:'s| is| do i have)(?: left)? (?:to do )?today$|^mijn herinneringen(?: vandaag)?$"#, options: .regularExpression) != nil {
      return .vandaag
    }
    if let r = k.range(of: #"^(?:verzet|verschuif|zet|move|schuif)\s+(?:die|hem|het|deze|dat|it|that)\s+(?:naar|op|to|tot)?\s*"#, options: .regularExpression) {
      let (tijd, over) = leesTijd(String(k[r.upperBound...]), nu: nu)
      guard !tijd.leeg, over.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
      return .verzet(tijd)
    }
    return nil
  }

  // MARK: tijd lezen

  static let weekdagen: [(String, Int)] = [
    ("maandag", 2), ("dinsdag", 3), ("woensdag", 4), ("donderdag", 5), ("vrijdag", 6), ("zaterdag", 7), ("zondag", 1),
    ("monday", 2), ("tuesday", 3), ("wednesday", 4), ("thursday", 5), ("friday", 6), ("saturday", 7), ("sunday", 1),
    ("montag", 2), ("dienstag", 3), ("mittwoch", 4), ("donnerstag", 5), ("freitag", 6), ("samstag", 7), ("sonntag", 1),
  ]
  static let getallen: [String: Int] = ["een": 1, "één": 1, "a": 1, "an": 1, "one": 1, "twee": 2, "two": 2, "drie": 3, "three": 3,
                                        "half": 30, "kwartier": 15]

  /// Dag en tijd uit een zin, en wat er over is. Klein en voorspelbaar: vandaag, morgen, overmorgen, vanavond, vanochtend,
  /// weekdagen, "9 uur", "om 9", "20:00", "9.30", "half 9", "9am", "over een uur", "in 30 minutes".
  static func leesTijd(_ invoer: String, nu: Date, k: Calendar = .current) -> (Tijdstuk, String) {
    var s = " " + invoer.lowercased() + " "
    var t = Tijdstuk()
    func weg(_ patroon: String) -> [String]? {
      guard let r = try? NSRegularExpression(pattern: patroon, options: [.caseInsensitive]) else { return nil }
      let ns = s as NSString
      guard let m = r.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)) else { return nil }
      let groepen = (0..<m.numberOfRanges).map { m.range(at: $0).location == NSNotFound ? "" : ns.substring(with: m.range(at: $0)) }
      s = ns.replacingCharacters(in: m.range, with: " ")
      return groepen
    }
    let vandaag = k.startOfDay(for: nu)
    // "over een uur", "over 30 minuten", "in an hour", "in 2 hours".
    if let g = weg(#"\b(?:over|in)\s+(een half|een kwartier|kwartier|half|een|één|an|a|one|twee|two|drie|three|\d+)\s*(uur|uren|hour|hours|minuten|minuut|min|minutes|minute|stunde|stunden)?\b"#) {
      // Een kwartier en een half uur in minuten; verder het getal keer de eenheid (geen eenheid: uren).
      let seconden: Double
      if g[1].contains("kwartier") { seconden = 15 * 60 }
      else if g[1].contains("half") { seconden = 30 * 60 }
      else { seconden = Double(Int(g[1]) ?? getallen[g[1]] ?? 1) * (g[2].hasPrefix("min") ? 60 : 3600) }
      t.absoluut = nu.addingTimeInterval(seconden)
      return (t, s.trimmingCharacters(in: .whitespaces))
    }
    if weg(#"\b(overmorgen|day after tomorrow|übermorgen)\b"#) != nil { t.dag = k.date(byAdding: .day, value: 2, to: vandaag) }
    else if weg(#"\b(morgen ?(?:ochtend|middag|avond)?|tomorrow(?: morning| evening| afternoon)?)\b"#) != nil { t.dag = k.date(byAdding: .day, value: 1, to: vandaag) }
    else if weg(#"\b(vandaag|today|heute)\b"#) != nil { t.dag = vandaag }
    if let g = weg(#"\b(vanavond|tonight|heute abend|vanochtend|this morning|vanmiddag|this afternoon)\b"#) {
      t.dag = t.dag ?? vandaag
      let w = g[1]
      t.uur = w.contains("ochtend") || w.contains("morning") ? 9 : (w.contains("middag") || w.contains("afternoon") ? 14 : 20)
    }
    for (naam, wd) in weekdagen where t.dag == nil {
      if weg(#"\b(?:a\.s\.\s+|aanstaande\s+|next\s+|op\s+|on\s+)?"# + naam + #"\b"#) != nil {
        var d = vandaag
        repeat { d = k.date(byAdding: .day, value: 1, to: d) ?? d } while k.component(.weekday, from: d) != wd
        t.dag = d
      }
    }
    // Tijden: "20:00", "9.30", "half 9", "9 uur", "om 9", "9am", "9 pm", "9u".
    if let g = weg(#"\bhalf\s+(\d{1,2})\b"#), let u = Int(g[1]) { t.uur = (u + 23) % 24; t.minuut = 30 }
    else if let g = weg(#"\b(?:om\s+|at\s+|um\s+)?(\d{1,2})[:.](\d{2})\s*(am|pm)?\b"#), let u = Int(g[1]), let m = Int(g[2]), u < 24, m < 60 {
      t.uur = g[3] == "pm" && u < 12 ? u + 12 : (g[3] == "am" && u == 12 ? 0 : u); t.minuut = m
    } else if let g = weg(#"\b(?:om\s+|at\s+|um\s+)?(\d{1,2})\s*(uur|u|am|pm|o'clock|uhr)\b"#), let u = Int(g[1]), u < 24 {
      t.uur = g[2] == "pm" && u < 12 ? u + 12 : (g[2] == "am" && u == 12 ? 0 : u); t.minuut = 0
    } else if let g = weg(#"\b(?:om|at|um)\s+(\d{1,2})\b"#), let u = Int(g[1]), u < 24 {
      t.uur = u; t.minuut = 0
    }
    // "vanavond om 8": in de avond is 8 uur 20:00.
    if let u = t.uur, u < 12, u >= 5, let d = t.dag, d == vandaag, invoer.lowercased().contains("avond") || invoer.lowercased().contains("tonight") { t.uur = u + 12 }
    return (t, s.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression))
  }

  // MARK: keuzes

  /// De drie keuzes bij "Wanneer?": vanavond 20:00 (na 20:00: morgen 20:00), morgen 9:00, over een uur. (label-sleutel, tekst)
  enum WanneerKeuze: Equatable { case vanavond, morgenAvond, morgenOchtend, overEenUur }
  static func wanneerKeuzes(nu: Date, k: Calendar = .current) -> [WanneerKeuze] {
    [k.component(.hour, from: nu) < 20 ? .vanavond : .morgenAvond, .morgenOchtend, .overEenUur]
  }
}
