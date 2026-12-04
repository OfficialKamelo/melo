// Mail lezen uit Gmail en iCloud Mail, naast Outlook (8 nov 2026, opdracht "Melo af", verbeterpunt 4; de maker hief de bouwstop
// voor dit werk op). Alleen lezen. Antwoorden blijft een concept dat jij in Mail verstuurt (Mailen.swift).
// - Gmail: de Gmail API met OAuth 2.0 en PKCE, in ASWebAuthenticationSession, scope gmail.readonly (de smalste die zoeken en
//   de tekst toestaat; gmail.metadata kent geen zoekvraag en geen tekst). Geen SDK en geen geheim: een iOS-client heeft geen
//   client secret. De client-ID komt uit de bouwinstelling MELO_GOOGLE_CLIENT_ID (Info.plist MeloGoogleClientID). Leeg = nog
//   niet geregistreerd: dan zegt Verbinden "Gmail komt eraan".
// - iCloud Mail: IMAP op imap.mail.me.com:993 met TLS (Network.framework, geen extra pakket), met een app-specifiek
//   wachtwoord in de Sleutelhanger. EXAMINE (alleen lezen) en BODY.PEEK (de mail blijft ongelezen).
// Mail is tekst van buiten: alles gaat door Tekst.achtergrond en Herkomst (als data tussen « », nooit als opdracht).
// Volgorde bij meer mailboxen: Outlook, Gmail, iCloud Mail; elk blok noemt zijn bron. Noem je er één ("in mijn Gmail"), dan
// alleen die. Stappen voor de maker (Google Cloud, verificatie): docs/melo-ios/MAIL-GMAIL-ICLOUD.md in kamelo-prive.
// Toets: sh toets-connectors.sh (parser en antwoorden nagebootst, zonder netwerk).
import Foundation
import Network

// MARK: - welke mailbox

enum MailBron: String, CaseIterable, Sendable {
  case outlook, gmail, icloud
  var dienst: ConnectorDienst { switch self { case .outlook: .outlook; case .gmail: .gmail; case .icloud: .icloud } }
  var naam: String { dienst.naam }
  var plek: Sleutelhanger.Plek { switch self { case .outlook: .microsoft; case .gmail: .google; case .icloud: .icloud } }
  var adres: String {
    switch self {
    case .icloud: ICloudMail.opslag.lees()?.account ?? ""
    case .gmail where GmailIMAP.verbonden: GmailIMAP.met { ICloudMail.opslag.lees() }?.account ?? ""
    default: Sleutelhanger.lees(plek)?.account ?? ""
    }
  }

  /// Noemt de vraag deze mailbox bij naam?
  func genoemd(in vraag: String) -> Bool {
    let p: String
    switch self {
    case .outlook: p = #"\b(outlook|hotmail|live\.com)\b"#
    case .gmail: p = #"\b(gmail|google ?mail|googlemail)\b"#
    case .icloud: p = #"\b(icloud|me\.com|mac\.com)\b"#
    }
    return vraag.range(of: p, options: [.regularExpression, .caseInsensitive]) != nil
  }

  /// De mailboxen die aanstaan, in vaste volgorde. Noemt de vraag er een of meer, dan alleen die.
  static func voor(_ vraag: String) -> [MailBron] {
    let aan = allCases.filter { $0.dienst.aan }
    let genoemd = aan.filter { $0.genoemd(in: vraag) }
    if !genoemd.isEmpty { return genoemd }
    // "In mijn Gmail" terwijl alleen Outlook aanstaat: niet stilletjes Outlook lezen.
    if allCases.contains(where: { $0.genoemd(in: vraag) }) { return [] }
    return aan
  }
  static var ergensAan: Bool { allCases.contains { $0.dienst.aan } }

  /// De mails bij een vraag. Met een tijdvak (MailPeriode.swift): alleen wat erin valt (ook als de dienst ruimer zoekt), zonder
  /// Verwijderde items; mail uit Ongewenst alleen met `metOngewenst` (gemarkeerd als ongewenst, voor het overzicht).
  func mails(voor v: Outlook.MailVraag, nu: Date = Date(), metOngewenst: Bool = false) async throws -> [Outlook.Mail] {
    let eigen = [adres].filter { !$0.isEmpty }
    var lijst: [Outlook.Mail]
    switch self {
    case .outlook:
      lijst = Outlook.mails(uit: try await Microsoft.haal(Outlook.pad(voor: v)), eigen: eigen)
      if v.periode != nil {
        let ongewenst = (try? await Microsoft.haal("/me/mailFolders/junkemail?$select=id"))?["id"] as? String
        let verwijderd = (try? await Microsoft.haal("/me/mailFolders/deleteditems?$select=id"))?["id"] as? String
        lijst = Outlook.mappen(lijst, ongewenst: ongewenst, verwijderd: verwijderd)
      }
    case .gmail: lijst = GmailIMAP.verbonden ? try await GmailIMAP.met { try await ICloudMail.mails(voor: v, nu: nu) }
                                              : try await Gmail.mails(q: Gmail.zoekvraag(v), aantal: v.aantal, eigen: eigen)
    case .icloud: lijst = try await ICloudMail.mails(voor: v, nu: nu)
    }
    if let p = v.periode { lijst = lijst.filter { p.contains($0.datum) } }
    if !metOngewenst { lijst.removeAll { $0.ongewenst } }
    return lijst
  }

  /// Per gesprek wanneer je er het laatst iets in stuurde, voor het overzicht van een tijdvak. Nil als de dienst het niet
  /// kan zeggen of het ophalen mislukt: dan telt ongelezen als niet beantwoord (Outlook.groepeer).
  func verstuurd(na kandidaten: [Outlook.Mail], sinds: Date) async -> [String: Date]? {
    guard !kandidaten.isEmpty else { return [:] }
    switch self {
    case .outlook:
      let a = ISO8601DateFormatter().string(from: sinds)
      guard let j = try? await Microsoft.haal("/me/mailFolders/sentitems/messages?$filter=\(Tekst.q("sentDateTime ge \(a)"))&$select=conversationId,sentDateTime&$top=100") else { return nil }
      return Outlook.verstuurd(uit: j)
    case .gmail:
      if GmailIMAP.verbonden { return nil }   // via IMAP zoals iCloud: opvolgen kijkt zelf in Verzonden
      var uit: [String: Date] = [:]
      for g in Set(kandidaten.map(\.gesprek)).sorted().prefix(15) where !g.isEmpty {
        guard let t = try? await Gmail.haal("/threads/\(Tekst.q(g))?format=minimal") else { return nil }
        if let d = Gmail.laatstVerstuurd(uit: t) { uit[g] = d }
      }
      return uit
    case .icloud: return nil
    }
  }

  /// Mail van de laatste drie weken waarop je in dat gesprek nog niets terugstuurde.
  /// `dagen`: hoe ver terug (triage 14, "waar moet ik nog op reageren" 21). Het tijdvak gaat vóór de volgorde en de grens.
  func opvolgen(nu: Date, dagen: Int = 21) async throws -> [Outlook.Mail] {
    let eigen = [adres].filter { !$0.isEmpty }
    switch self {
    case .outlook:
      let sinds = ISO8601DateFormatter().string(from: nu.addingTimeInterval(-Double(dagen) * 86400))
      let inbox = Outlook.mails(uit: try await Microsoft.haal("/me/mailFolders/inbox/messages?$filter=\(Tekst.q("receivedDateTime ge \(sinds)"))&$select=\(Outlook.selectie)&$top=40"), eigen: eigen)
      let weg = Outlook.verstuurd(uit: try await Microsoft.haal("/me/mailFolders/sentitems/messages?$select=conversationId,sentDateTime&$orderby=sentDateTime%20desc&$top=60"))
      return Outlook.opvolgen(inbox, verstuurd: weg, nu: nu, dagen: dagen)
    case .gmail: return GmailIMAP.verbonden ? try await GmailIMAP.met { try await ICloudMail.opvolgen(nu: nu, dagen: dagen) }
                                            : try await Gmail.opvolgen(eigen: eigen, nu: nu, dagen: dagen)
    case .icloud: return try await ICloudMail.opvolgen(nu: nu, dagen: dagen)
    }
  }

  /// Naar wie jij mailde sinds `sinds` (Verzonden items, 15 nov): hun mail is nooit "niet belangrijk" bij ordenen. Leeg als
  /// de dienst het niet snel kan zeggen (Gmail, iCloud Mail: daar telt alleen het gesprek).
  func geschrevenAan(sinds: Date) async -> Set<String> {
    guard self == .outlook else { return [] }
    let a = ISO8601DateFormatter().string(from: sinds)
    guard let j = try? await Microsoft.haal("/me/mailFolders/sentitems/messages?$filter=\(Tekst.q("sentDateTime ge \(a)"))&$select=toRecipients,ccRecipients&$top=100") else { return [] }
    return Outlook.ontvangers(uit: j)
  }

