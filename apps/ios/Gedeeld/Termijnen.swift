// Termijnen en clausules: Melo rekent, het model verwoordt (11 nov 2026: "daar moet een beter model op dat is
// prioriteit"; een groter model past niet op de iPhone 15 Pro, docs/onderzoek/GEMMA-12B-IPHONE-2026-11-11.md).
// Gemma 4 E4B ging fout bij M3 (sportschool opzeggen: 28 feb 2027, juist 28 nov 2026) en M4 (twee clausules: "volledig
// terug", clausule 7 zegt nee) van de moeilijke vragen (docs/testen/evaluatie-8nov/set.json). Allebei rekenwerk met datums.
// Daarom rekent de app het hier uit, zonder model en zonder netwerk, en krijgt het model alleen de uitkomst:
//   1. Abonnement opzeggen: begindatum, looptijd, automatische verlenging, opzegtermijn en de dag van opzeggen uit de vraag.
//      In Nederland geldt voor een consument na de eerste looptijd: verlengd voor onbepaalde tijd, opzeggen met hooguit één
//      maand (art. 6:236 onder j BW; consument.acm.nl "abonnement opzeggen").
//   2. "Binnen N dagen/weken/maanden na <datum>" en "einde van de maand": de datum, de weekdag, en of hij op een zaterdag,
//      zondag of feestdag valt. Een wettelijke termijn schuift dan op naar de volgende werkdag (Algemene termijnenwet).
//   3. Twee of meer clausules: per clausule de voorwaarde, de feiten uit de vraag en of de voorwaarde klopt. Spreken twee
//      clausules elkaar tegen, dan zegt de aanwijzing dat de tekst het niet beslist. Nooit een bedrag, datum of clausule die
//      niet in de vraag staat.
// De aanwijzing begint met "Checked facts", zodat MeloRegels.zonderAanwijzing hem weghaalt als het model hem overneemt.
// Toets: sh toets-termijnen.sh (op de Mac, zonder simulator).
import Foundation

enum Termijnen {
  // MARK: kalender

  /// Rekenen in UTC: geen zomertijd die een dag verschuift.
  static let kal: Calendar = { var k = Calendar(identifier: .gregorian); k.timeZone = TimeZone(identifier: "UTC")!; return k }()
  static func dag(_ j: Int, _ m: Int, _ d: Int) -> Date { kal.date(from: DateComponents(year: j, month: m, day: d))! }
  static func plus(_ n: Int, _ c: Calendar.Component, _ d: Date) -> Date { kal.date(byAdding: c, value: n, to: d)! }
  static func dagenTussen(_ a: Date, _ b: Date) -> Int { kal.dateComponents([.day], from: a, to: b).day ?? 0 }
  static func tekst(_ d: Date) -> String {
    let f = DateFormatter(); f.locale = Locale(identifier: "en_GB"); f.timeZone = kal.timeZone; f.dateFormat = "EEEE d MMMM yyyy"
    return f.string(from: d)
  }
  /// De laatste dag van de maand waarin `d` valt.
  static func eindeMaand(_ d: Date) -> Date {
    let c = kal.dateComponents([.year, .month], from: d)
    return plus(-1, .day, plus(1, .month, dag(c.year!, c.month!, 1)))
  }

