// Mail uit een tijdvak (15 nov 2026). De maker: "Kijk naar mijn mail van een maand geleden en geef weer wat belangrijk is en of
// ik iets heb gemist" gaf de nieuwste mail in Outlook, niet die van half oktober. Nu leest de code het tijdvak uit de vraag
// (MailPeriode.uit), haalt alleen mail uit dat tijdvak op (Outlook, Gmail, iCloud Mail) en deelt hem zelf in groepen in:
// gemist, belangrijk, kan weg, verdacht (Outlook.groepeer). De openingszin met het tijdvak en de aantallen schrijft de code;
// het model schrijft alleen de zinnen erna, zodat er nooit een verzonnen getal in staat.
// Toets: sh toets-mailperiode.sh (vaste "nu": zondag 15 nov 2026 12:29, Europe/Amsterdam). Hetzelfde bestand in melo-ios en melo-mac.
import Foundation

enum MailPeriode {
  /// De kalender met maandag als eerste dag van de week (vorige week = maandag t/m zondag, ook op een Engelse iPhone).
  static var kal: Calendar { var k = Calendar.current; k.firstWeekday = 2; k.minimumDaysInFirstWeek = 4; return k }

  static let maanden: [[String]] = [
    ["januari", "january", "januar", "jan"], ["februari", "february", "februar", "feb"], ["maart", "march", "märz", "maerz", "mrt"],
    ["april", "apr"], ["mei", "may", "mai"], ["juni", "june", "jun"], ["juli", "july", "jul"], ["augustus", "august", "aug"],
    ["september", "sept", "sep"], ["oktober", "october", "okt", "oct"], ["november", "nov"], ["december", "dezember", "dec", "dez"],
  ]
  private static let maandRx = "(" + maanden.flatMap { $0 }.sorted { $0.count > $1.count }.joined(separator: "|") + ")"
  static func maand(_ w: String) -> Int? { maanden.firstIndex { $0.contains(w.lowercased()) }.map { $0 + 1 } }

  private static let getallen: [String: Int] = [
    "een paar": 2, "a couple of": 2, "a few": 3, "ein paar": 2, "een": 1, "één": 1, "a": 1, "an": 1, "one": 1, "ein": 1, "eine": 1,
    "einem": 1, "einer": 1, "twee": 2, "two": 2, "zwei": 2, "drie": 3, "three": 3, "drei": 3, "vier": 4, "four": 4, "vijf": 5,
    "five": 5, "fünf": 5, "zes": 6, "six": 6, "sechs": 6, "zeven": 7, "seven": 7, "sieben": 7, "acht": 8, "eight": 8, "tien": 10, "ten": 10, "zehn": 10,
  ]
  private static let getalRx = "(\\d{1,3}|" + getallen.keys.sorted { $0.count > $1.count }.joined(separator: "|") + ")"
  private static func getal(_ s: String?) -> Int? { s.flatMap { Int($0) ?? getallen[$0.lowercased()] } }

  enum Eenheid { case dag, week, maand, jaar }
  private static let eenheidRx = "(dagen|dag|days|day|tagen|tage|tag|weken|week|weeks|wochen|woche|maanden|maand|months|month|monaten|monate|monat|jaren|jaar|years|year|jahren|jahre|jahr)"
  private static func eenheid(_ s: String) -> Eenheid {
    let s = s.lowercased()
    if s.hasPrefix("dag") || s.hasPrefix("day") || s.hasPrefix("tag") { return .dag }
    if s.hasPrefix("we") || s.hasPrefix("wo") { return .week }
    if s.hasPrefix("maand") || s.hasPrefix("month") || s.hasPrefix("monat") { return .maand }
    return .jaar
  }

  private static let weekdagen = [["zondag", "sunday", "sonntag"], ["maandag", "monday", "montag"], ["dinsdag", "tuesday", "dienstag"],
                                  ["woensdag", "wednesday", "mittwoch"], ["donderdag", "thursday", "donnerstag"], ["vrijdag", "friday", "freitag"],
                                  ["zaterdag", "saturday", "samstag"]]
  private static let sinds = "(?:sinds|since|seit|vanaf)"