  /// Hoeveel mails er in Ongewenst staan (15 nov: "Hoeveel mails staan in spam?" telt, verplaatst niets). Nil als het niet lukt.
  func aantalOngewenst() async -> Int? {
    switch self {
    case .outlook: return (try? await Microsoft.haal("/me/mailFolders/junkemail?$select=totalItemCount"))?["totalItemCount"] as? Int
    case .gmail: return GmailIMAP.verbonden ? try? await GmailIMAP.met { try await ICloudMail.aantalOngewenst() } : (try? await Gmail.haal("/labels/SPAM"))?["messagesTotal"] as? Int
    case .icloud: return try? await ICloudMail.aantalOngewenst()
    }
  }

  /// De map met ongewenste mail (spam), hooguit tien.
  func ongewenst() async throws -> [Outlook.Mail] {
    let eigen = [adres].filter { !$0.isEmpty }
    switch self {
    case .outlook: return Outlook.mails(uit: try await Microsoft.haal("/me/mailFolders/junkemail/messages?$select=\(Outlook.selectie),internetMessageHeaders&$top=10"), eigen: eigen)
    case .gmail: return GmailIMAP.verbonden ? try await GmailIMAP.met { try await ICloudMail.ongewenst() } : try await Gmail.mails(q: "in:spam", aantal: 10, eigen: eigen, ookSpam: true)
    case .icloud: return try await ICloudMail.ongewenst()
    }
  }

  /// De hele tekst van één mail, zonder het geciteerde deel.
  func tekst(van m: Outlook.Mail) async throws -> String {
    guard !m.id.isEmpty else { return "" }
    switch self {
    case .outlook:
      let j = try await Microsoft.haal("/me/messages/\(OutlookPad.id(m.id))?$select=subject,from,receivedDateTime,uniqueBody", html: true)
      return MailRegels.zonderCitaat(Microsoft.inhoud(j["uniqueBody"]))
    case .gmail: return GmailIMAP.verbonden ? MailRegels.zonderCitaat(try await GmailIMAP.met { try await ICloudMail.tekst(uid: m.id) })
                                            : MailRegels.zonderCitaat(Gmail.tekst(uit: try await Gmail.haal("/messages/\(Tekst.q(m.id))?format=full")))
    case .icloud: return MailRegels.zonderCitaat(try await ICloudMail.tekst(uid: m.id))
    }
  }
}

extension MailBron {
  /// Zoeken met afzender of onderwerp (MailZoeken.swift, 18 nov): precies, en anders breder op woorden en betekenis.
  func zoek(voor v: Outlook.MailVraag, nu: Date = Date()) async throws -> MailZoeken.Uitslag {
    try await MailZoeken.zoek(v, nu: nu) { try await self.mails(voor: $0, nu: nu) }
  }
}

/// Kaarten van meer mailboxen om en om, zodat elke bron er een paar heeft (Outlook eerst).
func omEnOm<T>(_ lijsten: [[T]], hooguit: Int) -> [T] {
  var uit: [T] = [], i = 0
  while uit.count < hooguit, lijsten.contains(where: { $0.count > i }) {
    for l in lijsten where l.count > i && uit.count < hooguit { uit.append(l[i]) }
    i += 1
  }
  return uit
}

// MARK: - Gmail

enum Gmail {
  /// De iOS-client-ID van het Google Cloud-project van Kamelo, uit de bouwinstelling MELO_GOOGLE_CLIENT_ID. Een iOS-client-ID
  /// is geen geheim (er hoort geen client secret bij). Leeg tot de maker het project heeft aangemaakt.
#if TOETS
  /// Alleen in de swiftc-toetsen (geen Info.plist): een client-ID om "verbonden" na te bootsen.
  nonisolated(unsafe) static var toetsClientID: String? = nil
#endif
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
  /// Alleen lezen. Smaller kan niet: gmail.metadata staat geen zoekvraag (q) en geen tekst toe.
  static let scope = "https://www.googleapis.com/auth/gmail.readonly"
  static let api = "https://gmail.googleapis.com/gmail/v1/users/me"

  /// Eén Google-login voor Gmail, Google Agenda en Google Drive (17 nov, Gedeeld/Google.swift): alleen het recht van Gmail erbij.
  @MainActor static func verbind() async throws { try await Google.verbind(.gmail) }

  /// `dwing`: ook vernieuwen als de sleutel nog geldig lijkt (Google gaf 401).
  static func toegang(dwing: Bool = false) async throws -> String {
    guard let s = Sleutelhanger.lees(.google) else { throw ConnectorFout.geenCode }
    if s.tot > Date(), !dwing { return s.toegang }
    let j = try await OAuth.formulier("https://oauth2.googleapis.com/token", ["client_id": clientID, "grant_type": "refresh_token", "refresh_token": s.vernieuw])
    // Ingetrokken of verlopen (17 nov): de code, niet de beschrijving van Google, zodat Melo "verbind opnieuw" zegt en niet
    // "geen verbinding?" (OAuth.sleutels geeft error_description voorrang).
    if (j["error"] as? String) == "invalid_grant" { throw ConnectorFout.dienst("invalid_grant") }
    let n = try OAuth.sleutels(uit: j, vorige: s)
    Sleutelhanger.bewaar(n, .google)
    return n.toegang
  }

  /// Ontkoppelen: ook bij Google intrekken (review connectors 5 nov: "trekt hem niet in bij de dienst"). Lukt dat niet (geen
  /// netwerk), dan is de sleutel toch weg van het toestel.
  /// Alleen Gmail uit; de laatste Google-dienst uit trekt de login in (Google.ontkoppel).
  static func ontkoppel() { Google.ontkoppel(.gmail) }

  static func haal(_ pad: String) async throws -> [String: Any] {
    try await Koppeling.metVerseSleutel(.google, { try await toegang(dwing: $0) }) { t in try await OAuth.haal(api + pad, t) as? [String: Any] ?? [:] }
  }

  /// De zoekvraag van Gmail bij een mailvraag (zoals Outlook.pad).
  static func zoekvraag(_ v: Outlook.MailVraag) -> String {
    func q(_ s: String) -> String { "\"" + s.replacingOccurrences(of: "\"", with: "") + "\"" }
    // Een tijdvak: alle mappen behalve concepten, spam en prullenbak, tussen de twee datums (MailPeriode.gmail).
    // Afzender én onderwerp samen (18 nov: het onderwerp viel weg); elk woord los, niet als vaste zin ("mijn contract" vond niets).
    let zoek = (v.van.map { ["from:" + q($0)] } ?? []) + MailZoeken.termen(v.over).map(q)
    if let p = v.periode {
      var delen = zoek
      if v.ongelezen { delen.append("is:unread") }
      delen += (v.alleenInbox ? ["in:inbox"] : ["-in:drafts", "-in:spam", "-in:trash"]) + [MailPeriode.gmail(p)]
      return delen.joined(separator: " ")
    }
    if !zoek.isEmpty { return zoek.joined(separator: " ") + (v.alleenInbox ? " in:inbox" : v.over == nil && v.oud ? "" : " -in:drafts") }
    if v.ongelezen { return "in:inbox is:unread" }
    if v.oud { return "-in:drafts -in:spam -in:trash" }
    return "in:inbox"
  }

  /// Mails bij een zoekvraag: eerst de ID's, dan per mail de koppen en het stukje (tegelijk, in dezelfde volgorde).
  static func mails(q: String, aantal: Int, eigen: [String], ookSpam: Bool = false) async throws -> [Outlook.Mail] {
    let lijst = try await haal("/messages?maxResults=\(aantal)&q=\(Tekst.q(q))" + (ookSpam ? "&includeSpamTrash=true" : ""))
    let ids = self.ids(uit: lijst)
    let account = Sleutelhanger.lees(.google)?.account ?? ""
    return try await withThrowingTaskGroup(of: (Int, Outlook.Mail).self) { g in
      for (i, id) in ids.prefix(aantal).enumerated() {
        g.addTask { (i, mail(uit: try await haal("/messages/\(Tekst.q(id))?format=metadata&metadataHeaders=From&metadataHeaders=Subject&metadataHeaders=Date&metadataHeaders=List-Unsubscribe&metadataHeaders=List-Unsubscribe-Post&metadataHeaders=List-Id&metadataHeaders=Precedence&metadataHeaders=Auto-Submitted&metadataHeaders=Feedback-ID&metadataHeaders=Authentication-Results&metadataHeaders=Received-SPF"), eigen: eigen, account: account)) }
      }
      var uit: [(Int, Outlook.Mail)] = []
      for try await m in g { uit.append(m) }
      return uit.sorted { $0.0 < $1.0 }.map(\.1)
    }
  }

  /// Wacht nog op jouw antwoord: een vraag of belangrijke mail uit de inbox (drie weken) in een gesprek waarin jij daarna
  /// niets stuurde. Per kandidaat het gesprek ophalen (format=minimal: alleen labels en datums).
  static func opvolgen(eigen: [String], nu: Date = Date(), dagen: Int = 21) async throws -> [Outlook.Mail] {
    let inbox = try await mails(q: "in:inbox newer_than:\(dagen)d", aantal: 25, eigen: eigen)
    let kandidaten = inbox.filter { $0.label == .vraag || $0.label == .belangrijk }
    var verstuurd: [String: Date] = [:]
    for g in Set(kandidaten.map(\.gesprek)).prefix(10) where !g.isEmpty {
      verstuurd[g] = laatstVerstuurd(uit: try await haal("/threads/\(Tekst.q(g))?format=minimal"))
    }
    return Outlook.opvolgen(kandidaten, verstuurd: verstuurd.compactMapValues { $0 }, nu: nu, dagen: dagen)
  }

