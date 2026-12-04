// Agenda en taken na jouw ja (15 nov 2026: "dit moet ook zo bij alle andere connectors", na mail ordenen). Hetzelfde
// patroon als Gedeeld/MailActies.swift: de code leest de opdracht in jouw vraag en kiest wat het raakt, jij vinkt af op de
// kaart (App/Goedkeuring.swift), de app kijkt na of het echt zo is en geeft één knop om het terug te zetten.
// - Outlook-agenda (Graph, Calendars.ReadWrite): uitnodiging accepteren, misschien of weigeren (met bericht; de organisator
//   krijgt je antwoord, dus een verstuur-kaart), verzetten (PATCH start/end, de tijd rekent Bestaand/Plannen uit),
//   afzeggen (eigen afspraak: POST cancel, verstuur-kaart; van een ander: weigeren), en een vrij moment zoeken (alleen
//   lezen, uit je eigen agenda). Terugzetten: verzetten terug naar de oude tijd; een antwoord terug naar je vorige antwoord
//   (de organisator heeft het eerste antwoord dan al gekregen; dat zegt Melo eerlijk). Afzeggen kan niet terug.
// - Microsoft To Do (Graph, Tasks.ReadWrite): afvinken, weer open, verschuiven ("schuif alles van vandaag naar morgen"),
//   belangrijk, naar een andere lijst (nieuw in de andere lijst, dan weg uit de oude; terugzetten = andersom).
// - Apple Herinneringen (App/AgendaOrdenen.swift, EventKit): afvinken en verschuiven, met dezelfde regels.
// Apple Agenda verzetten en afzeggen deed App/Bestaand.swift al; uitnodigingen beantwoorden kan daar niet (EventKit).
// Toets: sh toets-agendaacties.sh (nagebootste Graph, geen netwerk, geen EventKit). Hetzelfde bestand in melo-ios en melo-mac.
import Foundation

/// Graph met je eigen tijdzone (zoals Microsoft.haal), voor agenda en taken. De toets zet hier een nagebootste Graph.
enum AgendaGraph {
  nonisolated(unsafe) static var doe: (_ methode: String, _ pad: String, _ body: [String: Any]?) async throws -> [String: Any] = { methode, pad, body in
    let t = try await Microsoft.toegang()
    let data = try body.map { try JSONSerialization.data(withJSONObject: $0) }
    return try await OAuth.haal(Microsoft.graph + pad, t, headers: ["Prefer": "outlook.timezone=\"\(TimeZone.current.identifier)\""], body: data, methode: methode) as? [String: Any] ?? [:]
  }
  /// "2026-11-16T14:00:00" in je eigen tijdzone (Graph dateTimeTimeZone).
  static func tijd(_ d: Date) -> [String: Any] {
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = .current; f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
    return ["dateTime": f.string(from: d), "timeZone": TimeZone.current.identifier]
  }
  static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }
  static func groep(_ r: NSRegularExpression, _ t: String, _ i: Int = 1) -> String? {
    guard let m = r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), i < m.numberOfRanges, let g = Range(m.range(at: i), in: t) else { return nil }
    let s = t[g].trimmingCharacters(in: .whitespaces)
    return s.isEmpty ? nil : s
  }
  /// Een dag in de vraag: vandaag, morgen, deze/volgende week, of een weekdag (de eerstvolgende, vandaag meegeteld). Zoals
  /// WerkAgenda.dag op de iPhone; hier, zodat dit bestand ook op de Mac past.
  static func dag(_ t: String, nu: Date) -> DateInterval? {
    if let d = Herken.dag(t, nu: nu) { return d }
    let k = Calendar.current, l = t.lowercased()
    let namen = [["zondag", "sunday", "sonntag"], ["maandag", "monday", "montag"], ["dinsdag", "tuesday", "dienstag"], ["woensdag", "wednesday", "mittwoch"],
                 ["donderdag", "thursday", "donnerstag"], ["vrijdag", "friday", "freitag"], ["zaterdag", "saturday", "samstag"]]
    for (i, n) in namen.enumerated() where n.contains(where: { l.range(of: #"\b"# + $0 + #"(middag|ochtend|avond|morgen|abend|nachmittag)?\b"#, options: .regularExpression) != nil }) {
      let vandaag = k.startOfDay(for: nu)
      let verschil = (i + 1 - k.component(.weekday, from: nu) + 7) % 7
      return DateInterval(start: k.date(byAdding: .day, value: verschil, to: vandaag)!, duration: 86400)
    }
    return nil
  }

  /// De woorden van een naam (3+ letters, zonder vulwoorden): elk moet in de titel staan.
  static func past(_ naam: String?, bij titel: String) -> Bool {
    guard let naam else { return true }
    let vul: Set<String> = ["de", "het", "een", "the", "die", "der", "das", "van", "met", "with", "mit", "mijn", "my", "taak", "task", "afspraak", "meeting", "uitnodiging", "invite", "invitation"]
    let w = naam.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init).filter { $0.count >= 3 && !vul.contains($0) }
    let t = titel.lowercased()
    return !w.isEmpty && w.allSatisfy { t.contains($0) }
  }
}

// MARK: - Outlook-agenda

enum AgendaActies {
  struct Afspraak: Equatable, Sendable {
    var id: String, titel: String, begin: Date, eind: Date, plek = "", heleDag = false
    var organisator = false, deelnemers = 0
    /// none, notResponded, accepted, tentativelyAccepted, declined, organizer
    var antwoord = "none"
    var van = ""
  }

  /// calendarView met wat de acties nodig hebben (alleen lezen).
  static func pad(_ d: DateInterval) -> String {
    let f = ISO8601DateFormatter()
    return "/me/calendarView?startDateTime=\(Tekst.q(f.string(from: d.start)))&endDateTime=\(Tekst.q(f.string(from: d.end)))&$select=id,subject,start,end,location,isAllDay,isOrganizer,attendees,responseStatus,organizer,isCancelled&$orderby=start/dateTime&$top=50"
  }

