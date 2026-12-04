// Google Agenda en Google Drive op de Mac, alleen lezen (17 nov 2026, coördinator: "ga verder met alles", branch
// google-agenda-drive). Gelijk van opzet met melo-ios Gedeeld/Google.swift: één Google-login, Melo vraagt alleen het recht
// van de connector die je aanzet (incrementeel: include_granted_scopes); welke rechten Google gaf staat in Sleutels.rechten.
// Gmail niet: die leest de Mac via Mail op deze Mac (MailMac.swift).
// - Google Agenda: calendar.readonly. Afspraken vandaag/deze week/een dag/volgende week, vrije tijd, "wanneer is X".
// - Google Drive: drive.metadata.readonly. Zoeken op naam, recente bestanden, de link om te openen. Geen inhoud.
// Alleen GET (OAuth.haal). Wat Melo vindt gaat als achtergrond (data) naar het model op deze Mac, zoals de andere connectors.
// Alleen als je de dienst noemt; een gewone agendavraag blijft Apple Agenda.
// De client-ID: bouwinstelling MELO_GOOGLE_CLIENT_ID_MAC (Info.plist MeloGoogleClientID). Leeg = "komt eraan".
// Toets zonder netwerk, inloggen of Sleutelhanger: sh toets-google.sh.
import Foundation

// MARK: - de login

enum Google {
#if TOETS
  /// Alleen in de swiftc-toetsen (geen Info.plist): een client-ID om "verbonden" na te bootsen.
  nonisolated(unsafe) static var toetsClientID: String? = nil
#endif
  /// Een client-ID is geen geheim (bij een app hoort geen client secret). Alleen een echte ID telt.
  static var clientID: String {
#if TOETS
    if let t = toetsClientID { return t }
#endif
    let id = (Bundle.main.object(forInfoDictionaryKey: "MeloGoogleClientID") as? String ?? "").trimmingCharacters(in: .whitespaces)
    return id.hasSuffix(".apps.googleusercontent.com") ? id : ""
  }
  static var klaar: Bool { !clientID.isEmpty }
  /// Het omgekeerde client-ID als schema: com.googleusercontent.apps.<nummer-code>:/oauth2redirect.
  static func redirect(_ id: String) -> String {
    "com.googleusercontent.apps." + id.replacingOccurrences(of: ".apps.googleusercontent.com", with: "") + ":/oauth2redirect"
  }
  static let token = "https://oauth2.googleapis.com/token"
  /// Alleen je adres, om te tonen met welk account je bent ingelogd.
  static let basis = ["openid", "email"]
  static let diensten: [ConnectorDienst] = [.googleAgenda, .googleDrive]

  static func scope(_ d: ConnectorDienst) -> String {
    switch d {
    case .googleAgenda: "https://www.googleapis.com/auth/calendar.readonly"
    case .googleDrive: "https://www.googleapis.com/auth/drive.metadata.readonly"
    default: ""
    }
  }
  static var adres: String { Sleutelhanger.lees(.google)?.account ?? "" }

  /// Gaf Google dit recht? Op het toestemmingsscherm kun je er een uitvinken, dus dat telt per dienst.
  static func heeft(_ d: ConnectorDienst, _ s: Sleutels? = Sleutelhanger.lees(.google)) -> Bool {
    guard let r = s?.rechten, !scope(d).isEmpty else { return false }
    return r.split(separator: " ").contains(Substring(scope(d)))
  }

  /// Het inlogscherm. `hint`: het account dat al gekoppeld is (een recht erbij vragen); nil = zelf kiezen.
  static func inlogURL(id: String, dienst d: ConnectorDienst, challenge: String, staat: String, hint: String?) -> URL {
    var c = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
    c.queryItems = [.init(name: "client_id", value: id), .init(name: "response_type", value: "code"), .init(name: "redirect_uri", value: redirect(id)),
                    .init(name: "scope", value: (basis + [scope(d)]).joined(separator: " ")), .init(name: "code_challenge", value: challenge),
                    .init(name: "code_challenge_method", value: "S256"), .init(name: "state", value: staat),
                    .init(name: "include_granted_scopes", value: "true"), .init(name: "access_type", value: "offline")]
    if let hint, !hint.isEmpty { c.queryItems?.append(.init(name: "login_hint", value: hint)) }
    else { c.queryItems?.append(.init(name: "prompt", value: "select_account")) }
    return c.url!
  }