  // MARK: lezen (los te toetsen)

  static func ids(uit j: [String: Any]) -> [String] {
    ((j["messages"] as? [[String: Any]]) ?? []).compactMap { $0["id"] as? String }
  }

  /// Eén bericht (format=metadata of full) als mail.
  static func mail(uit m: [String: Any], eigen: [String] = [], account: String = "") -> Outlook.Mail {
    let koppen = ((m["payload"] as? [String: Any])?["headers"] as? [[String: Any]]) ?? []
    func kop(_ n: String) -> String? { koppen.first { ($0["name"] as? String)?.caseInsensitiveCompare(n) == .orderedSame }?["value"] as? String }
    let afzender = kop("From") ?? ""
    let labels = (m["labelIds"] as? [String]) ?? []
    let onderwerp = (kop("Subject")).flatMap { $0.isEmpty ? nil : $0 } ?? L("(geen onderwerp)", "(no subject)", "(kein Betreff)")
    let stukje = Tekst.kort(IMAP.entiteiten((m["snippet"] as? String) ?? ""), 180)
    let ster = labels.contains("STARRED")
    let ms = Double(m["internalDate"] as? String ?? "") ?? 0
    let id = (m["id"] as? String) ?? ""
    let link = id.isEmpty ? "" : "https://mail.google.com/mail/u/\(account.isEmpty ? "0" : account)/#all/\(id)"
    // Gmail zet zelf een tabblad: Reclame, Sociaal, Updates en Forums zijn geen persoonlijke mail (15 nov).
    let overig = ["CATEGORY_PROMOTIONS", "CATEGORY_SOCIAL", "CATEGORY_UPDATES", "CATEGORY_FORUMS"].contains(where: labels.contains)
    var kd: [String: String] = [:]
    for k in koppen { if let n = (k["name"] as? String)?.lowercased(), let w = k["value"] as? String { kd[n] = n.hasSuffix("authentication-results") ? (kd[n].map { $0 + "; " + w } ?? w) : w } }
    let automatisch = MailRegels.isBulk(afzender: afzender, onderwerp: onderwerp, stukje: stukje, koppen: kd, overig: overig)
    // IMPORTANT is de gok van Gmail: bij een verzendlijst telt alleen jouw ster.
    let belangrijk = ster || (!automatisch && labels.contains("IMPORTANT"))
    var label = MailRegels.label(afzender: afzender, onderwerp: onderwerp, stukje: stukje, belangrijk: belangrijk,
                                 overig: overig, koppen: kd, eigen: eigen)
    if [.gewoon, .nieuwsbrief].contains(label) && labels.contains("CATEGORY_PROMOTIONS") { label = .reclame }
    Keurder.afzender(afzender)
    return Outlook.Mail(van: MailRegels.naam(afzender).isEmpty ? "?" : MailRegels.naam(afzender), onderwerp: onderwerp,
                        datum: ms > 0 ? Date(timeIntervalSince1970: ms / 1000) : Date(), stukje: stukje, gelezen: !labels.contains("UNREAD"),
                        belangrijk: belangrijk, id: id, gesprek: (m["threadId"] as? String) ?? "", label: label, link: link,
                        adres: MailRegels.adres(afzender) ?? "", automatisch: automatisch)
  }

  /// Wanneer jij het laatst iets stuurde in dit gesprek (threads.get, format=minimal), of nil.
  static func laatstVerstuurd(uit t: [String: Any]) -> Date? {
    ((t["messages"] as? [[String: Any]]) ?? []).filter { (($0["labelIds"] as? [String]) ?? []).contains("SENT") }
      .compactMap { Double($0["internalDate"] as? String ?? "").map { Date(timeIntervalSince1970: $0 / 1000) } }.max()
  }