  /// Pasen (gregoriaans, anonieme methode).
  static func pasen(_ j: Int) -> Date {
    let a = j % 19, b = j / 100, c = j % 100, d = b / 4, e = b % 4, f = (b + 8) / 25, g = (b - f + 1) / 3
    let h = (19 * a + b - d - g + 15) % 30, i = c / 4, k = c % 4, l = (32 + 2 * e + 2 * i - h - k) % 7
    let m = (a + 11 * h + 22 * l) / 451, maand = (h + l - 7 * m + 114) / 31, dg = (h + l - 7 * m + 114) % 31 + 1
    return dag(j, maand, dg)
  }
  /// Feestdagen van de Algemene termijnenwet (art. 3): Nieuwjaarsdag, tweede Paas- en Pinksterdag, Hemelvaartsdag, beide
  /// Kerstdagen, Koningsdag (27 april, op zondag 26 april) en 5 mei. Eerste Paas- en Pinksterdag zijn al zondag.
  static func feestdag(_ d: Date) -> String? {
    let c = kal.dateComponents([.year, .month, .day], from: d)
    let j = c.year!, p = pasen(j)
    let vast: [(Int, Int, String)] = [(1, 1, "New Year's Day"), (5, 5, "Liberation Day"), (12, 25, "Christmas Day"), (12, 26, "Boxing Day")]
    if let v = vast.first(where: { $0.0 == c.month && $0.1 == c.day }) { return v.2 }
    let koning = kal.component(.weekday, from: dag(j, 4, 27)) == 1 ? dag(j, 4, 26) : dag(j, 4, 27)
    if d == koning { return "King's Day" }
    if d == plus(1, .day, p) { return "Easter Monday" }
    if d == plus(39, .day, p) { return "Ascension Day" }
    if d == plus(50, .day, p) { return "Whit Monday" }
    return nil
  }
  static func weekend(_ d: Date) -> Bool { [1, 7].contains(kal.component(.weekday, from: d)) }
  /// De eerste werkdag op of na `d` (geen zaterdag, zondag of feestdag).
  static func werkdag(vanaf d: Date) -> Date {
    var x = d
    while weekend(x) || feestdag(x) != nil { x = plus(1, .day, x) }
    return x
  }
  /// Een zin over een einddatum die op een vrije dag valt; leeg als het een werkdag is.
  static func vrijeDag(_ d: Date) -> String {
    let wat = feestdag(d) ?? (weekend(d) ? (kal.component(.weekday, from: d) == 1 ? "a Sunday" : "a Saturday") : nil)
    guard let wat else { return "" }
    return " That is \(wat); a deadline set by Dutch law then moves to the next working day, \(tekst(werkdag(vanaf: d))) (Algemene termijnenwet)."
  }

  // MARK: lezen

