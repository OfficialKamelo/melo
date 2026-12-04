// Jouw regels voor Melo (15 nov 2026, na de feedback van Ritik op Discord; "sws dit doen").
// Wat jij Melo opdraagt ("mail nooit naar Sanne", "plan niets na 22:00") staat hier, los van Over jou en los van zoeken op
// betekenis. Het geheugen vindt iets "ongeveer" terug; een regel geldt altijd, precies zoals jij hem zei.
// - De code herkent een regel in jouw eigen vraag (nooit in een mail, een pagina of een antwoord van het model).
// - Elke regel heeft een status: actief, vervangen (door een nieuwere van dezelfde soort) of ingetrokken, met een geschiedenis.
//   Een regel verandert dus nooit stilletjes: in Instellingen > Regels zie je wat geldt en wat eerder gold.
// - De poort (Gedeeld/Poort.swift) leest deze lijst vóór elke actie die iets verstuurt, verplaatst, verwijdert of plant.
// - In een proef (-droog, -opruimen, -connectorNep, -toets1000, een toets) staat de lijst alleen in het geheugen.
// Alleen Foundation: hetzelfde bestand in melo-ios (Gedeeld/) en melo-mac. Toets: sh toets-regels.sh.
import Foundation

/// Wat een regel verbiedt. De sleutel bepaalt wat een nieuwere regel vervangt: één tijd voor "niet na", één regel per persoon.
enum RegelSoort: Codable, Equatable, Hashable, Sendable {
  /// Nooit mailen of een bericht sturen naar deze persoon of dit adres.
  case nooitNaar(String)
  /// Niets plannen dat na deze tijd eindigt (minuten na middernacht, 22:00 = 1320).
  case nietNa(Int)
  /// Niets plannen dat voor deze tijd begint.
  case nietVoor(Int)
  /// Niets plannen op zaterdag of zondag.
  case nietInWeekend
  /// Nooit iets weggooien (mail naar de Prullenbak, bestanden). Archiveren mag wel.
  case nooitVerwijderen

  var sleutel: String {
    switch self {
    case .nooitNaar(let w): "naar:" + JouwRegels.normaal(w)
    case .nietNa: "na"
    case .nietVoor: "voor"
    case .nietInWeekend: "weekend"
    case .nooitVerwijderen: "verwijderen"
    }
  }

  /// Hoe de regel in Instellingen staat: kort, in de taal van de app.
  var tekst: String {
    switch self {
    case .nooitNaar(let w): L("Nooit mailen naar \(w)", "Never email \(w)", "Nie an \(w) mailen")
    case .nietNa(let m): L("Niets plannen na \(JouwRegels.tijd(m))", "Nothing scheduled after \(JouwRegels.tijd(m))", "Nichts nach \(JouwRegels.tijd(m)) planen")
    case .nietVoor(let m): L("Niets plannen voor \(JouwRegels.tijd(m))", "Nothing scheduled before \(JouwRegels.tijd(m))", "Nichts vor \(JouwRegels.tijd(m)) planen")
    case .nietInWeekend: L("Niets plannen in het weekend", "Nothing scheduled on weekends", "Am Wochenende nichts planen")
    case .nooitVerwijderen: L("Nooit iets verwijderen", "Never delete anything", "Nie etwas löschen")
    }
  }
}

enum RegelStatus: String, Codable, Sendable { case actief, vervangen, ingetrokken }

struct Regel: Codable, Equatable, Identifiable, Sendable {
  struct Stap: Codable, Equatable, Sendable {
    enum Wat: String, Codable, Sendable { case aangemaakt, vervangen, ingetrokken }
    var wanneer: Date
    var wat: Wat
    /// Jouw eigen woorden bij deze stap.
    var zin: String
    /// Bij vervangen: de regel die ervoor in de plaats kwam.
    var door: UUID? = nil
  }
  var id = UUID()
  var soort: RegelSoort
  /// Jouw woorden toen je de regel gaf.
  var zin: String
  var status: RegelStatus = .actief
  var geschiedenis: [Stap] = []
  var sinds: Date { geschiedenis.first?.wanneer ?? .distantPast }
  var tekst: String { soort.tekst }
}