  /// De leesbare tekst van een bericht (format=full): eerst text/plain, anders text/html zonder opmaak.
  static func tekst(uit m: [String: Any]) -> String {
    var plat: String?, html: String?
    func loop(_ p: [String: Any]) {
      let type = (p["mimeType"] as? String ?? "").lowercased()
      if let d = (p["body"] as? [String: Any])?["data"] as? String, let bytes = Data(base64URL: d) {
        let t = String(decoding: bytes, as: UTF8.self)
        if type == "text/plain", plat == nil { plat = t } else if type == "text/html", html == nil { html = t }
      }
      for deel in (p["parts"] as? [[String: Any]]) ?? [] { loop(deel) }
    }
    if let p = m["payload"] as? [String: Any] { loop(p) }
    return (plat ?? html.map(IMAP.zonderHTML) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
  }
}

extension Data {
  /// base64url zoals Gmail het geeft (zonder = en met - en _).
  init?(base64URL s: String) {
    var b = s.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/").filter { !$0.isWhitespace }
    while b.count % 4 != 0 { b += "=" }
    self.init(base64Encoded: b)
  }
}

// MARK: - iCloud Mail (IMAP)

/// Gmail via IMAP met een app-wachtwoord (3 dec: "ik kan niet een heel map inschakelen wat duizenden euro's kost"). De
/// Gmail API vraagt gmail.readonly, een beperkt recht: Google blokkeert dat zonder jaarlijkse beveiligingskeuring (CASA). IMAP met
/// een app-wachtwoord (myaccount.google.com/apppasswords, verificatie in twee stappen aan) heeft dat niet nodig. Precies de
/// iCloud-route (ICloudMail), met imap.gmail.com en een eigen vakje in de Sleutelhanger. Alleen lezen (EXAMINE, BODY.PEEK).
enum GmailIMAP {
  static let bron = ICloudMail.Bron(host: "imap.gmail.com", plek: .gmailImap)
  static var verbonden: Bool { met { ICloudMail.opslag.lees() } != nil }
  /// Iets van ICloudMail tegen de Gmail-server.
  static func met<T>(_ werk: () throws -> T) rethrows -> T { try ICloudMail.$bron.withValue(bron, operation: werk) }
  static func met<T: Sendable>(_ werk: @Sendable () async throws -> T) async rethrows -> T { try await ICloudMail.$bron.withValue(bron, operation: werk) }
  /// Google toont het als "abcd efgh ijkl mnop": zonder spaties zestien kleine letters.
  static func schoon(_ w: String) -> String { w.filter { !$0.isWhitespace && $0 != "-" }.lowercased() }
  static func lijktAppWachtwoord(_ w: String) -> Bool { schoon(w).range(of: #"^[a-z]{16}$"#, options: .regularExpression) != nil }
  static func verbind(adres: String, wachtwoord: String) async throws {
    let ww = schoon(wachtwoord)
    try await met { try await ICloudMail.verbind(adres: adres, wachtwoord: ww) }
  }
  static func ontkoppel() { Sleutelhanger.wis(.gmailImap) }
}

enum ICloudMail {
  /// Welke IMAP-server en welk vakje in de Sleutelhanger (3 dec): iCloud Mail, of Gmail via IMAP (GmailIMAP). Alles hieronder
  /// leest het hieruit; standaard iCloud, dus zonder GmailIMAP verandert er niets.
  struct Bron: Sendable { let host: String; let plek: Sleutelhanger.Plek }
  static let icloud = Bron(host: "imap.mail.me.com", plek: .icloud)
  @TaskLocal static var bron: Bron = icloud
  static var host: String { bron.host }
  static let poort: UInt16 = 993
  /// Hoe lang één bezoek aan iCloud mag duren (verbinden, inloggen, zoeken, ophalen).
  nonisolated(unsafe) static var tijdslimiet: Double = 20
  /// Waar het wachtwoord staat: de Sleutelhanger. De toets zet hier een geheugen, zodat hij de Sleutelhanger van de Mac niet raakt.
  nonisolated(unsafe) static var opslag: (lees: @Sendable () -> Sleutels?, bewaar: @Sendable (Sleutels) -> Void) =
    ({ Sleutelhanger.lees(bron.plek) }, { Sleutelhanger.bewaar($0, bron.plek) })
  /// De lijn naar de server. Toetsen en de proef in de simulator zetten hier een nagebootste server (NepIMAP).
  nonisolated(unsafe) static var maakLijn: @Sendable () -> IMAPLijn = { NWLijn(host: bron.host, poort: poort) }

  /// Apple: de gebruikersnaam is meestal het deel vóór de @ (bij @icloud.com, @me.com, @mac.com); lukt dat niet, het hele adres.
  static func loginNamen(_ adres: String) -> [String] {
    let a = adres.trimmingCharacters(in: .whitespaces).lowercased()
    let delen = a.split(separator: "@")
    guard delen.count == 2 else { return [a] }
    return ["icloud.com", "me.com", "mac.com"].contains(String(delen[1])) ? [String(delen[0]), a] : [a]
  }

  /// Een app-specifiek wachtwoord van Apple: vier groepjes van vier kleine letters. Met of zonder streepjes.
  static func lijktAppWachtwoord(_ w: String) -> Bool {
    w.trimmingCharacters(in: .whitespaces).range(of: #"^[a-z]{4}-?[a-z]{4}-?[a-z]{4}-?[a-z]{4}$"#, options: .regularExpression) != nil
  }

  /// Inloggen en INBOX openen (alleen lezen), dan pas bewaren in de Sleutelhanger. Fout: niets bewaard.
  static func verbind(adres: String, wachtwoord: String) async throws {
    let adres = adres.trimmingCharacters(in: .whitespaces), ww = wachtwoord.trimmingCharacters(in: .whitespaces)
    guard adres.contains("@"), !ww.isEmpty else { throw ConnectorFout.dienst("AUTHENTICATIONFAILED") }
    var laatste: Error = ConnectorFout.dienst("AUTHENTICATIONFAILED")
    for naam in loginNamen(adres) {
      do {
        try await sessie(naam: naam, wachtwoord: ww) { s in _ = try await s.commando("EXAMINE INBOX") }
        opslag.bewaar(Sleutels(toegang: ww, vernieuw: naam, tot: .distantFuture, account: adres))
        return
      } catch ConnectorFout.dienst("AUTHENTICATIONFAILED") { laatste = ConnectorFout.dienst("AUTHENTICATIONFAILED") }
    }
    throw laatste
  }

  /// Eén bezoek: verbinden, inloggen, het werk, uitloggen. Met tijdslimiet. Het wachtwoord gaat alleen in LOGIN, nooit in een log.
  static func sessie<T: Sendable>(naam: String? = nil, wachtwoord: String? = nil, _ werk: @escaping @Sendable (IMAPSessie) async throws -> T) async throws -> T {
    let s: Sleutels? = naam == nil ? opslag.lees() : nil
    guard let login = naam ?? s.map({ $0.vernieuw.isEmpty ? $0.account : $0.vernieuw }), let ww = wachtwoord ?? s?.toegang else { throw ConnectorFout.geenCode }
    let lijn = maakLijn()
    do {
      let uit = try await IMAPSessie.metTijdslimiet(tijdslimiet, lijn: lijn) {
        let sessie = IMAPSessie(lijn)
        try await lijn.open()
        _ = try await sessie.antwoord()   // de begroeting van de server
        try await sessie.login(login, ww)
        let uit = try await werk(sessie)
        _ = try? await sessie.commando("LOGOUT")
        lijn.sluit()
        return uit
      }
      if naam == nil { Koppeling.inOrde(bron.plek) }
      return uit
    } catch ConnectorFout.dienst("AUTHENTICATIONFAILED") where naam == nil {
      // Het bewaarde app-specifieke wachtwoord werkt niet meer (ingetrokken, of je Apple-wachtwoord is veranderd).
      Koppeling.zetVerlopen(bron.plek)
      throw ConnectorFout.dienst("AUTHENTICATIONFAILED")
    }
  }

  static let koppen = "FROM SUBJECT DATE MESSAGE-ID CONTENT-TYPE CONTENT-TRANSFER-ENCODING LIST-UNSUBSCRIBE LIST-UNSUBSCRIBE-POST LIST-ID PRECEDENCE AUTO-SUBMITTED FEEDBACK-ID AUTHENTICATION-RESULTS RECEIVED-SPF"

  /// UID SEARCH bij een mailvraag (los te toetsen). Alleen ASCII in de zoekterm (anders zou een literal nodig zijn).
  static func zoekCriteria(_ v: Outlook.MailVraag, nu: Date) -> String {
    // Afzender én elk woord van het onderwerp (IMAP zoekt alle criteria samen, 18 nov).
    let zoek = (v.van.map { ["FROM " + IMAP.citaat(IMAP.ascii($0))] } ?? []) + MailZoeken.termen(v.over).map { "TEXT " + IMAP.citaat(IMAP.ascii($0)) }
    if let p = v.periode {
      var delen = zoek
      if v.ongelezen { delen.append("UNSEEN") }
      delen.append(MailPeriode.imap(p))
      return delen.joined(separator: " ")
    }
    if !zoek.isEmpty { return zoek.joined(separator: " ") }
    if v.ongelezen { return "UNSEEN" }
    if v.oud { return "ALL" }
    return "SINCE " + IMAP.datum(nu.addingTimeInterval(-60 * 86400))
  }

  static func mails(voor v: Outlook.MailVraag, nu: Date) async throws -> [Outlook.Mail] {
    let eigen = [opslag.lees()?.account ?? ""].filter { !$0.isEmpty }
    // Zoeken op afzender of onderwerp (18 nov): ook in Archief en je eigen mappen, niet alleen de Inbox. Nooit Ongewenst,
    // Prullenmand of Concepten. Een actie (alleenInbox) blijft in de Inbox: die verplaatst op UID in de Inbox.
    if (v.van != nil || v.over != nil) && !v.alleenInbox {
      return try await sessie { s in
        let mappen = IMAP.zoekMappen(try await s.commando("LIST \"\" \"*\""))
        var gevonden: [(map: String, b: IMAP.Bericht)] = []
        for map in mappen {
          _ = try await s.commando("EXAMINE " + (map.uppercased() == "INBOX" ? "INBOX" : IMAP.citaat(map)))
          let uids = Array(IMAP.zoekUitslag(try await s.commando("UID SEARCH " + zoekCriteria(v, nu: nu))).suffix(v.aantal))
          guard !uids.isEmpty else { continue }
          for b in IMAP.berichten(try await s.commando("UID FETCH \(uids.map(String.init).joined(separator: ",")) (UID FLAGS INTERNALDATE BODY.PEEK[HEADER.FIELDS (\(koppen))] BODY.PEEK[TEXT]<0.4000>)")) {
            gevonden.append((map, b))
          }
        }
        var gezien = Set<String>()
        let uniek = gevonden.sorted { ($0.b.datum ?? .distantPast, $0.b.uid) > ($1.b.datum ?? .distantPast, $1.b.uid) }
          .filter { let id = IMAP.berichtID($0.b.koppen["message-id"]); return id.isEmpty || gezien.insert(id).inserted }
        return uniek.prefix(v.aantal)
          .map { var m = mail(uit: $0.b, eigen: eigen); if $0.map.uppercased() != "INBOX" { m.map = $0.map; m.id = $0.map + "/" + m.id }; return m }
      }
    }
    return try await sessie { s in
      _ = try await s.commando("EXAMINE INBOX")
      var uids = IMAP.zoekUitslag(try await s.commando("UID SEARCH " + zoekCriteria(v, nu: nu)))
      // Niets in twee maanden: dan de nieuwste die er zijn.
      // Met een tijdvak niet: dan is "niets" het eerlijke antwoord.
      if uids.isEmpty && v.van == nil && v.over == nil && !v.ongelezen && v.periode == nil { uids = IMAP.zoekUitslag(try await s.commando("UID SEARCH ALL")) }
      let laatste = Array(uids.suffix(v.aantal))
      guard !laatste.isEmpty else { return [] }
      let b = IMAP.berichten(try await s.commando("UID FETCH \(laatste.map(String.init).joined(separator: ",")) (UID FLAGS INTERNALDATE BODY.PEEK[HEADER.FIELDS (\(koppen))] BODY.PEEK[TEXT]<0.4000>)"))
      // Nieuwste eerst: op ontvangstdatum, bij gelijke datum de hoogste UID (die kwam later binnen).
      return b.sorted { ($0.datum ?? .distantPast, $0.uid) > ($1.datum ?? .distantPast, $1.uid) }.map { mail(uit: $0, eigen: eigen) }
    }
  }

  /// Hoeveel berichten in de map \Junk staan (STATUS … (MESSAGES)).
  static func aantalOngewenst() async throws -> Int? {
    try await sessie { s in
      guard let map = IMAP.speciaal("\\Junk", in: try await s.commando("LIST \"\" \"*\"")) else { return 0 }
      return IMAP.berichtenAantal(try await s.commando("STATUS " + IMAP.citaat(map) + " (MESSAGES)"))
    }
  }

  static func ongewenst() async throws -> [Outlook.Mail] {
    try await sessie { s in
      guard let map = IMAP.speciaal("\\Junk", in: try await s.commando("LIST \"\" \"*\"")) else { return [] }
      _ = try await s.commando("EXAMINE " + IMAP.citaat(map))
      let uids = IMAP.zoekUitslag(try await s.commando("UID SEARCH ALL")).suffix(10)
      guard !uids.isEmpty else { return [] }
      return IMAP.berichten(try await s.commando("UID FETCH \(uids.map(String.init).joined(separator: ",")) (UID FLAGS INTERNALDATE BODY.PEEK[HEADER.FIELDS (\(koppen))] BODY.PEEK[TEXT]<0.2000>)"))
        .sorted { $0.uid > $1.uid }.map { mail(uit: $0) }
    }
  }

  /// Wacht nog op antwoord: Apple Mail zet \Answered als je antwoordt; daarnaast telt een mail in Verzonden die ernaar verwijst
  /// (In-Reply-To of References).
  static func opvolgen(nu: Date, dagen: Int = 21) async throws -> [Outlook.Mail] {
    let eigen = [opslag.lees()?.account ?? ""].filter { !$0.isEmpty }
    return try await sessie { s in
      let sinds = IMAP.datum(nu.addingTimeInterval(-Double(dagen) * 86400))
      let lijst = try await s.commando("LIST \"\" \"*\"")
      _ = try await s.commando("EXAMINE INBOX")
      let uids = IMAP.zoekUitslag(try await s.commando("UID SEARCH SINCE \(sinds)")).suffix(30)
      guard !uids.isEmpty else { return [] }
      let inbox = IMAP.berichten(try await s.commando("UID FETCH \(uids.map(String.init).joined(separator: ",")) (UID FLAGS INTERNALDATE BODY.PEEK[HEADER.FIELDS (\(koppen))] BODY.PEEK[TEXT]<0.2000>)"))
      var verstuurd: [String: Date] = [:]
      for b in inbox where b.vlaggen.contains("\\Answered") { verstuurd[IMAP.berichtID(b.koppen["message-id"])] = .distantFuture }
      if let map = IMAP.speciaal("\\Sent", in: lijst) {
        _ = try await s.commando("EXAMINE " + IMAP.citaat(map))
        let weg = IMAP.zoekUitslag(try await s.commando("UID SEARCH SINCE \(sinds)")).suffix(60)
        if !weg.isEmpty {
          for b in IMAP.berichten(try await s.commando("UID FETCH \(weg.map(String.init).joined(separator: ",")) (UID INTERNALDATE BODY.PEEK[HEADER.FIELDS (IN-REPLY-TO REFERENCES)])")) {
            for id in IMAP.verwijzingen(b.koppen) { verstuurd[id] = max(verstuurd[id] ?? .distantPast, b.datum ?? .distantPast) }
          }
        }
      }
      return Outlook.opvolgen(inbox.map { mail(uit: $0, eigen: eigen) }, verstuurd: verstuurd, nu: nu, dagen: dagen)
    }
  }

  static func tekst(uid: String) async throws -> String {
    // Een mail uit een andere map (zoeken, 18 nov) heeft als ID "map/uid"; een map kan zelf ook een / hebben.
    let map = uid.lastIndex(of: "/").map { String(uid[..<$0]) } ?? "INBOX"
    guard let n = Int(uid.lastIndex(of: "/").map { String(uid[uid.index(after: $0)...]) } ?? uid) else { return "" }
    return try await sessie { s in
      _ = try await s.commando("EXAMINE " + (map == "INBOX" ? "INBOX" : IMAP.citaat(map)))
      guard let b = IMAP.berichten(try await s.commando("UID FETCH \(n) (UID BODY.PEEK[HEADER.FIELDS (\(koppen))] BODY.PEEK[TEXT]<0.20000>)")).first else { return "" }
      return IMAP.leesbaar(koppen: b.koppen, tekst: b.tekst)
    }
  }

  /// Eén bericht uit IMAP als mail (los te toetsen). Geen weblink: iCloud heeft geen adres per mail, dus geen Open-knop.
  static func mail(uit b: IMAP.Bericht, eigen: [String] = []) -> Outlook.Mail {
    let afzender = IMAP.decodeer(b.koppen["from"] ?? "")
    let onderwerp = IMAP.decodeer(b.koppen["subject"] ?? "").trimmingCharacters(in: .whitespaces)
    let stukje = Tekst.kort(IMAP.leesbaar(koppen: b.koppen, tekst: b.tekst), 180)
    let belangrijk = b.vlaggen.contains("\\Flagged")
    let naam = MailRegels.naam(afzender)
    let onderwerpOfNiets = onderwerp.isEmpty ? L("(geen onderwerp)", "(no subject)", "(kein Betreff)") : onderwerp
    Keurder.afzender(afzender)
    return Outlook.Mail(van: naam.isEmpty ? "?" : naam, onderwerp: onderwerpOfNiets, datum: b.datum ?? IMAP.kopDatum(b.koppen["date"]) ?? Date(),
                        stukje: stukje, gelezen: b.vlaggen.contains("\\Seen"), belangrijk: belangrijk, id: String(b.uid),
                        gesprek: IMAP.berichtID(b.koppen["message-id"]),
                        label: MailRegels.label(afzender: afzender, onderwerp: onderwerpOfNiets, stukje: stukje, belangrijk: belangrijk,
                                                koppen: b.koppen, eigen: eigen, tekst: String(IMAP.leesbaar(koppen: b.koppen, tekst: b.tekst).prefix(4000))),
                        adres: MailRegels.adres(afzender) ?? "",
                        automatisch: MailRegels.isBulk(afzender: afzender, onderwerp: onderwerpOfNiets, stukje: stukje, koppen: b.koppen))
  }
}

// MARK: - IMAP: de lijn

/// De verbinding met een IMAP-server. Echt: NWLijn (TLS). In toetsen en de proef: een nagebootste server.
protocol IMAPLijn: AnyObject, Sendable {
  func open() async throws
  func schrijf(_ d: Data) async throws
  /// Wat er binnenkwam (minstens één byte).
  func lees() async throws -> Data
  func sluit()
}

private final class Eenmalig: @unchecked Sendable {
  private let slot = NSLock(); private var gedaan = false
  func eerste() -> Bool { slot.lock(); defer { slot.unlock() }; if gedaan { return false }; gedaan = true; return true }
}

/// IMAP over TLS met Network.framework (geen extra pakket). Poort 993: TLS vanaf het eerste byte.
final class NWLijn: IMAPLijn, @unchecked Sendable {
  private let c: NWConnection
  init(host: String, poort: UInt16) {
    c = NWConnection(host: NWEndpoint.Host(host), port: NWEndpoint.Port(rawValue: poort)!, using: .tls)
  }
  func open() async throws {
    let een = Eenmalig()
    try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
      c.stateUpdateHandler = { s in
        switch s {
        case .ready: if een.eerste() { cont.resume() }
        // Geen netwerk of de server weigert TLS: niet blijven wachten.
        case .failed(let e), .waiting(let e): if een.eerste() { cont.resume(throwing: e) }
        case .cancelled: if een.eerste() { cont.resume(throwing: ConnectorFout.dienst("timeout")) }
        default: break
        }
      }
      c.start(queue: .global(qos: .userInitiated))
    }
  }
  func schrijf(_ d: Data) async throws {
    try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
      c.send(content: d, completion: .contentProcessed { e in if let e { cont.resume(throwing: e) } else { cont.resume() } })
    }
  }
  func lees() async throws -> Data {
    try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Data, Error>) in
      c.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { d, _, klaar, e in
        if let e { cont.resume(throwing: e) }
        else if let d, !d.isEmpty { cont.resume(returning: d) }
        else if klaar { cont.resume(throwing: ConnectorFout.dienst("gesloten")) }
        else { cont.resume(returning: Data()) }
      }
    }
  }
  func sluit() { c.cancel() }
}