  /// Koppelen: inloggen met het recht van `d` erbij. Gaf Google het al (zelfde login), dan alleen jouw schakelaar.
  /// `opnieuw` (verlopen login, koppelingen-blijven 15 nov): altijd inloggen, de oude sleutel blijft tot de nieuwe er is.
  /// `nieuwAccount`: zonder hint, zodat je een ander Google-account kiest.
  @MainActor static func verbind(_ d: ConnectorDienst, opnieuw: Bool = false, nieuwAccount: Bool = false) async throws {
    guard klaar else { throw ConnectorFout.nietGeregistreerd }
    let vorige = Sleutelhanger.lees(.google)
    if !opnieuw, !nieuwAccount, let vorige, heeft(d, vorige), !vorige.account.isEmpty { zetAan(d); return }
    let id = clientID, terug = redirect(id), v = OAuth.willekeurig(32), staat = OAuth.willekeurig(16)
    let code = try await OAuth.code(inlogURL(id: id, dienst: d, challenge: OAuth.challenge(v), staat: staat, hint: nieuwAccount ? nil : vorige?.account), redirect: terug, staat: staat)
    let j = try await OAuth.formulier(token, ["client_id": id, "grant_type": "authorization_code", "code": code, "redirect_uri": terug, "code_verifier": v])
    try await bewaar(antwoord: j, vorige: vorige)
    guard heeft(d) else { throw ConnectorFout.dienst("geen-recht") }
    zetAan(d)
  }

  /// Het tokenantwoord als login bewaren, met je adres (los te toetsen).
  static func bewaar(antwoord j: [String: Any], vorige: Sleutels?) async throws {
    var s = try OAuth.sleutels(uit: j, vorige: vorige)
    let ik = try? await OAuth.haal("https://openidconnect.googleapis.com/v1/userinfo", s.toegang) as? [String: Any]
    let mail = ik?["email"] as? String ?? ""
    if let vorige, !mail.isEmpty, !vorige.account.isEmpty, mail.caseInsensitiveCompare(vorige.account) != .orderedSame {
      // Een ander account gekozen: niets van de vorige login meenemen.
      s.vernieuw = j["refresh_token"] as? String ?? ""
      s.rechten = j["scope"] as? String
      for x in diensten { DienstStand.zet(x.rawValue, false) }
    }
    if !mail.isEmpty { s.account = mail }
    Sleutelhanger.bewaar(s, .google)
  }

  static func zetAan(_ d: ConnectorDienst) {
    DienstStand.zet(d.rawValue, true)
    UserDefaults.standard.removeObject(forKey: "connector.fout.\(d.rawValue)")
  }

  /// Eén dienst uit. De laatste uit: de login weg van deze Mac en ingetrokken bij Google. Google trekt rechten alleen samen in;
  /// zolang er een andere Google-connector aanstaat, blijft de login en gebruikt Melo dit recht niet meer.
  static func ontkoppel(_ d: ConnectorDienst) {
    DienstStand.zet(d.rawValue, false)
    UserDefaults.standard.removeObject(forKey: "connector.fout.\(d.rawValue)")
    if !diensten.contains(where: { DienstStand.aan($0.rawValue) }) { ontkoppelAlles() }
  }

  /// De Google-connectors die nu aanstaan en waar Google het recht voor gaf.
  static var aanstaand: [ConnectorDienst] { diensten.filter { DienstStand.aan($0.rawValue) && heeft($0) } }

  /// Een oude login intrekken bij Google (na het kiezen van een ander account).
  static func trekIn(_ s: Sleutels) {
    let sleutel = s.vernieuw.isEmpty ? s.toegang : s.vernieuw
    Task.detached { _ = try? await OAuth.formulier("https://oauth2.googleapis.com/revoke", ["token": sleutel]) }
  }

  static func ontkoppelAlles() {
    for x in diensten { DienstStand.zet(x.rawValue, false) }
    guard let s = Sleutelhanger.lees(.google) else { return }
    Sleutelhanger.wis(.google)
    let sleutel = s.vernieuw.isEmpty ? s.toegang : s.vernieuw
    Task.detached { _ = try? await OAuth.formulier("https://oauth2.googleapis.com/revoke", ["token": sleutel]) }
  }

