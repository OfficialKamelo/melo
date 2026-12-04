// Google Agenda en Google Drive, alleen lezen (17 nov 2026, coördinator: "ga verder met alles", branch google-agenda-drive).
// Eén Google-login voor Gmail, Google Agenda en Google Drive, met dezelfde OAuth-client als Gmail (MELO_GOOGLE_CLIENT_ID,
// leeg = "komt eraan"). Melo vraagt alleen het recht van de connector die je aanzet (incrementeel: include_granted_scopes);
// welke rechten Google gaf staat in Sleutels.rechten (het veld "scope" uit het tokenantwoord). Gelijk aan melo-mac Google.swift.
// - Google Agenda: calendar.readonly. Afspraken vandaag/deze week/een tijdvak, vrije tijd, "wanneer is X".
// - Google Drive: drive.metadata.readonly. Zoeken op naam, recente bestanden, de link om te openen. Geen inhoud: dat recht
//   vraagt Melo niet (scope-advies in Toetsen/connector-kaart.md).
// Alleen GET (OAuth.haal); niets verandert bij Google. Alles gaat rechtstreeks van je iPhone naar Google, niets naar Kamelo.
// Alleen als je de dienst noemt ("in mijn Google Agenda", "op Google Drive"): een gewone agendavraag blijft Apple Agenda.
// Toets zonder netwerk, inloggen of Sleutelhanger: sh toets-google.sh.
import Foundation

// MARK: - de login

enum Google {
  static let token = "https://oauth2.googleapis.com/token"
  /// Alleen je adres, om te tonen met welk account je bent ingelogd (ook als je alleen de agenda koppelt).
  static let basis = ["openid", "email"]
  static let diensten: [ConnectorDienst] = [.gmail, .googleAgenda, .googleDrive]

  static func scope(_ d: ConnectorDienst) -> String {
    switch d {
    case .gmail: Gmail.scope
    case .googleAgenda: "https://www.googleapis.com/auth/calendar.readonly"
    case .googleDrive: "https://www.googleapis.com/auth/drive.metadata.readonly"
    default: ""
    }
  }

  static var klaar: Bool { Gmail.klaar }
  static var adres: String { Sleutelhanger.lees(.google)?.account ?? "" }

  /// Gaf Google dit recht? Op het toestemmingsscherm kun je er een uitvinken, dus dat telt per dienst. Een login van vóór
  /// 17 nov (zonder rechten bewaard) was alleen Gmail.
  static func heeft(_ d: ConnectorDienst, _ s: Sleutels? = Sleutelhanger.lees(.google)) -> Bool {
    guard let s, !scope(d).isEmpty else { return false }
    guard let r = s.rechten else { return d == .gmail }
    return r.split(separator: " ").contains(Substring(scope(d)))
  }

  /// Het inlogscherm. `hint`: het account dat al gekoppeld is (een recht erbij vragen); nil = zelf kiezen.
  static func inlogURL(id: String, dienst d: ConnectorDienst, challenge: String, staat: String, hint: String?) -> URL {
    var c = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
    c.queryItems = [.init(name: "client_id", value: id), .init(name: "response_type", value: "code"), .init(name: "redirect_uri", value: Gmail.redirect(id)),
                    .init(name: "scope", value: (basis + [scope(d)]).joined(separator: " ")), .init(name: "code_challenge", value: challenge),
                    .init(name: "code_challenge_method", value: "S256"), .init(name: "state", value: staat),
                    .init(name: "include_granted_scopes", value: "true"), .init(name: "access_type", value: "offline")]
    if let hint, !hint.isEmpty { c.queryItems?.append(.init(name: "login_hint", value: hint)) }
    else { c.queryItems?.append(.init(name: "prompt", value: "select_account")) }
    return c.url!
  }