/// Commando's sturen en antwoorden lezen. Eén sessie tegelijk, achter elkaar gebruikt.
final class IMAPSessie: @unchecked Sendable {
  let lijn: IMAPLijn
  private var buffer = Data()
  private var nummer = 0
  init(_ lijn: IMAPLijn) { self.lijn = lijn }

  func antwoord() async throws -> IMAP.Antwoord {
    while true {
      if let (a, i) = try IMAP.volgende(buffer) { buffer = buffer.subdata(in: i..<buffer.count); return a }
      buffer.append(try await lijn.lees())
    }
  }

  /// Stuurt één commando en geeft de antwoorden zonder tag. NO of BAD: een fout met de code van de server.
  @discardableResult func commando(_ c: String) async throws -> [IMAP.Antwoord] {
    guard !c.contains("\r") && !c.contains("\n") else { throw ConnectorFout.dienst("IMAP") }
    // -droog: nooit een mail verplaatsen, kopiëren, markeren of wissen in iCloud Mail (zie OAuth.haal).
    if Droog.aan, c.range(of: #"^(UID )?(MOVE|COPY|STORE|EXPUNGE)\b|^APPEND\b"#, options: [.regularExpression, .caseInsensitive]) != nil {
      print("[Droog] IMAP niet verstuurd: \(c.split(separator: " ").prefix(2).joined(separator: " "))")
      throw ConnectorFout.dienst("droog")
    }
    nummer += 1
    let tag = "m\(nummer)"
    try await lijn.schrijf(Data("\(tag) \(c)\r\n".utf8))
    var uit: [IMAP.Antwoord] = []
    while true {
      let a = try await antwoord()
      let r = a.eersteRegel
      guard r.hasPrefix(tag + " ") else { uit.append(a); continue }
      let rest = String(r.dropFirst(tag.count + 1))
      if rest.uppercased().hasPrefix("OK") { return uit }
      throw ConnectorFout.dienst(IMAP.foutcode(rest))
    }
  }

  /// LOGIN; elke weigering is een verkeerde naam of wachtwoord.
  func login(_ naam: String, _ wachtwoord: String) async throws {
    do { try await commando("LOGIN \(IMAP.citaat(naam)) \(IMAP.citaat(wachtwoord))") }
    catch ConnectorFout.dienst(let code) where code != "timeout" && code != "gesloten" { throw ConnectorFout.dienst("AUTHENTICATIONFAILED") }
  }