  /// `dwing`: ook vernieuwen als de sleutel nog geldig lijkt (Google gaf 401).
  static func toegang(dwing: Bool = false) async throws -> String {
    guard let s = Sleutelhanger.lees(.google) else { throw ConnectorFout.geenCode }
    if s.tot > Date(), !dwing { return s.toegang }
    let j = try await OAuth.formulier(token, ["client_id": clientID, "grant_type": "refresh_token", "refresh_token": s.vernieuw])
    // Ingetrokken of verlopen: de code, niet de beschrijving van Google, zodat Melo "verbind opnieuw" zegt.
    if (j["error"] as? String) == "invalid_grant" { throw ConnectorFout.dienst("invalid_grant") }
    let n = try OAuth.sleutels(uit: j, vorige: s)
    Sleutelhanger.bewaar(n, .google)
    return n.toegang
  }

  /// GET bij een Google-API. Een 401 met een sleutel die nog geldig leek: één keer vernieuwen en opnieuw.
  static func haal(_ url: String) async throws -> [String: Any] {
    do { return try await OAuth.haal(url, try await toegang()) as? [String: Any] ?? [:] }
    catch ConnectorFout.dienst("401") {
      return try await OAuth.haal(url, try await toegang(dwing: true)) as? [String: Any] ?? [:]
    }
  }

  // MARK: welke dienst je noemt