/// De lijst zelf: een JSON-bestand in Application Support, apart van Over jou. Thread-veilig.
final class JouwRegels: @unchecked Sendable {
  /// Het bestand, of nil in een proef (dan alleen in het geheugen).
  static var standaardBestand: URL? {
    guard !inProef else { return nil }
    let map = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appending(path: "Melo", directoryHint: .isDirectory)
    try? FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
    return map.appending(path: "regels.json")
  }
  /// Een proef of toets: nooit iets echts aanraken.
  static var inProef: Bool {
#if DEBUG || TOETS
    let a = ProcessInfo.processInfo.arguments, e = ProcessInfo.processInfo.environment
    return a.contains { ["-droog", "-opruimen", "-connectorNep", "-toets1000", "-taakNep"].contains($0) }
      || e["XCTestConfigurationFilePath"] != nil || e["MELO_ZONDER_VENSTER"] != nil || e["MELO_TOETS"] != nil
#else
    // Release (App Store 2.5.19): geen startargumenten. Alleen een toetsprogramma zonder bundel-id (swiftc-toets) telt als proef.
    let e = ProcessInfo.processInfo.environment
    return Bundle.main.bundleIdentifier == nil && (e["MELO_ZONDER_VENSTER"] != nil || e["MELO_TOETS"] != nil)
#endif
  }

  nonisolated(unsafe) static var gedeeld = JouwRegels(bestand: standaardBestand)

  private let bestand: URL?
  private let slot = NSLock()
  private var lijst: [Regel] = []
  /// Na elke verandering (Instellingen ververst zich hiermee).
  var veranderd: (() -> Void)?

  init(bestand: URL?) {
    self.bestand = bestand
    if let bestand, let d = try? Data(contentsOf: bestand) {
      let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
      lijst = (try? dec.decode([Regel].self, from: d)) ?? []
    }
  }

  var alle: [Regel] { slot.withLock { lijst } }
  var actief: [Regel] { alle.filter { $0.status == .actief } }
  /// Wat eerder gold, nieuwste eerst.
  var eerder: [Regel] { alle.filter { $0.status != .actief }.sorted { ($0.geschiedenis.last?.wanneer ?? .distantPast) > ($1.geschiedenis.last?.wanneer ?? .distantPast) } }

  /// Een nieuwe regel. Een actieve van dezelfde sleutel wordt vervangen (met geschiedenis); precies dezelfde regel nog eens:
  /// niets nieuws, die geldt al.
  @discardableResult func voegToe(_ soort: RegelSoort, zin: String, nu: Date = Date()) -> (nieuw: Regel, vervangen: Regel?) {
    let uit: (Regel, Regel?) = slot.withLock {
      if let i = lijst.firstIndex(where: { $0.status == .actief && $0.soort == soort }) { return (lijst[i], nil) }
      var n = Regel(soort: soort, zin: zin)
      n.geschiedenis = [.init(wanneer: nu, wat: .aangemaakt, zin: zin)]
      var oud: Regel?
      if let i = lijst.firstIndex(where: { $0.status == .actief && $0.soort.sleutel == soort.sleutel }) {
        lijst[i].status = .vervangen
        lijst[i].geschiedenis.append(.init(wanneer: nu, wat: .vervangen, zin: zin, door: n.id))
        oud = lijst[i]
      }
      lijst.append(n)
      return (n, oud)
    }
    bewaar()
    return uit
  }

  /// Intrekken: de regel blijft in de geschiedenis staan, maar geldt niet meer.
  @discardableResult func trekIn(_ id: UUID, zin: String, nu: Date = Date()) -> Regel? {
    let uit: Regel? = slot.withLock {
      guard let i = lijst.firstIndex(where: { $0.id == id && $0.status == .actief }) else { return nil }
      lijst[i].status = .ingetrokken
      lijst[i].geschiedenis.append(.init(wanneer: nu, wat: .ingetrokken, zin: zin))
      return lijst[i]
    }
    if uit != nil { bewaar() }
    return uit
  }