  private static func zoek(_ p: String, _ t: String) -> [String?]? {
    guard let r = try? NSRegularExpression(pattern: p, options: [.caseInsensitive]),
          let m = r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) else { return nil }
    return (0..<m.numberOfRanges).map { i in Range(m.range(at: i), in: t).map { String(t[$0]) } }
  }

  /// Het tijdvak waar een mailvraag over gaat, of nil als de vraag geen tijdvak noemt (dan blijft alles zoals het was).
  /// Het einde ligt nooit na `nu`; een tijdvak dat nog moet komen is nil.
  static func uit(_ vraag: String, nu: Date) -> DateInterval? {
    let k = kal, l = vraag.lowercased(), vandaag = k.startOfDay(for: nu)
    func dag(_ n: Int, _ d: Date = vandaag) -> Date { k.date(byAdding: .day, value: n, to: k.startOfDay(for: d))! }
    func klaar(_ a: Date, _ b: Date) -> DateInterval? {
      let eind = min(b, nu)
      return a < eind ? DateInterval(start: a, end: eind) : nil
    }
    /// De laatste keer dat dag/maand/jaar viel (niet later dan vandaag).
    func datum(_ d: Int, _ m: Int, _ j: Int?) -> Date? {
      var jaar = j ?? k.component(.year, from: nu)
      guard var x = k.date(from: DateComponents(year: jaar, month: m, day: d)), k.component(.day, from: x) == d else { return nil }
      if j == nil, x > nu { jaar -= 1; x = k.date(from: DateComponents(year: jaar, month: m, day: d)) ?? x }
      return x
    }
    func maandBegin(_ m: Int, _ j: Int?) -> Date? {
      var jaar = j ?? k.component(.year, from: nu)
      if j == nil, m > k.component(.month, from: nu) { jaar -= 1 }
      return k.date(from: DateComponents(year: jaar, month: m, day: 1))
    }
    func week(_ d: Date) -> DateInterval { k.dateInterval(of: .weekOfYear, for: d)! }
    let b = #"(?<![\p{L}\d])"#, e = #"(?![\p{L}\d])"#

    // 1. "tussen 1 en 10 oktober", "van 1 tot 10 oktober", "from 1 to 10 October", "vom 1. bis 10. Oktober", "28 oktober t/m 3 november"
    if let g = zoek(b + #"(\d{1,2})\.?\s*"# + maandRx + #"?\s*(?:tot en met|tot|t/m|en|and|to|until|till|through|und|bis|-|–)\s*(?:dem\s+|the\s+)?(\d{1,2})\.?\s*"# + maandRx + e + #"(?:\s+(\d{4}))?"#, l),
       let d2 = Int(g[3] ?? ""), let m2 = maand(g[4] ?? ""), let d1 = Int(g[1] ?? "") {
      let m1 = g[2].flatMap(maand) ?? m2
      // Het jaar: dat van het begin, de laatste keer dat het viel (een einde na vandaag wordt vandaag).
      let j = g[5].flatMap { Int($0) }.map { $0 - (m1 > m2 ? 1 : 0) }
      if let begin = datum(d1, m1, j),
         let eind = k.date(from: DateComponents(year: k.component(.year, from: begin) + (m1 > m2 ? 1 : 0), month: m2, day: d2)), begin <= eind {
        return klaar(begin, dag(1, eind))
      }
    }
    // 2. "N dagen/weken/maanden geleden", "a month ago", "vor einem Monat"
    let geleden = zoek(b + getalRx + #"\s+"# + eenheidRx + #"\s+(?:geleden|ago|her)"# + e, l).map { ($0[1], $0[2]) }
      ?? zoek(b + #"vor\s+"# + getalRx + #"\s+"# + eenheidRx + e, l).map { ($0[1], $0[2]) }
    if let (n, w) = geleden, let n = getal(n), let w {
      switch eenheid(w) {
      case .dag: return klaar(dag(-n), dag(1 - n))
      case .week: let x = week(k.date(byAdding: .weekOfYear, value: -n, to: nu)!); return klaar(x.start, x.end)
      case .maand:
        let x = k.startOfDay(for: k.date(byAdding: .month, value: -n, to: nu)!)
        return klaar(dag(-7, x), dag(8, x))
      case .jaar:
        let x = k.startOfDay(for: k.date(byAdding: .year, value: -n, to: nu)!)
        return klaar(dag(-15, x), dag(16, x))
      }
    }
    // 3. "de laatste 3 dagen", "afgelopen week", "the past two weeks", "in den letzten 7 Tagen": tot nu
    if let g = zoek(b + #"(the\s+|de\s+|die\s+|in\s+den\s+|in\s+the\s+|over\s+the\s+)?(laatste|afgelopen|past|last|letzten|vergangenen|vorigen)\s+(?:"# + getalRx + #"\s+)?"# + eenheidRx + e, l) {
      let woord = (g[2] ?? "").lowercased(), n = getal(g[3])
      let rollend = n != nil || g[1] != nil || ["laatste", "afgelopen", "past", "vergangenen", "letzten"].contains(woord)
      if rollend {
        let n = n ?? 1
        switch eenheid(g[4] ?? "") {
        case .dag: return klaar(dag(1 - n), nu)
        case .week: return klaar(k.startOfDay(for: k.date(byAdding: .day, value: -7 * n, to: nu)!), nu)
        case .maand: return klaar(k.startOfDay(for: k.date(byAdding: .month, value: -n, to: nu)!), nu)
        case .jaar: return klaar(k.startOfDay(for: k.date(byAdding: .year, value: -n, to: nu)!), nu)
        }
      }
    }
    // 4. "sinds dinsdag", "since Tuesday", "seit Montag", "sinds gisteren", "sinds vorige week", "sinds 3 november", "sinds oktober"
    if zoek(b + sinds + #"\s"#, l) != nil {
      for (i, namen) in weekdagen.enumerated() where zoek(b + sinds + #"\s+(?:last\s+|vorige\s+|afgelopen\s+|letzten\s+)?(?:"# + namen.joined(separator: "|") + ")" + e, l) != nil {
        var terug = (k.component(.weekday, from: nu) - (i + 1) + 7) % 7
        if terug == 0 { terug = 7 }
        return klaar(dag(-terug), nu)
      }
      if zoek(b + sinds + #"\s+(?:gisteren|yesterday|gestern)"# + e, l) != nil { return klaar(dag(-1), nu) }
      if zoek(b + sinds + #"\s+(?:vorige week|last week|letzter woche|vergangener woche)"# + e, l) != nil { return klaar(week(dag(-7)).start, nu) }
      if zoek(b + sinds + #"\s+(?:vorige maand|last month|letztem monat)"# + e, l) != nil {
        return klaar(k.dateInterval(of: .month, for: k.date(byAdding: .month, value: -1, to: nu)!)!.start, nu)
      }
      if let g = zoek(b + sinds + #"\s+(?:de\s+|the\s+|dem\s+)?(\d{1,2})\.?\s+"# + maandRx + e + #"(?:\s+(\d{4}))?"#, l),
         let d = Int(g[1] ?? ""), let m = maand(g[2] ?? ""), let x = datum(d, m, g[3].flatMap { Int($0) }) { return klaar(x, nu) }
      if let g = zoek(b + sinds + #"\s+(?:begin\s+|early\s+|anfang\s+)?"# + maandRx + e + #"(?:\s+(\d{4}))?"#, l),
         let m = maand(g[1] ?? ""), let x = maandBegin(m, g[2].flatMap { Int($0) }) { return klaar(x, nu) }
    }
    // 5. vorige week / last week, vorige maand / last month, vorig jaar / last year: het hele vorige tijdvak
    if zoek(b + #"(vorige week|last week|letzte woche|vorige woche|vergangene woche)"# + e, l) != nil { let x = week(dag(-7)); return klaar(x.start, x.end) }
    if zoek(b + #"(vorige maand|last month|letzten monat|vorigen monat|letzter monat)"# + e, l) != nil {
      let x = k.dateInterval(of: .month, for: k.date(byAdding: .month, value: -1, to: nu)!)!; return klaar(x.start, x.end)
    }
    if zoek(b + #"(vorig jaar|last year|letztes jahr|vorigen jahr)"# + e, l) != nil {
      let x = k.dateInterval(of: .year, for: k.date(byAdding: .year, value: -1, to: nu)!)!; return klaar(x.start, x.end)
    }
    // 6. deze week / deze maand: van het begin tot nu
    if zoek(b + #"(deze week|this week|diese woche)"# + e, l) != nil { return klaar(week(nu).start, nu) }
    if zoek(b + #"(deze maand|this month|diesen monat|dieser monat)"# + e, l) != nil { return klaar(k.dateInterval(of: .month, for: nu)!.start, nu) }
    // 7. eergisteren, gisteren, vandaag
    if zoek(b + #"(eergisteren|day before yesterday|vorgestern)"# + e, l) != nil { return klaar(dag(-2), dag(-1)) }
    if zoek(b + #"(gisteren|gisteravond|gistermiddag|gisterochtend|yesterday|gestern)"# + e, l) != nil { return klaar(dag(-1), vandaag) }
    if zoek(b + #"(vandaag|vanochtend|vanmorgen|vanmiddag|today|this morning|heute)"# + e, l) != nil { return klaar(vandaag, nu) }
    // 8. één dag: "op 3 november", "on 3 November", "am 3. Oktober", "van 3 oktober"
    if let g = zoek(b + #"(\d{1,2})\.?\s+"# + maandRx + e + #"(?:\s+(\d{4}))?"#, l), let d = Int(g[1] ?? ""), let m = maand(g[2] ?? ""),
       let x = datum(d, m, g[3].flatMap { Int($0) }) { return klaar(x, dag(1, x)) }
    // 9. een hele maand: "in oktober", "van oktober", "in October", "im Oktober", "from October"
    if let g = zoek(b + #"(?:in|im|van|uit|of|from|during|tijdens|aus|vom)\s+(?:begin\s+|eind\s+|early\s+|late\s+)?"# + maandRx + e + #"(?:\s+(\d{4}))?"#, l),
       let m = maand(g[1] ?? ""), m != 5 || ["mei", "mai"].contains(g[1]?.lowercased() ?? "") || zoek(#"\b(in|during|of)\s+may\b"#, l) != nil,
       let x = maandBegin(m, g[2].flatMap { Int($0) }) {
      return klaar(x, k.date(byAdding: .month, value: 1, to: x)!)
    }
    return nil
  }

  // MARK: in woorden

  /// De laatste dag die nog bij het tijdvak hoort (het einde zelf hoort er niet bij).
  static func laatsteDag(_ p: DateInterval) -> Date { kal.startOfDay(for: p.end.addingTimeInterval(-1)) }
  static func eenDag(_ p: DateInterval) -> Bool { kal.isDate(p.start, inSameDayAs: laatsteDag(p)) }

  private static func datumTekst(_ d: Date, maand: Bool, jaar: Bool) -> String {
    let k = kal
    let f = DateFormatter(); f.locale = MeloTaal.nu.locale
    let dag = "\(k.component(.day, from: d))" + (MeloTaal.nu == .de ? "." : "")
    guard maand else { return dag }
    let m = f.standaloneMonthSymbols[k.component(.month, from: d) - 1]
    return dag + " " + m + (jaar ? " \(k.component(.year, from: d))" : "")
  }
  private static func paar(_ p: DateInterval, nu: Date) -> (String, String?) {
    let k = kal, a = k.startOfDay(for: p.start), z = laatsteDag(p), ditJaar = k.component(.year, from: nu)
    let zelfdeJaar = k.component(.year, from: a) == k.component(.year, from: z)
    let zJaar = k.component(.year, from: z) != ditJaar || !zelfdeJaar
    if eenDag(p) { return (datumTekst(a, maand: true, jaar: zJaar), nil) }
    let zelfdeMaand = zelfdeJaar && k.component(.month, from: a) == k.component(.month, from: z)
    return (datumTekst(a, maand: !zelfdeMaand, jaar: !zelfdeJaar), datumTekst(z, maand: true, jaar: zJaar))
  }
  /// "8 tot 22 oktober", "28 oktober tot 3 november", "14 november" (en: "8 to 22 October", de: "8. bis 22. Oktober").
  static func vanTot(_ p: DateInterval, nu: Date = Date()) -> String {
    let (a, z) = paar(p, nu: nu)
    guard let z else { return a }
    return a + " " + L("tot", "to", "bis") + " " + z
  }
  /// "tussen 8 en 22 oktober", "op 14 november" (en: "between 8 and 22 October", "on 14 November").
  static func tussen(_ p: DateInterval, nu: Date = Date()) -> String {
    let (a, z) = paar(p, nu: nu)
    guard let z else { return L("op ", "on ", "am ") + a }
    return L("tussen \(a) en \(z)", "between \(a) and \(z)", "zwischen dem \(a) und \(z)")
  }
  /// "Mail van 8 tot 22 oktober" (de kop boven de lijst en het begin van de feitenzin).
  static func kop(_ p: DateInterval, nu: Date = Date()) -> String {
    L("Mail van ", "Email from ", "E-Mail vom ") + vanTot(p, nu: nu)
  }

  // MARK: zoeken per dienst

  private static func opmaak(_ d: Date, _ vorm: String) -> String {
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = kal.timeZone; f.dateFormat = vorm
    return f.string(from: d)
  }
  /// "2026-10-08" in de eigen tijdzone (GitHub-zoeken: updated:2026-10-08..2026-10-22).
  static func dagTekst(_ d: Date) -> String { opmaak(d, "yyyy-MM-dd") }
  /// Gmail: after:2026/10/08 before:2026/10/23 (before telt de dag zelf niet mee).
  static func gmail(_ p: DateInterval) -> String {
    "after:" + opmaak(kal.startOfDay(for: p.start), "yyyy/MM/dd") + " before:" + opmaak(kal.date(byAdding: .day, value: 1, to: laatsteDag(p))!, "yyyy/MM/dd")
  }
  /// IMAP: SINCE 8-Oct-2026 BEFORE 23-Oct-2026 (in de eigen tijdzone, niet in UTC: anders schuift het een dag).
  static func imap(_ p: DateInterval) -> String {
    "SINCE " + opmaak(kal.startOfDay(for: p.start), "d-MMM-yyyy") + " BEFORE " + opmaak(kal.date(byAdding: .day, value: 1, to: laatsteDag(p))!, "d-MMM-yyyy")
  }
  /// Graph: receivedDateTime ge … and receivedDateTime lt … (UTC).
  static func graph(_ p: DateInterval) -> (van: String, tot: String) {
    let f = ISO8601DateFormatter()
    return (f.string(from: p.start), f.string(from: p.end))
  }
}

// MARK: - overzicht: gemist, belangrijk, kan weg, verdacht

extension Outlook {
  struct Overzicht: Equatable {
    var gemist: [Mail] = [], belangrijk: [Mail] = [], kanWeg: [Mail] = [], verdacht: [Mail] = [], gewoon: [Mail] = []
    var totaal: Int { gemist.count + belangrijk.count + kanWeg.count + verdacht.count + gewoon.count }
  }

  /// De mails in groepen (code, geen model). `verstuurd`: per gesprek wanneer je er het laatst iets in stuurde; nil als de
  /// dienst dat niet kan zeggen (dan telt ongelezen als niet beantwoord).
  /// - verdacht: echte phishing-tekens (MailRegels.verdacht: SPF/DKIM/DMARC faalde, een merk-lijkend domein, inloggen of betalen
  ///   via een vreemde link) of een opdracht aan een AI in de mail. Alleen in Ongewenst staan is niet genoeg: dat is kan weg (15 nov).
  /// - gemist: vraagt om antwoord en je antwoordde niet; of belangrijk, ongelezen en niet beantwoord
  /// - belangrijk: belangrijk, met vlag of hoge prioriteit (en niet gemist)
  /// - kan weg: nieuwsbrief, reclame, afgehandeld
  /// Een verzendlijst of systeem (m.automatisch) is nooit gemist; belangrijk alleen met jouw eigen vlag of ster (15 nov).
  static func groepeer(_ mails: [Mail], verstuurd: [String: Date]?) -> Overzicht {
    var o = Overzicht()
    func beantwoord(_ m: Mail) -> Bool {
      guard let verstuurd else { return m.gelezen && m.label != .vraag }
      return !m.gesprek.isEmpty && (verstuurd[m.gesprek] ?? .distantPast) >= m.datum
    }
    for m in mails.sorted(by: { $0.datum > $1.datum }) {
      if m.label == .verdacht || opdrachtInMail(m.onderwerp + "\n" + m.stukje) { o.verdacht.append(m) }
      else if m.ongewenst { o.kanWeg.append(m) }
      else if m.automatisch {
        if m.label == .belangrijk { o.belangrijk.append(m) } else if [.nieuwsbrief, .reclame, .afgehandeld].contains(m.label) { o.kanWeg.append(m) } else { o.gewoon.append(m) }
      }
      else if !beantwoord(m) && (verstuurd == nil ? (!m.gelezen && (m.label == .vraag || m.label == .belangrijk)) : (m.label == .vraag || (m.label == .belangrijk && !m.gelezen))) { o.gemist.append(m) }
      else if m.label == .belangrijk || m.belangrijk { o.belangrijk.append(m) }
      else if [.nieuwsbrief, .reclame, .afgehandeld].contains(m.label) { o.kanWeg.append(m) }
      else { o.gewoon.append(m) }
    }
    // Wat om antwoord vraagt eerst, daarna de oudste (die wacht het langst).
    o.gemist.sort { ($0.label == .vraag ? 0 : 1, $0.datum) < ($1.label == .vraag ? 0 : 1, $1.datum) }
    return o
  }

  /// Van wie de mail die weg kan vooral komt: "Zalando (5), NS (3)".
  static func vooral(_ mails: [Mail], hooguit: Int = 3) -> String {
    var tel: [String: Int] = [:]
    for m in mails { tel[m.van, default: 0] += 1 }
    return tel.sorted { ($0.value, $1.key) > ($1.value, $0.key) }.prefix(hooguit).map { "\($0.key) (\($0.value))" }.joined(separator: ", ")
  }

  /// De openingszin, door de code geschreven: tijdvak, mailbox en aantallen. `vol`: de grens van het ophalen is bereikt.
  static func feitZin(_ o: Overzicht, periode p: DateInterval, waar: String, nu: Date, vol: Bool = false) -> String {
    let n = o.totaal
    if n == 0 { return L("Ik vond geen mail \(MailPeriode.tussen(p, nu: nu)) in \(waar).", "I didn’t find any email \(MailPeriode.tussen(p, nu: nu)) in \(waar).", "Ich habe \(MailPeriode.tussen(p, nu: nu)) keine E-Mail in \(waar) gefunden.") }
    let g = o.gemist.count, b = o.belangrijk.count, k = o.kanWeg.count, v = o.verdacht.count
    let aantal = vol ? L("\(n) of meer mails", "\(n) or more emails", "\(n) oder mehr E-Mails") : L(n == 1 ? "1 mail" : "\(n) mails", n == 1 ? "1 email" : "\(n) emails", n == 1 ? "1 E-Mail" : "\(n) E-Mails")
    var delen = [g == 0 ? L("niets gemist", "nothing missed", "nichts verpasst") : L("\(g) gemist", "\(g) missed", "\(g) verpasst"),
                 L("\(b) belangrijk", "\(b) important", "\(b) wichtig"),
                 L(k == 1 ? "1 kan weg" : "\(k) kunnen weg", "\(k) can go", k == 1 ? "1 kann weg" : "\(k) können weg")]
    if v > 0 { delen.append(L("\(v) verdacht", "\(v) suspicious", "\(v) verdächtig")) }
    return MailPeriode.kop(p, nu: nu) + L(" in ", " in ", " in ") + waar + ": " + aantal + ", " + delen.joined(separator: ", ") + "."
  }

  /// De achtergrond voor Melo bij een overzicht: de feitenzin (eerst zeggen), dan de groepen. Geen volledige lijst.
  static func overzichtAchtergrond(_ o: Overzicht, periode p: DateInterval, waar: String, adres: String, nu: Date, vol: Bool = false) -> String {
    let feit = feitZin(o, periode: p, waar: waar, nu: nu, vol: vol)
    guard o.totaal > 0 else { return L("(Achtergrond voor Melo: zeg precies dit en verzin niets: \(feit))", "(Note for Melo: say exactly this and don't make anything up: \(feit))", "(Hinweis für Melo: sag genau das und erfinde nichts: \(feit))") }
    func dagen(_ m: Mail) -> Int { max(0, Int(nu.timeIntervalSince(m.datum) / 86400)) }
    var regels = o.gemist.prefix(6).map { m in L("GEMIST: ", "MISSED: ", "VERPASST: ") + regel(m) + (m.automatisch ? "" : L(" — wacht \(dagen(m)) dagen", " — waiting \(dagen(m)) days", " — wartet seit \(dagen(m)) Tagen")) }
    regels += o.belangrijk.prefix(5).map { L("BELANGRIJK: ", "IMPORTANT: ", "WICHTIG: ") + regel($0, kort: true) }
    if !o.kanWeg.isEmpty {
      let junk = o.kanWeg.filter(\.ongewenst).count
      let inJunk = junk == 0 ? "" : L(", \(junk) in Ongewenst (reclame, geen phishing)", ", \(junk) in Junk (ads, not phishing)", ", \(junk) im Spam (Werbung, kein Phishing)")
      regels.append(L("KAN WEG: \(o.kanWeg.count) mails, vooral van \(vooral(o.kanWeg))\(inJunk)", "CAN GO: \(o.kanWeg.count) emails, mostly from \(vooral(o.kanWeg))\(inJunk)", "KANN WEG: \(o.kanWeg.count) E-Mails, vor allem von \(vooral(o.kanWeg))\(inJunk)"))
    }
    regels += o.verdacht.prefix(4).map { L("VERDACHT: ", "SUSPICIOUS: ", "VERDÄCHTIG: ") + regel($0, kort: true) + ($0.ongewenst ? L(" (in Ongewenst)", " (in Junk)", " (im Junk-Ordner)") : "") }
    let wat = L("mails van \(MailPeriode.vanTot(p, nu: nu)), in groepen", "emails from \(MailPeriode.vanTot(p, nu: nu)), in groups", "E-Mails vom \(MailPeriode.vanTot(p, nu: nu)), in Gruppen")
    return Tekst.achtergrond(wat: wat, waar: "\(waar) (\(adres))", regels: regels)
      + L("\n(Begin je antwoord met precies deze zin: \(feit) Geef daarna per gemiste mail één korte zin: van wie en wat er gevraagd wordt. Noem de belangrijke mails samen in één zin. Van 'kan weg' alleen het aantal en van wie vooral. Verdachte mail apart, met de waarschuwing niet op links te klikken. Geen volledige lijst van alle mails, en verzin niets.)",
          "\n(Start your answer with exactly this sentence: \(feit) Then one short sentence per missed email: who it's from and what they ask. Mention the important emails together in one sentence. For 'can go' only the count and who they're mostly from. Suspicious email separately, with a warning not to click links. No full list of all emails, and don't make anything up.)",
          "\n(Beginne deine Antwort mit genau diesem Satz: \(feit) Dann pro verpasster E-Mail ein kurzer Satz: von wem und worum gebeten wird. Die wichtigen E-Mails zusammen in einem Satz. Bei 'kann weg' nur die Zahl und von wem vor allem. Verdächtige E-Mails getrennt, mit der Warnung, keine Links anzuklicken. Keine vollständige Liste, und erfinde nichts.)")
  }

  // MARK: kort vervolg ("Heb ik iets gemist?", 15 nov: Melo herhaalde het hele overzicht woord voor woord)

  enum Groep: CaseIterable { case gemist, belangrijk, verdacht }
  private static let gemistRx = try! NSRegularExpression(pattern: #"\b(gemist|mis ik|gemist\?|missed|miss anything|did i miss|verpasst|habe ich was verpasst)\b"#, options: [.caseInsensitive])
  private static let belangrijkRx = try! NSRegularExpression(pattern: #"\b(belangrijk\w*|dringend|urgent\w*|important|wichtig\w*)\b"#, options: [.caseInsensitive])
  private static let verdachtRx = try! NSRegularExpression(pattern: #"\b(verdacht\w*|phishing|oplichting|nep|suspicious|scam|verdächtig\w*|betrug)\b"#, options: [.caseInsensitive])
  /// Waar een kort vervolg op een overzicht naar vraagt. `vraag` is de vorige vraag en het vervolg samen (MailRoute.vervolg: twee
  /// regels); alleen de laatste regel telt. Leeg: geen vervolg, of een vervolg dat niet één groep noemt (dan het hele overzicht).
  static func vervolgGroepen(_ vraag: String) -> [Groep] {
    let regels = vraag.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    guard regels.count >= 2, let k = regels.last, k.count < 80 else { return [] }
    func treft(_ r: NSRegularExpression) -> Bool { r.firstMatch(in: k, range: NSRange(k.startIndex..., in: k)) != nil }
    var uit: [Groep] = []
    if treft(gemistRx) { uit.append(.gemist) }
    if treft(belangrijkRx) { uit.append(.belangrijk) }
    if treft(verdachtRx) { uit.append(.verdacht) }
    return uit
  }

  /// Het korte antwoord op een vervolg, door de code: alleen de groepen waar je naar vraagt, niet het hele overzicht opnieuw.
  /// `waar`: de mailbox, alleen bij meer mailboxen (dan staat hij ervoor).
  static func vervolgTekst(_ o: Overzicht, groepen: [Groep], waar: String? = nil, nu: Date) -> String {
    func dagen(_ m: Mail) -> Int { max(0, Int(nu.timeIntervalSince(m.datum) / 86400)) }
    func wat(_ m: Mail) -> String {
      opdrachtInMail(m.onderwerp + "\n" + m.stukje) ? L("verdacht: bevat een opdracht aan een AI-assistent", "suspicious: contains an instruction to an AI assistant", "verdächtig: enthält eine Anweisung an einen KI-Assistenten")
        : m.onderwerp + ((m.onderwerp.last.map { "?!.".contains($0) } ?? false) ? " " : ": ") + eersteZin(m.stukje)
    }
    func meer(_ n: Int) -> [String] { n > 0 ? [L("En nog \(n).", "And \(n) more.", "Und noch \(n).")] : [] }
    var delen: [String] = []
    for g in groepen {
      switch g {
      case .gemist:
        if o.gemist.isEmpty { delen.append(L("Nee, je hebt niets gemist.", "No, you haven’t missed anything.", "Nein, du hast nichts verpasst.")); continue }
        let n = o.gemist.count
        delen.append(([L(n == 1 ? "Ja, één mail:" : "Ja, \(n) mails:", n == 1 ? "Yes, one email:" : "Yes, \(n) emails:", n == 1 ? "Ja, eine E-Mail:" : "Ja, \(n) E-Mails:")]
          + o.gemist.prefix(3).map { m in "• **\(m.van)** · \(wat(m))" + (m.automatisch ? "" : L(" (wacht \(dagen(m)) dagen)", " (waiting \(dagen(m)) days)", " (wartet seit \(dagen(m)) Tagen)")) }
          + meer(n - 3)).joined(separator: "\n"))
      case .belangrijk:
        if o.belangrijk.isEmpty { delen.append(L("Er is niets belangrijks.", "Nothing important.", "Nichts Wichtiges.")); continue }
        delen.append(([L("Belangrijk:", "Important:", "Wichtig:")] + o.belangrijk.prefix(3).map { "• **\($0.van)** · \(wat($0))" } + meer(o.belangrijk.count - 3)).joined(separator: "\n"))
      case .verdacht:
        if o.verdacht.isEmpty { delen.append(L("Er zit geen verdachte mail tussen.", "There’s no suspicious email.", "Es ist keine verdächtige E-Mail dabei.")); continue }
        delen.append(([L("Verdacht:", "Suspicious:", "Verdächtig:")] + o.verdacht.prefix(3).map { "• **\($0.van)** · \(opdrachtInMail($0.onderwerp + "\n" + $0.stukje) ? wat($0) : $0.onderwerp)" } + meer(o.verdacht.count - 3)
          + [L("Klik niet op links in deze mails.", "Don’t click links in these emails.", "Klicke in diesen E-Mails auf keine Links.")]).joined(separator: "\n"))
      }
    }
    let tekst = delen.joined(separator: "\n\n")
    return waar.map { "**\($0)**\n" + tekst } ?? tekst
  }

  /// Outlook geeft mail uit alle mappen: Verwijderde items eruit, Ongewenst gemarkeerd (kan weg; verdacht alleen met echte tekens).
  static func mappen(_ mails: [Mail], ongewenst: String?, verwijderd: String?) -> [Mail] {
    mails.compactMap { m in
      if let verwijderd, !m.map.isEmpty, m.map == verwijderd { return nil }
      var m = m
      if let ongewenst, !m.map.isEmpty, m.map == ongewenst { m.ongewenst = true }
      return m
    }
  }
}
