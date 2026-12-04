// Stel tijden voor en Verzetten (18 nov 2026, dagfuncties stap 6). Iemand vraagt in een mail wanneer je tijd hebt, of wil een
// afspraak verzetten: Melo zoekt in je agenda drie vrije tijden op drie verschillende werkdagen vanaf morgen en schrijft een
// zin voor het concept, in de taal van de mail. Jij verstuurt zelf. Regels, allemaal in code:
//   - nooit in het verleden, nooit vandaag (dan is "morgen" de eerste dag), nooit in het weekend;
//   - binnen de werkuren (standaard 9 tot 18), het hele blok;
//   - nooit over een bezet blok, met 15 minuten marge ervoor en erna;
//   - tijden op het kwartier.
// De agenda zelf leest de app (Apple Agenda of Outlook); hier komen alleen de bezette blokken binnen. Alleen Foundation.
// Toets: sh toets-tijdvoorstel.sh.
import Foundation

enum TijdVoorstel {
  enum Soort: String, Sendable { case tijdVragen, verzetten }

  static func re(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  static let verzetRx: [(String, NSRegularExpression)] = [
    ("nl", re(#"\b(kunnen we\b.{0,40}\b(verzetten|verplaatsen|verschuiven)|(afspraak|meeting|overleg|gesprek|call|lunch)\b.{0,30}\b(verzetten|verplaatsen|verschuiven)|(een )?andere (dag|tijd|datum|moment) (prikken|kiezen|vinden))\b"#)),
    ("en", re(#"\b(reschedul\w*|move (our|the|my) (meeting|call|appointment|lunch)|push (it|the meeting|our call) back|(find|pick) (another|a different|a new) (time|day|date))\b"#)),
    ("de", re(#"\b(verschieben|verlegen|einen anderen termin|neuen termin (finden|vereinbaren))\b"#)),
  ]
  static let tijdRx: [(String, NSRegularExpression)] = [
    ("nl", re(#"\b(wanneer (kun|kan|heb|ben|zou|past|schikt)\b.{0,20}\b(je|jij|u|het)|heb (je|jij|u)\b.{0,25}\btijd\b|ben (je|jij|u)\b.{0,25}\bbeschikbaar|wat schikt (je|jou|u)|kunnen we\b.{0,25}\b(afspraak|meeting|overleg|gesprek|kennismaking)\b.{0,15}\b(plannen|inplannen|maken|prikken))\b"#)),
    ("en", re(#"\b(when (are|would) you (be )?(free|available)|when (would|does|could) .{0,25}\b(work|suit)|what time (works|suits)|are you (free|available)|can we (schedule|set up|find a time|book)|let me know your availability|your availability)\b"#)),
    ("de", re(#"\b(wann (hast du|haben sie|hättest du|hätten sie|passt( es)? (dir|ihnen))|(hast du|haben sie)\b.{0,25}\bzeit|können wir einen termin|wann wäre es (dir|ihnen) recht)\b"#)),
  ]
  static let reclameRx = re(MailRegels.sterkeReclame)

  /// Vraagt de mail om een tijd of om verzetten, en in welke taal? Verzetten gaat voor ("kunnen we verzetten, wanneer kun je?").
  static func herken(_ tekst: String) -> (soort: Soort, taal: String)? {
    let r = NSRange(tekst.startIndex..., in: tekst)
    guard reclameRx.firstMatch(in: tekst, range: r) == nil else { return nil }
    if let v = verzetRx.first(where: { $0.1.firstMatch(in: tekst, range: r) != nil }) { return (.verzetten, v.0) }
    if let t = tijdRx.first(where: { $0.1.firstMatch(in: tekst, range: r) != nil }) { return (.tijdVragen, t.0) }
    return nil
  }

  /// Drie vrije tijden op drie verschillende werkdagen, vanaf morgen. Per dag de eerste die past.
  static func voorstellen(bezet: [DateInterval], nu: Date, minuten: Int = 60, van: Int = 9, tot: Int = 18, marge: Int = 15,
                          aantal: Int = 3, maxDagen: Int = 21, kalender k: Calendar = .current) -> [DateInterval] {
    let duur = TimeInterval(minuten * 60), m = TimeInterval(marge * 60)
    let vandaag = k.startOfDay(for: nu)
    var uit: [DateInterval] = []
    for n in 1...maxDagen where uit.count < aantal {
      guard let dag = k.date(byAdding: .day, value: n, to: vandaag), (2...6).contains(k.component(.weekday, from: dag)),
            var begin = k.date(bySettingHour: van, minute: 0, second: 0, of: dag),
            let einde = k.date(bySettingHour: tot, minute: 0, second: 0, of: dag) else { continue }
      while begin.addingTimeInterval(duur) <= einde {
        let eind = begin.addingTimeInterval(duur)
        let vrij = begin > nu && !bezet.contains { $0.start < eind.addingTimeInterval(m) && $0.end > begin.addingTimeInterval(-m) }
        if vrij { uit.append(DateInterval(start: begin, end: eind)); break }
        begin = begin.addingTimeInterval(15 * 60)
      }
    }
    return uit
  }

  static func locale(_ taal: String) -> Locale { Locale(identifier: taal == "de" ? "de_DE" : taal == "en" ? "en_GB" : "nl_NL") }

  /// "dinsdag 24 november om 9:00" / "Tuesday 24 November at 9:00" / "Dienstag, 24. November um 9:00 Uhr".
  static func moment(_ d: Date, taal: String, kalender k: Calendar = .current) -> String {
    let f = DateFormatter(); f.locale = locale(taal); f.timeZone = k.timeZone; f.calendar = k
    f.dateFormat = taal == "de" ? "EEEE, d. MMMM" : "EEEE d MMMM"
    let u = DateFormatter(); u.locale = locale(taal); u.timeZone = k.timeZone; u.dateFormat = "H:mm"
    switch taal {
    case "de": return f.string(from: d) + " um " + u.string(from: d) + " Uhr"
    case "en": return f.string(from: d) + " at " + u.string(from: d)
    default: return f.string(from: d) + " om " + u.string(from: d)
    }
  }

  /// De zin voor het concept, in de taal van de mail. Nil zonder tijden.
  static func zin(_ tijden: [DateInterval], soort: Soort, taal: String, kalender k: Calendar = .current) -> String? {
    guard !tijden.isEmpty else { return nil }
    let delen = tijden.map { moment($0.start, taal: taal, kalender: k) }
    let of = taal == "de" ? " oder " : taal == "en" ? " or " : " of "
    let lijst = delen.count == 1 ? delen[0] : delen.dropLast().joined(separator: ", ") + of + delen.last!
    switch taal {
    case "en":
      return (soort == .verzetten ? "Happy to reschedule. " : "") + "I'm free on \(lijst). Does one of these work for you?"
    case "de":
      return (soort == .verzetten ? "Verschieben geht gern. " : "") + "Ich kann am \(lijst). Passt dir einer davon?"
    default:
      return (soort == .verzetten ? "Verzetten kan. " : "") + "Ik kan op \(lijst). Past een van deze?"
    }
  }
}
