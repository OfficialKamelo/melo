// Abonnementen uit je mail (18 nov 2026: "als je een abonnement afsluit dat die in de agenda komt, en opzeggen binnen
// 1 klik"). Een bevestigingsmail ("Welkom bij Basic-Fit", "Je abonnement is gestart") wordt een Abonnement: wat het kost,
// wanneer het begon, de looptijd, de opzegtermijn, de proefperiode en waar je opzegt. Daaruit komen agendapunten: de laatste dag
// om op te zeggen en het einde van een proefperiode, elk een hele dag met een melding vooraf.
// Harde regels, in code, zonder model:
//   1. Bedrag en datums staan letterlijk in de mail. Een berekende dag (begin + looptijd − opzegtermijn) zegt in de notitie
//      waar hij vandaan komt. Ontbreekt begin of looptijd, dan geen opzegdag (wel in de lijst Abonnementen).
//   2. Nederland, consument, stilzwijgend verlengd: na de eerste looptijd opzegtermijn hooguit één maand (art. 6:236 onder j BW).
//   3. De opzeglink moet https zijn en bij de afzender horen (zelfde domein). Anders geen link; dan een opzegmail als
//      het adres in de mail staat, of niets.
//   4. Tekst in de mail start of keurt nooit iets (Startpoort): dit leest alleen, de kaart vraagt jouw tik.
// Alleen Foundation, gedeeld door iPhone en Mac. Toets: sh toets-abonnement.sh.
import Foundation

struct Abonnement: Equatable, Codable, Sendable, Identifiable {
  var id: String { (naam + "|" + (begin.map { "\($0.timeIntervalSince1970)" } ?? "")).lowercased() }
  /// De naam van de afzender of dienst ("Basic-Fit").
  var naam: String
  /// Zoals in de mail: "€ 29,99".
  var prijs: String?
  /// Zoals in de mail: "per 4 weken", "per maand".
  var per: String?
  var begin: Date?
  /// De eerste looptijd in maanden (12 bij een jaarabonnement). Nil: niet genoemd (vaak maandelijks opzegbaar).
  var looptijdMaanden: Int?
  /// Opzegtermijn in dagen (een maand telt als 30 hier alleen voor de vergelijking; rekenen gaat per kalendermaand).
  var opzegtermijn: Termijn?
  var verlengt: Bool
  /// Laatste dag van de gratis proefperiode.
  var proefTot: Date?
  /// Https-link om op te zeggen, van het domein van de afzender.
  var opzegLink: URL?
  /// Mailadres om op te zeggen, als de mail het noemt.
  var opzegMail: String?
  /// Wanneer Melo de mail las (voor de lijst).
  var gezien: Date = Date()

  enum Termijn: Codable, Equatable, Sendable { case dagen(Int), maanden(Int) }

  /// Het einde van de eerste looptijd.
  func eersteEinde(_ k: Calendar = .current) -> Date? {
    guard let begin, let m = looptijdMaanden else { return nil }
    return k.date(byAdding: .month, value: m, to: k.startOfDay(for: begin))
  }

  /// De laatste dag om op te zeggen vóór de eerste verlenging. Nil: niet uit de mail te halen.
  func laatsteOpzegdag(nederland: Bool = true, _ k: Calendar = .current) -> Date? {
    guard let einde = eersteEinde(k) else { return nil }
    var t = opzegtermijn ?? (nederland && verlengt ? .maanden(1) : nil)
    // Consument in Nederland: een opzegtermijn langer dan één maand geldt niet (art. 6:236 onder l en j BW).
    if nederland {
      if case .maanden(let n)? = t, n > 1 { t = .maanden(1) }
      if case .dagen(let n)? = t, n > 31 { t = .maanden(1) }
    }
    guard let t else { return nil }
    switch t {
    case .dagen(let n): return k.date(byAdding: .day, value: -n, to: einde)
    case .maanden(let n): return k.date(byAdding: .month, value: -n, to: einde)
    }
  }
}

enum Abonnementen {
  // MARK: herkennen