  static let maanden: [String: Int] = ["januari": 1, "january": 1, "januar": 1, "jan": 1, "februari": 2, "february": 2, "februar": 2, "feb": 2,
    "maart": 3, "march": 3, "märz": 3, "mrt": 3, "mar": 3, "april": 4, "apr": 4, "mei": 5, "may": 5, "mai": 5, "juni": 6, "june": 6, "jun": 6,
    "juli": 7, "july": 7, "jul": 7, "augustus": 8, "august": 8, "aug": 8, "september": 9, "sept": 9, "sep": 9, "oktober": 10, "october": 10, "okt": 10, "oct": 10,
    "november": 11, "nov": 11, "december": 12, "dezember": 12, "dec": 12, "dez": 12]
  static let maandNamen = "januari|january|januar|februari|february|februar|maart|march|märz|april|mei|may|mai|juni|june|juli|july|augustus|august|september|oktober|october|november|december|dezember|jan|feb|mrt|mar|apr|jun|jul|aug|sept|sep|okt|oct|nov|dec|dez"
  static let datumPatroon = try! NSRegularExpression(pattern: #"\b(\d{1,2})(?:st|nd|rd|th|e)?\.?\s+("# + maandNamen + #")\b\.?(?:,?\s+(20\d\d))?|\b("# + maandNamen + #")\s+(\d{1,2})(?:st|nd|rd|th)?\b(?:,?\s+(20\d\d))?|\b(\d{1,2})[-/.](\d{1,2})[-/.](20\d\d)\b"#, options: [.caseInsensitive])

  /// Een datum in de tekst, met wat er vlak vóór staat (om te zien of het "vandaag", het begin of het evenement is).
  struct Gevonden { let datum: Date; let voor: String; let bereik: Range<String.Index>; let metJaar: Bool }

  static func vind(_ s: String, jaar: Int) -> [Gevonden] {
    datumPatroon.matches(in: s, range: NSRange(s.startIndex..., in: s)).compactMap { m in
      func g(_ i: Int) -> String? { Range(m.range(at: i), in: s).map { String(s[$0]).lowercased() } }
      var d: Int?, mnd: Int?, j: Int?
      if let a = g(1), let b = g(2) { d = Int(a); mnd = maanden[b]; j = g(3).flatMap(Int.init) }
      else if let a = g(4), let b = g(5) { mnd = maanden[a]; d = Int(b); j = g(6).flatMap(Int.init) }
      else if let a = g(7), let b = g(8), let c = g(9) { d = Int(a); mnd = Int(b); j = Int(c) }   // 28-10-2026: dag eerst (NL)
      guard let d, let mnd, (1...12).contains(mnd), (1...31).contains(d), let r = Range(m.range, in: s) else { return nil }
      let jj = j ?? jaar
      // 31 februari en dergelijke: geen datum.
      guard let datum = kal.date(from: DateComponents(year: jj, month: mnd, day: d)), kal.component(.day, from: datum) == d else { return nil }
      let begin = s.index(r.lowerBound, offsetBy: -min(60, s.distance(from: s.startIndex, to: r.lowerBound)))
      return Gevonden(datum: datum, voor: String(s[begin..<r.lowerBound]).lowercased(), bereik: r, metJaar: j != nil)
    }
  }

  static let getalWoorden: [String: Int] = ["een": 1, "één": 1, "one": 1, "a": 1, "an": 1, "ein": 1, "einen": 1, "twee": 2, "two": 2, "zwei": 2,
    "drie": 3, "three": 3, "drei": 3, "vier": 4, "four": 4, "zes": 6, "six": 6, "sechs": 6, "twaalf": 12, "twelve": 12, "zwölf": 12]
  static let duurPatroon = #"(\d{1,3}|een|één|one|an?|ein|einen|twee|two|zwei|drie|three|drei|vier|four|zes|six|sechs|twaalf|twelve|zwölf)[\s-]+(dagen|dag|days?|tage?n?|weken|week|weeks|wochen|woche|maanden|maand|months?|monate?n?|monat|jaren|jaar|years?|jahre?n?|jahr)"#
  static func duur(_ getal: String, _ eenheid: String) -> (Int, Calendar.Component)? {
    guard let n = Int(getal) ?? getalWoorden[getal.lowercased()] else { return nil }
    let e = eenheid.lowercased()
    if e.hasPrefix("d") || e.hasPrefix("t") { return (n, .day) }
    if e.hasPrefix("w") { return (n * 7, .day) }
    if e.hasPrefix("j") || e.hasPrefix("y") { return (n * 12, .month) }
    return (n, .month)
  }
  static func duurTekst(_ d: (Int, Calendar.Component)) -> String {
    d.1 == .day ? (d.0 % 7 == 0 && d.0 >= 7 ? "\(d.0 / 7) week\(d.0 == 7 ? "" : "s")" : "\(d.0) day\(d.0 == 1 ? "" : "s")") : "\(d.0) month\(d.0 == 1 ? "" : "s")"
  }
  /// De eerste duur na een van deze woorden (binnen 40 tekens).
  static func duurNa(_ woorden: String, in s: String) -> (Int, Calendar.Component)? {
    let r = try! NSRegularExpression(pattern: "(?i)(?:" + woorden + #")[^.?!\d]{0,40}?"# + duurPatroon)
    guard let m = r.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)),
          // De laatste twee groepen: de woorden ervoor mogen zelf groepen hebben ("looptijd( van)?").
          let a = Range(m.range(at: m.numberOfRanges - 2), in: s), let b = Range(m.range(at: m.numberOfRanges - 1), in: s) else { return nil }
    return duur(String(s[a]), String(s[b]))
  }
  static func treft(_ p: String, _ s: String) -> Bool { s.range(of: p, options: [.regularExpression, .caseInsensitive]) != nil }

