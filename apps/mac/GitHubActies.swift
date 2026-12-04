// GitHub na jouw ja (15 nov 2026: "dit moet ook zo bij alle andere connectors"). Hetzelfde patroon als MailActies:
// de code leest de opdracht in jouw vraag en zoekt de issues, pull requests of meldingen; jij vinkt af op de kaart; de app
// kijkt na of het echt zo is; één knop zet het terug waar dat kan.
// Met de rechten die er al zijn (repo, notifications): meldingen gelezen (terug kan niet: GitHub kent geen "ongelezen"),
// een draad dempen (en weer volgen), een reactie plaatsen (de tekst staat letterlijk op de verstuur-kaart; terug = de reactie
// weghalen, maar wie meekijkt kreeg hem al), een issue of pull request sluiten of heropenen, een label erbij, een reviewer
// vragen, iemand toewijzen. Nooit mergen, pushen, een release maken of iets wissen in een repository.
// Toets: sh toets-githubacties.sh (nagebootste GitHub). Hetzelfde bestand in melo-ios en melo-mac.
import Foundation

struct GitHubDoel: Equatable, Sendable, Identifiable {
  /// "owner/repo#12", of de id van een melding.
  var id: String
  var repo: String
  var nummer: Int
  var titel: String
  var pr = false
  var open = true
  /// Een melding: de id van de draad.
  var draad = ""
  /// Na een reactie: de id ervan (om hem weg te halen).
  var reactie = 0
}

enum GitHubActies {
  enum Actie: Equatable, Sendable {
    case gelezen, dempen, volgen, reactie(String), sluit, heropen, label(String), labelWeg(String), reviewer(String), reviewerWeg(String), wijsToe(String), toewijzingWeg(String), reactieWeg
    var verstuurt: Bool { switch self { case .reactie, .reviewer, .wijsToe, .sluit, .heropen: true; default: false } }
    func kop(_ n: Int) -> String {
      let d = n == 1 ? "1 " + L("item", "item", "Eintrag") : "\(n) " + L("items", "items", "Einträge")
      switch self {
      case .gelezen: return (n == 1 ? L("1 melding", "1 notification", "1 Benachrichtigung") : L("\(n) meldingen", "\(n) notifications", "\(n) Benachrichtigungen")) + L(" als gelezen", " as read", " als gelesen")
      case .dempen: return L("\(d) dempen", "Mute \(d)", "\(d) stummschalten")
      case .volgen: return L("\(d) weer volgen", "Follow \(d) again", "\(d) wieder folgen")
      case .reactie: return L("Reactie plaatsen", "Post a comment", "Kommentar posten")
      case .sluit: return L("\(d) sluiten", "Close \(d)", "\(d) schließen")
      case .heropen: return L("\(d) heropenen", "Reopen \(d)", "\(d) wieder öffnen")
      case .label(let l): return L("Label \(l) bij \(d)", "Label \(l) on \(d)", "Label \(l) für \(d)")
      case .labelWeg(let l): return L("Label \(l) weg", "Remove label \(l)", "Label \(l) entfernen")
      case .reviewer(let w): return L("\(w) om review vragen", "Ask \(w) for a review", "\(w) um Review bitten")
      case .reviewerWeg(let w): return L("Reviewverzoek aan \(w) intrekken", "Withdraw review request to \(w)", "Review-Anfrage an \(w) zurückziehen")
      case .wijsToe(let w): return L("Toewijzen aan \(w)", "Assign to \(w)", "\(w) zuweisen")
      case .toewijzingWeg(let w): return L("Toewijzing aan \(w) weg", "Unassign \(w)", "Zuweisung an \(w) entfernen")
      case .reactieWeg: return L("Reactie weghalen", "Delete comment", "Kommentar löschen")
      }
    }
    func gedaan(_ n: Int) -> String {
      switch self {
      case .gelezen: return (n == 1 ? L("1 melding", "1 notification", "1 Benachrichtigung") : L("\(n) meldingen", "\(n) notifications", "\(n) Benachrichtigungen")) + L(" gelezen", " marked read", " gelesen")
      case .dempen: return L("Gedempt", "Muted", "Stummgeschaltet")
      case .volgen: return L("Je volgt het weer", "Following again", "Du folgst wieder")
      case .reactie: return L("Je reactie staat erop", "Your comment is posted", "Dein Kommentar ist gepostet")
      case .sluit: return L("Gesloten", "Closed", "Geschlossen")
      case .heropen: return L("Weer open", "Reopened", "Wieder offen")
      case .label(let l): return L("Label \(l) staat erbij", "Label \(l) added", "Label \(l) hinzugefügt")
      case .labelWeg(let l): return L("Label \(l) is weg", "Label \(l) removed", "Label \(l) entfernt")
      case .reviewer(let w): return L("\(w) is om review gevraagd", "\(w) was asked for a review", "\(w) wurde um ein Review gebeten")
      case .reviewerWeg(let w): return L("Reviewverzoek aan \(w) ingetrokken", "Review request to \(w) withdrawn", "Review-Anfrage an \(w) zurückgezogen")
      case .wijsToe(let w): return L("Toegewezen aan \(w)", "Assigned to \(w)", "\(w) zugewiesen")
      case .toewijzingWeg(let w): return L("Toewijzing aan \(w) weg", "\(w) unassigned", "Zuweisung an \(w) entfernt")
      case .reactieWeg: return L("Reactie weggehaald", "Comment deleted", "Kommentar gelöscht")
      }
    }
  }
  struct Opdracht: Equatable, Sendable {
    var actie: Actie
    var repo: String? = nil
    var nummer: Int? = nil
    var naam: String? = nil
    var alles = false
    var periode: DateInterval? = nil
  }