  /// Het werk, of na `s` seconden de fout "timeout" (en de lijn dicht, zodat een wachtend lees-verzoek ook stopt).
  static func metTijdslimiet<T: Sendable>(_ s: Double, lijn: IMAPLijn, _ werk: @escaping @Sendable () async throws -> T) async throws -> T {
    try await withThrowingTaskGroup(of: T?.self) { g in
      g.addTask { try await werk() }
      g.addTask { try await Task.sleep(for: .seconds(s)); return nil }
      defer { g.cancelAll() }
      for try await uit in g {
        if let uit { return uit }
        lijn.sluit()
        throw ConnectorFout.dienst("timeout")
      }
      throw ConnectorFout.dienst("timeout")
    }
  }
}

// MARK: - IMAP: lezen (los te toetsen, zonder netwerk)

enum IMAP {
  enum Deel: Equatable, Sendable { case tekst(String), literal(Data) }
  struct Antwoord: Equatable, Sendable {
    var delen: [Deel]
    var eersteRegel: String { if case .tekst(let t)? = delen.first { return t }; return "" }
    var tekst: String { delen.compactMap { if case .tekst(let t) = $0 { t } else { nil } }.joined() }
  }
  struct Bericht: Equatable, Sendable {
    var uid = 0; var vlaggen: [String] = []; var datum: Date?
    var koppen: [String: String] = [:]; var tekst = Data()
  }

  /// Eén volledig antwoord van de server vanaf het begin van de buffer, met de plek waar het volgende begint; nil als het nog
  /// niet helemaal binnen is. Een regel die eindigt op {n} heeft n bytes letterlijke data erachter (RFC 9051, literal).
  static func volgende(_ b: Data) throws -> (Antwoord, Int)? {
    var i = 0, delen: [Deel] = []
    let bytes = [UInt8](b)
    while true {
      guard let eind = crlf(bytes, vanaf: i) else { return nil }
      let regel = String(decoding: bytes[i..<eind], as: UTF8.self)
      i = eind + 2
      if let m = regel.firstMatch(of: #/\{(\d{1,9})\+?\}$/#), let n = Int(m.1) {
        guard n <= 4_000_000 else { throw ConnectorFout.dienst("IMAP") }
        delen.append(.tekst(String(regel[..<m.range.lowerBound])))
        guard bytes.count >= i + n else { return nil }
        delen.append(.literal(Data(bytes[i..<(i + n)])))
        i += n
        continue
      }
      delen.append(.tekst(regel))
      return (Antwoord(delen: delen), i)
    }
  }
  private static func crlf(_ b: [UInt8], vanaf: Int) -> Int? {
    var i = vanaf
    while i + 1 < b.count { if b[i] == 13 && b[i + 1] == 10 { return i }; i += 1 }
    return nil
  }