  /// Een ingetrokken regel weer aan ("Zet terug"): als nieuwe regel, met verwijzing in de geschiedenis.
  @discardableResult func zetTerug(_ id: UUID, nu: Date = Date()) -> Regel? {
    guard let r = alle.first(where: { $0.id == id }), r.status != .actief else { return nil }
    return voegToe(r.soort, zin: r.zin, nu: nu).nieuw
  }

  private func bewaar() {
    if let bestand {
      let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601; enc.outputFormatting = [.prettyPrinted, .sortedKeys]
      if let d = try? enc.encode(alle) { Self.schrijf(d, naar: bestand) }
    }
    veranderd?()
  }

  /// Schrijven, versleuteld zolang het toestel op slot is. Faalt dat (16 nov: op macOS buiten een app-container geeft
  /// .completeFileProtection fout 513, en `try?` verloor dan stil al je regels), dan op de Mac zonder die bescherming per
  /// bestand (de map van de app is van jou alleen); op de iPhone niet, maar wel zichtbaar in het logboek. Geeft terug of het lukte.
  @discardableResult static func schrijf(_ d: Data, naar bestand: URL) -> Bool {
    do { try d.write(to: bestand, options: [.atomic, .completeFileProtection]); return true }
    catch {
#if os(macOS)
      do { try d.write(to: bestand, options: [.atomic]); return true }
      catch { print("[Regels] niet bewaard: \(error.localizedDescription)"); return false }
#else
      print("[Regels] niet bewaard: \(error.localizedDescription)")
      return false
#endif
    }
  }

  // MARK: toetsen tegen een actie

  /// De eerste actieve regel die deze actie verbiedt, of nil.
  func botst(_ h: Handeling, kalender: Calendar = .current) -> Regel? {
    actief.first { Self.verbiedt($0.soort, h, kalender: kalender) }
  }

  static func verbiedt(_ s: RegelSoort, _ h: Handeling, kalender k: Calendar) -> Bool {
    switch s {
    // Een ontvanger telt bij elke soort (een verzette afspraak stuurt ook bericht); een tijd bij plannen en wijzigen
    // (verzetten), nooit bij verwijderen (afzeggen mag altijd).
    case .nooitNaar(let wie):
      return h.aan.contains { past(wie, op: $0) }
    case .nietNa(let m):
      guard h.soort == .plannen || h.soort == .wijzigen else { return false }
      return h.wanneer.contains { iv in
        let begin = minuut(iv.start, k), eind = minuut(iv.end, k)
        // Over middernacht heen, of begint/eindigt na de grens.
        return !k.isDate(iv.start, inSameDayAs: iv.end.addingTimeInterval(-1)) || begin >= m || eind > m
      }
    case .nietVoor(let m):
      guard h.soort == .plannen || h.soort == .wijzigen else { return false }
      return h.wanneer.contains { minuut($0.start, k) < m }
    case .nietInWeekend:
      guard h.soort == .plannen || h.soort == .wijzigen else { return false }
      return h.wanneer.contains { k.isDateInWeekend($0.start) || k.isDateInWeekend($0.end.addingTimeInterval(-1)) }
    case .nooitVerwijderen:
      return h.soort == .verwijderen
    }
  }

  private static func minuut(_ d: Date, _ k: Calendar) -> Int {
    let c = k.dateComponents([.hour, .minute], from: d); return (c.hour ?? 0) * 60 + (c.minute ?? 0)
  }

  /// Past "sanne" op "Sanne de Vries <sanne@voorbeeld.nl>"? Een adres moet helemaal gelijk zijn; een naam als heel woord.
  static func past(_ wie: String, op ontvanger: String) -> Bool {
    let w = normaal(wie), o = normaal(ontvanger)
    guard !w.isEmpty else { return false }
    if w.contains("@") { return o.contains(w) && adressen(in: o).contains(w) }
    let woorden = o.split { !$0.isLetter && !$0.isNumber }.map(String.init)
    let deel = w.split { !$0.isLetter && !$0.isNumber }.map(String.init)
    guard !deel.isEmpty, deel.count <= woorden.count else { return false }
    // Alle woorden van de naam, achter elkaar ("sanne de vries"), in de naam of het adres van de ontvanger.
    for i in 0...(woorden.count - deel.count) where Array(woorden[i..<(i + deel.count)]) == deel { return true }
    return false
  }
  private static func adressen(in t: String) -> [String] {
    t.split { $0 == " " || $0 == "<" || $0 == ">" || $0 == "," || $0 == ";" || $0 == "(" || $0 == ")" }.map(String.init).filter { $0.contains("@") }
  }
  static func normaal(_ s: String) -> String {
    s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).trimmingCharacters(in: .whitespacesAndNewlines)
  }
  static func tijd(_ m: Int) -> String { String(format: "%02d:%02d", m / 60, m % 60) }
}