  private static let codeWoord = AgendaGraph.rx(#"\b(github|issue|issues|pull[ -]?requests?|prs?|melding\w*|notification\w*|benachrichtigung\w*|draad|thread|repo|repository)\b|#\d+"#)
  private static let uitleg = AgendaGraph.rx(#"^\s*(hoe|how|waarom|why|wat is|what is|wie|warum)\b"#)
  private static let nummerRx = AgendaGraph.rx(#"#(\d{1,7})\b|\b(?:issue|pr|pull request)\s+(\d{1,7})\b"#)
  private static let repoRx = AgendaGraph.rx(#"\b(?:in|op|van|on|from|im)\s+(?:repo\s+|repository\s+)?([A-Za-z0-9][A-Za-z0-9_.-]*/[A-Za-z0-9_.-]+|[A-Za-z0-9][A-Za-z0-9_.-]{1,60}(?=\s*(?:repo|repository)\b))"#)
  private static let gelezenRx = AgendaGraph.rx(#"\b(markeer|zet|mark|markier\w*)\b.{0,50}\b(gelezen|read|gelesen)\b"#)
  private static let dempRx = AgendaGraph.rx(#"\b(demp|dempen|mute|stummschalt\w*|niet meer volgen|unsubscribe|unwatch)\b"#)
  private static let volgRx = AgendaGraph.rx(#"\b(weer volgen|volg .{0,30}weer|unmute|follow .{0,30}again|wieder folgen)\b"#)
  private static let reactieRx = AgendaGraph.rx(#"\b(?:reageer|reactie|comment|kommentier\w*|antwoord|schrijf)\b[^:]{0,80}:\s*["“„]?(.+?)["”“]?\s*$"#)
  /// "Reageer op issue 12 dat het opgelost is", "comment on PR 5 that it looks good" (16 nov): de tekst zonder dubbele punt,
  /// na het nummer en "dat/that/met/with/saying/mit".
  private static let reactieZonderPunt = AgendaGraph.rx(#"\b(?:reageer|reactie|comment|kommentier\w*|reply|schrijf)\b.{0,40}?(?:#\d{1,7}|\b(?:issue|pr|pull request)\s+\d{1,7})\b\s+(?:dat|that|met|with|saying|mit|zeggend)\s+["“„]?(.+?)["”“]?\s*[.!]?\s*$"#)
  private static let sluitRx = AgendaGraph.rx(#"\b(sluit|close|schließ\w*|mach .{0,20}zu)\b"#)
  private static let heropenRx = AgendaGraph.rx(#"\b(heropen\w*|open .{0,30}weer|reopen|wieder öffnen)\b"#)
  private static let labelRx = AgendaGraph.rx(#"\b(?:label|tag)\s+["“]?([\p{L}0-9 _:./-]{1,40}?)["”]?\s+(?:bij|aan|op|to|on|an|für)\b|\b(?:label|tag)\b.{0,40}\b(?:als|as)\s+["“]?([\p{L}0-9_:./-]{1,40})["”]?|\badd (?:the )?label\s+["“]?([\p{L}0-9_:./-]{1,40})["”]?"#)
  private static let reviewerRx = AgendaGraph.rx(#"\b(?:vraag|ask|request\w*|bitte)\s+@?([A-Za-z0-9-]{1,39})\s+(?:om|for|to|um)\b.{0,15}\breview|\breview (?:from|van|von)\s+@?([A-Za-z0-9-]{1,39})|\brequest (?:a )?review from\s+@?([A-Za-z0-9-]{1,39})"#)
  private static let wijsToeRx = AgendaGraph.rx(#"\b(?:wijs|assign|weise)\b.{0,40}\b(?:toe aan|to|zu)\s+@?([A-Za-z0-9-]{1,39})|\bassign\s+@?([A-Za-z0-9-]{1,39})\s+to\b"#)
  private static let gevaar = AgendaGraph.rx(#"\b(merge|mergen|push|pushen|release|deploy|delete (the )?repo|verwijder (de )?repo|force)\b"#)

  /// De opdracht in jouw vraag, of nil. Mergen, pushen en releasen doet Melo nooit (nil: geen actie).
  static func herken(_ t: String, nu: Date = Date()) -> Opdracht? {
    guard t.count < 400, AgendaGraph.treft(codeWoord, t), !AgendaGraph.treft(uitleg, t) else { return nil }
    let reactieTekst = AgendaGraph.groep(reactieRx, t) ?? AgendaGraph.groep(reactieZonderPunt, t)
    let zonderReactie = reactieTekst.map { t.replacingOccurrences(of: $0, with: "") } ?? t
    if AgendaGraph.treft(gevaar, zonderReactie) { return nil }
    let actie: Actie
    if let tekst = reactieTekst { actie = .reactie(tekst) }
    else if AgendaGraph.treft(volgRx, t) { actie = .volgen }
    else if AgendaGraph.treft(dempRx, t) { actie = .dempen }
    else if AgendaGraph.treft(gelezenRx, t) { actie = .gelezen }
    else if let w = AgendaGraph.groep(reviewerRx, t, 1) ?? AgendaGraph.groep(reviewerRx, t, 2) ?? AgendaGraph.groep(reviewerRx, t, 3) { actie = .reviewer(w) }
    else if let w = AgendaGraph.groep(wijsToeRx, t, 1) ?? AgendaGraph.groep(wijsToeRx, t, 2) { actie = .wijsToe(w) }
    else if let l = AgendaGraph.groep(labelRx, t, 1) ?? AgendaGraph.groep(labelRx, t, 2) ?? AgendaGraph.groep(labelRx, t, 3) { actie = .label(l) }
    else if AgendaGraph.treft(heropenRx, t) { actie = .heropen }
    else if AgendaGraph.treft(sluitRx, t) { actie = .sluit }
    else { return nil }
    var o = Opdracht(actie: actie)
    if let m = nummerRx.firstMatch(in: zonderReactie, range: NSRange(zonderReactie.startIndex..., in: zonderReactie)) {
      for i in 1...2 { if let r = Range(m.range(at: i), in: zonderReactie), let n = Int(zonderReactie[r]) { o.nummer = n } }
    }
    o.repo = AgendaGraph.groep(repoRx, zonderReactie).flatMap { ["mijn", "my", "github", "de", "the"].contains($0.lowercased()) ? nil : $0 }
    o.alles = AgendaGraph.treft(AgendaGraph.rx(#"\b(alle|alles|all|everything|allemaal)\b"#), zonderReactie)
    o.periode = MailPeriode.uit(zonderReactie, nu: nu)
    if o.nummer == nil, let n = AgendaGraph.groep(AgendaGraph.rx(#"\b(?:over|about|über)\s+(?:de |het |the )?([\p{L}0-9][\p{L}0-9 '&-]{2,40}?)\s*(?:[.!?]|$|\b(?:in|op|on)\b)"#), zonderReactie) { o.naam = n }
    // Meldingen mogen zonder nummer ("markeer alle meldingen als gelezen"); de rest heeft een nummer of naam nodig.
    let melding = [Actie.gelezen, .dempen, .volgen].contains(o.actie)
    if !melding && o.nummer == nil && o.naam == nil { return nil }
    return o
  }

  /// Welke items (code): het nummer (en de repo als die er is), of de titel. Bij sluiten alleen wat open is, enzovoort.
  static func kies(_ d: [GitHubDoel], voor o: Opdracht) -> [GitHubDoel] {
    Array(d.filter { x in
      if let n = o.nummer, x.nummer != n { return false }
      if let r = o.repo, !(x.repo.localizedCaseInsensitiveCompare(r) == .orderedSame || x.repo.lowercased().hasSuffix("/" + r.lowercased())) { return false }
      if let n = o.naam, !AgendaGraph.past(n, bij: x.titel) { return false }
      switch o.actie {
      case .sluit: return x.open
      case .heropen: return !x.open
      case .reviewer: return x.pr && x.open
      default: return true
      }
    }.prefix(10))
  }

  // MARK: GitHub (de toets zet hier een nagebootste)

  nonisolated(unsafe) static var api: (_ methode: String, _ pad: String, _ body: [String: Any]?) async throws -> Any = { methode, pad, body in
    guard let s = Sleutelhanger.lees(.github) else { throw ConnectorFout.geenCode }
    return try await OAuth.haal("https://api.github.com" + pad, s.toegang, headers: ["Accept": "application/vnd.github+json", "X-GitHub-Api-Version": "2022-11-28"],
                                body: try body.map { try JSONSerialization.data(withJSONObject: $0) }, methode: methode)
  }
  static func obj(_ a: Any?) -> [String: Any] { a as? [String: Any] ?? [:] }

  /// Je meldingen (ongelezen; met `alles` ook gelezen) als doelen.
  static func meldingen(uit a: Any) -> [GitHubDoel] {
    ((a as? [[String: Any]]) ?? []).compactMap { m in
      guard let id = m["id"] as? String else { return nil }
      let s = obj(m["subject"]), repo = obj(m["repository"])["full_name"] as? String ?? ""
      let nummer = Int((s["url"] as? String ?? "").split(separator: "/").last ?? "") ?? 0
      return GitHubDoel(id: id, repo: repo, nummer: nummer, titel: s["title"] as? String ?? "?", pr: s["type"] as? String == "PullRequest", open: m["unread"] as? Bool ?? true, draad: id)
    }
  }
  /// Issues en pull requests uit /search/issues.
  static func items(uit a: Any) -> [GitHubDoel] {
    ((obj(a)["items"] as? [[String: Any]]) ?? []).compactMap { i in
      guard let n = i["number"] as? Int else { return nil }
      let repo = ((i["repository_url"] as? String) ?? "").components(separatedBy: "/repos/").last ?? ""
      return GitHubDoel(id: "\(repo)#\(n)", repo: repo, nummer: n, titel: i["title"] as? String ?? "?", pr: i["pull_request"] != nil, open: i["state"] as? String == "open")
    }
  }
  /// De zoekvraag voor jouw items (betrokken, en open of dicht bij heropenen), met een tijdvak als dat er is.
  static func zoekPad(_ o: Opdracht) -> String {
    var q = ["involves:@me", "archived:false"]
    if let r = o.repo, r.contains("/") { q.append("repo:\(r)") }
    if case .heropen = o.actie { q.append("is:closed") } else { q.append("is:open") }
    if case .reviewer = o.actie { q.append("is:pr") }
    if let p = o.periode { q.append("updated:\(MailPeriode.dagTekst(p.start))..\(MailPeriode.dagTekst(MailPeriode.laatsteDag(p)))") }
    if let n = o.naam { q.append(n) }
    return "/search/issues?q=\(Tekst.q(q.joined(separator: " ")))&per_page=50"
  }

  /// Wat GitHub krijgt (los te toetsen).
  static func verzoek(_ a: Actie, _ x: GitHubDoel) -> (methode: String, pad: String, body: [String: Any]?) {
    let issue = "/repos/\(x.repo)/issues/\(x.nummer)"
    switch a {
    case .gelezen: return ("PATCH", "/notifications/threads/\(x.draad)", nil)
    case .dempen: return ("PUT", "/notifications/threads/\(x.draad)/subscription", ["ignored": true])
    case .volgen: return ("PUT", "/notifications/threads/\(x.draad)/subscription", ["ignored": false])
    case .reactie(let t): return ("POST", issue + "/comments", ["body": t])
    case .reactieWeg: return ("DELETE", "/repos/\(x.repo)/issues/comments/\(x.reactie)", nil)
    case .sluit: return ("PATCH", issue, ["state": "closed"])
    case .heropen: return ("PATCH", issue, ["state": "open"])
    case .label(let l): return ("POST", issue + "/labels", ["labels": [l]])
    case .labelWeg(let l): return ("DELETE", issue + "/labels/\(Tekst.q(l))", nil)
    case .reviewer(let w): return ("POST", "/repos/\(x.repo)/pulls/\(x.nummer)/requested_reviewers", ["reviewers": [w]])
    case .reviewerWeg(let w): return ("DELETE", "/repos/\(x.repo)/pulls/\(x.nummer)/requested_reviewers", ["reviewers": [w]])
    case .wijsToe(let w): return ("POST", issue + "/assignees", ["assignees": [w]])
    case .toewijzingWeg(let w): return ("DELETE", issue + "/assignees", ["assignees": [w]])
    }
  }

  /// Voor de poort (Gedeeld/Poort.swift): een reactie, sluiten en heropenen sturen meekijkers bericht (versturen), een review
  /// of toewijzing gaat naar die persoon (versturen, met de naam als ontvanger), een reactie weghalen = verwijderen, de rest
  /// wijzigen. De doelen: dezelfde id's als op de kaart.
  static func handeling(_ a: Actie, _ doelen: [GitHubDoel]) -> Handeling {
    let soort: Handeling.Soort = a == .reactieWeg ? .verwijderen : a.verstuurt ? .versturen : .wijzigen
    var aan: [String] = []
    if case .reviewer(let w) = a { aan = [w] } else if case .wijsToe(let w) = a { aan = [w] }
    return Handeling(soort: soort, dienst: "github", doelen: doelen.map(\.id), aan: aan, actie: Poort.naam(a))
  }

  /// Eén actie, en nakijken bij GitHub zelf. Geeft het doel zoals het nu is, of nil.
  /// `toestemming`: jouw tik op de kaart; zonder tik, of tegen een regel in: nil, niets gedaan.
  static func doe(_ a: Actie, _ x: GitHubDoel, toestemming: Toestemming?) async -> GitHubDoel? {
    // De poort, vlak voor het echte verzoek. Een proef (-droog, een toets): niets bij GitHub, doen alsof.
    if case .nee(let z) = Uitgang.mag(Uitgang.Verzoek(kanaal: .koppeling, aan: handeling(a, [x]).aan, tekst: String(describing: a), dienst: "github")) {
      print("[Uitgang] GitHub niet: \(z)"); return nil
    }
    switch Poort.mag(handeling(a, [x]), toestemming) {
    case .nee(let z): print("[Poort] GitHub \(a) niet: \(z)"); return nil
    case .nep: print("[Poort] GitHub \(a) niet uitgevoerd, proef"); return x
    case .ja: break
    }
    let v = verzoek(a, x)
    guard let r = try? await api(v.methode, v.pad, v.body) else { return nil }
    let issue = "/repos/\(x.repo)/issues/\(x.nummer)"
    var n = x
    func lijst(_ pad: String, _ sleutel: String = "login") async -> [String] {
      let a = try? await api("GET", pad, nil)
      let rijen = (a as? [[String: Any]]) ?? (obj(a)["users"] as? [[String: Any]]) ?? []
      return rijen.compactMap { ($0[sleutel] as? String)?.lowercased() }
    }
    switch a {
    case .gelezen:
      guard obj(try? await api("GET", "/notifications/threads/\(x.draad)", nil))["unread"] as? Bool == false else { return nil }
      n.open = false
    case .dempen, .volgen:
      let wil = a == .dempen
      guard obj(try? await api("GET", "/notifications/threads/\(x.draad)/subscription", nil))["ignored"] as? Bool == wil else { return nil }
    case .reactie(let t):
      guard let id = obj(r)["id"] as? Int, obj(try? await api("GET", "/repos/\(x.repo)/issues/comments/\(id)", nil))["body"] as? String == t else { return nil }
      n.reactie = id
    case .reactieWeg:
      if (try? await api("GET", "/repos/\(x.repo)/issues/comments/\(x.reactie)", nil)) != nil { return nil }
      n.reactie = 0
    case .sluit, .heropen:
      let wil = a == .sluit ? "closed" : "open"
      guard obj(try? await api("GET", issue, nil))["state"] as? String == wil else { return nil }
      n.open = a == .heropen
    case .label(let l):
      guard await lijst(issue + "/labels", "name").contains(l.lowercased()) else { return nil }
    case .labelWeg(let l):
      guard !(await lijst(issue + "/labels", "name").contains(l.lowercased())) else { return nil }
    case .reviewer(let w):
      guard await lijst("/repos/\(x.repo)/pulls/\(x.nummer)/requested_reviewers").contains(w.lowercased()) else { return nil }
    case .reviewerWeg(let w):
      guard !(await lijst("/repos/\(x.repo)/pulls/\(x.nummer)/requested_reviewers").contains(w.lowercased())) else { return nil }
    case .wijsToe(let w):
      guard (obj(try? await api("GET", issue, nil))["assignees"] as? [[String: Any]] ?? []).contains(where: { ($0["login"] as? String)?.lowercased() == w.lowercased() }) else { return nil }
    case .toewijzingWeg(let w):
      guard !(obj(try? await api("GET", issue, nil))["assignees"] as? [[String: Any]] ?? []).contains(where: { ($0["login"] as? String)?.lowercased() == w.lowercased() }) else { return nil }
    }
    return n
  }

  /// Wat terugzetten doet. Nil: kan niet (gelezen kan niet terug naar ongelezen).
  static func terug(_ a: Actie) -> Actie? {
    switch a {
    case .gelezen: nil
    case .dempen: .volgen
    case .volgen: .dempen
    case .reactie: .reactieWeg
    case .reactieWeg: nil
    case .sluit: .heropen
    case .heropen: .sluit
    case .label(let l): .labelWeg(l)
    case .labelWeg(let l): .label(l)
    case .reviewer(let w): .reviewerWeg(w)
    case .reviewerWeg(let w): .reviewer(w)
    case .wijsToe(let w): .toewijzingWeg(w)
    case .toewijzingWeg(let w): .wijsToe(w)
    }
  }

  static func zin(_ a: Actie, gelukt: [GitHubDoel], mislukt: [String]) -> String {
    if gelukt.isEmpty { return L("Dat lukte niet: GitHub bevestigde het niet. Er is verder niets veranderd.", "That didn't work: GitHub didn't confirm it. Nothing else changed.", "Das hat nicht geklappt: GitHub hat es nicht bestätigt. Sonst wurde nichts geändert.") }
    let waar = gelukt.prefix(3).map { $0.nummer > 0 ? "\($0.repo)#\($0.nummer)" : $0.titel }.joined(separator: ", ")
    return a.gedaan(gelukt.count) + ": " + waar + "." + (mislukt.isEmpty ? "" : L(" \(mislukt.count) lukte niet.", " \(mislukt.count) didn't work.", " \(mislukt.count) hat nicht geklappt."))
  }
}