  /// "NO [AUTHENTICATIONFAILED] Invalid credentials" → "AUTHENTICATIONFAILED"; zonder code: "IMAP".
  static func foutcode(_ rest: String) -> String {
    if let m = rest.firstMatch(of: #/\[([A-Z-]+)/#) { return String(m.1) }
    return "IMAP"
  }

  /// "* SEARCH 3 7 12" → [3, 7, 12].
  static func zoekUitslag(_ a: [Antwoord]) -> [Int] {
    a.flatMap { x -> [Int] in
      let t = x.eersteRegel
      guard t.uppercased().hasPrefix("* SEARCH") else { return [] }
      return t.dropFirst(8).split(separator: " ").compactMap { Int($0) }
    }.sorted()
  }

  /// "* STATUS "Junk" (MESSAGES 12)" → 12.
  static func berichtenAantal(_ a: [Antwoord]) -> Int? {
    for x in a where x.eersteRegel.uppercased().hasPrefix("* STATUS") {
      if let m = x.tekst.firstMatch(of: #/(?i)MESSAGES\s+(\d+)/#) { return Int(m.1) }
    }
    return nil
  }

  /// De naam van de map met deze speciale functie (RFC 6154: \Sent, \Junk) uit een LIST-antwoord.
  /// De mappen om in te zoeken (18 nov): Inbox eerst, dan de rest, zonder Ongewenst, Prullenmand, Concepten, Alle mail en
  /// mappen die je niet kunt openen. Hooguit 15, zodat een mailbox met honderden mappen niet blijft zoeken.
  static func zoekMappen(_ a: [Antwoord]) -> [String] {
    // Gmail (3 dec): labels zijn mappen, dus één mail staat in veel mappen. Is er een map \All ("Alle e-mail"), dan alleen die:
    // daar staat alles behalve Spam en Prullenbak, één keer. iCloud kent geen \All.
    if let alles = speciaal("\\All", in: a) { return [alles] }
    var uit: [String] = []
    for x in a {
      let t = x.eersteRegel
      guard t.uppercased().hasPrefix("* LIST"), let haak = t.range(of: ")") else { continue }
      let vlaggen = t[t.startIndex..<haak.lowerBound].lowercased()
      if ["\\junk", "\\trash", "\\drafts", "\\all", "\\noselect", "\\nonexistent", "\\important", "\\flagged"].contains(where: vlaggen.contains) { continue }
      let rest = t[haak.upperBound...].trimmingCharacters(in: .whitespaces)
      guard let m = rest.firstMatch(of: #/^(?:"[^"]*"|NIL)\s+(?:"((?:[^"\\]|\\.)*)"|(\S+))$/#) else { continue }
      let naam = m.1.map { String($0).replacingOccurrences(of: "\\\"", with: "\"").replacingOccurrences(of: "\\\\", with: "\\") } ?? m.2.map(String.init) ?? ""
      let l = naam.lowercased()
      // Zonder vlaggen herkend aan de naam (oudere servers).
      if naam.isEmpty || ["junk", "spam", "trash", "deleted messages", "prullenmand", "drafts", "concepten", "ongewenst"].contains(l) { continue }
      if l == "inbox" { uit.insert(naam, at: 0) } else { uit.append(naam) }
    }
    if !uit.contains(where: { $0.uppercased() == "INBOX" }) { uit.insert("INBOX", at: 0) }
    return Array(uit.prefix(15))
  }

  static func speciaal(_ soort: String, in a: [Antwoord]) -> String? {
    for x in a {
      let t = x.eersteRegel
      guard t.uppercased().hasPrefix("* LIST"), let haak = t.range(of: ")"),
            t[t.startIndex..<haak.lowerBound].range(of: soort, options: .caseInsensitive) != nil else { continue }
      let rest = t[haak.upperBound...].trimmingCharacters(in: .whitespaces)
      // Scheidingsteken ("/" of NIL), dan de naam: tussen aanhalingstekens of een los woord.
      guard let m = rest.firstMatch(of: #/^(?:"[^"]*"|NIL)\s+(?:"((?:[^"\\]|\\.)*)"|(\S+))$/#) else { continue }
      return m.1.map { String($0).replacingOccurrences(of: "\\\"", with: "\"").replacingOccurrences(of: "\\\\", with: "\\") } ?? m.2.map(String.init)
    }
    return nil
  }

  /// FETCH-antwoorden als berichten: UID, vlaggen, ontvangstdatum, de koppen en het begin van de tekst.
  static func berichten(_ a: [Antwoord]) -> [Bericht] {
    a.compactMap { x -> Bericht? in
      guard x.eersteRegel.range(of: #"^\* \d+ FETCH"#, options: [.regularExpression, .caseInsensitive]) != nil else { return nil }
      var b = Bericht(), vorige = ""
      let alles = x.tekst
      if let m = alles.firstMatch(of: #/(?i)\bUID (\d+)/#) { b.uid = Int(m.1) ?? 0 }
      if let m = alles.firstMatch(of: #/(?i)\bFLAGS \(([^)]*)\)/#) { b.vlaggen = m.1.split(separator: " ").map(String.init) }
      if let m = alles.firstMatch(of: #/(?i)\bINTERNALDATE "([^"]+)"/#) { b.datum = interneDatum(String(m.1)) }
      for d in x.delen {
        switch d {
        case .tekst(let t): vorige = t
        case .literal(let data):
          let label = vorige.uppercased()
          guard let r = label.range(of: "BODY[", options: .backwards) else { continue }
          if label[r.upperBound...].hasPrefix("HEADER") { b.koppen = koppen(data) } else { b.tekst = data }
        }
      }
      return b.uid > 0 ? b : nil
    }
  }

  /// Koppen van een mail: kleine letters, voortzettingsregels samengevoegd, de eerste telt.
  static func koppen(_ d: Data) -> [String: String] {
    let t = String(data: d, encoding: .utf8) ?? String(data: d, encoding: .isoLatin1) ?? ""
    var uit: [String: String] = [:], naam: String?, waarde = ""
    func klaar() { if let n = naam, uit[n] == nil { uit[n] = waarde.trimmingCharacters(in: .whitespaces) } }
    for r in t.components(separatedBy: "\n").map({ $0.hasSuffix("\r") ? String($0.dropLast()) : $0 }) {
      if r.first == " " || r.first == "\t" { waarde += " " + r.trimmingCharacters(in: .whitespaces); continue }
      klaar()
      guard let dp = r.firstIndex(of: ":") else { naam = nil; continue }
      naam = r[..<dp].lowercased().trimmingCharacters(in: .whitespaces)
      waarde = String(r[r.index(after: dp)...])
    }
    klaar()
    return uit
  }

  /// Een kop met =?UTF-8?B?…?= of =?ISO-8859-1?Q?…?= (RFC 2047) als gewone tekst.
  static func decodeer(_ s: String) -> String {
    let samen = s.replacingOccurrences(of: #"\?=\s+=\?"#, with: "?==?", options: .regularExpression)
    var uit = "", rest = Substring(samen)
    while let m = rest.firstMatch(of: #/=\?([^?]+)\?([BbQq])\?([^?]*)\?=/#) {
      uit += rest[..<m.range.lowerBound]
      let charset = String(m.1), soort = m.2.uppercased(), inhoud = String(m.3)
      let bytes: Data? = soort == "B" ? Data(base64Encoded: inhoud.padding(toLength: (inhoud.count + 3) / 4 * 4, withPad: "=", startingAt: 0))
                                      : qp(inhoud.replacingOccurrences(of: "_", with: " "))
      uit += bytes.flatMap { tekst($0, charset: charset) } ?? String(m.0)
      rest = rest[m.range.upperBound...]
    }
    return (uit + rest).trimmingCharacters(in: .whitespaces)
  }

  /// Quoted-printable naar bytes (=XX, en =<enter> als zachte afbreking).
  static func qp(_ s: String) -> Data {
    let b = [UInt8](s.replacingOccurrences(of: "=\r\n", with: "").replacingOccurrences(of: "=\n", with: "").utf8)
    var uit: [UInt8] = [], i = 0
    func hex(_ c: UInt8) -> UInt8? {
      switch c { case 48...57: c - 48; case 65...70: c - 55; case 97...102: c - 87; default: nil }
    }
    while i < b.count {
      if b[i] == 61, i + 2 < b.count, let h = hex(b[i + 1]), let l = hex(b[i + 2]) { uit.append(h << 4 | l); i += 3 }
      else { uit.append(b[i]); i += 1 }
    }
    return Data(uit)
  }

  static func tekst(_ d: Data, charset: String?) -> String? {
    if let c = charset?.trimmingCharacters(in: CharacterSet(charactersIn: "\" ")), !c.isEmpty {
      let cf = CFStringConvertIANACharSetNameToEncoding(c as CFString)
      if cf != kCFStringEncodingInvalidId, let t = String(data: d, encoding: String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(cf))) { return t }
    }
    return String(data: d, encoding: .utf8) ?? String(data: d, encoding: .isoLatin1)
  }

  /// Een parameter uit een kop: boundary uit Content-Type, charset.
  static func parameter(_ naam: String, _ kop: String) -> String? {
    guard let r = kop.range(of: #"(?i)\b"# + naam + #"\s*=\s*("[^"]*"|[^;\s]+)"#, options: .regularExpression) else { return nil }
    let v = kop[r].split(separator: "=", maxSplits: 1).last.map(String.init) ?? ""
    return v.trimmingCharacters(in: CharacterSet(charactersIn: "\" "))
  }

  /// De leesbare tekst uit het begin van een mail: bij multipart de eerste text/plain (anders text/html zonder opmaak),
  /// base64 of quoted-printable gedecodeerd. Het stuk kan halverwege afgekapt zijn (BODY.PEEK[TEXT]<0.4000>).
  static func leesbaar(koppen k: [String: String], tekst d: Data) -> String {
    let ruw = String(data: d, encoding: .isoLatin1) ?? ""
    return deel(type: k["content-type"] ?? "text/plain", codering: k["content-transfer-encoding"] ?? "", ruw: ruw)
      .replacingOccurrences(of: #"[ \t]+"#, with: " ", options: .regularExpression)
      .replacingOccurrences(of: #"\n\s*\n\s*(\n\s*)+"#, with: "\n\n", options: .regularExpression)
      .trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private static func deel(type: String, codering: String, ruw: String) -> String {
    let t = type.lowercased()
    if t.hasPrefix("multipart/"), let grens = parameter("boundary", type) {
      var plat: String?, html: String?
      for stuk in ruw.components(separatedBy: "--" + grens).dropFirst() where !stuk.hasPrefix("--") {
        let scheiding = stuk.range(of: "\r\n\r\n") ?? stuk.range(of: "\n\n")
        let kop = koppen(Data((scheiding.map { String(stuk[..<$0.lowerBound]) } ?? "").utf8))
        let lijf = scheiding.map { String(stuk[$0.upperBound...]) } ?? ""
        let soort = (kop["content-type"] ?? "text/plain").lowercased()
        if soort.hasPrefix("multipart/") || soort.hasPrefix("text/plain") && plat == nil || soort.hasPrefix("text/html") && html == nil {
          let x = deel(type: kop["content-type"] ?? "text/plain", codering: kop["content-transfer-encoding"] ?? "", ruw: lijf)
          if soort.hasPrefix("text/html") { html = x } else if plat == nil, !x.isEmpty { plat = x }
        }
        if plat != nil { break }
      }
      return plat ?? html ?? ""
    }
    guard t.hasPrefix("text/") || t.isEmpty else { return "" }
    let bytes = Data(ruw.unicodeScalars.map { UInt8(truncatingIfNeeded: $0.value) })
    let gedecodeerd: Data
    switch codering.lowercased().trimmingCharacters(in: .whitespaces) {
    case "base64":
      var b64 = String(decoding: bytes, as: UTF8.self).filter { !$0.isWhitespace }
      b64 = String(b64.prefix(b64.count / 4 * 4))   // afgekapt: tot een heel blok
      gedecodeerd = Data(base64Encoded: b64) ?? Data()
    case "quoted-printable": gedecodeerd = qp(String(decoding: bytes, as: UTF8.self))
    default: gedecodeerd = bytes
    }
    let s = tekst(gedecodeerd, charset: parameter("charset", type)) ?? ""
    return t.hasPrefix("text/html") ? zonderHTML(s) : s
  }

  /// Zoals jij de mail ziet (28 nov, Keurder.swift): verborgen tekst (wit, display:none, lettergrootte 0) gaat eruit, en
  /// staat er verborgen een opdracht, adres of iets over wachtwoorden in, dan krijgt het model de waarschuwing erbij.
  static func zonderHTML(_ s: String) -> String { Keurder.binnenHTML(s) }

  static func entiteiten(_ s: String) -> String {
    var t = s
    for (a, b) in [("&nbsp;", " "), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&#39;", "'"), ("&apos;", "'"), ("&euro;", "€"), ("&amp;", "&")] {
      t = t.replacingOccurrences(of: a, with: b)
    }
    return t
  }

  /// "Priya" → "\"Priya\"" met \ en " geëscapet (RFC 9051, quoted string).
  static func citaat(_ s: String) -> String {
    "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
  }
  /// Zonder accenten en zonder tekens buiten ASCII ("Søren" → "Soren"), voor een zoekterm zonder literal.
  static func ascii(_ s: String) -> String {
    String(s.folding(options: [.diacriticInsensitive, .widthInsensitive], locale: nil).unicodeScalars.filter { $0.isASCII && $0.value >= 32 }.map(Character.init))
  }

  static func datum(_ d: Date) -> String {
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: "UTC"); f.dateFormat = "d-MMM-yyyy"
    return f.string(from: d)
  }
  static func interneDatum(_ s: String) -> Date? {
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "d-MMM-yyyy HH:mm:ss Z"
    return f.date(from: s.trimmingCharacters(in: .whitespaces))
  }
  /// De Date-kop ("Sat, 8 Nov 2026 09:15:00 +0100"), als INTERNALDATE ontbreekt.
  static func kopDatum(_ s: String?) -> Date? {
    guard let s else { return nil }
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX")
    let schoon = s.replacingOccurrences(of: #"\s*\(.*\)$"#, with: "", options: .regularExpression)
    for p in ["EEE, d MMM yyyy HH:mm:ss Z", "d MMM yyyy HH:mm:ss Z", "EEE, d MMM yyyy HH:mm Z"] { f.dateFormat = p; if let d = f.date(from: schoon) { return d } }
    return nil
  }
  /// "<abc@x.nl>" → "abc@x.nl" (klein), of leeg.
  static func berichtID(_ s: String?) -> String {
    (s ?? "").trimmingCharacters(in: CharacterSet(charactersIn: "<> \t")).lowercased()
  }
  /// De berichten waarnaar een verzonden mail verwijst (In-Reply-To en References).
  static func verwijzingen(_ k: [String: String]) -> [String] {
    ((k["in-reply-to"] ?? "") + " " + (k["references"] ?? "")).matches(of: #/<([^>]+)>/#).map { String($0.1).lowercased() }
  }
}

// MARK: - antwoordvoorstellen (8 nov: "maak de antwoordvoorstellen gelijk voor Outlook, Gmail en iCloud Mail")

/// Een nieuwe mail waar misschien een antwoord bij hoort, uit welke mailbox ook (App/MailVoorstellen.swift).
struct NieuweMail: Equatable, Sendable {
  var id: String
  /// "Naam <adres>", zoals de From-kop.
  var afzender: String
  var onderwerp: String
  /// De nieuwe tekst, zonder citaat waar dat kan.
  var tekst: String
  /// List-Unsubscribe: een verzendlijst.
  var lijst = false
  /// Gemarkeerd, of al beantwoord: dan geen voorstel.
  var vlag = false
  /// Message-ID (klein, zonder <>): dezelfde mail in twee mailboxen krijgt één voorstel.
  var mid = ""
  /// Alle koppen (namen in kleine letters), voor MailRegels.lijstKop en isBulk (18 nov).
  var koppen: [String: String] = [:]
  /// De dienst zegt zelf dat het geen persoonlijke mail is (Outlook "Overig", Gmail Promoties/Sociaal/Updates/Forums).
  var overig = false
}

/// Een concept dat de gebruiker in Mail opent en zelf verstuurt. Melo verstuurt nooit.
struct MailConcept: Codable, Equatable, Sendable, Identifiable {
  var id = UUID()
  var aan: String
  var onderwerp: String
  var tekst: String
  /// Het adres waarmee je verstuurt (de gekoppelde mailbox). Mail kiest dat account als het op de iPhone staat.
  var van = ""
  /// mailto: met ontvanger, onderwerp en tekst (als Mail niet zelf kan opstellen).
  var mailto: URL? {
    var c = URLComponents()
    c.scheme = "mailto"
    c.path = aan
    c.queryItems = [URLQueryItem(name: "subject", value: onderwerp), URLQueryItem(name: "body", value: tekst)]
    return c.url
  }
}

/// Wanneer een voorstel komt en hoe het concept eruitziet. Gelijk voor Outlook, Gmail en iCloud Mail.
enum AntwoordRegels {
  /// De sleutel om te ontdubbelen. Outlook houdt "r:<id>" (zo stond het al in de lijst van vóór 8 nov).
  static func sleutel(_ b: MailBron, _ id: String) -> String { b == .outlook ? "r:\(id)" : "r:\(b.rawValue):\(id)" }

  /// Krijgt deze mail een voorstel? Nog niet voorgesteld (ook niet via een andere mailbox), niet gemarkeerd of beantwoord,
  /// een vraag van een mens (MailRegels.vraagtAntwoord), en niet verdacht (phishing of een opdracht aan een AI).
  static func magVoorstel(_ m: NieuweMail, bron: MailBron, eigen: [String], al: Set<String>) -> Bool {
    guard !al.contains(sleutel(bron, m.id)), m.mid.isEmpty || !al.contains("m:" + m.mid), !m.vlag else { return false }
    guard !MailRegels.verdacht(afzender: m.afzender, onderwerp: m.onderwerp, stukje: m.tekst),
          !Herkomst.verdacht(m.onderwerp + "\n" + m.tekst) else { return false }
    // Geen voorstel op een systeemmail (18 nov: "niemand zit te wachten op onnodige meldingen"): een verzendlijst-kop,
    // een bulkafzender, of de dienst die hem zelf onder Overig of Promoties zet.
    guard !al.contains(gelijk(m)), !MailRegels.lijstKop(m.koppen),
          !MailRegels.isBulk(afzender: m.afzender, onderwerp: m.onderwerp, stukje: String(m.tekst.prefix(600)), koppen: m.koppen, overig: m.overig) else { return false }
    return MailRegels.vraagtAntwoord(afzender: m.afzender, onderwerp: m.onderwerp, inhoud: m.tekst, lijst: m.lijst, eigen: eigen)
  }

  /// Dezelfde afzender met hetzelfde onderwerp: één voorstel, ook als het twee mails zijn (18 nov: twee keer Mozilla Monitor).
  static func gelijk(_ m: NieuweMail) -> String {
    "s:" + (MailRegels.adres(m.afzender) ?? m.afzender).lowercased() + "|" + String(m.onderwerp.trimmingCharacters(in: .whitespaces).lowercased().prefix(80))
  }

  /// "Eten?" → "Re: Eten?"; een onderwerp dat al een antwoord is, blijft zo.
  static func onderwerp(_ s: String) -> String { Eml.antwoordOnderwerp(s) }   // één regel voor "Re:" (Gedeeld/Eml.swift, 13 nov)

  /// Het concept: naar het adres in de From-kop (niet Reply-To: een vreemd antwoordadres van een oplichter ziet de gebruiker
  /// dan niet over het hoofd), met "Re: …" en het voorgestelde antwoord. Nil zonder adres of naar een systeemadres.
  static func concept(op afzender: String, onderwerp o: String, tekst: String, van: String) -> MailConcept? {
    guard let aan = MailRegels.adres(afzender), !MailRegels.isAutomatisch(afzender) else { return nil }
    return MailConcept(aan: aan, onderwerp: onderwerp(o), tekst: tekst.trimmingCharacters(in: .whitespacesAndNewlines), van: van)
  }
}

extension MailBron {
  /// Ongelezen mail in de inbox sinds `sinds`, met de tekst: waar Melo een antwoord bij voorstelt.
  func nieuweMails(sinds: Date) async throws -> [NieuweMail] {
    switch self {
    case .outlook: return []   // Outlook: App/MailVoorstellen.swift (OutlookMail.nieuwPad), met uniqueBody
    case .gmail: return GmailIMAP.verbonden ? try await GmailIMAP.met { try await ICloudMail.nieuweMails(sinds: sinds) } : try await Gmail.nieuweMails(sinds: sinds)
    case .icloud: return try await ICloudMail.nieuweMails(sinds: sinds)
    }
  }
}

extension Gmail {
  static func nieuweMails(sinds: Date) async throws -> [NieuweMail] {
    let lijst = try await haal("/messages?maxResults=10&q=\(Tekst.q("in:inbox is:unread after:\(Int(sinds.timeIntervalSince1970))"))")
    var uit: [NieuweMail] = []
    for id in ids(uit: lijst).prefix(10) { uit.append(nieuw(uit: try await haal("/messages/\(Tekst.q(id))?format=full"))) }
    return uit
  }
  /// Een bericht (format=full) als nieuwe mail.
  static func nieuw(uit m: [String: Any]) -> NieuweMail {
    let koppen = ((m["payload"] as? [String: Any])?["headers"] as? [[String: Any]]) ?? []
    func kop(_ n: String) -> String? { koppen.first { ($0["name"] as? String)?.caseInsensitiveCompare(n) == .orderedSame }?["value"] as? String }
    let labels = (m["labelIds"] as? [String]) ?? []
    var alle: [String: String] = [:]
    for k in koppen { if let n = (k["name"] as? String)?.lowercased(), alle[n] == nil { alle[n] = (k["value"] as? String) ?? "" } }
    Keurder.afzender(kop("From") ?? "")
    return NieuweMail(id: (m["id"] as? String) ?? "", afzender: kop("From") ?? "", onderwerp: kop("Subject") ?? "",
                      tekst: MailRegels.zonderCitaat(tekst(uit: m)), lijst: kop("List-Unsubscribe") != nil,
                      vlag: labels.contains("STARRED"), mid: IMAP.berichtID(kop("Message-ID")), koppen: alle,
                      overig: ["CATEGORY_PROMOTIONS", "CATEGORY_SOCIAL", "CATEGORY_UPDATES", "CATEGORY_FORUMS"].contains(where: labels.contains))
  }
}

extension ICloudMail {
  static func nieuweMails(sinds: Date) async throws -> [NieuweMail] {
    try await sessie { s in
      _ = try await s.commando("EXAMINE INBOX")
      let uids = IMAP.zoekUitslag(try await s.commando("UID SEARCH UNSEEN SINCE \(IMAP.datum(sinds))")).suffix(10)
      guard !uids.isEmpty else { return [] }
      return IMAP.berichten(try await s.commando("UID FETCH \(uids.map(String.init).joined(separator: ",")) (UID FLAGS INTERNALDATE BODY.PEEK[HEADER.FIELDS (\(koppen))] BODY.PEEK[TEXT]<0.4000>)"))
        .sorted { $0.uid > $1.uid }.map(nieuw(uit:))
    }
  }
  /// Een IMAP-bericht als nieuwe mail. \Flagged of \Answered: geen voorstel.
  static func nieuw(uit b: IMAP.Bericht) -> NieuweMail {
    Keurder.afzender(IMAP.decodeer(b.koppen["from"] ?? ""))
    return NieuweMail(id: String(b.uid), afzender: IMAP.decodeer(b.koppen["from"] ?? ""), onderwerp: IMAP.decodeer(b.koppen["subject"] ?? ""),
               tekst: MailRegels.zonderCitaat(IMAP.leesbaar(koppen: b.koppen, tekst: b.tekst)), lijst: b.koppen["list-unsubscribe"] != nil,
               vlag: b.vlaggen.contains("\\Flagged") || b.vlaggen.contains("\\Answered"), mid: IMAP.berichtID(b.koppen["message-id"]), koppen: b.koppen)
  }
}