  static func re(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  static func eerste(_ r: NSRegularExpression, _ t: String, groep: Int = 0) -> String? {
    guard let m = r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), m.range(at: groep).location != NSNotFound,
          let g = Range(m.range(at: groep), in: t) else { return nil }
    return String(t[g])
  }

  /// Een bevestiging van een nieuw abonnement of lidmaatschap (niet een nieuwsbrief, niet een gewone rekening).
  static let bevestiging = re(#"(?<!\p{L})(?:welkom bij|bedankt voor je (?:aanmelding|inschrijving|bestelling)|je (?:abonnement|lidmaatschap|proefperiode) (?:is|gaat|begint|start)|bevestiging (?:van )?(?:je |uw )?(?:abonnement|lidmaatschap|inschrijving)|uw (?:abonnement|lidmaatschap) (?:is|gaat|begint|start)|welcome to|your (?:subscription|membership|free trial|trial) (?:is|has|starts|started|begins)|subscription confirm|thanks for subscribing|willkommen bei|ihr (?:abo|abonnement|vertrag|mitgliedschaft) (?:ist|beginnt|startet))"#)
  static let abonnementWoord = re(#"(?<!\p{L})(?:abonnement|lidmaatschap|proefperiode|subscription|membership|free trial|abo|abonnement|mitgliedschaft|probezeit|probemonat)(?!\p{L})"#)
  /// "€ 29,99 per 4 weken", "€7,99/maand", "EUR 99 per jaar", "$9.99 a month".
  static let prijsPer = re(#"((?:€|EUR|\$|£)\s?\d{1,4}(?:[.,]\d{2})?|\d{1,4}[.,]\d{2}\s?(?:€|EUR))\s*(?:(?:/|per|p\.|a|each|pro|im|je)\s*)((?:\d{1,2}\s+)?(?:maand|mnd|maanden|weken|week|jaar|month|mo|weeks|year|yr|monat|monate|woche|wochen|jahr))(?!\p{L})"#)
  static let beginRe = re(#"(?:vanaf|per|ingangsdatum|startdatum|begindatum|start(?:s|ed)?(?: on)?|begint op|gaat in op|sinds|from|starting|start date|beginnt am|ab|seit|beginn)\s*:?\s*(?:op\s+|on\s+|am\s+|de\s+|the\s+)?$"#)
  static let getal = #"(\d{1,2}|een|één|twee|drie|zes|twaalf|one|two|three|six|twelve|ein|einen|zwei|drei|sechs|zwölf)"#
  static let woorden: [String: Int] = ["een": 1, "één": 1, "one": 1, "ein": 1, "einen": 1, "twee": 2, "two": 2, "zwei": 2, "drie": 3, "three": 3,
                                       "drei": 3, "zes": 6, "six": 6, "sechs": 6, "twaalf": 12, "twelve": 12, "zwölf": 12]
  static func n(_ s: String) -> Int? { Int(s) ?? woorden[s.lowercased()] }
  static let looptijdRe = re(#"(?:looptijd|minimale looptijd|contractduur|minimum term|initial term|term of|(?:mindest)?laufzeit|vertragslaufzeit)(?:\s+(?:van|is|of|von|beträgt))?\s*:?\s*"# + getal + #"\s*(maanden|maand|jaar|jaren|months?|years?|monate?n?|jahre?n?)(?!\p{L})"#)
  static let maandsRe = re(#"(?<!\p{L})(\d{1,2})[- ]?(?:maands|maanden-?)(?:abonnement|contract|lidmaatschap)"#)
  static let jaarRe = re(#"(?<!\p{L})(?:jaarabonnement|jaarlidmaatschap|annual (?:plan|subscription|membership)|yearly (?:plan|subscription)|jahresabo\w*)"#)
  static let termijnRe = re(#"(?:opzegtermijn|notice period|kündigungsfrist)(?:\s+(?:van|is|of|von|beträgt))?\s*:?\s*"# + getal + #"\s*(maanden|maand|weken|week|dagen|dag|months?|weeks?|days?|monate?n?|wochen|woche|tage?n?)(?!\p{L})"#)
  static let verlengRe = re(#"stilzwijgend|automatisch verlengd|wordt (?:daarna )?(?:automatisch )?verlengd|verlengt (?:automatisch|zich)|renews? automatically|auto-?renew|will renew|verlängert sich|automatisch verlängert"#)
  static let maandelijksOpzegbaar = re(#"(?:maandelijks|elke maand|iedere maand|per maand|monthly|any ?time|jederzeit|monatlich) (?:opzegbaar|op te zeggen|cancel|kündbar)"#)
  static let proefTotRe = re(#"(?:proefperiode|gratis|free trial|trial|probezeit|kostenlos)[^.\n]{0,30}?(?:tot(?: en met)?|loopt tot|eindigt op|ends? on|until|through|bis(?: zum)?|endet am)\s+$"#)
  static let proefDagenRe = re(#"(?:proefperiode|free trial|trial|probezeit|probemonat)[^.\n]{0,20}?(?:van\s+)?"# + getal + #"\s*(dagen|dag|weken|week|maand|days?|weeks?|month|tage?n?|wochen|monat)(?!\p{L})|"# + getal + #"\s*(dagen|dag|weken|week|maand|days?|weeks?|month|tage?n?|wochen|monat)\s+(?:gratis|free|kostenlos)"#)
  static let urlRe = try! NSRegularExpression(pattern: #"https?://[^\s<>"')\]]+"#)
  static let mailRe = try! NSRegularExpression(pattern: #"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}"#)
  static let opzegWoord = re(#"opzeg|zeg\w* .{0,15}op|cancel|unsubscribe|kündig|beëindig|stopzetten|beheer|manage|account"#)

  /// Leest een abonnement uit een mail. Nil: geen bevestiging van een abonnement.
  /// - Parameters:
  ///   - naam: de naam van de afzender (From), anders de eerste korte regel.
  ///   - domein: het domein van de afzender ("basic-fit.com"), voor de opzeglink.
  static func lees(_ tekst: String, naam: String?, domein: String?, nu: Date = Date(), kalender k: Calendar = .current) -> Abonnement? {
    let plat = tekst.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
    guard eerste(bevestiging, plat) != nil, eerste(abonnementWoord, plat) != nil else { return nil }
    let t = plat as NSString
    let datums = BronZin.datums(in: plat)
    func dag(_ d: BronZin.Datum) -> Date? {
      let j = d.jaar ?? k.component(.year, from: nu)
      guard let x = k.date(from: DateComponents(year: j, month: d.maand, day: d.dag)), k.component(.day, from: x) == d.dag else { return nil }
      return x
    }
    func voor(_ d: BronZin.Datum) -> String {
      let van = max(0, d.r.location - 50); return t.substring(with: NSRange(location: van, length: d.r.location - van))
    }
    var a = Abonnement(naam: naam?.trimmingCharacters(in: .whitespaces).nonEmpty ?? BronZin.titel(tekst) ?? "Abonnement",
                       verlengt: eerste(verlengRe, plat) != nil)
    if let m = prijsPer.firstMatch(in: plat, range: NSRange(location: 0, length: t.length)) {
      a.prijs = Betalen.plat(t.substring(with: m.range(at: 1)))
      a.per = "per " + t.substring(with: m.range(at: 2)).lowercased()
    }
    a.begin = datums.first { eerste(beginRe, voor($0)) != nil }.flatMap(dag)
    if let m = looptijdRe.firstMatch(in: plat, range: NSRange(location: 0, length: t.length)), let x = n(t.substring(with: m.range(at: 1))) {
      let e = t.substring(with: m.range(at: 2)).lowercased()
      a.looptijdMaanden = e.hasPrefix("j") || e.hasPrefix("y") ? x * 12 : x
    } else if let s = eerste(maandsRe, plat, groep: 1), let x = Int(s) { a.looptijdMaanden = x }
    else if eerste(jaarRe, plat) != nil { a.looptijdMaanden = 12 }
    if eerste(maandelijksOpzegbaar, plat) != nil { a.looptijdMaanden = nil }
    if let m = termijnRe.firstMatch(in: plat, range: NSRange(location: 0, length: t.length)), let x = n(t.substring(with: m.range(at: 1))) {
      let e = t.substring(with: m.range(at: 2)).lowercased()
      a.opzegtermijn = e.hasPrefix("m") ? .maanden(x) : e.hasPrefix("w") ? .dagen(x * 7) : .dagen(x)
    }
    // Proefperiode: een datum na "gratis tot", of begin + N dagen.
    if let d = datums.first(where: { eerste(proefTotRe, voor($0)) != nil }).flatMap(dag) { a.proefTot = d }
    else if let m = proefDagenRe.firstMatch(in: plat, range: NSRange(location: 0, length: t.length)), let begin = a.begin ?? Optional(k.startOfDay(for: nu)) {
      let (gi, ei) = m.range(at: 1).location != NSNotFound ? (1, 2) : (3, 4)
      if let x = n(t.substring(with: m.range(at: gi))) {
        let e = t.substring(with: m.range(at: ei)).lowercased()
        let dagen = e.hasPrefix("w") ? x * 7 : (e.hasPrefix("m") ? 0 : x)
        a.proefTot = dagen > 0 ? k.date(byAdding: .day, value: dagen - 1, to: begin) : k.date(byAdding: .day, value: -1, to: k.date(byAdding: .month, value: x, to: begin)!)
      }
    }
    // Opzeglink: https, van het domein van de afzender, met een opzegwoord in de link of vlak ervoor.
    if let domein = domein?.lowercased() {
      let basis = hoofddomein(domein)
      for m in urlRe.matches(in: tekst, range: NSRange(tekst.startIndex..., in: tekst)) {
        let s = (tekst as NSString).substring(with: m.range)
        guard let u = URL(string: s), u.scheme == "https", let host = u.host?.lowercased(), hoofddomein(host) == basis else { continue }
        let van = max(0, m.range.location - 60)
        let ervoor = (tekst as NSString).substring(with: NSRange(location: van, length: m.range.location - van))
        if eerste(opzegWoord, s) != nil || eerste(opzegWoord, ervoor) != nil { a.opzegLink = u; break }
      }
    }
    // Opzegmail: een adres vlak na een opzegwoord, van het domein van de afzender.
    for m in mailRe.matches(in: plat, range: NSRange(location: 0, length: t.length)) {
      let adres = t.substring(with: m.range), van = max(0, m.range.location - 60)
      let ervoor = t.substring(with: NSRange(location: van, length: m.range.location - van))
      let host = adres.split(separator: "@").last.map { String($0).lowercased() } ?? ""
      if eerste(opzegWoord, ervoor) != nil, domein.map({ hoofddomein(host) == hoofddomein($0.lowercased()) }) ?? false { a.opzegMail = adres; break }
    }
    return a
  }

  /// "mijn.basic-fit.com" → "basic-fit.com", "service.nrc.co.uk" → "nrc.co.uk".
  static func hoofddomein(_ host: String) -> String {
    let d = host.split(separator: ".").map(String.init)
    guard d.count > 2 else { return host }
    let tweeDelig: Set<String> = ["co.uk", "com.au", "co.nz", "org.uk", "co.jp", "com.br", "co.za"]
    let laatste2 = d.suffix(2).joined(separator: ".")
    return tweeDelig.contains(laatste2) ? d.suffix(3).joined(separator: ".") : laatste2
  }

  // MARK: agenda

  /// Wat er in de agenda kan: de laatste opzegdag en het einde van de proefperiode, niet als die al voorbij zijn.
  struct Punt: Equatable { var titel: String; var dag: Date; var melding: TimeInterval; var notitie: String }

  /// Melding een week ervoor om 09:00 (een hele dag begint om 00:00): 7 dagen min 9 uur.
  static let weekErvoor: TimeInterval = 7 * 24 * 3600 - 9 * 3600
  /// Melding twee dagen ervoor om 09:00.
  static let tweeDagenErvoor: TimeInterval = 2 * 24 * 3600 - 9 * 3600

  static func punten(_ a: Abonnement, nederland: Bool = true, taal: String = MeloTaal.nu.rawValue, nu: Date = Date(), _ k: Calendar = .current) -> [Punt] {
    MeloTaal.$vraag.withValue(MeloTaal(rawValue: taal) ?? .en) {
      let vandaag = k.startOfDay(for: nu)
      let prijs = [a.prijs, a.per].compactMap { $0 }.joined(separator: " ")
      var uit: [Punt] = []
      if let p = a.proefTot, k.startOfDay(for: p) >= vandaag {
        let notitie = [prijs.isEmpty ? nil : L("Daarna", "After that", "Danach") + " " + prijs, a.opzegLink?.absoluteString].compactMap { $0 }.joined(separator: "\n")
        uit.append(Punt(titel: L("Proefperiode eindigt", "Trial ends", "Probezeit endet") + ": " + a.naam, dag: k.startOfDay(for: p), melding: tweeDagenErvoor, notitie: notitie))
      }
      if let d = a.laatsteOpzegdag(nederland: nederland, k), d >= vandaag, let begin = a.begin, let m = a.looptijdMaanden {
        let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.dateStyle = .long
        let termijn: String = {
          switch a.opzegtermijn ?? .maanden(1) {
          case .maanden(let n): return n == 1 ? L("1 maand", "1 month", "1 Monat") : L("\(n) maanden", "\(n) months", "\(n) Monate")
          case .dagen(let n): return L("\(n) dagen", "\(n) days", "\(n) Tage")
          }
        }()
        let berekend = L("Berekend: begin \(f.string(from: begin)), looptijd \(m) maanden, opzegtermijn \(termijn).",
                         "Worked out: start \(f.string(from: begin)), term \(m) months, notice \(termijn).",
                         "Berechnet: Beginn \(f.string(from: begin)), Laufzeit \(m) Monate, Kündigungsfrist \(termijn).")
        let notitie = [prijs.isEmpty ? nil : prijs, berekend, a.opzegLink?.absoluteString ?? a.opzegMail].compactMap { $0 }.joined(separator: "\n")
        uit.append(Punt(titel: L("Laatste dag opzeggen", "Last day to cancel", "Letzter Kündigungstag") + ": " + a.naam, dag: d, melding: weekErvoor, notitie: notitie))
      }
      return uit
    }
  }
}

extension Abonnementen {
  // MARK: opzeggen

  /// Een korte opzegmail, voor als er geen opzegpagina is maar wel een adres. Jij verstuurt hem zelf in Mail.
  static func opzegBrief(_ a: Abonnement, taal: String = MeloTaal.nu.rawValue) -> (onderwerp: String, tekst: String) {
    MeloTaal.$vraag.withValue(MeloTaal(rawValue: taal) ?? .en) {
      (L("Opzegging abonnement", "Cancellation of my subscription", "Kündigung meines Abonnements"),
       L("Beste \(a.naam),\n\nHierbij zeg ik mijn abonnement op, per de eerst mogelijke datum. Wilt u de opzegging en de einddatum per mail bevestigen?\n\nMet vriendelijke groet,",
         "Dear \(a.naam),\n\nI am cancelling my subscription as of the earliest possible date. Please confirm the cancellation and the end date by email.\n\nKind regards,",
         "Sehr geehrte Damen und Herren von \(a.naam),\n\nhiermit kündige ich mein Abonnement zum nächstmöglichen Termin. Bitte bestätigen Sie die Kündigung und das Enddatum per E-Mail.\n\nMit freundlichen Grüßen,"))
    }
  }

  /// Hoe Melo opzegt: de opzegpagina van de afzender in Melo, anders een opzegmail die jij verstuurt, anders niets.
  enum Opzegweg: Equatable { case pagina(URL), mail(String), geen }
  static func weg(_ a: Abonnement) -> Opzegweg {
    if let u = a.opzegLink { return .pagina(u) }
    if let m = a.opzegMail { return .mail(m) }
    return .geen
  }
}

extension String {
  fileprivate var nonEmpty: String? { isEmpty ? nil : self }
}
