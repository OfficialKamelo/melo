// Inbox tot wat telt (28 nov 2026, Muse-functies stap 7). Een korte lijst mail die jou nodig heeft, op volgorde; nieuwsbrieven
// en reclame stil (alleen geteld), verdachte mail nooit in de lijst. Alleen lezen: opruimen gaat via de bestaande weg in het
// gesprek (MailOrdenenMac met de kaart en Zet terug). Bouwt op de labels van MailRegels. Alleen Foundation.
import Foundation

struct InboxMail: Equatable, Sendable {
  var id: String
  var van: String
  var onderwerp: String
  var stukje = ""
  var datum: Date
  var gelezen = false
  /// MailRegels.Label.rawValue: vraag, belangrijk, gewoon, nieuwsbrief, reclame, afgehandeld, verdacht.
  var label: String
  /// Jij antwoordde al (later dan deze mail).
  var beantwoord = false
}

struct InboxRij: Identifiable, Equatable, Sendable {
  var id: String { mail.id }
  let mail: InboxMail
  let waarom: String
  let punten: Double
}

struct InboxStand: Equatable, Sendable {
  var rijen: [InboxRij]
  var stil: Int
  var verdacht: Int
  /// De zin onder de lijst: "12 nieuwsbrieven en reclame stil · 1 verdacht weggelaten".
  var regel: String {
    var d: [String] = []
    if stil > 0 { d.append(L("\(stil) nieuwsbrieven en reclame stil", "\(stil) newsletters and promotions muted")) }
    if verdacht > 0 { d.append(L("\(verdacht) verdacht weggelaten", "\(verdacht) suspicious left out")) }
    return d.joined(separator: " · ")
  }
}

enum InboxTelt {
  static let max = 7
  static let stilLabels: Set<String> = ["nieuwsbrief", "reclame", "afgehandeld"]

  /// Punten: een vraag aan jou het hoogst, dan belangrijk, dan ongelezen gewone mail. Ouder dan een dag telt minder; ouder
  /// dan 14 dagen niet meer.
  static func punten(_ m: InboxMail, nu: Date) -> Double? {
    let dagen = Swift.max(0, nu.timeIntervalSince(m.datum) / 86400)
    guard dagen <= 14, !m.beantwoord else { return nil }
    let basis: Double
    switch m.label {
    case "vraag": basis = 3
    case "belangrijk": basis = 2
    case "gewoon": guard !m.gelezen else { return nil }; basis = 1
    default: return nil
    }
    return basis + (m.gelezen ? 0 : 0.5) - min(2, dagen * 0.2)
  }

  static func waarom(_ m: InboxMail) -> String {
    switch m.label {
    case "vraag": L("Vraagt om je antwoord", "Asks for your reply")
    case "belangrijk": L("Belangrijk", "Important")
    default: L("Ongelezen", "Unread")
    }
  }

  static func stand(_ mails: [InboxMail], nu: Date = Date()) -> InboxStand {
    let rijen = mails.compactMap { m -> InboxRij? in
      guard m.label != "verdacht", let p = punten(m, nu: nu) else { return nil }
      return InboxRij(mail: m, waarom: waarom(m), punten: p)
    }
    .sorted { ($0.punten, $0.mail.datum) > ($1.punten, $1.mail.datum) }
    return InboxStand(rijen: Array(rijen.prefix(max)), stil: mails.filter { stilLabels.contains($0.label) }.count,
                      verdacht: mails.filter { $0.label == "verdacht" }.count)
  }
}