  static func afspraken(uit j: [String: Any]) -> [Afspraak] {
    ((j["value"] as? [[String: Any]]) ?? []).compactMap { a in
      guard let id = a["id"] as? String, a["isCancelled"] as? Bool != true,
            let b = Tekst.datum((a["start"] as? [String: Any])?["dateTime"] as? String), let e = Tekst.datum((a["end"] as? [String: Any])?["dateTime"] as? String) else { return nil }
      return Afspraak(id: id, titel: (a["subject"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? L("(zonder titel)", "(no title)", "(ohne Titel)"), begin: b, eind: e,
                      plek: ((a["location"] as? [String: Any])?["displayName"] as? String) ?? "", heleDag: a["isAllDay"] as? Bool ?? false,
                      organisator: a["isOrganizer"] as? Bool ?? false, deelnemers: (a["attendees"] as? [Any])?.count ?? 0,
                      antwoord: ((a["responseStatus"] as? [String: Any])?["response"] as? String) ?? "none",
                      van: (((a["organizer"] as? [String: Any])?["emailAddress"] as? [String: Any])?["name"] as? String) ?? "")
    }
  }

  // MARK: uitnodigingen

  enum Antwoord: String, Sendable, CaseIterable {
    case accept, tentativelyAccept, decline
    var status: String { switch self { case .accept: "accepted"; case .tentativelyAccept: "tentativelyAccepted"; case .decline: "declined" } }
    static func uit(status: String) -> Antwoord? { allCases.first { $0.status == status } }
    func kop(_ n: Int) -> String {
      let u = n == 1 ? L("1 uitnodiging", "1 invitation", "1 Einladung") : L("\(n) uitnodigingen", "\(n) invitations", "\(n) Einladungen")
      switch self {
      case .accept: return u + L(" accepteren", " accept", " annehmen")
      case .tentativelyAccept: return u + L(" misschien", " tentative", " vorläufig annehmen")
      case .decline: return u + L(" weigeren", " decline", " ablehnen")
      }
    }
    func gedaan(_ n: Int) -> String {
      let u = n == 1 ? L("1 uitnodiging", "1 invitation", "1 Einladung") : L("\(n) uitnodigingen", "\(n) invitations", "\(n) Einladungen")
      switch self {
      case .accept: return u + L(" geaccepteerd", " accepted", " angenommen")
      case .tentativelyAccept: return u + L(" met misschien beantwoord", " answered tentative", " vorläufig angenommen")
      case .decline: return u + L(" geweigerd", " declined", " abgelehnt")
      }
    }
  }
  struct Uitnodiging: Equatable, Sendable { var antwoord: Antwoord; var bericht: String? = nil; var naam: String? = nil; var periode: DateInterval? = nil; var alles = false }

  private static let uitnodigingWoord = AgendaGraph.rx(#"\b(uitnodiging\w*|invite|invites|invitation\w*|einladung\w*|meeting\w*|vergadering\w*|afspraak|afspraken|termin\w*|besprechung\w*)\b"#)
  private static let accepteer = AgendaGraph.rx(#"\b(accepteer\w*|aannemen|neem .{0,40}\baan|zeg ja|accept\w*|say yes|annehmen|nimm .{0,30}\ban|zusagen)\b"#)
  /// "Zeg de uitnodiging van vrijdag af", "Sag die Einladung von Anna ab" (16 nov): het werkwoord staat in twee stukken. Alleen
  /// bij het woord uitnodiging/invite/Einladung; "zeg mijn afspraak af" blijft bij Bestaand (je eigen afspraak).
  private static let weigerScheidbaar = AgendaGraph.rx(#"\b(zeg .{0,40}\baf|sag .{0,40}\bab|absagen)\b"#)
  private static let echteUitnodiging = AgendaGraph.rx(#"\b(uitnodiging\w*|invite|invites|invitation\w*|einladung\w*)\b"#)
  private static let misschien = AgendaGraph.rx(#"\b(misschien|onder voorbehoud|tentative\w*|maybe|vielleicht|vorläufig)\b"#)
  private static let weiger = AgendaGraph.rx(#"\b(weiger\w*|sla .{0,40}\baf|zeg nee|decline\w*|say no|turn down|ablehnen|lehne .{0,30}\bab)\b"#)
  private static let bericht = AgendaGraph.rx(#"(?:\b(?:met (?:het )?bericht|en zeg|zeg erbij|with (?:the )?message|and say|mit (?:der )?nachricht|und sag)\b\s*:?\s*|:\s*)["“„]?(.+?)["”“]?\s*$"#)
  private static let uitleg = AgendaGraph.rx(#"^\s*(hoe|how|waarom|why|wat is|what is|wie|warum)\b"#)
  private static let vanWie = AgendaGraph.rx(#"\b(?:van|from|von)\s+((?-i:\p{Lu})[\p{L}'-]+(?:\s+(?-i:\p{Lu})[\p{L}'-]+)?)"#)
  private static let over = AgendaGraph.rx(#"\b(?:over|about|über|voor|for|für)\s+(?:de |het |the |den |die |das )?([\p{L}0-9][\p{L}0-9'&-]*(?:\s+[\p{L}0-9][\p{L}0-9'&-]*)?)"#)

  /// "Accepteer de uitnodiging van Priya", "weiger de meeting van vrijdag met bericht: ik ben op vakantie", "accept all invites".
  static func herkenUitnodiging(_ t: String, nu: Date = Date()) -> Uitnodiging? {
    guard AgendaGraph.treft(uitnodigingWoord, t), !AgendaGraph.treft(uitleg, t), t.count < 300 else { return nil }
    let a: Antwoord
    if AgendaGraph.treft(misschien, t) && (AgendaGraph.treft(accepteer, t) || AgendaGraph.treft(AgendaGraph.rx(#"\b(antwoord|beantwoord|zeg|reply|answer|respond|antworte)\b"#), t)) { a = .tentativelyAccept }
    else if AgendaGraph.treft(weiger, t) || (AgendaGraph.treft(weigerScheidbaar, t) && AgendaGraph.treft(echteUitnodiging, t)) { a = .decline }
    else if AgendaGraph.treft(accepteer, t) { a = .accept }
    else { return nil }
    var u = Uitnodiging(antwoord: a)
    u.bericht = AgendaGraph.groep(bericht, t).map { $0.trimmingCharacters(in: CharacterSet(charactersIn: ".!?\"”“ ")) }.flatMap { $0.isEmpty ? nil : $0 }
    let zonderBericht = u.bericht.map { b in t.replacingOccurrences(of: b, with: "") } ?? t
    u.naam = AgendaGraph.groep(vanWie, zonderBericht) ?? AgendaGraph.groep(over, zonderBericht)
    u.periode = AgendaGraph.dag(zonderBericht, nu: nu)
    u.alles = AgendaGraph.treft(AgendaGraph.rx(#"\b(alle|alles|all|allemaal|sämtliche)\b"#), zonderBericht)
    return u
  }

  /// Welke uitnodigingen het antwoord raakt: van een ander (niet je eigen afspraak), nog niet beantwoord (of anders dan nu),
  /// passend bij naam of dag. Hooguit 10.
  static func kies(_ a: [Afspraak], voor u: Uitnodiging) -> [Afspraak] {
    Array(a.filter { x in
      !x.organisator && x.antwoord != u.antwoord.status
        && (u.naam == nil || AgendaGraph.past(u.naam, bij: x.titel + " " + x.van))
        && (u.periode.map { $0.contains(x.begin) } ?? true)
        && (u.naam != nil || u.periode != nil || u.alles || ["none", "notResponded"].contains(x.antwoord))
    }.sorted { $0.begin < $1.begin }.prefix(10))
  }

  static func antwoordVerzoek(_ a: Antwoord, id: String, bericht: String?) -> (pad: String, body: [String: Any]) {
    var body: [String: Any] = ["sendResponse": true]
    if let bericht, !bericht.isEmpty { body["comment"] = bericht }
    return ("/me/events/\(OutlookPad.id(id))/\(a.rawValue)", body)
  }

  // MARK: voor de poort (Gedeeld/Poort.swift)

  /// Een antwoord op een uitnodiging: versturen, naar de organisator (zodat "Nooit mailen naar Sanne" ook hier geldt).
  static func handelingAntwoord(_ x: [Afspraak]) -> Handeling {
    Handeling(soort: .versturen, dienst: "agenda", doelen: x.map(\.id), aan: x.map(\.van).filter { !$0.isEmpty })
  }
  /// Verzetten: wijzigen, met de nieuwe tijd (zodat "Plan niets na 22:00" ook hier geldt) en wie bericht krijgt.
  static func handelingVerzet(_ x: Afspraak, begin: Date, eind: Date) -> Handeling {
    Handeling(soort: .wijzigen, dienst: "agenda", doelen: [x.id], aan: !x.organisator && !x.van.isEmpty ? [x.van] : [],
              wanneer: [DateInterval(start: begin, end: max(begin, eind))])
  }
  /// Afzeggen: je eigen afspraak met deelnemers = versturen (zij krijgen bericht), zonder = verwijderen; die van een ander
  /// = een antwoord (weigeren).
  static func handelingAfzeggen(_ x: Afspraak) -> Handeling {
    guard x.organisator else { return handelingAntwoord([x]) }
    return Handeling(soort: x.deelnemers > 0 ? .versturen : .verwijderen, dienst: "agenda", doelen: [x.id])
  }

  /// Antwoorden en nakijken: staat je antwoord er echt (een geweigerde afspraak mag ook weg zijn)?
  /// `toestemming`: jouw tik op de kaart; zonder tik, of tegen een regel in: false, niets verstuurd.
  static func beantwoord(_ a: Antwoord, _ x: Afspraak, bericht: String?, toestemming: Toestemming?) async -> Bool {
    // De uitgang (28 nov): je bericht bij het antwoord gaat naar de organisator. De organisator zelf komt uit de uitnodiging
    // (dat is de bedoeling), dus alleen (a) en (b): geen geheim, geen hele mail.
    if case .nee(let z) = Uitgang.mag(Uitgang.Verzoek(kanaal: .mail, tekst: bericht ?? "", dienst: "agenda")) { print("[Uitgang] uitnodiging niet: \(z)"); return false }
    switch Poort.mag(handelingAntwoord([x]), toestemming) {
    case .nee(let z): print("[Poort] uitnodiging \(a) niet: \(z)"); return false
    case .nep: print("[Poort] uitnodiging \(a) niet verstuurd, proef"); return true
    case .ja: break
    }
    let v = antwoordVerzoek(a, id: x.id, bericht: bericht)
    guard (try? await AgendaGraph.doe("POST", v.pad, v.body)) != nil else { return false }
    do {
      let j = try await AgendaGraph.doe("GET", "/me/events/\(OutlookPad.id(x.id))?$select=id,responseStatus", nil)
      return ((j["responseStatus"] as? [String: Any])?["response"] as? String) == a.status
    } catch ConnectorFout.dienst(let c) where a == .decline && (c == "ErrorItemNotFound" || c == "404") { return true }
    catch { return false }
  }

  // MARK: verzetten en afzeggen

  static func verzetVerzoek(id: String, begin: Date, eind: Date) -> (pad: String, body: [String: Any]) {
    ("/me/events/\(OutlookPad.id(id))", ["start": AgendaGraph.tijd(begin), "end": AgendaGraph.tijd(eind)])
  }

  /// Verzetten en nakijken: staat hij echt op de nieuwe tijd (op de minuut)?
  static func verzet(_ x: Afspraak, begin: Date, eind: Date, toestemming: Toestemming?) async -> Bool {
    switch Poort.mag(handelingVerzet(x, begin: begin, eind: eind), toestemming) {
    case .nee(let z): print("[Poort] afspraak niet verzet: \(z)"); return false
    case .nep: print("[Poort] afspraak niet verzet, proef"); return true
    case .ja: break
    }
    let v = verzetVerzoek(id: x.id, begin: begin, eind: eind)
    guard (try? await AgendaGraph.doe("PATCH", v.pad, v.body)) != nil,
          let j = try? await AgendaGraph.doe("GET", "/me/events/\(OutlookPad.id(x.id))?$select=id,start,end", nil),
          let b = Tekst.datum((j["start"] as? [String: Any])?["dateTime"] as? String), let e = Tekst.datum((j["end"] as? [String: Any])?["dateTime"] as? String) else { return false }
    return abs(b.timeIntervalSince(begin)) < 60 && abs(e.timeIntervalSince(eind)) < 60
  }

  /// Afzeggen: je eigen afspraak gaat eruit (de deelnemers krijgen bericht), die van een ander weiger je.
  static func zegAfVerzoek(_ x: Afspraak, bericht: String?) -> (pad: String, body: [String: Any]) {
    if x.organisator {
      var body: [String: Any] = [:]
      if let bericht, !bericht.isEmpty { body["comment"] = bericht }
      return ("/me/events/\(OutlookPad.id(x.id))/cancel", body)
    }
    return antwoordVerzoek(.decline, id: x.id, bericht: bericht)
  }
  static func zegAf(_ x: Afspraak, bericht: String?, toestemming: Toestemming?) async -> Bool {
    // Die van een ander: weigeren; beantwoord vraagt de poort (met dezelfde handeling, handelingAfzeggen).
    guard x.organisator else { return await beantwoord(.decline, x, bericht: bericht, toestemming: toestemming) }
    if case .nee(let z) = Uitgang.mag(Uitgang.Verzoek(kanaal: .mail, tekst: bericht ?? "", dienst: "agenda")) { print("[Uitgang] niet afgezegd: \(z)"); return false }
    switch Poort.mag(handelingAfzeggen(x), toestemming) {
    case .nee(let z): print("[Poort] afspraak niet afgezegd: \(z)"); return false
    case .nep: print("[Poort] afspraak niet afgezegd, proef"); return true
    case .ja: break
    }
    let v = zegAfVerzoek(x, bericht: bericht)
    guard (try? await AgendaGraph.doe("POST", v.pad, v.body)) != nil else { return false }
    do {
      let j = try await AgendaGraph.doe("GET", "/me/events/\(OutlookPad.id(x.id))?$select=id,isCancelled", nil)
      return j["isCancelled"] as? Bool == true
    } catch ConnectorFout.dienst(let c) where c == "ErrorItemNotFound" || c == "404" { return true }
    catch { return false }
  }

  /// Gaat er een bericht naar anderen (deelnemers of de organisator)? Dan vraagt de kaart om "versturen".
  static func stuurtBericht(_ x: Afspraak) -> Bool { !x.organisator || x.deelnemers > 0 }

  // MARK: een vrij moment (alleen lezen)

  private static let vrijRx = AgendaGraph.rx(#"\b(vrij moment|vrije tijd|tijd vrij|gat in mijn agenda|wanneer (ben|heb) ik\b.{0,30}\b(tijd|vrij)|^\s*(heb|ben) ik\b.{0,30}\b(een uur|uurtje|half uur|\d+ (minuten|uur))\b.{0,10}\b(vrij|tijd)|wanneer kan ik|free slot|free time|when am i\b.{0,30}\bfree|^\s*am i free\b|find (a )?time|free window|freie zeit|wann habe ich\b.{0,30}\b(zeit|frei)|wann bin ich\b.{0,30}\bfrei|zeitfenster|^\s*(heb|ben) ik\b.{0,40}\btijd voor\b.{0,40}\b(\d+|een|één|half|anderhalf)\s*(uur|minuten|min)|^\s*(do i have|have i got)\b.{0,30}\btime for\b.{0,40}\b(\d+|an?|one|half)\s*(hours?|minutes?|mins?))\b"#)
  private static let duurRx = AgendaGraph.rx(#"\b(\d+|een|één|anderhalf|half|a|an|one|two|twee|eine?)\s*(uur|uren|minuten|min|hours?|minutes?|stunden?)\b"#)

  /// "Wanneer ben ik morgen een uur vrij?", "find a free slot of 30 minutes this week": de dagen en hoe lang (standaard 60 min).
  static func herkenVrij(_ t: String, nu: Date = Date()) -> (dagen: DateInterval, minuten: Int)? {
    guard AgendaGraph.treft(vrijRx, t), !AgendaGraph.treft(uitleg, t) || AgendaGraph.treft(AgendaGraph.rx(#"^\s*wanneer\b|^\s*when\b|^\s*wann\b"#), t) else { return nil }
    let k = Calendar.current
    let dagen = AgendaGraph.dag(t, nu: nu) ?? DateInterval(start: k.startOfDay(for: nu), duration: 5 * 86400)
    var minuten = 60
    if let m = duurRx.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), let g1 = Range(m.range(at: 1), in: t), let g2 = Range(m.range(at: 2), in: t) {
      let w = t[g1].lowercased(), e = t[g2].lowercased()
      let n: Double = ["een": 1, "één": 1, "a": 1, "an": 1, "one": 1, "ein": 1, "eine": 1, "twee": 2, "two": 2, "half": 0.5, "anderhalf": 1.5][w] ?? Double(w) ?? 1
      minuten = Int(e.hasPrefix("min") ? n : n * 60)
    }
    return (dagen, max(15, min(minuten, 8 * 60)))
  }

  /// De eerste vrije stukken van minstens `minuten` tussen 9 en 17 uur op werkdagen, niet in het verleden. Hooguit `hooguit`.
  static func vrij(_ bezet: [DateInterval], in dagen: DateInterval, minuten: Int, nu: Date, van: Int = 9, tot: Int = 17, hooguit: Int = 3) -> [DateInterval] {
    let k = Calendar.current
    var uit: [DateInterval] = []
    var dag = k.startOfDay(for: dagen.start)
    while dag < dagen.end && uit.count < hooguit {
      defer { dag = k.date(byAdding: .day, value: 1, to: dag)! }
      if k.isDateInWeekend(dag) { continue }
      var begin = max(k.date(bySettingHour: van, minute: 0, second: 0, of: dag)!, nu)
      // Op een heel of half uur beginnen.
      let m = k.component(.minute, from: begin)
      if m % 30 != 0 { begin = k.date(byAdding: .minute, value: 30 - m % 30, to: begin)!; begin = k.date(bySetting: .second, value: 0, of: begin) ?? begin }
      let einde = k.date(bySettingHour: tot, minute: 0, second: 0, of: dag)!
      for b in bezet.filter({ $0.end > begin && $0.start < einde }).sorted(by: { $0.start < $1.start }) {
        if b.start.timeIntervalSince(begin) >= Double(minuten * 60) { uit.append(DateInterval(start: begin, duration: Double(minuten * 60))); if uit.count >= hooguit { return uit } }
        begin = max(begin, b.end)
      }
      if einde.timeIntervalSince(begin) >= Double(minuten * 60), uit.count < hooguit { uit.append(DateInterval(start: begin, duration: Double(minuten * 60))) }
    }
    return uit
  }

  static func vrijZin(_ v: [DateInterval], minuten: Int) -> String {
    guard !v.isEmpty else {
      return L("Ik vond geen vrij stuk van \(minuten) minuten tussen 9 en 17 uur in die dagen.", "I found no free \(minuten)-minute slot between 9 and 5 on those days.", "Ich habe an diesen Tagen kein freies Fenster von \(minuten) Minuten zwischen 9 und 17 Uhr gefunden.")
    }
    let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.setLocalizedDateFormatFromTemplate("EEE d MMM HH:mm")
    let u = DateFormatter(); u.locale = MeloTaal.nu.locale; u.timeStyle = .short; u.dateStyle = .none
    return L("Vrij in je agenda:", "Free in your calendar:", "Frei in deinem Kalender:") + "\n" + v.map { "• " + f.string(from: $0.start) + "–" + u.string(from: $0.end) }.joined(separator: "\n")
  }
}

// MARK: - taken (Microsoft To Do en Apple Herinneringen)

enum TaakBron: String, Sendable { case todo, herinneringen
  var naam: String { self == .todo ? "Microsoft To Do" : L("Herinneringen", "Reminders", "Erinnerungen") }
}

struct TaakItem: Equatable, Sendable, Identifiable {
  var bron: TaakBron
  var id: String
  var lijstID: String
  var lijst: String
  var titel: String
  var voor: Date?
  var belangrijk = false
  var af = false
}

enum TakenActies {
  enum Actie: Equatable, Sendable {
    case afvinken, weerOpen, verschuif(naar: Date), belangrijk, nietBelangrijk, naarLijst(String)
    var omgekeerdNodig: Bool { true }
    func kop(_ n: Int) -> String {
      let t = n == 1 ? L("1 taak", "1 task", "1 Aufgabe") : L("\(n) taken", "\(n) tasks", "\(n) Aufgaben")
      switch self {
      case .afvinken: return t + L(" afvinken", " complete", " abhaken")
      case .weerOpen: return t + L(" weer open", " reopen", " wieder öffnen")
      case .verschuif(let d): return t + L(" naar ", " to ", " auf ") + Tekst.dag(d)
      case .belangrijk: return t + L(" belangrijk maken", " mark important", " als wichtig markieren")
      case .nietBelangrijk: return t + L(" niet meer belangrijk", " not important", " nicht mehr wichtig")
      case .naarLijst(let l): return t + L(" naar de lijst \(l)", " to the list \(l)", " in die Liste \(l)")
      }
    }
    func gedaan(_ n: Int) -> String {
      let een = n == 1
      let t = een ? L("1 taak", "1 task", "1 Aufgabe") : L("\(n) taken", "\(n) tasks", "\(n) Aufgaben")
      switch self {
      case .afvinken: return t + L(" afgevinkt", " completed", " abgehakt")
      case .weerOpen: return t + L(een ? " staat weer open" : " staan weer open", een ? " is open again" : " are open again", " wieder offen")
      case .verschuif(let d): return t + L(een ? " staat nu op " : " staan nu op ", een ? " is now due " : " are now due ", " jetzt am ") + Tekst.dag(d)
      case .belangrijk: return t + L(" gemarkeerd als belangrijk", " marked important", " als wichtig markiert")
      case .nietBelangrijk: return t + L(" niet meer belangrijk", " no longer important", " nicht mehr wichtig")
      case .naarLijst(let l): return t + L(een ? " staat in \(l)" : " staan in \(l)", een ? " is in \(l)" : " are in \(l)", " in \(l)")
      }
    }
  }
  struct Opdracht: Equatable, Sendable {
    var actie: Actie
    var naam: String? = nil
    /// Welke: die op deze dag (of eerder, bij "vandaag": wat te laat is telt mee).
    var dag: DateInterval? = nil
    var alles = false
  }

  private static let taakWoord = AgendaGraph.rx(#"\b(taak|taken|to[ -]?do'?s?|todo|herinnering\w*|klusje\w*|lijst|lijstje|task|tasks|reminder\w*|aufgabe\w*|erinnerung\w*|liste)\b"#)
  private static let agendaWoord = AgendaGraph.rx(#"\b(agenda|afspraak|afspraken|meeting\w*|vergadering\w*|calendar|termin\w*|kalender|uitnodiging\w*|event\w*)\b"#)
  private static let afvinkRx = AgendaGraph.rx(#"\b(vink\w*\b.{0,60}\baf|afvinken|markeer\b.{0,60}\b(als )?(gedaan|klaar|af)|(is|zijn) (gedaan|klaar)\b|mark\b.{0,60}\b(as )?(done|complete\w*)|complete\b|check\w* off|tick\w* off|erledigt|abhaken|hake?\b.{0,40}\bab\b)"#)
  private static let weerOpenRx = AgendaGraph.rx(#"\b(weer open|terug open|niet af|niet gedaan|uncheck|reopen|mark\b.{0,40}\b(as )?(not done|incomplete)|wieder offen|nicht erledigt)\b"#)
  private static let verschuifRx = AgendaGraph.rx(#"\b(schuif|verschuif|verzet|verplaats|zet|doe|move|push|postpone|verschieb\w*|leg)\b(.*?)\b(?:naar|op|to|until|tot|auf|nach)\s+(.+?)[.!?]*$"#)
  private static let belangrijkRx = AgendaGraph.rx(#"\b(markeer|maak|zet|mark|make|flag|markier\w*)\b.{0,60}\b(als )?(belangrijk|important|wichtig)\b"#)
  private static let nietBelangrijkRx = AgendaGraph.rx(#"\bniet (meer )?belangrijk\b|\bnot important\b|\bunimportant\b|\bnicht (mehr )?wichtig\b"#)
  private static let naarLijstRx = AgendaGraph.rx(#"\b(?:zet|verplaats|move|put|verschieb\w*|leg)\b(.*?)\b(?:naar|in|to|into|auf|nach)\s+(?:de |het |mijn |my |the |die |meine )?(?:lijst|list|liste)\s+["“]?([\p{L}0-9][\p{L}0-9 '&-]{0,30}?)["”]?\s*[.!?]*$|\b(?:zet|verplaats|move|put)\b(.*?)\b(?:naar|to|into)\s+(?:de |het |mijn |my |the )?["“]?([\p{L}0-9][\p{L}0-9'&-]{0,30})["”]?[- ]?(?:lijst|list)\s*[.!?]*$"#)
  private static let allesRx = AgendaGraph.rx(#"\b(alle|alles|all|everything|allemaal|alle taken)\b"#)
  private static let uitleg = AgendaGraph.rx(#"^\s*(hoe|how|waarom|why|wat is|what is|warum)\b"#)
  /// Woorden die geen naam van een taak zijn.
  private static let vul = #"(?i)\b(kun je|kan je|wil je|can you|could you|please|even|eens|graag|mijn|m'n|my|de|het|een|the|die|der|das|taak|taken|to[ -]?do'?s?|todo|herinnering\w*|klusje\w*|task|tasks|reminders?|aufgabe\w*|in|op|van|from|on|uit|als|as|alle|alles|all|everything|allemaal|vandaag|today|heute|morgen|tomorrow|gisteren|yesterday|lijst|list|liste|microsoft|af|vink|markeer|mark|gedaan|klaar|done|complete|belangrijk|important|wichtig|niet|meer|weer|open|zet|maak|make|schuif|verschuif|verzet|verplaats|move|push|naar|to|hak|hake|ab|abhaken|erledigt|erledige)\b"#

  /// De opdracht in jouw vraag, of nil. Een agendawoord ("afspraak", "meeting") is geen taak: dat doet Bestaand/AgendaActies.
  static func herken(_ t: String, nu: Date = Date()) -> Opdracht? {
    guard t.count < 200, !AgendaGraph.treft(uitleg, t), !AgendaGraph.treft(agendaWoord, t) else { return nil }
    let k = Calendar.current
    let alles = AgendaGraph.treft(allesRx, t)
    // Zonder taakwoord alleen "schuif alles van vandaag naar morgen" (Robin's voorbeeld) en "vink X af".
    let taak = AgendaGraph.treft(taakWoord, t)
    var o: Opdracht
    var naamDeel = t
    if let lijst = AgendaGraph.groep(naarLijstRx, t, 2) ?? AgendaGraph.groep(naarLijstRx, t, 4), taak || AgendaGraph.treft(AgendaGraph.rx(#"\b(lijst|list|liste)\b"#), t) {
      o = Opdracht(actie: .naarLijst(lijst)); naamDeel = AgendaGraph.groep(naarLijstRx, t, 1) ?? AgendaGraph.groep(naarLijstRx, t, 3) ?? ""
    } else if AgendaGraph.treft(weerOpenRx, t), taak {
      o = Opdracht(actie: .weerOpen)
    } else if AgendaGraph.treft(afvinkRx, t), taak || AgendaGraph.treft(AgendaGraph.rx(#"\bvink\b|\bafvinken\b|\bcheck off\b|\babhaken\b|\bhake?\b.{0,40}\bab\b|\bmark\b.{0,60}\bas (done|complete\w*)\b|\bmarkeer\b.{0,60}\bals (gedaan|klaar)\b"#), t),
              !AgendaGraph.treft(AgendaGraph.rx(#"\b(mail|mails|e-?mails?|bericht\w*|message\w*|nachricht\w*|issue\w*|pr|pull request\w*|melding\w*|notification\w*)\b"#), t) {
      o = Opdracht(actie: .afvinken)
    } else if AgendaGraph.treft(nietBelangrijkRx, t), taak {
      o = Opdracht(actie: .nietBelangrijk)
    } else if AgendaGraph.treft(belangrijkRx, t), taak {
      o = Opdracht(actie: .belangrijk)
    } else if let naar = AgendaGraph.groep(verschuifRx, t, 3), taak || alles, let d = AgendaGraph.dag(naar, nu: nu) {
      // De nieuwe dag: het begin van die dag ("morgen", "vrijdag", "volgende week" = maandag).
      o = Opdracht(actie: .verschuif(naar: k.startOfDay(for: d.start))); naamDeel = AgendaGraph.groep(verschuifRx, t, 2) ?? ""
    } else { return nil }
    o.alles = alles
    // "van vandaag", "voor morgen", "die van gisteren": welke taken (op de vervaldag).
    let bron = naamDeel.replacingOccurrences(of: #"(?i)\b(naar|to|auf|nach)\b.*$"#, with: "", options: .regularExpression)
    if let d = Herken.dag(bron, nu: nu) { o.dag = d }
    else if let p = MailPeriode.uit(bron, nu: nu) { o.dag = p }
    let naam = bron.replacingOccurrences(of: vul, with: " ", options: .regularExpression)
      .replacingOccurrences(of: #"[^\p{L}0-9'& -]"#, with: " ", options: .regularExpression)
      .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
    o.naam = naam.count >= 3 ? naam : nil
    // Niets genoemd (geen naam, dag of alles): niet raden.
    if o.naam == nil && o.dag == nil && !o.alles { return nil }
    return o
  }

  /// Welke taken het raakt (code, geen model): hooguit 25. Bij "vandaag" telt wat te laat is mee.
  static func kies(_ taken: [TaakItem], voor o: Opdracht, nu: Date = Date()) -> [TaakItem] {
    let k = Calendar.current
    return Array(taken.filter { x in
      switch o.actie {
      case .weerOpen: if !x.af { return false }
      case .belangrijk: if x.af || x.belangrijk { return false }
      case .nietBelangrijk: if x.af || !x.belangrijk { return false }
      case .naarLijst(let l): if x.af || x.lijst.localizedCaseInsensitiveCompare(l) == .orderedSame { return false }
      case .verschuif(let naar): if x.af || x.voor.map({ k.isDate($0, inSameDayAs: naar) }) == true { return false }
      case .afvinken: if x.af { return false }
      }
      if let n = o.naam, !AgendaGraph.past(n, bij: x.titel) { return false }
      if let d = o.dag {
        guard let v = x.voor else { return false }
        let vandaag = k.isDate(d.start, inSameDayAs: nu)
        if !(d.contains(v) || (vandaag && v < d.start)) { return false }
      }
      return true
    }.sorted { ($0.voor ?? .distantFuture) < ($1.voor ?? .distantFuture) }.prefix(25))
  }

  // MARK: Microsoft To Do (Graph)

  static func takenPad(lijst: String, ookAf: Bool) -> String {
    "/me/todo/lists/\(OutlookPad.id(lijst))/tasks?" + (ookAf ? "" : "$filter=\(Tekst.q("status ne 'completed'"))&") + "$top=50"
  }
  static func taken(uit j: [String: Any], lijstID: String, lijst: String) -> [TaakItem] {
    ((j["value"] as? [[String: Any]]) ?? []).compactMap { t in
      guard let id = t["id"] as? String else { return nil }
      return TaakItem(bron: .todo, id: id, lijstID: lijstID, lijst: lijst, titel: t["title"] as? String ?? "?",
                      voor: Tekst.datum((t["dueDateTime"] as? [String: Any])?["dateTime"] as? String), belangrijk: t["importance"] as? String == "high",
                      af: t["status"] as? String == "completed")
    }
  }

  /// Wat Graph krijgt voor één taak (los te toetsen). Naar een andere lijst gaat in twee stappen (todoNaarLijst).
  static func todoVerzoek(_ a: Actie, _ x: TaakItem) -> (methode: String, pad: String, body: [String: Any]) {
    let pad = "/me/todo/lists/\(OutlookPad.id(x.lijstID))/tasks/\(OutlookPad.id(x.id))"
    switch a {
    case .afvinken: return ("PATCH", pad, ["status": "completed"])
    case .weerOpen: return ("PATCH", pad, ["status": "notStarted"])
    case .belangrijk: return ("PATCH", pad, ["importance": "high"])
    case .nietBelangrijk: return ("PATCH", pad, ["importance": "normal"])
    case .verschuif(let d): return ("PATCH", pad, ["dueDateTime": AgendaGraph.tijd(Calendar.current.startOfDay(for: d))])
    case .naarLijst: return ("POST", "/me/todo/lists/\(OutlookPad.id(x.lijstID))/tasks", nieuwBody(x))
    }
  }
  static func nieuwBody(_ x: TaakItem) -> [String: Any] {
    var b: [String: Any] = ["title": x.titel, "importance": x.belangrijk ? "high" : "normal", "status": x.af ? "completed" : "notStarted"]
    if let v = x.voor { b["dueDateTime"] = AgendaGraph.tijd(v) }
    return b
  }

  /// Voor de poort: naar een andere lijst = verplaatsen, de rest wijzigen; de doelen zoals op de kaart (bron:id).
  static func sleutel(_ x: TaakItem) -> String { x.bron.rawValue + ":" + x.id }
  static func handeling(_ a: Actie, _ x: [TaakItem]) -> Handeling {
    let soort: Handeling.Soort = { if case .naarLijst = a { return .verplaatsen }; return .wijzigen }()
    return Handeling(soort: soort, dienst: "taken", doelen: x.map(sleutel), actie: Poort.naam(a))
  }

  /// Eén taak bij To Do, en nakijken (de taak opnieuw ophalen). Geeft de taak zoals hij nu is, of nil.
  /// `toestemming`: jouw tik op de kaart; zonder tik, of tegen een regel in: nil, niets gedaan.
  static func todo(_ a: Actie, _ x: TaakItem, lijsten: [String: String] = [:], toestemming: Toestemming?) async -> TaakItem? {
    // De poort, vlak voor het echte verzoek. Een proef (-droog, een toets): niets bij Microsoft To Do, doen alsof.
    switch Poort.mag(handeling(a, [x]), toestemming) {
    case .nee(let z): print("[Poort] To Do \(a) niet: \(z)"); return nil
    case .nep: print("[Poort] To Do \(a) niet uitgevoerd, proef"); return x
    case .ja: break
    }
    if case .naarLijst(let naam) = a {
      guard let doelID = lijsten.first(where: { $0.value.localizedCaseInsensitiveCompare(naam) == .orderedSame })?.key else { return nil }
      var nieuw = x; nieuw.lijstID = doelID; nieuw.lijst = lijsten[doelID] ?? naam
      // Eerst de nieuwe, nakijken, dan pas de oude weg: zo raak je nooit een taak kwijt.
      guard let r = try? await AgendaGraph.doe("POST", "/me/todo/lists/\(OutlookPad.id(doelID))/tasks", nieuwBody(x)), let id = r["id"] as? String,
            (try? await AgendaGraph.doe("GET", "/me/todo/lists/\(OutlookPad.id(doelID))/tasks/\(OutlookPad.id(id))", nil))?["id"] as? String == id else { return nil }
      nieuw.id = id
      guard (try? await AgendaGraph.doe("DELETE", "/me/todo/lists/\(OutlookPad.id(x.lijstID))/tasks/\(OutlookPad.id(x.id))", nil)) != nil else { return nil }
      return nieuw
    }
    let v = todoVerzoek(a, x)
    guard (try? await AgendaGraph.doe(v.methode, v.pad, v.body)) != nil,
          let j = try? await AgendaGraph.doe("GET", v.pad, nil), let nu = taken(uit: ["value": [j]], lijstID: x.lijstID, lijst: x.lijst).first else { return nil }
    let k = Calendar.current
    switch a {
    case .afvinken: return nu.af ? nu : nil
    case .weerOpen: return !nu.af ? nu : nil
    case .belangrijk: return nu.belangrijk ? nu : nil
    case .nietBelangrijk: return !nu.belangrijk ? nu : nil
    case .verschuif(let d): return nu.voor.map { k.isDate($0, inSameDayAs: d) } == true ? nu : nil
    case .naarLijst: return nil
    }
  }

  /// Wat terugzetten doet, per taak: het omgekeerde, met de oude waarden.
  static func terug(_ a: Actie, was: TaakItem) -> Actie? {
    switch a {
    case .afvinken: return .weerOpen
    case .weerOpen: return .afvinken
    case .belangrijk: return .nietBelangrijk
    case .nietBelangrijk: return .belangrijk
    case .verschuif: return was.voor.map { .verschuif(naar: $0) }
    case .naarLijst: return .naarLijst(was.lijst)
    }
  }

  static func zin(_ a: Actie, gelukt: Int, mislukt: [String]) -> String {
    if gelukt == 0 { return L("Dat lukte niet: ik kon niet nagaan dat het gelukt is. Er is verder niets veranderd.", "That didn't work: I couldn't confirm it. Nothing else changed.", "Das hat nicht geklappt: Ich konnte es nicht bestätigen. Sonst wurde nichts geändert.") }
    return a.gedaan(gelukt) + "." + (mislukt.isEmpty ? "" : L(" \(mislukt.count) lukte niet: \(mislukt.prefix(3).joined(separator: ", ")).", " \(mislukt.count) didn't work: \(mislukt.prefix(3).joined(separator: ", ")).", " \(mislukt.count) hat nicht geklappt: \(mislukt.prefix(3).joined(separator: ", "))."))
  }
}

// MARK: veel tegelijk (E4, 17 nov 2026: "meer dan 10 items: eerst een voorbeeld, dan per groep")

/// Voor agenda (uitnodigingen per organisator), taken (per lijst) en bestanden (per map): hetzelfde als MailActies doet per
/// afzender. Meer dan `grens` items: een voorbeeld per groep op de kaart, uitvoeren per groep in stukken van hooguit `stuk`,
/// na elk stuk de stand, en stop werkt per item (een item dat onderweg is maakt Melo af en kijkt het na).
/// Staat hier zodat de toetsen van AgendaActies en BestandActies het al meebouwen (zelfde bestand in melo-ios en melo-mac).
enum Veel {
  static let grens = 10
  static let stuk = 10

  /// Per groep, grootste eerst (gelijk: de volgorde van de lijst). Een lege naam heet "Overig".
  static func groepen<T>(_ xs: [T], naam: (T) -> String) -> [(naam: String, items: [T])] {
    var uit: [(naam: String, items: [T])] = [], plek: [String: Int] = [:]
    for x in xs {
      let n = naam(x).isEmpty ? L("Overig", "Other", "Sonstiges") : naam(x)
      if let p = plek[n] { uit[p].items.append(x) } else { plek[n] = uit.count; uit.append((n, [x])) }
    }
    return uit.enumerated().sorted { $0.element.items.count > $1.element.items.count || ($0.element.items.count == $1.element.items.count && $0.offset < $1.offset) }.map(\.element)
  }

  /// De volgorde om uit te voeren: per groep, in stukken van hooguit `stuk`. Tot en met `grens`: één stuk.
  static func stukken<T>(_ xs: [T], naam: (T) -> String) -> [[T]] {
    guard xs.count > grens else { return xs.isEmpty ? [] : [xs] }
    var uit: [[T]] = [], nu: [T] = []
    for g in groepen(xs, naam: naam) {
      for x in g.items { nu.append(x); if nu.count == stuk { uit.append(nu); nu = [] } }
    }
    if !nu.isEmpty { uit.append(nu) }
    return uit
  }

  /// Wat er geteld wordt, in drie talen: de dingen, de groepen, en "per groep".
  struct Woorden: Sendable {
    let dingen: (nl: String, en: String, de: String), groepen: (nl: String, en: String, de: String), per: (nl: String, en: String, de: String)
    var bij: (nl: String, en: String, de: String) = ("in", "in", "in")
    static let uitnodigingen = Woorden(dingen: ("uitnodigingen", "invitations", "Einladungen"), groepen: ("organisatoren", "organizers", "Organisatoren"), per: ("per organisator", "per organizer", "nach Organisator"), bij: ("van", "from", "von"))
    static let taken = Woorden(dingen: ("taken", "tasks", "Aufgaben"), groepen: ("lijsten", "lists", "Listen"), per: ("per lijst", "per list", "nach Liste"))
    static let bestanden = Woorden(dingen: ("bestanden", "files", "Dateien"), groepen: ("mappen", "folders", "Ordnern"), per: ("per map", "per folder", "nach Ordner"))
  }

  /// "25 bestanden in 6 mappen: Facturen 8, Foto's 5, Belastingdienst 4 en 3 andere. Melo doet ze per map, 10 tegelijk;
  /// stoppen kan altijd." Nil bij `grens` of minder.
  static func voorbeeld<T>(_ xs: [T], _ w: Woorden, naam: (T) -> String) -> String? {
    guard xs.count > grens else { return nil }
    let g = groepen(xs, naam: naam)
    let top = g.prefix(3).map { "\($0.naam) \($0.items.count)" }.joined(separator: ", ")
    let rest = g.count - min(3, g.count), n = xs.count
    return L("\(n) \(w.dingen.nl) \(w.bij.nl) \(g.count) \(w.groepen.nl): \(top)\(rest > 0 ? " en \(rest) andere" : ""). Melo doet ze \(w.per.nl), \(stuk) tegelijk; stoppen kan altijd.",
             "\(n) \(w.dingen.en) \(w.bij.en) \(g.count) \(w.groepen.en): \(top)\(rest > 0 ? " and \(rest) more" : ""). Melo does them \(w.per.en), \(stuk) at a time; you can stop anytime.",
             "\(n) \(w.dingen.de) \(w.bij.de) \(g.count) \(w.groepen.de): \(top)\(rest > 0 ? " und \(rest) weitere" : ""). Melo erledigt sie \(w.per.de), \(stuk) auf einmal; stoppen geht immer.")
  }
  /// "10 van 25 klaar. Stoppen kan." (zelfde zin als MailActies.bezig).
  static func bezig(_ klaar: Int, van n: Int) -> String {
    L("\(klaar) van \(n) klaar. Stoppen kan.", "\(klaar) of \(n) done. You can stop.", "\(klaar) von \(n) erledigt. Stoppen geht.")
  }
  /// "Gestopt na 12 van 25. De andere 13 heeft Melo niet aangeraakt." Leeg als er niet gestopt is.
  static func gestoptZin(gedaan: Int, gestopt: Int) -> String {
    guard gestopt > 0 else { return "" }
    let n = gedaan + gestopt
    return L("Gestopt na \(gedaan) van \(n). De andere \(gestopt) heeft Melo niet aangeraakt.", "Stopped after \(gedaan) of \(n). Melo didn't touch the other \(gestopt).", "Gestoppt nach \(gedaan) von \(n). Die anderen \(gestopt) hat Melo nicht angerührt.")
  }

  /// Gaat aan als je op stop drukt.
  final class Vlag: @unchecked Sendable {
    private let slot = NSLock(); private var _aan = false
    var aan: Bool { slot.withLock { _aan } }
    func zet() { slot.withLock { _aan = true } }
  }
  struct Uitslag<T, U> { var gelukt: [(was: T, nu: U)] = []; var mislukt: [T] = []; var gestopt: [T] = [] }

  /// Voert `doe` uit per stuk, met de stand na elk stuk (alleen bij meer dan `grens`). De stopknop annuleert de taak; het
  /// werk zelf loopt in een eigen taak, zodat een item dat onderweg is niet halverwege afbreekt.
  static func voerUit<T: Sendable, U: Sendable>(_ xs: [T], naam: @escaping @Sendable (T) -> String, voortgang: (@Sendable (Int, Int) -> Void)? = nil,
                                               doe: @escaping @Sendable (T) async -> U?) async -> Uitslag<T, U> {
    let stop = Vlag()
    return await withTaskCancellationHandler {
      await Task { await voerUit(xs, naam: naam, stop: stop, voortgang: voortgang, doe: doe) }.value
    } onCancel: { stop.zet() }
  }
  /// Hetzelfde, met een vlag die de toets zelf zet.
  static func voerUit<T: Sendable, U: Sendable>(_ xs: [T], naam: @Sendable (T) -> String, stop: Vlag, voortgang: (@Sendable (Int, Int) -> Void)? = nil,
                                               doe: @Sendable (T) async -> U?) async -> Uitslag<T, U> {
    var u = Uitslag<T, U>()
    for deel in stukken(xs, naam: naam) {
      for x in deel {
        if stop.aan { u.gestopt.append(x); continue }
        if let n = await doe(x) { u.gelukt.append((x, n)) } else { u.mislukt.append(x) }
      }
      if xs.count > grens, !stop.aan { voortgang?(u.gelukt.count + u.mislukt.count, xs.count) }
    }
    return u
  }
}