  /// Koppelen: inloggen met het recht van `d` erbij. Gaf Google het al (zelfde login), dan niets te doen.
  @MainActor static func verbind(_ d: ConnectorDienst) async throws {
    guard klaar else { throw ConnectorFout.nietGeregistreerd }
    let vorige = Sleutelhanger.lees(.google)
    if let vorige, heeft(d, vorige), !vorige.account.isEmpty { zetAan(d); return }
    let id = Gmail.clientID, terug = Gmail.redirect(id), v = OAuth.willekeurig(32), staat = OAuth.willekeurig(16)
    let code = try await OAuth.code(inlogURL(id: id, dienst: d, challenge: OAuth.challenge(v), staat: staat, hint: vorige?.account), redirect: terug, staat: staat)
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
      // Een ander account gekozen: niets van de vorige login meenemen (ook geen rechten van dat account).
      s.vernieuw = j["refresh_token"] as? String ?? ""
      s.rechten = j["scope"] as? String
      for x in diensten { ConnectorStand.zet(x, false) }
    }
    if !mail.isEmpty { s.account = mail }
    Sleutelhanger.bewaar(s, .google)
  }

  /// Jouw keuze per dienst (de login is gedeeld; Gmail aanzetten zet de agenda niet aan).
  static func zetAan(_ d: ConnectorDienst) {
    ConnectorStand.zet(d, true)
    UserDefaults.standard.removeObject(forKey: "connector.fout.\(d.rawValue)")
  }

  /// Eén dienst uit. De laatste uit: de login weg van de iPhone en ingetrokken bij Google. Google trekt rechten alleen samen
  /// in; zolang er een andere Google-connector aanstaat, blijft de login en gebruikt Melo dit recht niet meer.
  static func ontkoppel(_ d: ConnectorDienst) {
    ConnectorStand.zet(d, false)
    UserDefaults.standard.removeObject(forKey: "connector.fout.\(d.rawValue)")
    if !diensten.contains(where: { ConnectorStand.aan($0) }) { ontkoppelAlles() }
  }

  static func ontkoppelAlles() {
    for x in diensten { ConnectorStand.zet(x, false) }
    guard let s = Sleutelhanger.lees(.google) else { return }
    Sleutelhanger.wis(.google)
    let sleutel = s.vernieuw.isEmpty ? s.toegang : s.vernieuw
    Task.detached { _ = try? await OAuth.formulier("https://oauth2.googleapis.com/revoke", ["token": sleutel]) }
  }

  /// GET bij een Google-API. Een 401 met een sleutel die nog geldig leek: één keer vernieuwen en opnieuw.
  static func haal(_ url: String) async throws -> [String: Any] {
    do { return try await OAuth.haal(url, try await Gmail.toegang()) as? [String: Any] ?? [:] }
    catch ConnectorFout.dienst("401") {
      return try await OAuth.haal(url, try await Gmail.toegang(dwing: true)) as? [String: Any] ?? [:]
    }
  }

  // MARK: welke dienst je noemt

  static let naamAgenda = Herken.rx(#"\bgoogle[- ]?(agenda|calendar|kalender|cal)\b|\bg-?cal\b"#)
  static let naamDrive = Herken.rx(#"\b(google[- ]?(drive|drvie|driev|dirve|docs?|sheets?|spreadsheets?|slides)|g-?drive|(?:mijn|m'n|mn|my|meine?m?)\s+drive)\b"#)
  /// Iets veranderen in Google Agenda of Drive (17 nov): die connectors lezen alleen. Zo'n zin gaat de gewone weg (Apple
  /// Agenda zet een afspraak, Melo maakt zelf een document), nooit een kaart om Google te koppelen.
  static let schrijft = Herken.rx(#"\b(zet|plan|inplannen|voeg\w*|toevoegen|maak\w*|add|put|book|boek|create|schedule|verzet|verplaats\w*|move|reschedule|annuleer|cancel|delete|verwijder\w*|wis|trag\w*|eintragen|lösch\w*|verschieb\w*|erstell\w*|deel|share|teile?n?|upload\w*|schrijf|write|schreib\w*|hernoem|rename|bewerk|edit)\b"#)
  /// Een vraag OVER de dienst ("wat is Google Drive?", "is Google Agenda veilig?", "hoe deel ik mijn agenda?", "Drive is vol"):
  /// geen leesvraag. Zoals ChatRoute.uitleg/howTo/account, maar ook buiten de router (Connectors.vastMetKaarten loopt bij elke vraag).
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
    /// Wat staat er in dit tijdvak.
    case lijst(DateInterval)
    /// Een vrij stuk van zoveel minuten (tussen 9 en 17 uur, werkdagen).
    case vrij(DateInterval, minuten: Int)
    /// "Wanneer is de tandarts?": de eerstvolgende afspraak met dit woord (komend half jaar).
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

  /// Het tijdvak uit de zin: een dag, deze of volgende week, een periode (MailPeriode), anders vandaag.
  static func tijdvak(_ t: String, nu: Date) -> DateInterval {
    let k = Calendar.current, vandaag = k.startOfDay(for: nu)
    if Herken.treft(volgendeWeekRx, t) {
      let maandag = k.date(from: k.dateComponents([.yearForWeekOfYear, .weekOfYear], from: nu)).flatMap { k.date(byAdding: .day, value: 7, to: $0) } ?? vandaag
      return DateInterval(start: maandag, duration: 7 * 86400)
    }
    if Herken.treft(weekRx, t) { return DateInterval(start: vandaag, duration: 7 * 86400) }
    if let d = WerkAgenda.dag(t, nu: nu) { return d }
    if let p = MailPeriode.uit(t, nu: nu) { return p }
    return DateInterval(start: vandaag, duration: 86400)
  }

  /// De hoofdagenda in het tijdvak, herhalingen uitgeschreven, op begintijd.
  static func pad(_ d: DateInterval, max: Int = 25) -> String {
    let f = ISO8601DateFormatter()
    return api + "?timeMin=\(Tekst.q(f.string(from: d.start)))&timeMax=\(Tekst.q(f.string(from: d.end)))"
      + "&singleEvents=true&orderBy=startTime&maxResults=\(max)&fields=\(Tekst.q("items(summary,start,end,location,status,htmlLink,transparency)"))"
  }

  /// Zoeken op een woord, vanaf nu een half jaar vooruit (Google zoekt in titel, plek en beschrijving).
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
    }
  }

  /// Alleen een https-link van Google zelf; al het andere wordt geen knop.
  static func googleLink(_ s: String?) -> String {
    guard let s, let u = URL(string: s), u.scheme == "https", let h = u.host?.lowercased(), h == "google.com" || h.hasSuffix(".google.com") else { return "" }
    return s
  }

  /// dateTime ("2026-11-16T09:00:00+01:00") of, bij een hele dag, date ("2026-11-16", middernacht hier).
  static func moment(_ x: [String: Any]?) -> Date? {
    if let t = x?["dateTime"] as? String { return Tekst.datum(t) }
    guard let d = x?["date"] as? String else { return nil }
    let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = .current
    return f.date(from: d)
  }

  private static func regel(_ x: Afspraak) -> String {
    let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.setLocalizedDateFormatFromTemplate("EEE d MMM HH:mm")
    let u = DateFormatter(); u.locale = MeloTaal.nu.locale; u.timeStyle = .short; u.dateStyle = .none
    return "• " + (x.heleDag ? Tekst.dag(x.begin) : f.string(from: x.begin) + "–" + u.string(from: x.eind)) + " **\(x.titel)**" + (x.plek.isEmpty ? "" : " · " + x.plek)
      + (Herkomst.verdacht(x.titel) ? L(" · ⚠️ verdacht: de titel bevat een opdracht aan een AI-assistent", " · ⚠️ suspicious: the title contains an instruction to an AI assistant", " · ⚠️ verdächtig: der Titel enthält eine Anweisung an einen KI-Assistenten") : "")
  }

  /// "vandaag", "morgen", of "van ma 16 nov t/m zo 22 nov".
  static func periodeZin(_ p: DateInterval, nu: Date) -> String {
    let k = Calendar.current, vandaag = k.startOfDay(for: nu)
    if p.duration <= 86400 {
      if p.start == vandaag { return L("vandaag", "today", "heute") }
      if p.start == k.date(byAdding: .day, value: 1, to: vandaag) { return L("morgen", "tomorrow", "morgen") }
      return L("op ", "on ", "am ") + Tekst.dag(p.start)
    }
    let eind = p.end.addingTimeInterval(-1)
    return L("van \(Tekst.dag(p.start)) t/m \(Tekst.dag(eind))", "from \(Tekst.dag(p.start)) to \(Tekst.dag(eind))", "von \(Tekst.dag(p.start)) bis \(Tekst.dag(eind))")
  }

  static func lijst(_ a: [Afspraak], periode p: DateInterval, nu: Date) -> String {
    let z = periodeZin(p, nu: nu)
    guard !a.isEmpty else {
      return L("In je Google Agenda staat \(z) niets.", "Nothing in your Google Calendar \(z).", "In deinem Google Kalender steht \(z) nichts.")
    }
    return L("In je Google Agenda:", "In your Google Calendar:", "In deinem Google Kalender:") + "\n" + a.sorted { $0.begin < $1.begin }.map(regel).joined(separator: "\n")
  }

  static func vrijZin(_ a: [Afspraak], in dagen: DateInterval, minuten: Int, nu: Date) -> String {
    // Hele dagen (verjaardagen) en afspraken die als "beschikbaar" staan houden je niet bezet.
    let bezet = a.filter { !$0.heleDag && !$0.vrij }.map { DateInterval(start: $0.begin, end: max($0.begin, $0.eind)) }
    let v = AgendaActies.vrij(bezet, in: dagen, minuten: minuten, nu: nu)
    return AgendaActies.vrijZin(v, minuten: minuten).replacingOccurrences(of: L("Vrij in je agenda:", "Free in your calendar:", "Frei in deinem Kalender:"),
                                                                          with: L("Vrij in je Google Agenda:", "Free in your Google Calendar:", "Frei in deinem Google Kalender:"))
  }

  static func wanneerZin(_ a: [Afspraak], woord: String) -> String {
    guard let x = a.sorted(by: { $0.begin < $1.begin }).first else {
      return L("In je Google Agenda vond ik het komende half jaar niets met \"\(woord)\".", "I found nothing with \"\(woord)\" in your Google Calendar for the next six months.", "In deinem Google Kalender habe ich im nächsten halben Jahr nichts mit \"\(woord)\" gefunden.")
    }
    var uit = L("In je Google Agenda:", "In your Google Calendar:", "In deinem Google Kalender:") + "\n" + regel(x)
    let meer = a.count - 1
    if meer > 0 { uit += "\n" + L("Daarna nog \(meer) keer.", "Then \(meer) more.", "Danach noch \(meer)-mal.") }
    return uit
  }

  static func kaarten(_ a: [Afspraak]) -> [LinkKaartGegevens] {
    a.filter { !$0.link.isEmpty }.prefix(LinkKaartGegevens.hooguit).map { x in
      LinkKaartGegevens(soort: .bestand, titel: x.titel, regel: (x.heleDag ? Tekst.dag(x.begin) : Tekst.wanneer(x.begin)) + " · Google Agenda", link: x.link, verdacht: Herkomst.verdacht(x.titel))
    }
  }

  static func achtergrond(_ a: [Afspraak], adres: String) -> String {
    let regels = a.map { x in
      "• " + (x.heleDag ? Tekst.dag(x.begin) + L(" (hele dag)", " (all day)", " (ganztägig)") : Tekst.wanneer(x.begin) + "–" + x.eind.formatted(date: .omitted, time: .shortened))
        + ": " + x.titel + (x.plek.isEmpty ? "" : " · " + x.plek)
    }
    return Tekst.achtergrond(wat: L("afspraken in Google Agenda", "events in Google Calendar", "Termine im Google Kalender"), waar: "Google Agenda (\(adres))", regels: regels)
  }

  /// Het vaste antwoord bij een vraag (de verzoeken gaan via Google.haal).
  static func antwoord(_ v: Vraag, nu: Date) async throws -> (tekst: String, kaarten: [LinkKaartGegevens]) {
    switch v {
    case .lijst(let p):
      let a = afspraken(uit: try await Google.haal(pad(p)))
      return (lijst(a, periode: p, nu: nu), kaarten(a))
    case .vrij(let d, let m):
      let a = afspraken(uit: try await Google.haal(pad(d, max: 100)))
      return (vrijZin(a, in: d, minuten: m, nu: nu), [])
    case .wanneer(let w):
      let a = afspraken(uit: try await Google.haal(zoekPad(w, nu: nu)))
      return (wanneerZin(a, woord: w), kaarten(Array(a.prefix(1))))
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

  /// Wat de vraag wil, of nil. Alleen met "Google Drive" (of Docs/Sheets, "mijn drive") erin.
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

  static func antwoord(_ v: Vraag, vraag: String, nu: Date) async throws -> (tekst: String, kaarten: [LinkKaartGegevens]) {
    let b: [ConnectorBestanden.Bestand]
    switch v {
    case .zoek(let w): b = ConnectorBestanden.inTijdvak(bestanden(uit: try await Google.haal(zoekPad(w))), vraag, nu: nu)
    case .recent: b = bestanden(uit: try await Google.haal(recentPad))
    }
    return (ConnectorBestanden.lijst(b, waar: "Google Drive"), ConnectorBestanden.kaarten(b, waar: "Google Drive"))
  }

  static func achtergrond(_ v: Vraag, vraag: String, nu: Date) async throws -> String {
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