// MARK: - herkennen in jouw vraag (code, geen model)

extension JouwRegels {
  enum Opdracht: Equatable, Sendable {
    case nieuw(RegelSoort)
    /// Intrekken: de soort die weg moet ("je mag weer mailen naar Sanne").
    case intrekken(RegelSoort)
  }

  private static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  private static func groep(_ r: NSRegularExpression, _ t: String, _ n: Int = 1) -> String? {
    guard let m = r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), m.numberOfRanges > n, let g = Range(m.range(at: n), in: t) else { return nil }
    return String(t[g])
  }
  private static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }

  // Een vraag ("Mail ik nooit naar Sanne?", "Waarom plan je niets na 22:00?") is geen opdracht.
  private static let vraagRx = rx(#"\?\s*$|^\s*(waarom|hoe|wat|wanneer|welke|wie|why|how|what|when|which|who|warum|wie|was|wann|welche|wer|mag ik|kan ik|can i|darf ich)\b"#)
  private static let nooitRx = rx(#"\b(nooit|niet meer|never|don'?t ever|do not ever|don'?t|do not|niemals|nie|nicht mehr)\b"#)
  private static let sturenRx = rx(#"\b(mail\w*|e-?mail\w*|stuur\w*|sturen|bericht\w*|whatsapp\w*|appen|app|message|text|send|write|schreib\w*|schick\w*|nachricht\w*)\b"#)
  /// "naar Sanne", "to Sanne", "an Sanne", of het lijdend voorwerp bij "e-mail Sanne"/"never email Sanne".
  /// Een naam: het eerste woord (of adres), daarna alleen woorden met een hoofdletter, eventueel na "de", "van" of "von".
  private static let naarRx = rx(#"\b(?:naar|aan|to|an)\s+([\p{L}0-9][\p{L}0-9'._@+-]*(?:\s+(?:(?:de|van|der|den|von|ter)\s+)*(?-i:\p{Lu})[\p{L}'-]+){0,3})"#)
  private static let lijdendRx = rx(#"\b(?:e-?mail|mail|message|text)\s+([\p{L}0-9][\p{L}0-9'._@+-]*(?:\s+(?:(?:de|van|der|den|von|ter)\s+)*(?-i:\p{Lu})[\p{L}'-]+){0,2})"#)
  private static let plannenRx = rx(#"\b(plan\w*|inplan\w*|in te plannen|afspra\w*|agenda|schedul\w*|book\w*|meeting\w*|calendar|termin\w*|einplan\w*)\b"#)
  /// "Plan niets na 22:00", "geen afspraken voor 8 uur", "no meetings on weekends".
  private static let altijdRx = rx(#"\b(altijd|ooit|voortaan|vanaf nu|from now on|always|ever|immer|ab jetzt|ab sofort)\b"#)
  private static let eenDagRx = rx(#"\b(vandaag|morgen|overmorgen|vanavond|maandag|dinsdag|woensdag|donderdag|vrijdag|deze week|volgende week|today|tomorrow|tonight|monday|tuesday|wednesday|thursday|friday|this week|next week|heute|morgen|übermorgen|montag|dienstag|mittwoch|donnerstag|freitag|nächste woche|diese woche|\d{1,2}[-/]\d{1,2}|\d{1,2} (jan|feb|mrt|maart|apr|mei|jun|jul|aug|sep|okt|nov|dec)\w*)\b"#)
  private static let geenRx = rx(#"\b(niets|niks|geen|nothing|no|nichts|keine?n?)\b"#)
  private static let naTijdRx = rx(#"\b(?:na|after|nach|later dan|later than|spaeter als|später als)\s+(\d{1,2})(?:[:.u](\d{2}))?\s*(uur|u|h|pm|am|p\.m\.|a\.m\.|uhr|'s avonds|s avonds)?"#)
  private static let voorTijdRx = rx(#"\b(?:voor|before|vor|eerder dan|earlier than|frueher als|früher als)\s+(\d{1,2})(?:[:.u](\d{2}))?\s*(uur|u|h|pm|am|p\.m\.|a\.m\.|uhr|'s ochtends|s ochtends)?"#)
  private static let weekendRx = rx(#"\b(weekend\w*|zaterdag en zondag|saturdays? (and|or) sundays?|wochenende\w*)\b"#)
  private static let verwijderRx = rx(#"\b(verwijder\w*|gooi\w*\b.{0,30}\bweg|weggooien|wis\w*|delete\w*|trash|lösch\w*|losch\w*)\b"#)
  private static let weerMagRx = rx(#"\b(je mag weer|mag weer|mag je weer|you can again|you may again|it'?s ok(ay)? to|du darfst wieder|darfst wieder)\b"#)
  private static let schrapRx = rx(#"\b(vergeet|schrap|trek\b.{0,30}\bin|haal\b.{0,40}\bweg|forget|remove|drop|revoke|vergiss|entfern\w*|lösch\w*)\b.{0,40}\b(regel|rule|regel\w*)\b"#)
  private static let geenNaam: Set<String> = ["mij", "me", "mezelf", "myself", "mich", "iemand", "anyone", "someone", "niemand", "nobody", "jemand", "de", "het", "the", "een", "a", "an",
                                              "mijn", "my", "mein", "meine", "melo", "kamelo", "inbox", "spam",
                                              "om", "over", "voor", "aan", "met", "naar", "to", "about", "for", "with", "um", "über", "für", "mit", "an"]

  /// De opdracht in jouw vraag, of nil. Alleen een korte, duidelijke opdracht aan Melo telt.
  static func herken(_ zin: String) -> Opdracht? {
    // De iPhone typt een krul (don’t): gelijk aan een gewone apostrof.
    let t = zin.replacingOccurrences(of: "’", with: "'").trimmingCharacters(in: .whitespacesAndNewlines)
    guard !t.isEmpty, t.count <= 160, !treft(vraagRx, t) else { return nil }
    // Intrekken: "je mag weer mailen naar Sanne", "vergeet de regel over 22:00".
    let intrekken = treft(weerMagRx, t) || treft(schrapRx, t)
    // "Plan geen afspraak morgen na 14:00" is een vraag voor één dag, geen regel; "plan nooit iets na 22:00" wel.
    let altijd = treft(nooitRx, t) || treft(altijdRx, t)
    guard intrekken || altijd || (treft(geenRx, t) && treft(plannenRx, t) && !treft(eenDagRx, t)) else { return nil }
    guard let s = soort(in: t, intrekken: intrekken) else { return nil }
    return intrekken ? .intrekken(s) : .nieuw(s)
  }

  private static func soort(in t: String, intrekken: Bool) -> RegelSoort? {
    if treft(plannenRx, t) || intrekken {
      if let m = tijd(naTijdRx, t, avond: true) { return .nietNa(m) }
      if let m = tijd(voorTijdRx, t, avond: false) { return .nietVoor(m) }
      if treft(weekendRx, t) { return .nietInWeekend }
    }
    // Mailen en verwijderen alleen met een echt "nooit"/"never" of bij intrekken (16 nov: "Schrijf een mail om een afspraak te
    // verzetten. Gebruik geen invulvelden." kwam via "geen" + "afspraak" binnen en werd "Nooit mailen naar om").
    guard intrekken || treft(nooitRx, t) || treft(altijdRx, t) else { return nil }
    if treft(sturenRx, t), let wie = ontvanger(t) { return .nooitNaar(wie) }
    if treft(verwijderRx, t), !treft(sturenRx, t) || t.lowercased().contains("mail") { return .nooitVerwijderen }
    if intrekken, treft(rx(#"\b(verwijder|delete|lösch)\w*"#), t) { return .nooitVerwijderen }
    return nil
  }

  /// "22", "22:00", "10 pm", "22u", "half elf" niet (te vaag). Zonder am/pm en onder de 12 bij "na": 's avonds (na 10 = 22:00).
  private static func tijd(_ r: NSRegularExpression, _ t: String, avond: Bool) -> Int? {
    guard let u = groep(r, t, 1).flatMap(Int.init), (0...24).contains(u) else { return nil }
    let mm = groep(r, t, 2).flatMap(Int.init) ?? 0
    guard (0..<60).contains(mm) else { return nil }
    let teken = (groep(r, t, 3) ?? "").lowercased()
    var uur = u
    if teken.hasPrefix("p") || teken.contains("avond") { if uur < 12 { uur += 12 } }
    else if teken.hasPrefix("a") || teken.contains("ochtend") { if uur == 12 { uur = 0 } }
    else if avond, uur < 12, uur >= 6 { uur += 12 }
    return Swift.min(uur * 60 + mm, 24 * 60)
  }

  private static func ontvanger(_ t: String) -> String? {
    let kandidaat = groep(naarRx, t) ?? groep(lijdendRx, t)
    guard var w = kandidaat else { return nil }
    // Stopwoorden aan het eind weg ("naar Sanne meer", "to Sanne again", "naar Sanne sturen").
    let staart: Set<String> = ["meer", "ooit", "again", "ever", "anymore", "mehr", "sturen", "mailen", "sturen.", "please", "aub", "alsjeblieft", "bitte", "een", "mail", "mails", "bericht", "berichten"]
    var delen = w.split(separator: " ").map(String.init)
    while let l = delen.last, staart.contains(l.lowercased().trimmingCharacters(in: .punctuationCharacters)) { delen.removeLast() }
    w = delen.joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: ".,!;:"))
    guard let eerste = delen.first?.lowercased(), !geenNaam.contains(eerste), !w.isEmpty else { return nil }
    return w
  }

  /// Wat Melo zegt na een regel (code, geen model).
  static func zin(_ o: Opdracht, nieuw: Regel?, vervangen: Regel?, gevonden: Bool) -> String {
    switch o {
    case .nieuw(let s):
      if nieuw == nil { return L("Die regel geldt al: \(s.tekst).", "That rule already applies: \(s.tekst).", "Diese Regel gilt schon: \(s.tekst).") }
      if let v = vervangen { return L("Regel aangepast: \(s.tekst). Eerder: \(v.tekst).", "Rule updated: \(s.tekst). Before: \(v.tekst).", "Regel geändert: \(s.tekst). Vorher: \(v.tekst).") }
      return L("Regel bewaard: \(s.tekst).", "Rule saved: \(s.tekst).", "Regel gespeichert: \(s.tekst).")
    case .intrekken(let s):
      return gevonden ? L("Regel ingetrokken: \(s.tekst).", "Rule removed: \(s.tekst).", "Regel entfernt: \(s.tekst).")
        : L("Die regel had ik niet.", "I didn't have that rule.", "Diese Regel hatte ich nicht.")
    }
  }

  /// Het hele verloop voor de chat: herkennen, bewaren of intrekken, en de zin. Nil = geen regel in deze vraag.
  func verwerk(_ vraag: String, nu: Date = Date()) -> String? {
    guard let o = Self.herken(vraag) else { return nil }
    switch o {
    case .nieuw(let s):
      let bestond = actief.contains { $0.soort == s }
      let (n, v) = voegToe(s, zin: vraag, nu: nu)
      return Self.zin(o, nieuw: bestond ? nil : n, vervangen: v, gevonden: true)
    case .intrekken(let s):
      // Dezelfde sleutel: een naam zonder hoofdletters, of een tijd die anders genoemd werd ("vergeet de regel over na 10").
      let r = actief.first { $0.soort == s } ?? actief.first { $0.soort.sleutel == s.sleutel }
      let weg = r.flatMap { trekIn($0.id, zin: vraag, nu: nu) }
      return Self.zin(.intrekken(weg?.soort ?? s), nieuw: nil, vervangen: nil, gevonden: weg != nil)
    }
  }
}