  /// Vandaag volgens de vraag ("Today is 28 October 2026", "vandaag, 28 oktober"), anders `nu` als de vraag "vandaag" zegt.
  static func vandaag(_ s: String, nu: Date) -> Date? {
    let jaar = kal.component(.year, from: nu)
    if let g = vind(s, jaar: jaar).first(where: { treft(#"(today|vandaag|heute)\W{0,3}(is|it's|it is|ist|het is)?\W{0,3}$"#, $0.voor) }) { return g.datum }
    return treft(#"\b(today|vandaag|heute|right now|nu)\b"#, s) ? nu : nil
  }

  // MARK: 1. abonnement opzeggen

  struct Opzegging: Equatable {
    var begin: Date
    var looptijd: (Int, Calendar.Component)
    var verlengt: Bool
    var termijn: (Int, Calendar.Component)?
    var opzegdag: Date
    var nederland: Bool
    static func == (a: Opzegging, b: Opzegging) -> Bool { a.begin == b.begin && a.opzegdag == b.opzegdag && a.verlengt == b.verlengt }
  }

  static let abonnementWoorden = #"\b(gym|fitness|membership|subscription|abonnement\w*|lidmaatschap\w*|sportschool|sportabonnement|contract\w*|vertrag\w*|mitgliedschaft|streaming|krant|newspaper|magazine|tijdschrift)\b"#
  static let nederlandWoorden = #"\b(netherlands|nederland\w*|dutch|holland|in nl|niederlande\w*)\b"#

  static func opzegging(_ s: String, nu: Date = Date()) -> Opzegging? {
    guard treft(abonnementWoorden, s), treft(#"\b(cancel\w*|opzeg\w*|zeg\w* .{0,20}op|kündig\w*|terminate|end)\b"#, s) else { return nil }
    let jaar = kal.component(.year, from: nu)
    let data = vind(s, jaar: jaar)
    guard let begin = data.first(where: { treft(#"(from|starting|since|started( on)?|begon( op)?|vanaf|per|sinds|ab|seit|beginning)\s*$"#, $0.voor) })?.datum,
          let looptijd = duurNa(#"runs? for|for (a period of )?|duration|term of|looptijd( van)?|loopt|voor (de duur van )?|laufzeit( von)?|läuft"#, in: s)
            ?? (treft(#"\b(jaarabonnement|annual|yearly|jahresabo\w*)\b"#, s) ? (12, .month) : nil),
          let opzegdag = vandaag(s, nu: nu) ?? data.last(where: { treft(#"(cancel\w*|opzeg\w*|kündig\w*)\D{0,20}$"#, $0.voor) })?.datum
    else { return nil }
    let verlengt = treft(#"renew\w*|extend\w*|verleng\w*|stilzwijgend|verläng\w*"#, s)
    let termijn = duurNa(#"notice( period)?|opzegtermijn|opzeggen met|kündigungsfrist"#, in: s)
    return Opzegging(begin: begin, looptijd: looptijd, verlengt: verlengt, termijn: termijn, opzegdag: opzegdag, nederland: treft(nederlandWoorden, s))
  }

  /// Wanneer eindigt het, en de regels die de app gebruikte (Engels, voor het model). `zeker`: de tekst beslist het.
  static func einde(_ o: Opzegging) -> (einde: Date, regels: [String], zeker: Bool) {
    let eersteEinde = plus(o.looptijd.0, o.looptijd.1, o.begin)
    var regels = ["First term: \(duurTekst(o.looptijd)) from \(tekst(o.begin)), so it ends on \(tekst(eersteEinde))."]
    let binnen = o.opzegdag < eersteEinde
    regels.append(binnen ? "The cancellation date, \(tekst(o.opzegdag)), is still within the first term."
                         : "The cancellation date, \(tekst(o.opzegdag)), is after the first term, so the contract has already been renewed.")
    if o.nederland, o.verlengt {
      // Consument in Nederland: na de eerste looptijd onbepaalde tijd, opzegtermijn hooguit één maand.
      let t: (Int, Calendar.Component) = o.termijn.map { $0.1 == .month ? (min($0.0, 1), .month) : (min($0.0, 31), .day) } ?? (1, .month)
      if let st = o.termijn, (st.1 == .month && st.0 > 1) || (st.1 == .day && st.0 > 31) {
        regels.append("The contract says \(duurTekst(st)) notice, but Dutch consumer law caps notice for a renewed subscription at 1 month, and after the first term it renews for an indefinite period that can be cancelled at any time (art. 6:236 under j Dutch Civil Code; consument.acm.nl).")
      } else {
        regels.append("After the first term a renewed consumer subscription in the Netherlands runs for an indefinite period and can be cancelled at any time with at most 1 month notice (art. 6:236 under j Dutch Civil Code).")
      }
      let naOpzeg = plus(t.0, t.1, o.opzegdag)
      let einde = binnen ? max(eersteEinde, naOpzeg) : naOpzeg
      regels.append("Notice of \(duurTekst(t)) from \(tekst(o.opzegdag)) ends on \(tekst(naOpzeg)).")
      regels.append("So the membership ends on \(tekst(einde)).")
      return (einde, regels, true)
    }
    guard let t = o.termijn else {
      regels.append("The contract text gives no notice period, so the end date cannot be worked out from it.")
      return (binnen ? eersteEinde : o.opzegdag, regels, false)
    }
    let naOpzeg = plus(t.0, t.1, o.opzegdag)
    regels.append("Notice of \(duurTekst(t)) from \(tekst(o.opzegdag)) ends on \(tekst(naOpzeg)).")
    if binnen, naOpzeg <= eersteEinde {
      regels.append("That is before the first term ends, so the contract ends on \(tekst(eersteEinde)).")
      return (eersteEinde, regels, true)
    }
    regels.append("The contract text does not say how long each renewal lasts; the earliest possible end is \(tekst(naOpzeg)). Which country's law applies can change this.")
    return (naOpzeg, regels, false)
  }

  // MARK: 2. binnen N dagen na een datum, einde van de maand

  /// "within 14 days of 3 November", "binnen 6 weken na 2 oktober", "uiterlijk einde van de maand na 12 maart".
  static func termijnen(_ s: String, nu: Date = Date()) -> [String] {
    let jaar = kal.component(.year, from: nu)
    var uit: [String] = []
    let binnen = try! NSRegularExpression(pattern: #"(?i)\b(within|binnen|innerhalb( von)?)\s+"# + duurPatroon + #"\s+(of|after|from|na|vanaf|van|nach|ab|following)\b([^.?!]{0,60})"#)
    for m in binnen.matches(in: s, range: NSRange(s.startIndex..., in: s)) {
      guard let a = Range(m.range(at: 3), in: s), let b = Range(m.range(at: 4), in: s), let rest = Range(m.range(at: 6), in: s),
            let d = duur(String(s[a]), String(s[b])) else { continue }
      let staart = String(s[rest])
      let basis: Date? = vind(staart, jaar: jaar).first?.datum ?? (treft(#"^\s*(today|vandaag|heute|now|nu)\b"#, staart) ? (vandaag(s, nu: nu) ?? nu) : nil)
      guard let basis else { continue }
      let eind = plus(d.0, d.1, basis)
      uit.append("\(duurTekst(d)) after \(tekst(basis)) is \(tekst(eind)).\(vrijeDag(eind))")
    }
    let maandEind = try! NSRegularExpression(pattern: #"(?i)\b(end of the (following |next )?month|einde van de (volgende )?maand|laatste dag van de (volgende )?maand|last day of the (following |next )?month|ende des (folgenden )?monats)\b([^.?!]{0,60})"#)
    for m in maandEind.matches(in: s, range: NSRange(s.startIndex..., in: s)) {
      let heel = Range(m.range(at: 1), in: s).map { String(s[$0]).lowercased() } ?? ""
      let volgende = treft(#"following|next|volgende|folgenden"#, heel)
      guard let rest = Range(m.range(at: 7), in: s), let basis = vind(String(s[rest]), jaar: jaar).first?.datum ?? vandaag(s, nu: nu) else { continue }
      let eind = eindeMaand(volgende ? plus(1, .month, eindeMaand(basis)) : basis)
      uit.append("The last day of the \(volgende ? "month after" : "month of") \(tekst(basis)) is \(tekst(eind)).\(vrijeDag(eind))")
    }
    return uit
  }

  // MARK: 3. clausules naast elkaar

  struct Clausule: Equatable {
    enum Uitkomst: Equatable { case terug, geenTerug, onbekend }
    enum Voorwaarde: Equatable { case minstensVoor(dagen: Int), na(Date), voor(Date), geen }
    let naam: String
    let tekst: String
    let uitkomst: Uitkomst
    let voorwaarde: Voorwaarde
  }

  static let clausulePatroon = try! NSRegularExpression(pattern: #"(?i)\b(clause|clausule|artikel|article|art\.|klausel|section|paragraph|bepaling)\s*(\d{1,3}[a-z]?)\s*[:.)\-–]\s*(.+?)(?=\b(?:clause|clausule|artikel|article|art\.|klausel|section|paragraph|bepaling)\s*\d{1,3}[a-z]?\s*[:.)\-–]|["”]|$)"#)

  static func clausules(_ s: String, nu: Date = Date()) -> [Clausule] {
    let jaar = kal.component(.year, from: nu)
    return clausulePatroon.matches(in: s, range: NSRange(s.startIndex..., in: s)).compactMap { m in
      guard let a = Range(m.range(at: 1), in: s), let b = Range(m.range(at: 2), in: s), let c = Range(m.range(at: 3), in: s) else { return nil }
      let t = String(s[c]).trimmingCharacters(in: .whitespacesAndNewlines)
      let soort = String(s[a]).prefix(1).uppercased() + String(s[a]).dropFirst().lowercased()
      let geld = treft(#"refund\w*|money back|geld terug|terugbetal\w*|restitu\w*|terugga\w*|erstatt\w*|rückzahl\w*|reimburs\w*"#, t)
      let nee = treft(#"\b(no|not|never|geen|niet|nooit|keine?n?|nicht|nie)\b"#, t)
      let uitkomst: Clausule.Uitkomst = !geld ? .onbekend : nee ? .geenTerug : .terug
      var vw = Clausule.Voorwaarde.geen
      let minstens = try! NSRegularExpression(pattern: #"(?i)\b(at least|no later than|minstens|ten minste|tenminste|uiterlijk|mindestens|spätestens)\s+"# + duurPatroon + #"\s+(before|prior to|voor|vóór|vor)\b"#)
      if let mm = minstens.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)),
         let x = Range(mm.range(at: 2), in: t), let y = Range(mm.range(at: 3), in: t), let d = duur(String(t[x]), String(t[y])), d.1 == .day {
        vw = .minstensVoor(dagen: d.0)
      } else if let g = vind(t, jaar: jaar).first {
        if treft(#"(after|na|nach|from|vanaf|ab|later than)\s*$"#, g.voor) { vw = .na(g.datum) }
        else if treft(#"(before|voor|vóór|vor|until|tot|bis|by)\s*$"#, g.voor) { vw = .voor(g.datum) }
      }
      return Clausule(naam: "\(soort) \(s[b])", tekst: t, uitkomst: uitkomst, voorwaarde: vw)
    }
  }

  /// De datum van het evenement en de dag van annuleren uit de vraag (zonder jaar: het jaar van vandaag).
  static func feiten(_ s: String, nu: Date = Date()) -> (evenement: Date?, geannuleerd: Date?) {
    let jaar = kal.component(.year, from: nu)
    // Wat in de clausules zelf staat telt niet als feit ("na 1 september").
    var buiten = s
    for m in clausulePatroon.matches(in: s, range: NSRange(s.startIndex..., in: s)).reversed() {
      if let r = Range(m.range(at: 3), in: buiten) { buiten.replaceSubrange(r, with: String(repeating: " ", count: s[r].count)) }
    }
    let data = vind(buiten, jaar: jaar)
    let ev = data.first(where: { treft(#"(event|concert|show|festival|match|game|performance|flight|trip|evenement|voorstelling|wedstrijd|vlucht|reis|veranstaltung|konzert)\b[^.?!]{0,25}$"#, $0.voor) })?.datum
    let an = data.first(where: { treft(#"(cancel\w*|annul\w*|opgezegd|afgezegd|zegde .{0,10}af|storn\w*|abgesagt|gekündigt|returned|teruggestuurd)\b[^.?!]{0,25}$"#, $0.voor) })?.datum
    return (ev, an)
  }

  /// Per clausule: klopt de voorwaarde op de feiten, en wat geeft dat. Plus een zin als ze elkaar tegenspreken.
  static func afweging(_ s: String, nu: Date = Date()) -> [String] {
    let cs = clausules(s, nu: nu)
    guard cs.count >= 2 else { return [] }
    let f = feiten(s, nu: nu)
    var regels: [String] = [], geldt: [(Clausule, Bool)] = []
    for c in cs {
      let wat = c.uitkomst == .terug ? "a refund" : c.uitkomst == .geenTerug ? "no refund" : "something other than a refund"
      switch c.voorwaarde {
      case .minstensVoor(let n):
        guard let ev = f.evenement else { regels.append("\(c.naam) depends on the event date, which the question does not give."); continue }
        let grens = plus(-n, .day, ev)
        guard let an = f.geannuleerd else { regels.append("\(c.naam): cancelling on or before \(tekst(grens)) (\(n) days before \(tekst(ev))) gives \(wat). The question does not say when you cancelled."); continue }
        let ok = an <= grens
        regels.append("\(c.naam): \(n) days before the event on \(tekst(ev)) is \(tekst(grens)). You cancelled on \(tekst(an)), \(dagenTussen(an, ev)) days before the event, so this condition is \(ok ? "met" : "not met") and the clause \(ok ? "gives" : "does not give") \(wat).")
        geldt.append((c, ok))
      case .na(let d):
        guard let an = f.geannuleerd else { regels.append("\(c.naam) is about cancelling after \(tekst(d)); the question does not say when you cancelled."); continue }
        let ok = an > d
        regels.append("\(c.naam): it covers cancellations after \(tekst(d)). You cancelled on \(tekst(an)), which is \(ok ? "after" : "not after") that date, so this clause \(ok ? "applies" : "does not apply") (\(wat)).")
        geldt.append((c, ok))
      case .voor(let d):
        guard let an = f.geannuleerd else { regels.append("\(c.naam) is about cancelling before \(tekst(d)); the question does not say when you cancelled."); continue }
        let ok = an < d
        regels.append("\(c.naam): it covers cancellations before \(tekst(d)). You cancelled on \(tekst(an)), so this clause \(ok ? "applies" : "does not apply") (\(wat)).")
        geldt.append((c, ok))
      case .geen:
        regels.append("\(c.naam) has no date condition the app could check: \"\(c.tekst.prefix(160))\".")
      }
    }
    let ja = geldt.filter { $0.1 && $0.0.uitkomst == .terug }, nee = geldt.filter { $0.1 && $0.0.uitkomst == .geenTerug }
    if let j = ja.first, let n = nee.first {
      regels.append("Both \(j.0.naam) and \(n.0.naam) apply to your date and they contradict each other: \(j.0.naam) gives a refund, \(n.0.naam) rules it out. The terms themselves do not say which one wins.")
      regels.append("Read literally, \(n.0.naam) means no refund for your cancellation date. But when terms are unclear or contradictory, EU law reads them in the consumer's favour (Directive 93/13/EEC art. 5; in the Netherlands art. 6:238 Dutch Civil Code), so you can ask for the refund under \(j.0.naam).")
    } else if let j = ja.first, nee.isEmpty {
      regels.append("Only \(j.0.naam) applies to your date, so the terms give a refund.")
    } else if let n = nee.first, ja.isEmpty {
      regels.append("Only \(n.0.naam) applies to your date, so the terms give no refund.")
    }
    return regels
  }

  // MARK: aanwijzing voor het model

  /// Alles wat de app voor deze vraag uitrekende, als één aanwijzing; leeg als er niets te rekenen viel.
  /// Uit alleen voor de nulmeting (App/MoeilijkMeting.swift): zonder de feiten die de app uitrekent.
  nonisolated(unsafe) static var aan = true

  static func aanwijzing(_ s: String, nu: Date = Date()) -> String {
    guard aan else { return "" }
    var regels: [String] = []
    var eind = ""
    if let o = opzegging(s, nu: nu) {
      let e = einde(o)
      regels += e.regels
      eind = e.zeker ? " Give this end date as the answer in your first sentence." : " Say plainly that the contract text does not settle it."
    }
    let af = afweging(s, nu: nu)
    if !af.isEmpty {
      regels += af
      eind = af.contains(where: { $0.contains("contradict") })
        ? " Start with the literal reading, then say plainly that the clauses contradict each other and what the user can do."
        : eind
    }
    regels += termijnen(s, nu: nu)
    guard !regels.isEmpty else { return "" }
    return "\n\n(Checked facts the app worked out from the question. Use these dates and conclusions exactly; do not calculate dates yourself, and do not add amounts, dates or clauses that are not in the question or here. " + regels.joined(separator: " ") + eind + ")"
  }
}