  static let naamAgenda = Herken.rx(#"\bgoogle[- ]?(agenda|calendar|kalender|cal)\b|\bg-?cal\b"#)
  static let naamDrive = Herken.rx(#"\b(google[- ]?(drive|drvie|driev|dirve|docs?|sheets?|spreadsheets?|slides)|g-?drive|(?:mijn|m'n|mn|my|meine?m?)\s+drive)\b"#)
  /// Iets veranderen in Google Agenda of Drive: deze connectors lezen alleen. Zo'n zin gaat de gewone weg.
  static let schrijft = Herken.rx(#"\b(zet|plan|inplannen|voeg\w*|toevoegen|maak\w*|add|put|book|boek|create|schedule|verzet|verplaats\w*|move|reschedule|annuleer|cancel|delete|verwijder\w*|wis|trag\w*|eintragen|lösch\w*|verschieb\w*|erstell\w*|deel|share|teile?n?|upload\w*|schrijf|write|schreib\w*|hernoem|rename|bewerk|edit)\b"#)
  /// Een vraag OVER de dienst ("wat is Google Drive?", "is Google Agenda veilig?", "hoe deel ik mijn agenda?"): geen leesvraag.
  static let overDeDienst = Herken.rx(#"^\s*(wat|what|was)\s+(is|are|ist|sind|betekent|means|bedeutet)\s+(een |de |het |a |an |the |ein |eine |der |die |das )?google\b|\b(hoe|how|wie)\s+(werkt|works?|do|does|can|could|should|kan|kun|moet|deel|share|maak|make|funktioniert|kann|teile)\b|\bhow to\b|\b(veilig\w*|safe|safety|secure|sicher\w*|kost\w*|costs?|price|prijs|preis|vol|full|voll|opslag ?(ruimte)?|storage|speicher\w*|gehackt|hacked|wachtwoord|password|passwort|inloggen|log ?in|login|account|konto|abonnement|subscription|abo|opzeggen|cancel\w*|kündig\w*|alternatie\w*|versus|vs\.?|verschil|difference|unterschied|werkt niet|doesn'?t work|not working|funktioniert nicht)\b"#)
  static func noemtAgenda(_ t: String) -> Bool { Herken.treft(naamAgenda, t) }
  static func noemtDrive(_ t: String) -> Bool { Herken.treft(naamDrive, t) }

  static func geenRecht(_ d: ConnectorDienst) -> String {
    L("Melo kreeg van Google geen toegang tot \(d.naam). Verbind \(d.naam) opnieuw bij Koppelingen en laat het vinkje op het scherm van Google staan.",
      "Google didn't give Melo access to \(d.naam). Connect \(d.naam) again in Connections and leave the box ticked on Google's screen.",
      "Google hat Melo keinen Zugriff auf \(d.naam) gegeben. Verbinde \(d.naam) unter Verbindungen neu und lass das Häkchen auf dem Google-Bildschirm stehen.")
  }
}

// MARK: - Google Agenda

enum GoogleAgenda {
  static let api = "https://www.googleapis.com/calendar/v3/calendars/primary/events"

  enum Vraag: Equatable {
    case lijst(DateInterval)
    case vrij(DateInterval, minuten: Int)
    case wanneer(String)
  }

  private static let wanneerRx = Herken.rx(#"^\s*(?:(?:weet je|kun je zien|zoek op|kijk)\s+)?(?:wanneer|when|wann)\s+(?:is|was|zijn|heb ik|staat|moet ik naar|ga ik naar|is my|is the|was my|do i have|have i got|am i seeing|ist|habe ich|hab ich|steht|sind)\s+(.+?)\s*\??\s*$"#)
  private static let vulsel = Herken.rx(#"\b(?:in|op|on|im|aus|uit|from|van)\s+(?:mijn|m'n|mn|my|meinem|meiner|de|the)?\s*google[- ]?(?:agenda|calendar|kalender|cal)\b|\bgoogle[- ]?(?:agenda|calendar|kalender|cal)\b|^\s*(?:mijn|m'n|mn|de|het|een|my|the|a|an|mein\w*|der|die|das|ein\w*)\s+|\b(?:weer|again|wieder|volgende keer|next time|nächstes mal|eigenlijk|actually|eigentlich)\b"#)
  private static let weekRx = Herken.rx(#"\b(deze week|komende week|this week|diese woche|de week|the week|die woche)\b"#)
  private static let volgendeWeekRx = Herken.rx(#"\b(volgende week|next week|nächste woche)\b"#)

  /// Wat de vraag wil weten, of nil. Alleen met "Google Agenda" erin (anders is het Apple Agenda).
  static func herken(_ t: String, nu: Date = Date()) -> Vraag? {
    guard Google.noemtAgenda(t), !Herken.treft(Google.schrijft, t), !Herken.treft(Google.overDeDienst, t) else { return nil }
    let zonderNaam = Herken.vervang(Google.naamAgenda, in: t, door: "agenda")
    if let v = AgendaActies.herkenVrij(zonderNaam, nu: nu) { return .vrij(v.dagen, minuten: v.minuten) }
    if let rest = Herken.groep(wanneerRx, t) {
      let term = Herken.vervang(vulsel, in: rest, door: " ").trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        .components(separatedBy: .whitespaces).filter { !$0.isEmpty }.joined(separator: " ")
      if !term.isEmpty, term.count <= 60, !["vrij", "free", "frei", "iets", "something", "etwas"].contains(term.lowercased()) { return .wanneer(term) }
    }
    return .lijst(tijdvak(t, nu: nu))
  }

  /// Een weekdag ("vrijdag", "on Friday"): de eerstvolgende, vandaag meegeteld (zoals melo-ios WerkAgenda.dag).
  static func weekdag(_ t: String, nu: Date) -> DateInterval? {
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

  /// Het tijdvak uit de zin: een dag, deze of volgende week, een periode (MailPeriode), anders vandaag.
  static func tijdvak(_ t: String, nu: Date) -> DateInterval {
    let k = Calendar.current, vandaag = k.startOfDay(for: nu)
    if Herken.treft(volgendeWeekRx, t) {
      let maandag = k.date(from: k.dateComponents([.yearForWeekOfYear, .weekOfYear], from: nu)).flatMap { k.date(byAdding: .day, value: 7, to: $0) } ?? vandaag
      return DateInterval(start: maandag, duration: 7 * 86400)
    }
    if Herken.treft(weekRx, t) { return DateInterval(start: vandaag, duration: 7 * 86400) }
    if let d = Herken.dag(t, nu: nu) ?? weekdag(t, nu: nu) { return d }
    if let p = MailPeriode.uit(t, nu: nu) { return p }
    return DateInterval(start: vandaag, duration: 86400)
  }

  static func pad(_ d: DateInterval, max: Int = 25) -> String {
    let f = ISO8601DateFormatter()
    return api + "?timeMin=\(Tekst.q(f.string(from: d.start)))&timeMax=\(Tekst.q(f.string(from: d.end)))"
      + "&singleEvents=true&orderBy=startTime&maxResults=\(max)&fields=\(Tekst.q("items(summary,start,end,location,status,htmlLink,transparency)"))"
  }

  static func zoekPad(_ woord: String, nu: Date) -> String {
    let f = ISO8601DateFormatter()
    return api + "?q=\(Tekst.q(woord))&timeMin=\(Tekst.q(f.string(from: nu)))&timeMax=\(Tekst.q(f.string(from: nu.addingTimeInterval(183 * 86400))))"
      + "&singleEvents=true&orderBy=startTime&maxResults=5&fields=\(Tekst.q("items(summary,start,end,location,status,htmlLink,transparency)"))"
  }

  struct Afspraak: Equatable { var titel: String; var begin: Date; var eind: Date; var plek: String; var heleDag: Bool; var link: String; var vrij: Bool }

  static func afspraken(uit j: [String: Any]) -> [Afspraak] {
    ((j["items"] as? [[String: Any]]) ?? []).compactMap { a in
      guard (a["status"] as? String) != "cancelled" else { return nil }
      let s = a["start"] as? [String: Any], e = a["end"] as? [String: Any]
      guard let b = moment(s), let eind = moment(e) else { return nil }
      let titel = (a["summary"] as? String).flatMap { $0.trimmingCharacters(in: .whitespaces).isEmpty ? nil : $0 } ?? L("(zonder titel)", "(no title)", "(ohne Titel)")
      return Afspraak(titel: titel, begin: b, eind: eind, plek: a["location"] as? String ?? "", heleDag: s?["date"] != nil,
                      link: googleLink(a["htmlLink"] as? String), vrij: (a["transparency"] as? String) == "transparent")
    }.sorted { $0.begin < $1.begin }
  }

  /// Alleen een https-link van Google zelf.
  static func googleLink(_ s: String?) -> String {
    guard let s, let u = URL(string: s), u.scheme == "https", let h = u.host?.lowercased(), h == "google.com" || h.hasSuffix(".google.com") else { return "" }
    return s
  }

  static func moment(_ x: [String: Any]?) -> Date? {
    if let t = x?["dateTime"] as? String { return Tekst.datum(t) }
    guard let d = x?["date"] as? String else { return nil }
    let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = .current
    return f.date(from: d)
  }

  static func regel(_ x: Afspraak) -> String {
    "• " + (x.heleDag ? Tekst.dag(x.begin) + L(" (hele dag)", " (all day)", " (ganztägig)") : Tekst.wanneer(x.begin) + "–" + x.eind.formatted(date: .omitted, time: .shortened))
      + ": " + x.titel + (x.plek.isEmpty ? "" : " · " + x.plek) + (x.link.isEmpty ? "" : " · " + x.link)
  }

  static var waar: String { "Google Agenda (\(Google.adres))" }

  static func achtergrond(_ a: [Afspraak], periode p: DateInterval) -> String {
    let wanneer = p.duration <= 86400 ? Tekst.dag(p.start) : Tekst.dag(p.start) + "–" + Tekst.dag(p.end.addingTimeInterval(-1))
    return Tekst.achtergrond(wat: L("afspraken (\(wanneer))", "events (\(wanneer))", "Termine (\(wanneer))"), waar: waar, regels: a.map(regel))
  }

  static func vrijAchtergrond(_ a: [Afspraak], in dagen: DateInterval, minuten: Int, nu: Date) -> String {
    // Hele dagen en afspraken die als "beschikbaar" staan houden je niet bezet.
    let bezet = a.filter { !$0.heleDag && !$0.vrij }.map { DateInterval(start: $0.begin, end: max($0.begin, $0.eind)) }
    let v = AgendaActies.vrij(bezet, in: dagen, minuten: minuten, nu: nu)
    let regels = v.map { "• " + Tekst.wanneer($0.start) + "–" + $0.end.formatted(date: .omitted, time: .shortened) }
    return Tekst.achtergrond(wat: L("vrije stukken van \(minuten) minuten tussen 9 en 17 uur", "free \(minuten)-minute slots between 9 and 5", "freie Zeitfenster von \(minuten) Minuten zwischen 9 und 17 Uhr"), waar: waar, regels: regels)
  }

  static func wanneerAchtergrond(_ a: [Afspraak], woord: String) -> String {
    Tekst.achtergrond(wat: L("afspraken met \"\(woord)\" (komend half jaar, eerstvolgende bovenaan)", "events matching \"\(woord)\" (next six months, soonest first)", "Termine mit \"\(woord)\" (nächstes halbes Jahr, nächster zuerst)"),
                      waar: waar, regels: a.prefix(3).map(regel))
  }

  /// De achtergrond bij een vraag (de verzoeken gaan via Google.haal).
  static func aanwijzing(_ v: Vraag, nu: Date) async throws -> String {
    switch v {
    case .lijst(let p): return achtergrond(afspraken(uit: try await Google.haal(pad(p))), periode: p)
    case .vrij(let d, let m): return vrijAchtergrond(afspraken(uit: try await Google.haal(pad(d, max: 100))), in: d, minuten: m, nu: nu)
    case .wanneer(let w): return wanneerAchtergrond(afspraken(uit: try await Google.haal(zoekPad(w, nu: nu))), woord: w)
    }
  }
}

// MARK: - Google Drive

enum GoogleDrive {
  static let api = "https://www.googleapis.com/drive/v3/files"
  static let velden = "files(id,name,mimeType,modifiedTime,webViewLink)"
  private static let geenMap = "trashed = false and mimeType != 'application/vnd.google-apps.folder'"

  enum Vraag: Equatable { case zoek(String), recent }

  private static let recentRx = Herken.rx(#"\b(recent\w*|laatst\w*|nieuwst\w*|latest|last|newest|zuletzt|neueste\w*|letzte\w*|onlangs|kürzlich)\b|^\s*(wat staat er (allemaal )?(in|op)|wat zit er in|what'?s (in|on)|show( me)?|list|was ist (in|auf))\s+(mijn |m'n |mn |my |meinem |meiner )?(google[- ]?drive|drive)\s*\??\s*$"#)
  private static let stop: Set<String> = Set("""
  zoek vind waar is staat zijn heb ik open mijn me mij het de een van in op voor met naar dat die dit er nog even graag alsjeblieft welke wat alle please find search look for where s is my the a an of in on for from with to that this do i have can you could which what all \
  such finde wo ist sind habe ich mein meine meinem der die das ein eine von im auf für mit nach bitte welche was alle ergens opgeslagen saved stored gespeichert kun kan je \
  bestand bestanden document documenten doc docs file files datei dateien dokument dokumente documents map folder ordner google drive gdrive sheet sheets slides spreadsheet spreadsheets staan zit
  """.split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init))

  static func herken(_ t: String) -> Vraag? {
    guard Google.noemtDrive(t), !Herken.treft(Google.schrijft, t), !Herken.treft(Google.overDeDienst, t) else { return nil }
    if Herken.treft(recentRx, t) { return .recent }
    let woorden = t.lowercased().components(separatedBy: CharacterSet.letters.union(.decimalDigits).union(CharacterSet(charactersIn: "-")).inverted)
      .filter { $0.count > 1 && !stop.contains($0) && !Herken.tijdwoord($0) }
    return woorden.isEmpty ? .recent : .zoek(woorden.prefix(3).joined(separator: " "))
  }

  static func zoekPad(_ woord: String) -> String {
    let w = woord.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "'", with: "\\'")
    return api + "?pageSize=6&orderBy=\(Tekst.q("modifiedTime desc"))&q=\(Tekst.q("name contains '\(w)' and \(geenMap)"))&fields=\(Tekst.q(velden))"
  }
  static var recentPad: String {
    api + "?pageSize=6&orderBy=\(Tekst.q("modifiedTime desc"))&q=\(Tekst.q(geenMap))&fields=\(Tekst.q(velden))"
  }

  static func bestanden(uit j: [String: Any]) -> [ConnectorBestanden.Bestand] {
    ((j["files"] as? [[String: Any]]) ?? []).prefix(6).map { b in
      ConnectorBestanden.Bestand(naam: b["name"] as? String ?? "?", map: "", gewijzigd: Tekst.datum(b["modifiedTime"] as? String),
                                 link: GoogleAgenda.googleLink(b["webViewLink"] as? String))
    }
  }

  static func aanwijzing(_ v: Vraag, vraag: String, nu: Date) async throws -> String {
    switch v {
    case .zoek(let w): return ConnectorBestanden.achtergrond(ConnectorBestanden.inTijdvak(bestanden(uit: try await Google.haal(zoekPad(w))), vraag, nu: nu), woord: w, waar: "Google Drive (\(Google.adres))")
    case .recent: return ConnectorBestanden.achtergrond(bestanden(uit: try await Google.haal(recentPad)), woord: "", waar: "Google Drive (\(Google.adres))")
    }
  }
}

extension Herken {
  static func vervang(_ r: NSRegularExpression, in t: String, door: String) -> String {
    r.stringByReplacingMatches(in: t, range: NSRange(t.startIndex..., in: t), withTemplate: NSRegularExpression.escapedTemplate(for: door))
  }
}

extension ConnectorDienst {
  var google: Bool { [.googleAgenda, .googleDrive].contains(self) }
}
