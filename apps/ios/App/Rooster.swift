// Schoolrooster via de agenda-link (30 nov 2026: "dit doen", spec koppelingen-30nov/schoolrooster-spec.md).
// Magister, Somtoday en Zermelo kunnen het rooster als agenda-link geven ("agenda koppelen"). Je plakt die link bij Melo; Melo
// opent hem als webcal://, en dan vraagt de iPhone of de Mac zelf of je wilt abonneren. Daarna staat je rooster in Apple Agenda,
// en die leest Melo al. EventKit kan zelf geen abonnement maken, dus Melo maakt en wist er ook geen.
// De link is geheim: wie hem heeft, ziet je rooster. Hij gaat nooit naar een model of de kluis (zonderLink), wordt niet gelogd,
// en Melo opent alleen een link die je zelf typte of plakte (nooit uit een mail of webpagina).
// Alleen Foundation: dezelfde code op de Mac, de iPhone en in de toets (toets-rooster).
import Foundation

enum Rooster {
  enum Bron: String, CaseIterable, Sendable { case magister = "Magister", somtoday = "Somtoday", zermelo = "Zermelo", anders = "" }

  /// Het eerste bericht van Melo bij een roostervraag: dit merk, en op de tweede regel de link als je die plakte.
  static let merk = "<!-- melo:rooster -->"

  // MARK: herkennen

  static let linkPatroon = try! NSRegularExpression(pattern: #"(?i)\b(?:webcals?|https?)://[^\s<>"'`]+"#)

  /// Een agenda-link in wat je typte: webcal://, of https:// naar een .ics of een agenda-feed (of naar Magister, Somtoday, Zermelo).
  /// Geen http (niet versleuteld) en geen andere soorten.
  static func link(in t: String) -> URL? { treffers(t).first?.url }

  /// Elke agenda-link met waar hij staat, zonder leestekens erachter (zo vinden link(in:) en zonderLink precies hetzelfde).
  static func treffers(_ t: String) -> [(bereik: Range<String.Index>, url: URL)] {
    var uit: [(Range<String.Index>, URL)] = []
    for m in linkPatroon.matches(in: t, range: NSRange(t.startIndex..., in: t)) {
      guard var r = Range(m.range, in: t) else { continue }
      while r.upperBound > r.lowerBound, let l = t[r].last, ".,;:!?)]}>\"'".contains(l) { r = r.lowerBound..<t.index(before: r.upperBound) }
      if let u = URL(string: String(t[r])), isAgendaLink(u) { uit.append((r, u)) }
    }
    return uit
  }

  static func isAgendaLink(_ u: URL) -> Bool {
    guard let schema = u.scheme?.lowercased(), let host = u.host?.lowercased(), host.count >= 4, host.contains("."), !host.hasPrefix(".") else { return false }
    if schema == "webcal" || schema == "webcals" { return true }
    guard schema == "https" else { return false }
    // Alleen een echte agenda: een .ics, of een rooster-feed van Magister, Somtoday of Zermelo (30 nov, toets-rooster: "/agenda",
    // "/feed" en "ical" in "medical" telden eerst ook, dan kreeg een blog- of RSS-link de roosterkaart).
    let p = u.path.lowercased(), q = (u.query ?? "").lowercased()
    if p.hasSuffix(".ics") || q.contains("format=ics") || q.contains("format=ical") { return true }
    return bron(u) != .anders && (p.contains("ical") || p.contains("calendar") || p.contains("agenda") || p.contains("rooster") || p.contains("feed") || p.contains("/ics") || p.contains(".ics") || p.contains("afspraken"))
  }

  static func bron(_ u: URL) -> Bron {
    let h = (u.host ?? "").lowercased()
    func onder(_ d: String) -> Bool { h == d || h.hasSuffix("." + d) }
    if onder("magister.net") { return .magister }
    if onder("somtoday.nl") || onder("som.today") { return .somtoday }
    if onder("zportal.nl") || onder("zermelo.nl") { return .zermelo }
    return .anders
  }

  /// De link zoals Agenda hem wil: webcal:// (de Mac en de iPhone halen hem daarna versleuteld op als de bron https is).
  static func webcal(_ u: URL) -> URL? {
    guard var c = URLComponents(url: u, resolvingAgainstBaseURL: false) else { return nil }
    c.scheme = "webcal"
    return c.url
  }

  /// "Koppel mijn schoolrooster", "zet Magister in Melo", "mijn rooster van Somtoday".
  static func isVraag(_ t: String) -> Bool {
    let v = t.lowercased()
    if v.contains("schoolrooster") || v.contains("lesrooster") { return true }
    let systeem = ["magister", "somtoday", "zermelo"].contains { v.contains($0) }
    let doen = ["koppel", "zet", "voeg", "toevoeg", "verbind", "link", "agenda", "rooster", "connect", "add", "sync"].contains { v.contains($0) }
    if systeem && doen { return true }
    return v.contains("rooster") && ["koppel", "in melo", "in mijn agenda", "toevoegen", "verbind"].contains { v.contains($0) }
  }

  // MARK: geheim houden

  /// Elke agenda-link eruit, voor alles wat naar een model of de kluis gaat.
  static func zonderLink(_ t: String) -> String {
    var uit = t
    for x in treffers(t).reversed() { uit.replaceSubrange(x.bereik, with: "[agenda-link]") }
    return uit
  }

  // MARK: het bericht

  static func bericht(link: URL?) -> String { merk + (link.map { "\n" + $0.absoluteString } ?? "") }

  /// Is dit Melo's roosterbericht? Dan de link (of nil) voor de kaart.
  static func uitBericht(_ t: String) -> (link: URL?, Void)? {
    guard t.hasPrefix(merk) else { return nil }
    let rest = t.dropFirst(merk.count).trimmingCharacters(in: .whitespacesAndNewlines)
    return (link(in: rest), ())
  }

  /// Waar je de link vindt. Niet elke school zet het aan; de namen in de app kunnen per school iets anders heten.
  static func stappen(_ b: Bron) -> [String] {
    switch b {
    case .magister: [L("Open Magister in de browser en ga naar Agenda.", "Open Magister in the browser and go to Agenda."),
                     L("Zoek de knop om je agenda te koppelen of te delen (vaak bij het tandwiel).", "Look for the button to link or share your calendar (often under the gear)."),
                     L("Kopieer de link en plak hem hieronder.", "Copy the link and paste it below.")]
    case .somtoday: [L("Open Somtoday en ga naar je rooster.", "Open Somtoday and go to your timetable."),
                     L("Zoek naar 'Rooster koppelen' of 'Agenda koppelen'.", "Look for 'Rooster koppelen' or 'Agenda koppelen'."),
                     L("Kopieer de link en plak hem hieronder.", "Copy the link and paste it below.")]
    case .zermelo: [L("Open de Zermelo-portal van je school en ga naar je rooster.", "Open your school's Zermelo portal and go to your timetable."),
                    L("Zoek naar 'Koppel met agenda' of 'iCal'.", "Look for 'Koppel met agenda' or 'iCal'."),
                    L("Kopieer de link en plak hem hieronder.", "Copy the link and paste it below.")]
    case .anders: [L("Open het rooster van je school.", "Open your school's timetable."),
                   L("Zoek naar 'agenda koppelen', 'iCal' of 'abonneren'.", "Look for 'link calendar', 'iCal' or 'subscribe'."),
                   L("Kopieer de link en plak hem hieronder.", "Copy the link and paste it below.")]
    }
  }

  /// Zelf weer weghalen (Melo wist geen agenda's): per toestel de weg.
  static var terugUitleg: String {
#if os(macOS)
    L("Open Agenda, klik met de rechtermuisknop op de agenda van school in de lijst links en kies Stop abonnement.",
      "Open Calendar, right-click the school calendar in the list on the left and choose Unsubscribe.")
#else
    L("Open Instellingen › Apps › Agenda › Agenda-accounts › Geabonneerde agenda's, kies de agenda van school en tik op Verwijder.",
      "Open Settings › Apps › Calendar › Calendar Accounts › Subscribed Calendars, choose the school calendar and tap Delete.")
#endif
  }
}
