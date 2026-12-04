// Connectors (2 nov 2026: "alr make this possible", "make this like a thing above automations called connectors";
// daarna "doe maar" voor Agenda, OneDrive en To Do, en "deze ook" voor Dropbox en GitHub).
// Diensten buiten dit apparaat die Melo mag lezen. Je logt in bij de dienst zelf, in Melo (OAuth met PKCE of de device flow
// van GitHub, zonder SDK en zonder geheim), Melo haalt het rechtstreeks bij die dienst op en het model op dit apparaat leest
// het. Er staat geen server van Kamelo tussen. Alleen lezen: Melo verstuurt, wijzigt of verwijdert niets.
// - Microsoft (één login): Outlook (mail), Outlook-agenda, OneDrive en Microsoft To Do, via Microsoft Graph.
// - Dropbox: bestanden zoeken. GitHub: pull requests, issues en meldingen.
// Zoals Koppelingen.swift herkent de app zelf een vraag en geeft wat ze vond als achtergrond mee, want het kleine model kiest
// tools slecht (toets 22 okt).
// Hetzelfde bestand in Melo voor Mac (Connectors.swift) en Melo voor iPhone (Gedeeld/Connectors.swift): pas ze samen aan.
// Registreren bij Microsoft, Dropbox en GitHub: docs/melo-ios/CONNECTORS.md. Toets: sh toets-connectors.sh (zonder netwerk).
import Foundation
import SwiftUI
import AuthenticationServices
import CryptoKit
import Security
#if os(iOS)
import UIKit
#else
import AppKit
#endif

// MARK: - de diensten

enum ConnectorDienst: String, CaseIterable, Identifiable, Sendable {
  case outlook, agenda, gmail, googleAgenda, googleDrive, icloud, onedrive, todo, dropbox, github, ns
  /// Alleen in deze landen in de lijst (MeloRegio, 17 nov). Nil: overal.
  var landen: Set<String>? { self == .ns ? ["NL"] : nil }
  var inDitLand: Bool { landen.map { $0.contains(MeloRegio.code) } ?? true }
  var id: String { rawValue }
  var naam: String {
    switch self {
    case .outlook: "Outlook"
    case .agenda: L("Outlook-agenda", "Outlook Calendar", "Outlook-Kalender")
    case .gmail: "Gmail"
    case .googleAgenda: L("Google Agenda", "Google Calendar", "Google Kalender")
    case .googleDrive: "Google Drive"
    case .icloud: "iCloud Mail"
    case .onedrive: "OneDrive"
    case .todo: "Microsoft To Do"
    case .dropbox: "Dropbox"
    case .github: "GitHub"
    case .ns: "NS"
    }
  }
  /// Wat je ermee hebt, niet wat het is (2 nov: niet "Lees je mail", "beter iets ervan maken").
  var belofte: String {
    switch self {
    case .outlook: L("Vraag wat er in je inbox staat", "Ask what's in your inbox", "Frag, was in deinem Posteingang ist")
    case .agenda: L("Je werkafspraken in je dag", "Your work meetings in your day", "Deine Arbeitstermine in deinem Tag")
    case .gmail: L("Vraag wat er in je Gmail staat", "Ask what's in your Gmail", "Frag, was in deinem Gmail ist")
    case .googleAgenda: L("Vraag wanneer je tijd hebt", "Ask when you're free", "Frag, wann du Zeit hast")
    case .googleDrive: L("Vind elk bestand in je Drive met één vraag", "Find any file in your Drive with one question", "Finde jede Datei in deinem Drive mit einer Frage")
    case .icloud: L("Vraag wat er in je iCloud-mail staat", "Ask what's in your iCloud mail", "Frag, was in deiner iCloud-Mail ist")
    case .onedrive: L("Vind elk bestand met één vraag", "Find any file with one question", "Finde jede Datei mit einer Frage")
    case .todo: L("Vraag wat er nog op je lijstje staat", "Ask what's still on your list", "Frag, was noch auf deiner Liste steht")
    case .dropbox: L("Zoek in je Dropbox zonder te zoeken", "Search your Dropbox without searching", "Durchsuche deine Dropbox ohne Suchen")
    case .github: L("Vraag welke pull requests op je wachten", "Ask which pull requests are waiting for you", "Frag, welche Pull Requests auf dich warten")
    case .ns: L("Vraag wanneer je trein gaat", "Ask when your train leaves", "Frag, wann dein Zug fährt")
    }
  }
  /// Een vraag om mee te beginnen: één tik en hij staat in de chat (6 nov, zoals de apps op je iPhone in ToestelConnectors.swift).
  var voorbeeld: String {
    switch self {
    case .outlook: L("Wat staat er nieuw in mijn inbox?", "What's new in my inbox?", "Was ist neu in meinem Posteingang?")
    case .agenda: L("Wat heb ik morgen op mijn werk?", "What do I have at work tomorrow?", "Was habe ich morgen bei der Arbeit?")
    case .gmail: L("Waar moet ik nog op reageren in Gmail?", "What do I still need to reply to in Gmail?", "Worauf muss ich in Gmail noch antworten?")
    case .googleAgenda: L("Wat staat er deze week in mijn Google Agenda?", "What's in my Google Calendar this week?", "Was steht diese Woche in meinem Google Kalender?")
    case .googleDrive: L("Zoek de offerte in mijn Google Drive", "Find the quote in my Google Drive", "Such das Angebot in meinem Google Drive")
    case .icloud: L("Wat staat er nieuw in mijn iCloud-mail?", "What's new in my iCloud mail?", "Was ist neu in meiner iCloud-Mail?")
    case .onedrive: L("Zoek mijn huurcontract in OneDrive", "Find my rental contract in OneDrive", "Such meinen Mietvertrag in OneDrive")
    case .todo: L("Wat staat er nog op mijn to-do-lijst?", "What's still on my to-do list?", "Was steht noch auf meiner To-do-Liste?")
    case .dropbox: L("Zoek de factuur van maart in Dropbox", "Find the March invoice in Dropbox", "Such die Rechnung von März in Dropbox")
    case .github: L("Welke pull requests wachten op mij?", "Which pull requests are waiting for me?", "Welche Pull Requests warten auf mich?")
    case .ns: L("Hoe laat gaat de trein van Utrecht naar Amsterdam?", "When does the train from Utrecht to Amsterdam leave?", "Wann fährt der Zug von Utrecht nach Amsterdam?")
    }
  }
  var icoon: String {
    switch self {
    case .outlook: "envelope"
    case .agenda: "calendar"
    case .gmail: "envelope.fill"
    case .googleAgenda: "calendar"
    case .googleDrive: "folder.fill"
    case .icloud: "icloud.fill"
    case .onedrive: "cloud"
    case .todo: "checklist"
    case .dropbox: "shippingbox"
    case .github: "chevron.left.forwardslash.chevron.right"
    case .ns: "tram.fill"
    }
  }
  var microsoft: Bool { [.outlook, .agenda, .onedrive, .todo].contains(self) }
  var google: Bool { [.gmail, .googleAgenda, .googleDrive].contains(self) }
  /// Het echte logo, van Brandfetch (4 nov: "gebruik de echte logo's via brandfetch"), in App/Assets.xcassets. Brandfetch heeft
  /// geen eigen logo voor de agenda, OneDrive en To Do: die krijgen het Outlook-logo of dat van Microsoft. vol = het logo is zelf al
  /// een tegel en vult hem helemaal.
  var logo: (naam: String, vol: Bool) {
    switch self {
    case .outlook, .agenda: ("LogoOutlook", true)
    // Gmail en iCloud Mail: geen asset (nog geen logo nagekeken op de merkregels van Google en Apple); ConnectorTegel tekent ze.
    case .gmail, .googleAgenda, .googleDrive, .icloud: ("", false)
    case .onedrive: ("LogoOneDrive", true)   // 6 nov: het icoon van de OneDrive-app (macOS), bijgesneden tot de tegel
    case .todo: ("LogoMicrosoft", false)     // geen eigen asset: ConnectorTegel tekent het blauwe vinkje van To Do
    case .dropbox: ("LogoDropbox", true)
    case .github: ("LogoGitHub", false)   // 13 nov: de officiële Invertocat (brand.github.com, GitHub_Logos.zip), zwart, ongewijzigd; GitHub staat logo bij een koppeling toe
    case .ns: ("LogoNS", true)   // het NS-logo (Wikimedia Commons) op NS-geel, zoals het app-icoon van NS
    }
  }
  var maker: String {
    switch self {
    case .gmail, .googleAgenda, .googleDrive: "Google"
    case .icloud: "Apple"
    case .dropbox: "Dropbox"
    case .ns: "NS"
    case .github: "GitHub"
    default: "Microsoft"
    }
  }
  /// Waar de sleutel staat (nil: NS, geen login).
  var plek: Sleutelhanger.Plek? {
    switch self {
    case .gmail: .gmailImap
    case .googleAgenda, .googleDrive: .google
    case .icloud: .icloud
    case .dropbox: .dropbox
    case .github: .github
    case .ns: nil
    default: .microsoft
    }
  }
  /// Wat Melo bij deze dienst mag, in gewone woorden (de rechten uit docs/melo-ios/CONNECTORS.md).
  var mag: [String] {
    switch self {
    case .outlook: [L("Je mail lezen", "Read your email", "Deine E-Mails lesen")]
    case .agenda: [L("Je afspraken lezen", "Read your meetings", "Deine Termine lesen")]
    case .gmail, .icloud: [L("Je mail lezen", "Read your email", "Deine E-Mails lesen")]
    case .googleAgenda: [L("Je afspraken lezen", "Read your events", "Deine Termine lesen")]
    case .googleDrive: [L("De namen van je bestanden zien en ze openen", "See your file names and open them", "Die Namen deiner Dateien sehen und sie öffnen")]
    case .onedrive: [L("Je bestanden zoeken en lezen", "Find and read your files", "Deine Dateien finden und lesen")]
    case .todo: [L("Je taken lezen", "Read your tasks", "Deine Aufgaben lesen")]
    case .dropbox: [L("Je bestanden zoeken en lezen", "Find and read your files", "Deine Dateien finden und lesen")]
    case .github: [L("Je repositories en pull requests lezen", "Read your repositories and pull requests", "Deine Repositorys und Pull Requests lesen"),
                   L("Je meldingen lezen", "Read your notifications", "Deine Benachrichtigungen lesen")]
    case .ns: [L("Vertrektijden, reizen en storingen opvragen", "Look up departures, journeys and disruptions", "Abfahrten, Verbindungen und Störungen abfragen")]
    }
  }
  /// Is de app bij deze dienst geregistreerd (client ID ingevuld)?
  var klaar: Bool {
    switch self {
    case .googleAgenda, .googleDrive: Gmail.klaar
    case .icloud, .gmail: true   // geen registratie: je eigen app-wachtwoord (Gmail via IMAP sinds 3 dec)
    case .dropbox: Dropbox.klaar
    case .ns: NS.klaar
    case .github: GitHub.klaar
    default: Microsoft.klaar
    }
  }
  /// Staat hij aan? Bij Microsoft: ingelogd én deze dienst aangezet (één login, per dienst je eigen keuze).
  var aan: Bool {
    switch self {
    case .dropbox: Sleutelhanger.lees(.dropbox) != nil
    // Zonder client-ID kan Gmail niet verbonden zijn, ook niet als er (van een proef) een sleutel staat (15 nov).
    // Eén Google-login voor drie diensten (17 nov): aan = het recht van Google én jouw keuze. Een Gmail-login van vóór 17 nov
    // (zonder rechten bewaard) telt als Gmail aan.
    // 3 dec: Gmail via IMAP met een app-wachtwoord; een oude Google-login met Gmail-recht telt nog mee.
    case .gmail: GmailIMAP.verbonden || (Gmail.klaar && (Sleutelhanger.lees(.google).map { Google.heeft(.gmail, $0) && ($0.rechten == nil || ConnectorStand.aan(self)) } ?? false))
    case .googleAgenda, .googleDrive: Gmail.klaar && (Sleutelhanger.lees(.google).map { Google.heeft(self, $0) && ConnectorStand.aan(self) } ?? false)
    case .icloud: Sleutelhanger.lees(.icloud) != nil
    case .github: Sleutelhanger.lees(.github) != nil
    case .ns: UserDefaults.standard.bool(forKey: "connector.ns")   // geen login: NS kent jou niet
    default: Sleutelhanger.lees(.microsoft) != nil && ConnectorStand.aan(self)
    }
  }
}

extension ConnectorDienst {
  /// De zin als Verbinden nog niet kan (geen registratie in deze bouw).
  static func komtEraan(_ d: ConnectorDienst) -> String {
    if d.google {
      return L("\(d.naam) komt eraan. Google moet Melo eerst goedkeuren.", "\(d.naam) is coming. Google has to approve Melo first.", "\(d.naam) kommt bald. Google muss Melo erst freigeben.")
    }
    return L("\(d.naam) verbinden komt in een volgende versie.", "Connecting \(d.naam) is coming in a later version.", "\(d.naam) verbinden kommt in einer späteren Version.")
  }
}

// MARK: - sleutelhanger

/// `rechten`: alleen Google (17 nov), de scopes die Google gaf (het veld "scope" uit het tokenantwoord). Nil bij oudere logins.
struct Sleutels: Codable, Sendable { var toegang: String; var vernieuw: String; var tot: Date; var account: String; var rechten: String? = nil }

enum Sleutelhanger {
  /// google: Google Agenda en Drive (OAuth; vroeger ook Gmail). icloud en gmailImap: het app-wachtwoord in `toegang`, de
  /// inlognaam in `vernieuw` (Gmail via IMAP sinds 3 dec: de Google-verificatie voor gmail.readonly kost duizenden euro's per jaar).
  enum Plek: String, CaseIterable { case microsoft, dropbox, github, google, icloud, gmailImap }
  /// De proef (-connectorNep, -connectorsLeeg) houdt zijn sleutels hier, in het geheugen, en nooit in de echte Sleutelhanger.
  /// nil = de echte Sleutelhanger. 15 nov: de toets van 1000 op Robin's iPhone overschreef zo zijn echte logins met nep-sleutels.
  nonisolated(unsafe) static var geheugen: [Plek: Sleutels]? = nil
  private static func basis(_ p: Plek) -> [String: Any] {
    var q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "eu.kamelo.melo.connector", kSecAttrAccount as String: p.rawValue]
    #if os(iOS)
    q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    #endif
    return q
  }
  static func lees(_ p: Plek) -> Sleutels? {
    if let g = geheugen { return g[p] }
    var q = basis(p); q[kSecReturnData as String] = true
    var uit: CFTypeRef?
    guard Sleutelkast.kopieer(q as CFDictionary, &uit) == errSecSuccess, let d = uit as? Data else { return nil }
    return try? JSONDecoder().decode(Sleutels.self, from: d)
  }
  /// Eerst bijwerken, anders toevoegen (D-20). Wissen en dan toevoegen liet bij een mislukte toevoeging niets achter: dan
  /// was je uitgelogd. Geeft terug of het gelukt is.
  @discardableResult static func bewaar(_ s: Sleutels, _ p: Plek) -> Bool {
    if geheugen != nil { geheugen?[p] = s; Koppeling.inOrde(p); return true }
    guard let d = try? JSONEncoder().encode(s) else { return false }
    var zoek = basis(p); zoek.removeValue(forKey: kSecAttrAccessible as String)
    var nieuw: [String: Any] = [kSecValueData as String: d]
    #if os(iOS)
    nieuw[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    #endif
    var status = Sleutelkast.werkBij(zoek as CFDictionary, nieuw as CFDictionary)
    if status == errSecItemNotFound {
      var q = basis(p); q[kSecValueData as String] = d
      status = Sleutelkast.voegToe(q as CFDictionary, nil)
    }
    if status != errSecSuccess { print("[Sleutelhanger] \(p.rawValue) niet bewaard: \(status)") }
    // Een nieuwe login of verse sleutel: "Opnieuw koppelen" is dan klaar.
    if status == errSecSuccess { Koppeling.inOrde(p) }
    return status == errSecSuccess
  }
  static func wis(_ p: Plek) {
    Koppeling.inOrde(p)
    if geheugen != nil { geheugen?[p] = nil; return }
    Sleutelkast.wis(basis(p) as CFDictionary)
  }

  /// Een login met een adres die niet van de proef is. Een nep-sleutel telt als niet ingelogd (15 nov): Verbind sloeg het
  /// inloggen over omdat de nep-sleutel van Microsoft een adres had.
  static func echtIngelogd(_ p: Plek) -> Bool {
    guard let s = lees(p), !s.account.isEmpty else { return false }
    return !NepOpruimen.isNep(s, p)
  }
}

/// Bij elke gewone start (15 nov 2026): de toets van 1000 (-connectorNep) schreef tot en met 15 nov nep-sleutels in de echte
/// Sleutelhanger van Robin's iPhone en zette de Microsoft-schakelaars aan. Die gaan weg; echte sleutels blijven. Elke start, niet één keer: een oudere Debug-bouw kan ze er weer in zetten, en vijf
/// keer lezen uit de Sleutelhanger kost niets. Herkend aan de
/// vaste waarden uit App/NepDiensten.swift (toegang "nep", of het wachtwoord van NepIMAP bij iCloud): een echte OAuth-sleutel
/// of een app-specifiek wachtwoord van Apple is nooit zo. In elke bouw, want de sleutels overleven een nieuwe installatie.
enum NepOpruimen {
  /// Gelijk aan NepIMAP.wachtwoord (dat bestaat alleen in Debug).
  static let nepIMAPWachtwoord = "nepw-acht-woor-dnep"
  /// De Microsoft-schakelaars die NepDiensten.start aanzette.
  static let microsoftSchakelaars = ["outlook", "agenda", "onedrive", "todo"]

  static func isNep(_ s: Sleutels, _ p: Sleutelhanger.Plek) -> Bool {
    p == .icloud ? s.toegang == nepIMAPWachtwoord : s.toegang == "nep"
  }

  /// Ruimt op als deze start geen proef met nep-diensten is. Geeft de opgeruimde plekken terug.
  @discardableResult static func bijStart(_ args: [String] = CommandLine.arguments, _ standaard: UserDefaults = .standard) -> [Sleutelhanger.Plek] {
#if DEBUG || TOETS
    guard Sleutelhanger.geheugen == nil,
          !args.contains(where: { ["-connectorNep", "-connectorNep401", "-connectorsLeeg"].contains($0) }) else { return [] }
#else
    // Release: geen startargumenten lezen (App Store 2.5.19); een proef met nep-diensten bestaat daar niet.
    guard Sleutelhanger.geheugen == nil else { return [] }
#endif
    let weg = ruimOp(standaard)
    if !weg.isEmpty { print("[Connectors] nep-sleutels van een proef weggehaald: \(weg.map(\.rawValue).joined(separator: ", "))") }
    return weg
  }

  /// Het werk zelf, los te toetsen (toets-nepopruimen.sh, met Sleutelhanger.geheugen in plaats van de echte Sleutelhanger).
  static func ruimOp(_ standaard: UserDefaults) -> [Sleutelhanger.Plek] {
    var weg: [Sleutelhanger.Plek] = []
    for p in Sleutelhanger.Plek.allCases {
      guard let s = Sleutelhanger.lees(p), isNep(s, p) else { continue }
      Sleutelhanger.wis(p)
      weg.append(p)
    }
    if weg.contains(.microsoft) {
      // Alleen als de Microsoft-sleutel nep was: dan zette de proef deze schakelaars aan. Een echte login houdt je keuzes.
      for d in microsoftSchakelaars { standaard.set(false, forKey: "connector.\(d)"); standaard.removeObject(forKey: "connector.fout.\(d)") }
    }
    for p in weg {
      switch p {
      case .google:
        for d in ["gmail", "googleAgenda", "googleDrive"] { standaard.removeObject(forKey: "connector.fout.\(d)"); standaard.set(false, forKey: "connector.\(d)") }
        standaard.set(false, forKey: "gmail.mailAntwoord")
      case .icloud: standaard.removeObject(forKey: "connector.fout.icloud"); standaard.set(false, forKey: "icloud.mailAntwoord")
      case .gmailImap: standaard.removeObject(forKey: "connector.fout.gmail"); standaard.set(false, forKey: "gmail.mailAntwoord")
      case .dropbox, .github: standaard.removeObject(forKey: "connector.fout.\(p.rawValue)")
      case .microsoft: break
      }
    }
    return weg
  }
}

/// Of een Microsoft-dienst aanstaat (connector.outlook, .agenda, .onedrive, .todo). De proef zet ze in het geheugen, niet in
/// UserDefaults (15 nov, zoals Sleutelhanger.geheugen).
enum ConnectorStand {
  nonisolated(unsafe) static var geheugen: [String: Bool]? = nil
  static func aan(_ d: ConnectorDienst) -> Bool { aan(d.rawValue) }
  static func aan(_ naam: String) -> Bool { geheugen.map { $0[naam] ?? false } ?? UserDefaults.standard.bool(forKey: "connector.\(naam)") }
  static func zet(_ d: ConnectorDienst, _ wil: Bool) { zet(d.rawValue, wil) }
  static func zet(_ naam: String, _ wil: Bool) {
    if geheugen != nil { geheugen?[naam] = wil; return }
    UserDefaults.standard.set(wil, forKey: "connector.\(naam)")
  }
}

// MARK: - inloggen

enum ConnectorFout: Error { case nietGeregistreerd, afgebroken, geenCode, dienst(String), status(Int), verlopen, tijdelijk }

enum OAuth {
  static func willekeurig(_ n: Int) -> String {
    var b = [UInt8](repeating: 0, count: n)
    _ = SecRandomCopyBytes(kSecRandomDefault, n, &b)
    return Data(b).base64URL
  }
  static func challenge(_ verifier: String) -> String { Data(SHA256.hash(data: Data(verifier.utf8))).base64URL }

  /// Opent het inlogscherm van de dienst en geeft de code terug.
  /// `staat`: de state die we meestuurden; komt er een andere terug, dan is het niet ons antwoord.
  @MainActor static func code(_ url: URL, redirect: String, staat: String? = nil) async throws -> String {
    let terug: URL = try await withCheckedThrowingContinuation { cont in
      let sessie = ASWebAuthenticationSession(url: url, callbackURLScheme: String(redirect.prefix { $0 != ":" })) { url, fout in
        if let url { cont.resume(returning: url) } else { cont.resume(throwing: fout == nil ? ConnectorFout.geenCode : ConnectorFout.afgebroken) }
      }
      sessie.presentationContextProvider = Anker.gedeeld
      sessie.prefersEphemeralWebBrowserSession = true
      sessie.start()
    }
    let items = URLComponents(url: terug, resolvingAgainstBaseURL: false)?.queryItems ?? []
    if let f = items.first(where: { $0.name == "error_description" })?.value { throw ConnectorFout.dienst(f) }
    if let staat, items.first(where: { $0.name == "state" })?.value != staat { throw ConnectorFout.geenCode }
    guard let code = items.first(where: { $0.name == "code" })?.value else { throw ConnectorFout.geenCode }
    return code
  }

  /// POST met formuliervelden, antwoord als JSON.
  static func formulier(_ url: String, _ velden: [String: String], headers: [String: String] = [:]) async throws -> [String: Any] {
#if TOETS
    // Ook inloggen, vernieuwen en intrekken gaan in een toets naar de nagebootste dienst (17 nov), nooit het netwerk.
    if let nep { return try nep("POST", url, velden.map { "\($0.key)=\($0.value)" }.sorted().joined(separator: "&").data(using: .utf8)) as? [String: Any] ?? [:] }
#endif
    var r = URLRequest(url: URL(string: url)!)
    r.httpMethod = "POST"
    r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
    r.setValue("application/json", forHTTPHeaderField: "Accept")
    headers.forEach { r.setValue($0.value, forHTTPHeaderField: $0.key) }
    r.httpBody = velden.map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "")" }.joined(separator: "&").data(using: .utf8)
    let (d, _) = try await URLSession.shared.data(for: r)
    return (try? JSONSerialization.jsonObject(with: d)) as? [String: Any] ?? [:]
  }

  static func sleutels(uit j: [String: Any], vorige: Sleutels? = nil, account: String = "") throws -> Sleutels {
    guard let t = j["access_token"] as? String else { throw ConnectorFout.dienst(j["error_description"] as? String ?? j["error"] as? String ?? "geen token") }
    // GitHub geeft geen einde (een sleutel van een OAuth-app blijft geldig tot je hem intrekt): dan tien jaar.
    let tienJaar: Double = 315_360_000
    let getal = j["expires_in"] as? Double
    let tekst = Double(j["expires_in"] as? String ?? "")
    let duur: Double = getal ?? tekst ?? tienJaar
    return Sleutels(toegang: t, vernieuw: j["refresh_token"] as? String ?? vorige?.vernieuw ?? "", tot: Date().addingTimeInterval(duur - 60), account: vorige?.account ?? account,
                    rechten: j["scope"] as? String ?? vorige?.rechten)
  }

  /// Verandert dit verzoek iets bij de dienst? GET niet; Dropbox leest ook met POST (zoeken, lijst, metadata, links).
  static let dropboxLezen = ["users/get_current_account", "files/search_v2", "files/search/continue_v2", "files/list_folder", "files/list_folder/continue",
                             "files/get_metadata", "files/get_temporary_link", "sharing/list_shared_links"]
  static func schrijft(_ url: String, body: Data?, methode: String?) -> Bool {
    let m = (methode ?? (body == nil ? "GET" : "POST")).uppercased()
    if m == "GET" { return false }
    if m == "POST", let r = url.range(of: "api.dropboxapi.com/2/") { return !dropboxLezen.contains(String(url[r.upperBound...])) }
    return true
  }

  /// GET met een toegangssleutel; antwoord als JSON (object of lijst).
  /// `methode`: PATCH voor een mail als gelezen of met vlag (MailActies.swift, 15 nov); anders POST met een body, GET zonder.
#if TOETS
  /// Alleen in de swiftc-toetsen (-D TOETS): elke aanroep naar een dienst gaat hierheen, zodat een toets ziet welke verzoeken
  /// er echt zouden vertrekken (methode, adres, body) en nagebootste antwoorden of fouten geeft. Nooit het netwerk.
  nonisolated(unsafe) static var nep: ((_ methode: String, _ url: String, _ body: Data?) throws -> Any)? = nil
#endif
  static func haal(_ url: String, _ t: String, headers: [String: String] = [:], body: Data? = nil, methode: String? = nil) async throws -> Any {
    // -droog (toets van 1000 op Robin's iPhone, 15 nov): nooit iets veranderen bij Outlook, OneDrive, Dropbox of GitHub. Een tik
    // op Doe het tijdens de proef archiveerde een echte mail. Lezen mag (GET, en de leesroutes van Dropbox die POST gebruiken).
    // Vóór de nagebootste dienst van de toetsen (16 nov): zo bewijst een toets met -droog dat er niets vertrekt.
    if Droog.aan, schrijft(url, body: body, methode: methode) {
      print("[Droog] niet verstuurd: \(methode ?? "POST") \(url.split(separator: "?").first ?? "")")
      throw ConnectorFout.dienst("droog")
    }
#if TOETS
    if let nep { return try nep(methode ?? (body == nil ? "GET" : "POST"), url, body) }
#endif
    var r = URLRequest(url: URL(string: url)!)
    r.setValue("Bearer \(t)", forHTTPHeaderField: "Authorization")
    headers.forEach { r.setValue($0.value, forHTTPHeaderField: $0.key) }
    if let body { r.httpMethod = "POST"; r.httpBody = body; r.setValue("application/json", forHTTPHeaderField: "Content-Type") }
    if let methode { r.httpMethod = methode }
    r.timeoutInterval = 15
    let (d, antwoord) = try await URLSession.shared.data(for: r)
    let j = (try? JSONSerialization.jsonObject(with: d)) ?? [:]
    // Een fout van de dienst (verlopen login, geen mailbox) is geen lege lijst: anders zei Melo "geen mails gevonden"
    // terwijl Microsoft weigerde (4 nov: "hz doet ie niks").
    let status = (antwoord as? HTTPURLResponse)?.statusCode ?? 200
    if status >= 400 || (j as? [String: Any])?["error"] != nil { throw ConnectorFout.dienst(foutcode(j, status: status)) }
    return j
  }

  /// "MailboxNotEnabledForRESTAPI", "InvalidAuthenticationToken", "401" … uit het antwoord van Graph, Dropbox of GitHub.
  static func foutcode(_ j: Any, status: Int) -> String {
    if status == 401 { return "401" }   // verlopen of ingetrokken login, bij elke dienst (GitHub zegt "Bad credentials")
    let o = j as? [String: Any]
    if let e = o?["error"] as? [String: Any] { return (e["code"] as? String) ?? (e[".tag"] as? String) ?? "\(status)" }
    return (o?["error"] as? String) ?? (o?["error_summary"] as? String) ?? (o?["message"] as? String) ?? "\(status)"
  }
}

// MARK: - koppelingen die blijven (15 nov 2026: "koppelingen mogen niet wegvallen, dat is de grootste klacht bij concurrenten")

/// Of een login echt verlopen is. Alleen als de dienst het zelf zegt: invalid_grant bij het vernieuwen, of 401 ook met een
/// verse sleutel. Een netwerkfout, een fout van de server of een wifi-inlogpagina is tijdelijk: dan blijft alles staan en
/// probeert de volgende vraag het opnieuw. Melo wist hier nooit een sleutel; Connectors toont "Opnieuw koppelen" en het
/// antwoord in de chat zegt het. Weg zodra iets weer lukt, je opnieuw koppelt of ontkoppelt.
enum Koppeling {
  /// De proef (Sleutelhanger.geheugen) houdt dit in het geheugen, nooit in je echte instellingen.
  nonisolated(unsafe) static var proef: Set<Sleutelhanger.Plek> = []
  static func sleutel(_ p: Sleutelhanger.Plek) -> String { "connector.verlopen.\(p.rawValue)" }
  static func verlopen(_ p: Sleutelhanger.Plek) -> Bool { Sleutelhanger.geheugen != nil ? proef.contains(p) : UserDefaults.standard.bool(forKey: sleutel(p)) }
  static func zetVerlopen(_ p: Sleutelhanger.Plek) {
    if Sleutelhanger.geheugen != nil { proef.insert(p); return }
    UserDefaults.standard.set(true, forKey: sleutel(p))
  }
  static func inOrde(_ p: Sleutelhanger.Plek) {
    guard verlopen(p) else { return }
    if Sleutelhanger.geheugen != nil { proef.remove(p); return }
    UserDefaults.standard.removeObject(forKey: sleutel(p))
  }

  /// Wat de dienst terugzegt als alleen opnieuw inloggen helpt (OAuth 2.0; Microsoft ook bij MFA of nieuwe toestemming).
  static let opnieuwInloggen: Set<String> = ["invalid_grant", "interaction_required", "consent_required", "login_required"]

  static func zin(_ d: ConnectorDienst) -> String {
    L("Je login bij \(d.naam) is verlopen. Tik bij Koppelingen › \(d.naam) op Opnieuw koppelen.",
      "Your \(d.naam) sign-in expired. In Connectors › \(d.naam), tap Reconnect.",
      "Deine Anmeldung bei \(d.naam) ist abgelaufen. Unter Connectors › \(d.naam) tippe auf Neu verbinden.")
  }

  /// Het werk met een sleutel. Zegt de dienst 401, dan één keer met een verse sleutel (ingetrokken of te vroeg verlopen
  /// sleutel, klok van het toestel verzet). Nog eens 401: opnieuw koppelen.
  static func metVerseSleutel<T>(_ p: Sleutelhanger.Plek, _ toegang: (Bool) async throws -> String, _ werk: (String) async throws -> T) async throws -> T {
    do {
      let r = try await werk(try await toegang(false)); inOrde(p); return r
    } catch ConnectorFout.dienst(let c) where c == "401" {
      do { let r = try await werk(try await toegang(true)); inOrde(p); return r }
      catch ConnectorFout.dienst(let c) where c == "401" { zetVerlopen(p); throw ConnectorFout.verlopen }
    }
  }

  /// Eén vernieuwing bij de dienst, met één nieuwe poging na een netwerk- of serverfout.
  static func vernieuw(_ url: String, _ velden: [String: String], vorige: Sleutels, plek p: Sleutelhanger.Plek) async throws -> Sleutels {
    var laatste: Error = ConnectorFout.tijdelijk
    for poging in 0..<2 {
      if poging > 0 { try await Task.sleep(for: .seconds(2)) }
      do {
        var r = URLRequest(url: URL(string: url)!)
        r.httpMethod = "POST"; r.timeoutInterval = 20
        r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        r.setValue("application/json", forHTTPHeaderField: "Accept")
        r.httpBody = velden.map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "")" }.joined(separator: "&").data(using: .utf8)
        let (d, antwoord) = try await URLSession.shared.data(for: r)
        let status = (antwoord as? HTTPURLResponse)?.statusCode ?? 0
        let j = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any] ?? [:]
        if j["access_token"] is String {
          let n = try OAuth.sleutels(uit: j, vorige: vorige)
          // Lukt bewaren even niet, dan toch deze sleutel gebruiken. De oude refresh token blijft staan; die werkt bij Google
          // en Dropbox gewoon nog, en Microsoft geeft de volgende keer een nieuwe.
          if !Sleutelhanger.bewaar(n, p) { print("[Connectors] \(p.rawValue): verse sleutel niet bewaard, de oude blijft staan") }
          return n
        }
        let fout = j["error"] as? String ?? ""
        if opnieuwInloggen.contains(fout) {
          print("[Connectors] \(p.rawValue): \(fout) bij vernieuwen, opnieuw koppelen nodig")
          zetVerlopen(p)
          throw ConnectorFout.verlopen
        }
        print("[Connectors] \(p.rawValue): vernieuwen gaf \(status) \(fout), tijdelijk")
        laatste = ConnectorFout.tijdelijk
      } catch let u as URLError {
        if u.code == .cancelled { throw u }
        laatste = u
      }
    }
    throw laatste
  }
}

/// Eén vernieuwing tegelijk per dienst. Gmail haalt zes mails tegelijk en Outlook en de agenda vragen samen: zonder dit
/// vernieuwden ze allemaal tegelijk met dezelfde refresh token.
actor Vernieuwen {
  static let gedeeld = Vernieuwen()
  private var bezig: [Sleutelhanger.Plek: Task<Sleutels, Error>] = [:]

  /// Een geldige toegangssleutel. `dwing`: ook vernieuwen als hij nog geldig lijkt (de dienst gaf 401).
  func toegang(_ p: Sleutelhanger.Plek, url: String, velden: [String: String], dwing: Bool = false) async throws -> String {
    if let klus = bezig[p] { return try await klus.value.toegang }
    guard let s = Sleutelhanger.lees(p) else { throw ConnectorFout.geenCode }
    if !dwing, s.tot > Date() { return s.toegang }
    guard !s.vernieuw.isEmpty else { Koppeling.zetVerlopen(p); throw ConnectorFout.verlopen }
    var v = velden; v["grant_type"] = "refresh_token"; v["refresh_token"] = s.vernieuw
    let klus = Task { try await Koppeling.vernieuw(url, v, vorige: s, plek: p) }
    bezig[p] = klus
    defer { bezig[p] = nil }
    return try await klus.value.toegang
  }
}

// MARK: - Microsoft (Outlook, agenda, OneDrive, To Do)

enum Microsoft {
  /// App-registratie bij Microsoft (Entra ID, "public client", geen geheim). Leeg = nog niet geregistreerd.
  static let clientID = "15dc8787-5b09-4dc7-b936-0e6c4b43a968"
  static var klaar: Bool { !clientID.isEmpty }
  static var redirect: String { "msauth.\(Bundle.main.bundleIdentifier ?? "eu.kamelo.melo")://auth" }
  /// Eén keer toestemming voor alle vier; welke Melo leest, kies je per rij. Mail.ReadWrite alleen als je op de iPhone
  /// Antwoorden voorstellen of Netjes houden aanzet (App/MailVoorstellen.swift): een concept maken en naar Archief zetten.
  static var scopes: String {
    let d = UserDefaults.standard
    return "offline_access User.Read \(d.bool(forKey: schrijfSleutel) ? "Mail.ReadWrite" : "Mail.Read") \(d.bool(forKey: agendaSchrijfSleutel) ? "Calendars.ReadWrite" : "Calendars.Read") \(d.bool(forKey: bestandenSchrijfSleutel) ? "Files.ReadWrite" : "Files.Read") \(d.bool(forKey: takenSchrijfSleutel) ? "Tasks.ReadWrite" : "Tasks.Read")"
  }
  static let schrijfSleutel = "microsoft.mailSchrijven"
  /// Agenda en To Do aanpassen (15 nov, AgendaActies.swift): net als mail één keer opnieuw inloggen met het schrijfrecht.
  static let agendaSchrijfSleutel = "microsoft.agendaSchrijven"
  static let takenSchrijfSleutel = "microsoft.takenSchrijven"
  static let bestandenSchrijfSleutel = "microsoft.bestandenSchrijven"
  static let login = "https://login.microsoftonline.com/common/oauth2/v2.0"
  static let graph = "https://graph.microsoft.com/v1.0"

  @MainActor static func verbind() async throws {
    guard klaar else { throw ConnectorFout.nietGeregistreerd }
    let v = OAuth.willekeurig(32)
    var c = URLComponents(string: login + "/authorize")!
    c.queryItems = [.init(name: "client_id", value: clientID), .init(name: "response_type", value: "code"),
                    .init(name: "redirect_uri", value: redirect), .init(name: "scope", value: scopes),
                    .init(name: "code_challenge", value: OAuth.challenge(v)), .init(name: "code_challenge_method", value: "S256"),
                    .init(name: "prompt", value: "select_account")]
    let code = try await OAuth.code(c.url!, redirect: redirect)
    var s = try OAuth.sleutels(uit: try await OAuth.formulier(login + "/token", ["client_id": clientID, "scope": scopes, "grant_type": "authorization_code", "code": code, "redirect_uri": redirect, "code_verifier": v]))
    let ik = try? await OAuth.haal(graph + "/me?$select=mail,userPrincipalName", s.toegang) as? [String: Any]
    s.account = (ik?["mail"] as? String) ?? (ik?["userPrincipalName"] as? String) ?? ""
    Sleutelhanger.bewaar(s, .microsoft)
  }

  /// De login en het adres weg (Ander account, Alles ontkoppelen). De keuzes per dienst blijven staan.
  static func wisLogin() {
    Sleutelhanger.wis(.microsoft)
    for d in ConnectorDienst.allCases where d.microsoft { UserDefaults.standard.removeObject(forKey: "connector.fout.\(d.rawValue)") }
  }

  static func toegang(dwing: Bool = false) async throws -> String {
    try await Vernieuwen.gedeeld.toegang(.microsoft, url: login + "/token", velden: ["client_id": clientID, "scope": scopes], dwing: dwing)
  }

  /// `html`: de inhoud van een mail als HTML (28 nov, Keurder.swift): als tekst zet Microsoft ook verborgen tekst (wit,
  /// display:none) erin, en die mag het model niet lezen. Gebruik dan `inhoud(_:)`.
  static func haal(_ pad: String, html: Bool = false) async throws -> [String: Any] {
    try await Koppeling.metVerseSleutel(.microsoft, { try await toegang(dwing: $0) }) { t in
      try await OAuth.haal(graph + pad, t, headers: ["Prefer": "outlook.body-content-type=\"\(html ? "html" : "text")\", outlook.timezone=\"\(TimeZone.current.identifier)\""]) as? [String: Any] ?? [:]
    }
  }
  /// De inhoud van een bericht uit Graph (body of uniqueBody) als tekst zoals jij hem ziet.
  static func inhoud(_ b: Any?, afzender: String = "", onderwerp: String = "") -> String {
    let d = b as? [String: Any]
    let c = (d?["content"] as? String) ?? ""
    return (d?["contentType"] as? String)?.lowercased() == "html" ? Keurder.binnenHTML(c, afzender: afzender, onderwerp: onderwerp) : Keurder.schoon(c)
  }
}

// MARK: - Dropbox

enum Dropbox {
  /// App key van de Dropbox-app "Melo by Kamelo" van voorbeeldagenda@gmail.com (4 nov 2026): Full Dropbox, files.metadata.read, files.content.read en
  /// account_info.read, redirect db-<key>://2/token, publieke clients (PKCE) aan. Status Ontwikkeling: tot 50 gebruikers, daarna
  /// "Apply for production" bij Dropbox.
  static let appKey = "rl14owskcbinu79"
  static var klaar: Bool { !appKey.isEmpty }
  static var redirect: String { "db-\(appKey)://2/token" }

  @MainActor static func verbind() async throws {
    guard klaar else { throw ConnectorFout.nietGeregistreerd }
    let v = OAuth.willekeurig(32)
    var c = URLComponents(string: "https://www.dropbox.com/oauth2/authorize")!
    c.queryItems = [.init(name: "client_id", value: appKey), .init(name: "response_type", value: "code"), .init(name: "redirect_uri", value: redirect),
                    .init(name: "code_challenge", value: OAuth.challenge(v)), .init(name: "code_challenge_method", value: "S256"),
                    .init(name: "token_access_type", value: "offline")]
    let code = try await OAuth.code(c.url!, redirect: redirect)
    var s = try OAuth.sleutels(uit: try await OAuth.formulier("https://api.dropboxapi.com/oauth2/token", ["client_id": appKey, "grant_type": "authorization_code", "code": code, "redirect_uri": redirect, "code_verifier": v]))
    let ik = try? await OAuth.haal("https://api.dropboxapi.com/2/users/get_current_account", s.toegang, body: Data("null".utf8)) as? [String: Any]
    s.account = ik?["email"] as? String ?? ""
    Sleutelhanger.bewaar(s, .dropbox)
  }

  static func toegang(dwing: Bool = false) async throws -> String {
    try await Vernieuwen.gedeeld.toegang(.dropbox, url: "https://api.dropboxapi.com/oauth2/token", velden: ["client_id": appKey], dwing: dwing)
  }

  /// Zoeken op naam en inhoud; zonder zoekwoord de nieuwste bestanden.
  static func zoek(_ woord: String?) async throws -> [String: Any] {
    try await Koppeling.metVerseSleutel(.dropbox, { try await toegang(dwing: $0) }) { t in
      if let woord, !woord.isEmpty {
        let body = try JSONSerialization.data(withJSONObject: ["query": woord, "options": ["max_results": 6, "file_status": "active"]])
        return try await OAuth.haal("https://api.dropboxapi.com/2/files/search_v2", t, body: body) as? [String: Any] ?? [:]
      }
      let body = try JSONSerialization.data(withJSONObject: ["path": "", "recursive": true, "limit": 200])
      return try await OAuth.haal("https://api.dropboxapi.com/2/files/list_folder", t, body: body) as? [String: Any] ?? [:]
    }
  }
}

// MARK: - GitHub (device flow: geen geheim nodig, je typt een code op github.com)

enum GitHub {
  /// Client ID van de OAuth-app van Kamelo op GitHub, met "Enable Device Flow" aan. Leeg = nog niet geregistreerd.
  static let clientID = "Ov23liIknMiKXAMNYm9N"
  static var klaar: Bool { !clientID.isEmpty }
  static let scopes = "repo notifications read:user"

  struct Code: Sendable { var gebruiker: String; var url: URL; var apparaat: String; var interval: Int }

  static func vraagCode() async throws -> Code {
    guard klaar else { throw ConnectorFout.nietGeregistreerd }
    let j = try await OAuth.formulier("https://github.com/login/device/code", ["client_id": clientID, "scope": scopes])
    guard let u = j["user_code"] as? String, let d = j["device_code"] as? String, let url = URL(string: j["verification_uri"] as? String ?? "") else {
      throw ConnectorFout.dienst(j["error_description"] as? String ?? "geen code")
    }
    return Code(gebruiker: u, url: url, apparaat: d, interval: max(5, j["interval"] as? Int ?? 5))
  }

  /// Wacht tot je de code op GitHub hebt ingevuld (hooguit 15 minuten).
  static func wacht(op c: Code) async throws {
    var interval = c.interval
    for _ in 0..<(900 / interval) {
      try await Task.sleep(for: .seconds(interval))
      let j = try await OAuth.formulier("https://github.com/login/oauth/access_token", ["client_id": clientID, "device_code": c.apparaat, "grant_type": "urn:ietf:params:oauth:grant-type:device_code"])
      switch j["error"] as? String {
      case "authorization_pending": continue
      case "slow_down": interval += 5; continue
      case nil:
        var s = try OAuth.sleutels(uit: j)
        let ik = try? await OAuth.haal("https://api.github.com/user", s.toegang) as? [String: Any]
        s.account = ik?["login"] as? String ?? ""
        Sleutelhanger.bewaar(s, .github)
        return
      default: throw ConnectorFout.dienst(j["error_description"] as? String ?? "geweigerd")
      }
    }
    throw ConnectorFout.afgebroken
  }

  static func haal(_ pad: String) async throws -> Any {
    guard let s = Sleutelhanger.lees(.github) else { throw ConnectorFout.geenCode }
    do {
      let r = try await OAuth.haal("https://api.github.com" + pad, s.toegang, headers: ["Accept": "application/vnd.github+json", "X-GitHub-Api-Version": "2022-11-28"])
      Koppeling.inOrde(.github)
      return r
    } catch ConnectorFout.dienst(let c) where c == "401" {
      // Een sleutel van GitHub verloopt niet vanzelf: 401 is ingetrokken (github.com › Settings › Applications).
      Koppeling.zetVerlopen(.github)
      throw ConnectorFout.verlopen
    }
  }
}

// MARK: - mail (Outlook)

enum Outlook {
  struct Mail: Equatable {
    var van: String; var onderwerp: String; var datum: Date; var stukje: String; var gelezen: Bool; var belangrijk = false
    var id = ""; var gesprek = ""; var label: MailRegels.Label = .gewoon
    /// webLink van Graph: de mail in Outlook op het web. Leeg als Graph hem niet gaf (dan geen knop op de kaart).
    var link = ""
    /// Het adres van de afzender (voor een antwoord in Mail). Leeg als de dienst het niet gaf.
    var adres = ""
    /// De map (parentFolderId van Graph) en of de mail in Ongewenst staat (alleen bij mail uit een tijdvak, MailPeriode.swift).
    var map = ""
    var ongewenst = false
    /// Van een verzendlijst of systeem (MailRegels.isBulk): nooit gemist of belangrijk, geen "wacht N dagen" (15 nov).
    var automatisch = false
  }
  /// Wat je wilt (4 nov: "moet ook oude mails kunnen lezen en snappen. follow ups kunnen geven op belangrijke mails",
  /// "spam onderscheiden"): een lijst, wat je nog moet opvolgen, wat spam of phishing is, of één mail echt lezen.
  /// `overzicht` (15 nov): mail uit een tijdvak in groepen (gemist, belangrijk, kan weg, verdacht), MailPeriode.swift.
  enum Soort: Equatable { case lijst, opvolgen, spam, lezen, overzicht }
  /// `periode`: het tijdvak uit de vraag ("van een maand geleden", "vorige week"); nil = de nieuwste mail, zoals altijd.
  /// `alleenInbox` (15 nov): alleen de Inbox, ook met een tijdvak (mail ordenen: nooit Archief, Verzonden of Ongewenst).
  struct MailVraag: Equatable { var van: String? = nil; var over: String? = nil; var ongelezen = false; var aantal = 6; var soort: Soort = .lijst; var oud = false; var periode: DateInterval? = nil; var alleenInbox = false }

  /// Het antwoord van Graph (`value` met berichten) als mails.
  static func mails(uit j: [String: Any], eigen: [String] = []) -> [Mail] {
    ((j["value"] as? [[String: Any]]) ?? []).map { m in
      let afz = (m["from"] as? [String: Any])?["emailAddress"] as? [String: Any]
      let adres = (afz?["address"] as? String) ?? ""
      let naam = (afz?["name"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? (adres.isEmpty ? "?" : adres)
      let onderwerp = (m["subject"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? L("(geen onderwerp)", "(no subject)", "(kein Betreff)")
      let stukje = Tekst.kort((m["bodyPreview"] as? String) ?? "", 180)
      let vlag = ((m["flag"] as? [String: Any])?["flagStatus"] as? String) == "flagged"
      let afzender = adres.isEmpty ? naam : "\(naam) <\(adres)>"
      Keurder.afzender(afzender)
      let koppen = Outlook.koppen(m["internetMessageHeaders"])
      let overig = (m["inferenceClassification"] as? String) == "other"
      let automatisch = MailRegels.isBulk(afzender: afzender, onderwerp: onderwerp, stukje: stukje, koppen: koppen, overig: overig)
      // Hoge prioriteit zet de afzender zelf (ook reclame): bij een verzendlijst telt alleen jouw eigen vlag.
      let belangrijk = vlag || (!automatisch && (m["importance"] as? String) == "high")
      return Mail(van: naam, onderwerp: onderwerp, datum: Tekst.datum(m["receivedDateTime"] as? String) ?? Date(), stukje: stukje,
                  gelezen: m["isRead"] as? Bool ?? true, belangrijk: belangrijk, id: (m["id"] as? String) ?? "",
                  gesprek: (m["conversationId"] as? String) ?? "",
                  label: MailRegels.label(afzender: afzender, onderwerp: onderwerp, stukje: stukje, belangrijk: belangrijk,
                                          overig: overig, koppen: koppen, eigen: eigen),
                  link: (m["webLink"] as? String) ?? "", adres: adres, map: (m["parentFolderId"] as? String) ?? "",
                  automatisch: automatisch)
    }
  }
  /// internetMessageHeaders van Graph als woordenboek, namen in kleine letters.
  static func koppen(_ x: Any?) -> [String: String] {
    var uit: [String: String] = [:]
    for k in (x as? [[String: Any]]) ?? [] {
      if let n = (k["name"] as? String)?.lowercased(), let w = k["value"] as? String { uit[n] = uit[n].map { $0 + ", " + w } ?? w }
    }
    return uit
  }

  /// Wat je nog moet opvolgen: een vraag of belangrijke mail van een mens waarop je in hetzelfde gesprek nog niets stuurde.
  /// `verstuurd`: per gesprek wanneer je er het laatst iets in stuurde (Verzonden items). Belangrijkste en oudste eerst.
  /// Volgorde (16 nov: de triage nam 6 kandidaten, oudste eerst, en filterde pas daarna op 14 dagen): eerst het tijdvak
  /// (`dagen` terug vanaf `nu`), dan de volgorde (een vraag eerst, dan een termijn erin, dan de nieuwste), dan pas `hooguit`.
  static func opvolgen(_ inbox: [Mail], verstuurd: [String: Date], nu: Date = Date(), dagen: Int = 21, hooguit: Int = 6) -> [Mail] {
    let sinds = nu.addingTimeInterval(-Double(dagen) * 86400)
    return inbox.filter { m in
      m.datum >= sinds && m.datum <= nu.addingTimeInterval(300)
        && (m.label == .vraag || m.label == .belangrijk) && !(m.automatisch && m.label == .vraag) && (m.gesprek.isEmpty || (verstuurd[m.gesprek] ?? .distantPast) < m.datum)
    }
    .sorted { a, b in
      let ka = (a.label == .vraag ? 0 : 1, termijn(a) == nil ? 1 : 0), kb = (b.label == .vraag ? 0 : 1, termijn(b) == nil ? 1 : 0)
      return ka != kb ? ka < kb : a.datum > b.datum
    }
    .prefix(hooguit).map { $0 }
  }
  /// De adressen uit Verzonden items (toRecipients en ccRecipients), in kleine letters.
  static func ontvangers(uit j: [String: Any]) -> Set<String> {
    var uit: Set<String> = []
    for m in (j["value"] as? [[String: Any]]) ?? [] {
      for veld in ["toRecipients", "ccRecipients"] {
        for r in (m[veld] as? [[String: Any]]) ?? [] {
          if let a = (r["emailAddress"] as? [String: Any])?["address"] as? String, !a.isEmpty { uit.insert(a.lowercased()) }
        }
      }
    }
    return uit
  }
  static func verstuurd(uit j: [String: Any]) -> [String: Date] {
    var uit: [String: Date] = [:]
    for m in (j["value"] as? [[String: Any]]) ?? [] {
      guard let g = m["conversationId"] as? String, let d = Tekst.datum(m["sentDateTime"] as? String) else { continue }
      uit[g] = max(uit[g] ?? .distantPast, d)
    }
    return uit
  }

  static func etiket(_ l: MailRegels.Label) -> String {
    switch l {
    case .verdacht: L(" (verdacht: lijkt phishing, niet op links klikken)", " (suspicious: looks like phishing, don't click links)", " (verdächtig: sieht nach Phishing aus, keine Links anklicken)")
    case .vraag: L(" (vraagt om antwoord)", " (asks for a reply)", " (bittet um Antwort)")
    case .belangrijk: L(" (belangrijk)", " (important)", " (wichtig)")
    case .nieuwsbrief: L(" (nieuwsbrief)", " (newsletter)", " (Newsletter)")
    case .reclame: L(" (reclame)", " (ad)", " (Werbung)")
    case .afgehandeld: L(" (afgehandeld)", " (done)", " (erledigt)")
    case .gewoon: ""
    }
  }

  /// Welke mails bij deze vraag horen: van iemand, over iets, ongelezen, of gewoon de nieuwste.
  static func pad(voor v: MailVraag) -> String {
    let velden = "$select=\(selectie)&$top=\(v.aantal)"
    // Een tijdvak: alle mappen (ook gearchiveerd), zonder concepten; Verwijderde items en Ongewenst haalt MailBron eruit.
    // Van iemand of over iets: $search kan niet samen met $filter, dus dan zoeken en het tijdvak in de code (MailBron.mails).
    if let p = v.periode, v.van == nil, v.over == nil {
      let (a, b) = MailPeriode.graph(p)
      let filter = "receivedDateTime ge \(a) and receivedDateTime lt \(b) and isDraft eq false" + (v.ongelezen ? " and isRead eq false" : "")
      if v.alleenInbox { return "/me/mailFolders/inbox/messages?$filter=\(Tekst.q(filter))&$orderby=receivedDateTime%20desc&$select=\(selectie),parentFolderId,internetMessageHeaders&$top=\(v.aantal)" }
      return "/me/messages?$filter=\(Tekst.q(filter))&$orderby=receivedDateTime%20desc&$select=\(selectie),parentFolderId,internetMessageHeaders&$top=\(v.aantal)"
    }
    // Afzender én onderwerp samen (18 nov); KQL zoekt alle woorden, niet de vaste zin.
    let kql = ((v.van.map { ["from:\(MailZoeken.zonderAanhaling($0))"] } ?? []) + MailZoeken.termen(v.over)).joined(separator: " ")
    if v.van != nil, v.alleenInbox { return "/me/mailFolders/inbox/messages?$search=\(Tekst.q("\"\(kql)\""))&\(velden)" }
    if !kql.isEmpty { return "/me/messages?$search=\(Tekst.q("\"\(kql)\""))&\(velden)" }
    if v.ongelezen { return "/me/mailFolders/inbox/messages?$filter=isRead%20eq%20false&$orderby=receivedDateTime%20desc&\(velden)" }
    // Oude mails: ook wat al gearchiveerd is (alle mappen), niet alleen de inbox.
    if v.oud { return "/me/messages?$filter=isDraft%20eq%20false&$orderby=receivedDateTime%20desc&\(velden)" }
    return "/me/mailFolders/inbox/messages?$orderby=receivedDateTime%20desc&\(velden)"
  }

  static let selectie = "id,conversationId,subject,from,receivedDateTime,bodyPreview,isRead,importance,flag,inferenceClassification,webLink"
  /// Een opdracht aan een AI-assistent in een mail (Herkomst.verdacht): in het overzicht van een tijdvak telt die als verdacht.
  /// Apart zodat MailPeriode.swift gelijk kan zijn op de Mac (die kent Herkomst.verdacht nog niet).
  static func opdrachtInMail(_ t: String) -> Bool { Herkomst.verdacht(t) }
  /// Eén mail als regel voor Melo. Een mail met een opdracht aan een AI-assistent: de tekst niet, wel dat hij verdacht is
  /// (Herkomst.verdacht, review 5 nov).
  static func regel(_ m: Mail, kort: Bool = false) -> String {
    let inhoud = Herkomst.verdacht(m.onderwerp + "\n" + m.stukje) ? Herkomst.verdachtZin : "\(m.onderwerp) | \(kort ? Tekst.kort(m.stukje, 100) : m.stukje)"
    return "• \(Tekst.wanneer(m.datum)) · \(m.van)\(m.gelezen ? "" : L(" (ongelezen)", " (unread)", " (ungelesen)"))\(etiket(m.label)): \(inhoud)"
  }

  /// De mails als lijst: van wie, wanneer, onderwerp, ongelezen. `waar`: de mailbox (Outlook, Gmail, iCloud Mail).
  static func lijst(_ mails: [Mail], vraag v: MailVraag, metStukje: Bool = false, waar: String = "Outlook") -> String {
    guard !mails.isEmpty else {
      if v.soort == .opvolgen {
        return L("In \(waar) wacht geen mail van de laatste drie weken op jouw antwoord.", "Nothing in \(waar) from the last three weeks is waiting for your reply.", "In \(waar) wartet keine E-Mail der letzten drei Wochen auf deine Antwort.")
      }
      if let p = v.periode {
        let wanneer = MailPeriode.tussen(p)
        return v.van.map { L("Ik vond geen mail van \($0) \(wanneer) in \(waar).", "I didn’t find email from \($0) \(wanneer) in \(waar).", "Ich habe \(wanneer) keine E-Mail von \($0) in \(waar) gefunden.") }
          ?? L("Ik vond geen mail \(wanneer) in \(waar).", "I didn’t find any email \(wanneer) in \(waar).", "Ich habe \(wanneer) keine E-Mail in \(waar) gefunden.")
      }
      return v.van.map { L("Ik vond geen mail van \($0) in \(waar).", "I didn’t find email from \($0) in \(waar).", "Ich habe keine E-Mail von \($0) in \(waar) gefunden.") }
        ?? (v.ongelezen ? L("Je hebt geen ongelezen mail in \(waar).", "You have no unread email in \(waar).", "Du hast keine ungelesene E-Mail in \(waar).")
                        : L("Ik vond geen mail in \(waar).", "I didn’t find any email in \(waar).", "Ich habe keine E-Mail in \(waar) gefunden."))
    }
    // Met een tijdvak noemt de kop het tijdvak ("Mail van 8 tot 22 oktober in Outlook:"), niet "Nieuwste mail".
    var periodeKop: String? = nil
    if let p = v.periode {
      let wanneer = MailPeriode.vanTot(p)
      if let wie = v.van { periodeKop = L("Mail van \(wie), \(wanneer), in \(waar):", "Email from \(wie), \(wanneer), in \(waar):", "E-Mail von \(wie), \(wanneer), in \(waar):") }
      else { periodeKop = MailPeriode.kop(p) + " in \(waar):" }
    }
    let kop = v.soort == .opvolgen ? L("Wacht nog op jouw antwoord in \(waar):", "Still waiting for your reply in \(waar):", "Wartet noch auf deine Antwort in \(waar):")
      : periodeKop
      ?? v.van.map { L("Mail van \($0) in \(waar):", "Email from \($0) in \(waar):", "E-Mail von \($0) in \(waar):") }
      ?? (v.ongelezen ? L("Ongelezen in \(waar):", "Unread in \(waar):", "Ungelesen in \(waar):") : L("Nieuwste mail in \(waar):", "Latest email in \(waar):", "Neueste E-Mail in \(waar):"))
    let stukje = v.van != nil || metStukje || v.soort == .opvolgen
    return kop + "\n" + mails.map { m in
      // Alles op één regel: de chat voegde "\n  " samen en de datum plakte aan het onderwerp (review connectors 5 nov).
      "• **\(m.van)**\(m.gelezen ? "" : L(" (ongelezen)", " (unread)", " (ungelesen)")) · \(Tekst.wanneer(m.datum)) · \(m.onderwerp)"
        + (Herkomst.verdacht(m.onderwerp + "\n" + m.stukje) ? L(" · ⚠️ verdacht: bevat een opdracht aan een AI-assistent", " · ⚠️ suspicious: contains an instruction to an AI assistant", " · ⚠️ verdächtig: enthält eine Anweisung an einen KI-Assistenten")
           : (stukje ? (m.onderwerp.last.map { "?!.".contains($0) } == true ? " " : ": ") + eersteZin(m.stukje) : ""))
    }.joined(separator: "\n")
  }

  /// Eén kaart per mail met "Open in Outlook" (webLink). Een verdachte mail: de waarschuwing, de link alleen als grijze knop.
  /// `van`: het adres van de mailbox. Een mail van een mens krijgt ook "Antwoord in Mail" (8 nov): een concept dat jij verstuurt.
  static func kaarten(_ mails: [Mail], van: String = "") -> [LinkKaartGegevens] {
    mails.prefix(LinkKaartGegevens.hooguit).map { m in
      let verdacht = Herkomst.verdacht(m.onderwerp + "\n" + m.stukje) || m.label == .verdacht
      var k = LinkKaartGegevens(soort: .mail, titel: m.onderwerp, regel: m.van + " · " + Tekst.dag(m.datum), link: m.link, verdacht: verdacht)
      if !verdacht, !m.adres.isEmpty, !MailRegels.isAutomatisch("<\(m.adres)>") {
        k.antwoordAan = m.adres; k.antwoordVan = van; k.antwoordOver = String((m.onderwerp + "\n\n" + m.stukje).prefix(400))
      }
      return k
    }
  }

  /// De eerste zin van een stukje mail, hooguit 140 tekens.
  static func eersteZin(_ s: String) -> String {
    // Het eigen leesteken blijft: een vraag houdt zijn vraagteken (15 nov: "Kun je … bevestigen." stond onder Gemist).
    let eind = s.firstIndex(where: { ".!?".contains($0) })
    let z = (eind.map { String(s[..<$0]) } ?? s).trimmingCharacters(in: .whitespacesAndNewlines)
    let teken = eind.map { String(s[$0]) } ?? "."
    return String(z.prefix(140)) + (z.count > 140 ? "…" : teken)
  }

  /// Wat je volgens je mail nog moet betalen: bedragen en datums die letterlijk in de mail staan (code, geen model).
  static func teBetalen(_ mails: [Mail], waar: String = "Outlook") -> String {
    let bedrag = try! NSRegularExpression(pattern: #"€\s?\d[\d.]*(?:,\d{2})?|\d[\d.]*,\d{2}\s?(?:euro|eur)"#, options: [.caseInsensitive])
    let datum = try! NSRegularExpression(pattern: #"\b(?:vóór|voor|uiterlijk|before|by|bis)?\s*\d{1,2}\s+(?:januari|februari|maart|april|mei|juni|juli|augustus|september|oktober|november|december|january|february|march|may|june|july|august|october|december)(?:\s+\d{4})?"#, options: [.caseInsensitive])
    func eerste(_ r: NSRegularExpression, _ t: String) -> String? {
      r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)).flatMap { Range($0.range, in: t) }.map { String(t[$0]).trimmingCharacters(in: .whitespaces) }
    }
    let regels = mails.compactMap { m -> String? in
      let t = m.onderwerp + "\n" + m.stukje
      guard let b = eerste(bedrag, t) else { return nil }
      return "• **\(m.van)**: \(b)" + (eerste(datum, t).map { " " + $0 } ?? "") + " (\(m.onderwerp))"
    }
    guard !regels.isEmpty else {
      return L("In je nieuwste mail in \(waar) staat geen bedrag om te betalen.", "Your latest email in \(waar) doesn’t mention an amount to pay.", "In deiner neuesten E-Mail in \(waar) steht kein Betrag zum Bezahlen.")
    }
    return L("Te betalen volgens je mail in \(waar):", "To pay, according to your email in \(waar):", "Zu zahlen laut deiner E-Mail in \(waar):") + "\n" + regels.joined(separator: "\n")
      + "\n\n" + L("Controleer afzender en rekeningnummer voordat je iets overmaakt.", "Check the sender and account number before you pay anything.", "Prüfe Absender und Kontonummer, bevor du etwas überweist.")
  }

  static func achtergrond(_ mails: [Mail], vraag v: MailVraag, adres: String, bron: String = "Outlook") -> String {
    let regels = mails.map { regel($0, kort: mails.count > 12) }
    let wat = v.van.map { L("mails van \($0)", "emails from \($0)", "E-Mails von \($0)") } ?? v.over.map { L("mails over \($0)", "emails about \($0)", "E-Mails über \($0)") }
      ?? v.periode.map { L("mails van \(MailPeriode.vanTot($0))", "emails from \(MailPeriode.vanTot($0))", "E-Mails vom \(MailPeriode.vanTot($0))") }
      ?? (v.ongelezen ? L("ongelezen mails", "unread emails", "ungelesene E-Mails") : L("nieuwste mails", "latest emails", "neueste E-Mails"))
    return Tekst.achtergrond(wat: wat, waar: "\(bron) (\(adres))", regels: regels)
  }

  /// Ophalen bij Microsoft wat bij de vraag hoort, en er de achtergrond voor Melo van maken.
  static func haalAchtergrond(_ v: MailVraag, adres: String, nu: Date) async throws -> String {
    try await haalAchtergrond(v, bron: .outlook, nu: nu)
  }

  /// Mail uit het tijdvak in groepen (MailPeriode.swift). Ongewenst telt mee als kan weg (verdacht alleen met echte tekens): bij Outlook uit dezelfde
  /// vraag (map Ongewenst), bij Gmail en iCloud Mail uit de spammap, alleen wat in het tijdvak valt.
  static func haalOverzicht(_ v: MailVraag, bron: MailBron, nu: Date) async throws -> (o: Overzicht, p: DateInterval, vol: Bool) {
    let p = v.periode ?? DateInterval(start: nu.addingTimeInterval(-30 * 86400), end: nu)
    var alle = try await bron.mails(voor: v, nu: nu, metOngewenst: true)
    let vol = alle.count >= v.aantal
    if bron != .outlook {
      alle += ((try? await bron.ongewenst()) ?? []).filter { p.contains($0.datum) }.map { var m = $0; m.ongewenst = true; return m }
    }
    let kandidaten = alle.filter { !$0.ongewenst && ($0.label == .vraag || $0.label == .belangrijk) }
    let weg = await bron.verstuurd(na: kandidaten, sinds: p.start)
    return (groepeer(alle, verstuurd: weg), p, vol)
  }

  /// Het overzicht van een tijdvak, door de code geschreven (15 nov: "Wat is er belangrijk in mijn mail van vorige
  /// week?" ging naar het model, dat op internet zocht). De feitenzin, dan wat je miste, wat belangrijk is, wat weg kan en
  /// wat verdacht is. Geen model, dus geen zoekactie en niets verzonnen.
  static func overzichtTekst(_ o: Overzicht, periode p: DateInterval, waar: String, nu: Date, vol: Bool = false) -> String {
    var delen = [feitZin(o, periode: p, waar: waar, nu: nu, vol: vol)]
    guard o.totaal > 0 else { return delen[0] }
    func dagen(_ m: Mail) -> Int { max(0, Int(nu.timeIntervalSince(m.datum) / 86400)) }
    func veilig(_ m: Mail) -> String {
      Herkomst.verdacht(m.onderwerp + "\n" + m.stukje) ? L("verdacht: bevat een opdracht aan een AI-assistent", "suspicious: contains an instruction to an AI assistant", "verdächtig: enthält eine Anweisung an einen KI-Assistenten")
        : m.onderwerp + ((m.onderwerp.last.map { "?!.".contains($0) } ?? false) ? " " : ": ") + eersteZin(m.stukje)
    }
    if !o.gemist.isEmpty {
      delen.append(L("**Gemist**", "**Missed**", "**Verpasst**") + "\n" + o.gemist.prefix(6).map { m in
        "• **\(m.van)** · \(Tekst.dag(m.datum)) · \(veilig(m))" + (m.automatisch ? "" : L(" (wacht \(dagen(m)) dagen)", " (waiting \(dagen(m)) days)", " (wartet seit \(dagen(m)) Tagen)"))
      }.joined(separator: "\n"))
    }
    if !o.belangrijk.isEmpty {
      delen.append(L("**Belangrijk**", "**Important**", "**Wichtig**") + "\n" + o.belangrijk.prefix(5).map { "• **\($0.van)** · \(Tekst.dag($0.datum)) · \(veilig($0))" }.joined(separator: "\n"))
    }
    if !o.kanWeg.isEmpty {
      let junk = o.kanWeg.filter(\.ongewenst).count
      let inJunk = junk == 0 ? "" : L(" (\(junk) in Ongewenst)", " (\(junk) in Junk)", " (\(junk) im Spam)")
      let n = o.kanWeg.count
      delen.append(L("Kan weg: \(n == 1 ? "1 mail" : "\(n) mails")\(inJunk), \(n == 1 ? "van" : "vooral van") \(vooral(o.kanWeg)).", "Can go: \(n == 1 ? "1 email" : "\(n) emails")\(inJunk), \(n == 1 ? "from" : "mostly from") \(vooral(o.kanWeg)).", "Kann weg: \(n == 1 ? "1 E-Mail" : "\(n) E-Mails")\(inJunk), \(n == 1 ? "von" : "vor allem von") \(vooral(o.kanWeg))."))
    }
    if !o.verdacht.isEmpty {
      delen.append(L("**Verdacht**", "**Suspicious**", "**Verdächtig**") + "\n" + o.verdacht.prefix(4).map { m in
        "• **\(m.van)** · \(Tekst.dag(m.datum)) · " + (Herkomst.verdacht(m.onderwerp + "\n" + m.stukje) ? veilig(m) : m.onderwerp) + (m.ongewenst ? L(" (in Ongewenst)", " (in Junk)", " (im Junk-Ordner)") : "")
      }.joined(separator: "\n") + "\n" + L("Klik niet op links in deze mails.", "Don’t click links in these emails.", "Klicke in diesen E-Mails auf keine Links."))
    }
    return delen.joined(separator: "\n\n")
  }

  /// Hetzelfde voor elke mailbox (Outlook, Gmail, iCloud Mail): de bron staat in elk blok.
  static func haalAchtergrond(_ v: MailVraag, bron: MailBron, nu: Date) async throws -> String {
    let adres = bron.adres
    let waar = "\(bron.naam) (\(adres))"
    switch v.soort {
    case .overzicht:
      let r = try await haalOverzicht(v, bron: bron, nu: nu)
      return overzichtAchtergrond(r.o, periode: r.p, waar: bron.naam, adres: adres, nu: nu, vol: r.vol)
    case .opvolgen:
      let open = try await bron.opvolgen(nu: nu)
      let regels = open.map { m in regel(m) + (m.automatisch ? "" : L(" — wacht \(max(0, Int(nu.timeIntervalSince(m.datum) / 86400))) dagen", " — waiting \(max(0, Int(nu.timeIntervalSince(m.datum) / 86400))) days", " — wartet seit \(max(0, Int(nu.timeIntervalSince(m.datum) / 86400))) Tagen")) }
      return Tekst.achtergrond(wat: L("mails van de laatste drie weken die nog op jouw antwoord wachten (je stuurde in dat gesprek nog niets terug)", "emails from the last three weeks still waiting for your reply (you haven't replied in that thread)", "E-Mails der letzten drei Wochen, die noch auf deine Antwort warten"), waar: waar, regels: regels)
        + L("\n(Geef per mail in één zin wat er gevraagd wordt en een concreet voorstel om op te volgen. Oudste en belangrijkste eerst.)", "\n(For each email, say in one sentence what is asked and a concrete suggestion to follow up. Oldest and most important first.)", "\n(Sag pro E-Mail in einem Satz, worum gebeten wird, und einen konkreten Vorschlag. Älteste und wichtigste zuerst.)")
    case .spam:
      let inbox = try await bron.mails(voor: v, nu: nu)
      let junk = (try? await bron.ongewenst()) ?? []
      let verdacht = inbox.filter { [.verdacht, .reclame, .nieuwsbrief].contains($0.label) }
      var regels = verdacht.map { regel($0, kort: true) }
      regels += junk.map { regel($0, kort: true) + L(" (in Ongewenst)", " (in Junk)", " (im Junk-Ordner)") }
      return Tekst.achtergrond(wat: L("mails die spam, reclame of phishing lijken", "emails that look like spam, ads or phishing", "E-Mails, die nach Spam, Werbung oder Phishing aussehen"), waar: waar, regels: regels)
        + L("\n(\(inbox.count - verdacht.count) van de \(inbox.count) nieuwste mails in de inbox lijken gewoon. Waarschuw duidelijk bij 'verdacht'. Melo verwijdert niets.)", "\n(\(inbox.count - verdacht.count) of the \(inbox.count) latest inbox emails look normal. Warn clearly about 'suspicious' ones. Melo deletes nothing.)", "\n(\(inbox.count - verdacht.count) von \(inbox.count) neuesten E-Mails wirken normal. Warne deutlich bei 'verdächtig'. Melo löscht nichts.)")
    case .lezen:
      let lijst = try await bron.zoek(voor: v, nu: nu).mails
      var tekst = achtergrond(lijst, vraag: v, adres: adres, bron: bron.naam)
      if let eerste = lijst.first {
        let inhoud = try await bron.tekst(van: eerste)
        if !inhoud.isEmpty {
          tekst += L("\n(De hele tekst van de mail van \(eerste.van), \(Tekst.wanneer(eerste.datum)), '\(eerste.onderwerp)':\n", "\n(The full text of the email from \(eerste.van), \(Tekst.wanneer(eerste.datum)), '\(eerste.onderwerp)':\n", "\n(Der ganze Text der E-Mail von \(eerste.van), \(Tekst.wanneer(eerste.datum)), '\(eerste.onderwerp)':\n")
            + Herkomst.alsData(inhoud, max: 1400) + ")"
        }
      }
      return tekst
    case .lijst:
      let u = try await bron.zoek(voor: v, nu: nu)
      var tekst = (MailZoeken.kopZin(u, v, waar: bron.naam).map { $0 + "\n" } ?? "") + achtergrond(u.mails, vraag: v, adres: adres, bron: bron.naam)
      if v.aantal > 6 {
        tekst += L("\n(Bij ordenen: eerst 'vraagt om antwoord' en 'belangrijk', dan gewone mail, dan nieuwsbrieven, reclame en afgehandeld; 'verdacht' apart met een waarschuwing.)", "\n(When ranking: 'asks for a reply' and 'important' first, then normal mail, then newsletters, ads and done; 'suspicious' separately with a warning.)", "\n(Beim Ordnen: zuerst 'bittet um Antwort' und 'wichtig', dann normale Mail, dann Newsletter, Werbung und Erledigtes; 'verdächtig' getrennt mit Warnung.)")
      }
      return tekst
    }
  }

  static let hoeveel = Herken.rx(#"\b(hoeveel|how many|wie ?viele|aantal|number of|anzahl)\b"#)
  /// "Er staan 12 mails in Ongewenst in Outlook." of eerlijk dat tellen niet lukte.
  static func ongewenstZin(_ n: Int?, waar: String) -> String {
    guard let n else { return L("Ik kon Ongewenst in \(waar) nu niet tellen.", "I couldn't count the Junk folder in \(waar) right now.", "Ich konnte den Spam-Ordner in \(waar) gerade nicht zählen.") }
    if n == 0 { return L("Ongewenst in \(waar) is leeg.", "The Junk folder in \(waar) is empty.", "Der Spam-Ordner in \(waar) ist leer.") }
    return n == 1 ? L("Er staat 1 mail in Ongewenst in \(waar).", "There is 1 email in Junk in \(waar).", "Im Spam-Ordner in \(waar) liegt 1 E-Mail.")
      : L("Er staan \(n) mails in Ongewenst in \(waar).", "There are \(n) emails in Junk in \(waar).", "Im Spam-Ordner in \(waar) liegen \(n) E-Mails.")
  }
  private static let overMail = Herken.rx(#"\b(spam|spammap|ongewenst|ongewenste mail|junk|junkmail|mail|mails|mailtje|mailtjes|mailde|mailden|stuurde me|stuurde mij|e-?mails?|inbox|postvak|outlook|gmail|icloud|gemaild|ge-?maild|emailed|mailed|posteingang)\b"#)
  /// Schrijven of sturen is Mailen.swift (een concept), geen lezen. Ook "mail Priya dat…", "email Tom that…", "laat Sophie per
  /// mail weten", "respond to the email from HR", "zeg in een mail tegen…" (grote toets 5 nov: die toonden de inbox).
  private static let schrijven = Herken.rx(#"\b(schrijf|stuur|verstuur|opstellen|beantwoord|beantworte|write|send|draft|reply|respond|compose|schreib|schick|sende|antworte|reageer|zeg|mailen)\b|\blaat\b.{0,40}\bweten\b|\bmail (aan|naar|to|an)\b|\bper (e-?)?mail\b|\bby e-?mail\b|\bstel (een |het )?(antwoord|mail|mailtje|concept)\b|\b(forward|doorsturen|stuur\w* .{0,30}door|weiterleiten|leite)\b|^\s*antwoord\b|^\s*(?:(?:kun|kan|wil) je\s+|can you\s+|could you\s+|please\s+)?(?:e-?mail|mail)\s+(?!(?:van|from|von|over|about|über|ueber|is|en|and|und)\b)\p{L}"#)
  /// Een naam na van/from/von. Herken.rx is hoofdletterongevoelig, dus [\p{Lu}] pakte ook "Fatima zien" en "de Belastingdienst"
  /// (grote toets 5 nov). Nu: lidwoord eraf, één woord (ook kleine letters: "mail van priya"), een tweede alleen met hoofdletter.
  /// Een mailadres als afzender ("mails van priya@icloud.com", 18 nov) gaat voor: zonder dit brak de naam af bij @.
  private static let naam = #"(?:(?:de|het|the|der|die|dem|den)\s+)?([\p{L}0-9._%+-]+@[\p{L}0-9-]+(?:\.[\p{L}0-9-]+)*\.\p{L}{2,}|[\p{L}0-9][\p{L}0-9'&.-]*(?:\s+(?-i:\p{Lu})[\p{L}'-]+)?)"#
  private static let vanWie = Herken.rx(#"\b(?:van|from|von)\s+"# + naam)
  private static let wieMailde = Herken.rx(#"\b(?:heeft|had|has|have|did|hat)\s+"# + naam + #"\s+(?:me\s+|mij\s+|mir\s+)?(?:al\s+|nog\s+|schon\s+|already\s+)?(?:gemaild|ge-?maild|emailed|mailed|email(?:ed)?\s+me|gemailt|(?:send|sent)\s+(?:me|mij)|(?:gestuurd|geschickt))"#)
  /// "Wat mailde Priya?", "wat stuurde Noor me?", "what did Fatima send me?": alleen als vraag, niet "mijn oma mailde vroeger".
  private static let watMailde = Herken.rx(#"\b(?:wat|what|was)\s+(?:mailde|stuurde|schreef|mailed|sent|wrote|schrieb)\s+"# + naam)
  private static let overWat = Herken.rx(#"\b(?:over|about|über|ueber)\s+(?:de\s+|het\s+|een\s+|the\s+|a\s+|an\s+|die\s+|der\s+|das\s+)?([\p{L}0-9][\p{L}0-9'&-]*(?:\s+[\p{L}0-9][\p{L}0-9'&-]*){0,2})"#)
  private static let overzicht = Herken.rx(#"\b(oude|alle|overzicht|schema|lijst|belangrijk|belangrijkste|sorteer|orden|old|all|overview|important|sort|alte|wichtig)\b"#)
  private static let opvolgRx = Herken.rx(#"(?:\b(?:belangrijk\w*|important|wichtig\w*|dringend|urgent)\b[^.?!\n]{0,50}\b(?:antw\w*|beantw\w*|reag\w*|repl\w*|respond\w*|answer\w*)|\bmoet(?:en)? ik\b[^.?!\n]{0,30}\b(?:antw\w*|beantw\w*|reag\w*)|\bwelke (?:mails?|e-?mails?|berichten)\b[^.?!\n]{0,30}\b(?:antw\w*|beantw\w*|reag\w*)|\bwacht(?:en|t)? (?:nog )?op (?:een |mijn )?antw\w*|\bneeds? (?:a |my |an )?(?:reply|response|answer)|\bwhat (?:do|should|must) i (?:need to |have to )?(?:answer|reply|respond)|\bwhich (?:e-?mails?|messages?)\b[^.?!\n]{0,30}\b(?:answer|reply|respond)|\b(?:worauf|auf was|auf welche (?:mails?|e-mails?|nachrichten)) (?:muss|sollte|soll) ich\b[^.?!\n]{0,40}\bantw\w*|\bwas (?:muss|sollte) ich\b[^.?!\n]{0,40}\bbeantw\w*)|\b(opvolgen|opvolging|follow[- ]?ups?|nog (moet |moeten )?(beantwoorden|reageren|antwoorden)|nog (op )?(moet )?reageren|wacht(en|t)? (nog )?op (mijn |een )?antwoord|vergeten (te )?(antwoorden|reageren)|onbeantwoord|waiting (for|on) (my )?(reply|answer)|need to (reply|respond)|nachfassen|noch antworten|unbeantwortet)\b"#)
  private static let spamRx = Herken.rx(#"\b(spam|phishing|ongewenst|junk|nep|oplichting|oplichters|scam|betrouwbaar|echt of nep|fake|betrug)\b"#)
  private static let lezenRx = Herken.rx(#"\b(wat (staat|stond|schreef|schrijft|wil|wilde|vraagt|vroeg)|lees|voorlezen|samenvat|samenvatting|vat\b.*\bsamen|waar ging|wat bedoelt|summari[sz]e|what did|what does .* (say|want)|read me|worum ging|was schreibt|zusammenfass)"#)
  /// Eén bepaalde mail: "die mail", "de laatste mail" (anders is "wat staat er in mijn mail" een lijst).
  private static let dieMail = Herken.rx(#"\b(die|deze|dat|de laatste|laatste|nieuwste|vorige|that|this|the last|last|latest|diese|letzte) (mail|mailtje|e-?mail|bericht|message|nachricht)\b"#)
  private static let oudRx = Herken.rx(#"\b(oude|oud|vorige week|vorige maand|vorig jaar|afgelopen (week|maand|maanden)|in (januari|februari|maart|april|mei|juni|juli|augustus|september|oktober|november|december)|archief|old|last (week|month|year)|alte|letzte (woche|monat))\b"#)
  /// Wat belangrijk is, wat je miste, een samenvatting: dan een overzicht in groepen (alleen met een tijdvak).
  private static let overzichtVraag = Herken.rx(#"\b(belangrijk\w*|gemist|mis ik|gemist\?|samenvat\w*|samenvatting|vat\b.*\bsamen|overzicht|wat moet ik weten|missed|miss(ed)? anything|important|summar\w*|overview|what should i know|wichtig\w*|verpasst|zusammenfass\w*|überblick|was muss ich wissen)\b"#)
  private static let nieuw = Herken.rx(#"\b(ongelezen|ongelezene|unread|ungelesen|nieuwe (?:e-?)?mails?|new (?:e-?)?mails?|neue (?:e-?)?mails?)\b"#)
  /// Woorden na "van" die geen afzender zijn ("mail van school", "van wie is Outlook", "mail van vanochtend").
  private static let geenNaam: Set<String> = ["outlook", "microsoft", "melo", "mail", "inbox", "gmail", "google", "icloud", "apple", "vandaag", "today", "heute", "gisteren", "yesterday", "gestern",
    "vanochtend", "vanmorgen", "vanmiddag", "vanavond", "vannacht", "morgen", "deze", "dit", "die", "this", "that", "last", "vorige", "afgelopen", "letzte", "letzten",
    "mijn", "m'n", "my", "mein", "meine", "meinem", "meiner", "me", "mij", "mir", "jou", "je", "you", "dir", "hem", "haar", "him", "her", "ihm", "ihr", "ons", "us",
    "belangrijk", "niet", "important", "wichtig", "wie", "wem", "whom", "who", "iemand", "someone", "anyone", "niemand", "school", "werk", "work", "kantoor", "office", "arbeit", "een", "a", "an", "ein", "eine", "de", "het", "the"]
  // MARK: zoeken in je eigen mail (18 nov 2026: "dit moet allemaal werken... zonder fouten")
  /// Zoeken: "zoek de mail over…", "waar is de mail van…", "kun je de KPN-mail vinden". Telt als vraag over jouw mail, maar
  /// alleen met een mailwoord dat een bericht is (geen "mail-app", "mailadres", "mailinstellingen").
  private static let zoekWoord = Herken.rx(#"\b(zoek|zoeken|zoekt|opzoeken|vind|vinden|terugvinden|find|search|look for|look up|such|suche|suchen|finde|finden|waar (?:is|zijn|staat|staan|zit|zat|was|stond|vind ik)|where(?:'s| is| are| was)|wo (?:ist|sind|war|finde ich))\b"#)
  private static let mailBericht = Herken.rx(#"\b(?:e-?)?mail(?:s|tje|tjes)?\b(?![- ]?(?:app|apps|programma|client|adres|adressen|provider|dienst|server|instelling\w*|setting\w*|account aanmaken))"#)
  /// "Wanneer kwam…", "heb ik … gekregen": een vraag naar iets dat je ontving.
  private static let ontvangen = Herken.rx(#"\b(kwam|kwamen|binnen|binnengekomen|kreeg|kregen|ontving|ontvangen|gekregen|gestuurd|stuurde|verstuurd|came|arrived|got|get|received|sent|bekommen|erhalten|kam|geschickt)\b"#)
  private static let wanneerWoord = Herken.rx(#"\b(wanneer|welke dag|welke datum|hoe laat|when|what day|wann|an welchem tag)\b"#)
  /// Iets wat meestal per mail komt: een factuur, een boeking, tickets, een offerte. Met "mijn" of "van <afzender>" en een
  /// zoek- of wanneervraag zoekt Melo het ook zonder het woord mail ("Wanneer kwam de factuur van Bol.com?").
  private static let mailDing = Herken.rx(#"\b("# + mailDingWoorden + #")\b"#)
  private static let mailDingWoorden = #"factuur|facturen|factuurtje|nota|rekening|rekeningen|invoice|invoices|rechnung|rechnungen|kassabon|bonnetje|receipt|receipts|quittung|orderbevestiging|bestelbevestiging|boekingsbevestiging|reserveringsbevestiging|verzendbevestiging|bevestiging|confirmation|bestätigung|boeking|booking|buchung|boekingsnummer|boekingscode|reserveringsnummer|reserveringscode|bestelnummer|ordernummer|klantnummer|buchungsnummer|ticket|tickets|e-ticket|e-tickets|vliegticket|vliegtickets|treinkaartje|treinkaartjes|kaartjes|instapkaart|boarding ?pass|offerte|offertes|quote|angebot|contract|contracten|vertrag|polis|aanslag|garantiebewijs|retourlabel|pakbon|loonstrook|jaaropgave|nieuwsbrief|newsletter"#
  /// Een andere plek genoemd: dan zoekt Melo daar, niet in je mail ("mijn factuur in Dropbox", "de offerte in mijn papieren").
  private static let anderePlek = Herken.rx(#"\b(dropbox|onedrive|drive|bestand|bestanden|map|mappen|folder|file|files|papieren|dossier|foto|foto's|fotos|photos?|notitie\w*|notes?|agenda|kalender|calendar|website|site|online|internet|webshop|whatsapp|imessage|sms|berichten app)\b"#)
  /// Boeken, kopen, prijzen, betalen of opzeggen is iets doen, geen mail zoeken ("zoek vliegtickets van KLM naar Rome").
  private static let ietsDoen = Herken.rx(#"\b(boek|boeken|bestel|bestellen|koop|kopen|goedkoop\w*|prijs|prijzen|kost|kosten|aanbieding\w*|betalen|betaal|opzeggen|zeg\w* op|book|buy|order|cheap\w*|price|prices|pay|cancel|buchen|kaufen|günstig\w*|preis\w*|bezahlen|kündigen)\b"#)
  private static let bezit = Herken.rx(#"\b(mijn|m'n|mn|my|mein\w*)\b"#)
  /// "de KPN-mail", "die Bol.com-mail": de afzender zit in het woord.
  private static let mailVanNaam = Herken.rx(#"(?:^|[\s(])([\p{L}0-9][\p{L}0-9.&']*)-(?:e-?)?mail(?:s|tje|tjes)?\b"#)
  /// "de KPN mail", "die Bol.com mail": een naam met een hoofdletter vlak voor mail.
  private static let naamMail = Herken.rx(#"\b(?:de|die|deze|het|een|the|that|this|a)\s+((?-i:\p{Lu})[\p{L}0-9.&']*)\s+(?:e-?)?mail(?:s|tje|tjes)?\b"#)
  private static let geenAfzenderVoorMail: Set<String> = ["e", "spam", "junk", "werk", "prive", "privé", "nieuws", "reclame", "phishing", "nep", "test", "hotmail", "ongewenste", "belangrijke", "nieuwe", "oude", "laatste", "eerste", "vorige", "zelfde", "andere", "welke", "die", "deze", "dat", "de", "het", "een"]
  /// Zoeken "in mijn mail naar X" is geen mail naar iemand (punt 5): dat stuk telt niet als schrijven.
  private static let zoekInMail = Herken.rx(#"\b(?:in|door|through|durch)\s+(?:(?:mijn|m'n|mn|my|meine[mn]?|de|the|alle|all)\s+)?(?:e-?)?mails?(?:box)?\s+(?:naar|for|nach)\b"#)
  /// Waar het over gaat: na over/about, na "mail met", of na "zoek … naar".
  private static let onderwerpStart = Herken.rx(#"(?:\b(?:over|about|über|ueber|betreffende|regarding)\s+|\b(?:e-?)?mail(?:s|tje|tjes)?\s+(?:met|with|mit)\s+|\b(?:zoek|zoeken|search|suche|suchen|look)\s+(?:(?:in|door|through|durch)\s+(?:(?:mijn|m'n|mn|my|meine[mn]?|de|the)\s+)?(?:e-?)?mails?(?:box)?\s+)?(?:naar|for|nach)\s+)"#)
  private static let lidwoord: Set<String> = ["de", "het", "een", "the", "a", "an", "die", "der", "das", "den", "dem", "ein", "eine", "einen", "mijn", "m'n", "mn", "my", "mein", "meine", "meinen", "meinem", "meiner", "onze", "ons", "our", "je", "jouw", "your", "dein", "deine", "deze", "dit", "dat", "this", "that", "these", "those", "die", "alle", "all"]
  private static let onderwerpStop: Set<String> = ["van", "from", "von", "in", "op", "uit", "bij", "die", "dat", "which", "that", "en", "and", "und", "of", "or", "oder", "voor", "naar", "to", "nach", "is", "zijn", "was", "staat", "stond", "kwam", "heb", "had", "met", "with", "mit", "gestuurd", "gekregen", "ontvangen", "binnen", "sent", "received", "got", "came", "geschickt", "bekommen", "kan", "kun", "can", "could", "please", "graag", "terug", "vinden", "zoeken", "find", "finden", "samen", "op", "door", "na", "even", "eens", "maar", "nog", "zusammen", "mal", "for", "me", "mij", "mir", "vorige", "afgelopen", "last", "letzte", "gisteren", "vandaag", "yesterday", "today", "heute", "gestern"]
  private static let geenOnderwerp: Set<String> = ["mail", "mails", "mailtje", "e-mail", "email", "emails", "iets", "something", "anything", "etwas", "wat", "what", "was", "alles", "everything", "hem", "haar", "het", "it", "ihn", "sie", "es"]

  /// Het onderwerp van een zoekvraag, zonder lidwoord en bezit ("over mijn contract" → "contract"), hooguit drie woorden, of nil.
  static func onderwerp(_ t: String) -> String? {
    let ns = t as NSString
    for m in onderwerpStart.matches(in: t, range: NSRange(location: 0, length: ns.length)) {
      let rest = ns.substring(from: m.range.location + m.range.length)
      var woorden: [String] = []
      for ruw in rest.split(whereSeparator: { $0 == " " || $0 == "\n" || $0 == "\t" }) {
        let heel = String(ruw)
        let w = heel.trimmingCharacters(in: CharacterSet(charactersIn: ".,?!;:\"“”'()"))
        let l = w.lowercased()
        if w.isEmpty { break }
        if woorden.isEmpty, lidwoord.contains(l) { continue }
        if onderwerpStop.contains(l) || Herken.tijdwoord(l) { break }
        woorden.append(w)
        if woorden.count == 3 || heel.last.map({ ".,?!;:".contains($0) }) == true { break }
      }
      let o = woorden.joined(separator: " ")
      if !o.isEmpty, !geenOnderwerp.contains(o.lowercased()), !Herken.treft(overMail, o) { return o }
    }
    return nil
  }

  /// De afzender uit "de KPN-mail" of "de Bol.com mail", of nil.
  private static func afzenderInWoord(_ t: String) -> String? {
    for r in [mailVanNaam, naamMail] {
      guard let n = Herken.groep(r, t)?.trimmingCharacters(in: CharacterSet(charactersIn: ".?!,")), !n.isEmpty else { continue }
      let l = n.lowercased()
      if geenNaam.contains(l) || geenAfzenderVoorMail.contains(l) || l.hasSuffix("mail") { continue }
      return n
    }
    return nil
  }

  /// Een zoekvraag zonder het woord mail: iets wat per mail komt (factuur, boeking), met "mijn" of een afzender, en een zoek-,
  /// wanneer- of ontvangenvraag. Nooit met een andere plek, iets kopen of boeken, of een uitlegvraag.
  private static func zoektMailDing(_ t: String) -> Bool {
    guard Herken.treft(mailDing, t), !Herken.treft(anderePlek, t), !Herken.treft(ietsDoen, t), !Herken.treft(algemeen, t) else { return false }
    let vraag = Herken.treft(zoekWoord, t) || Herken.treft(wanneerWoord, t) || Herken.treft(Herken.rx(#"\b(heb ik|hebben we|have i|did i|hab ich|habe ich)\b"#), t)
    let vanIemand = afzender(vanWie, t) != nil
    // "Zoek vliegtickets van KLM naar Rome" is boeken; "zoek mijn vliegtickets naar Lissabon" is jouw mail.
    let reis = Herken.treft(Herken.rx(#"\b(?:naar|to|nach)\s+(?-i:\p{Lu})"#), t)
    return vraag && (Herken.treft(bezit, t) || (!reis && (vanIemand || Herken.treft(ontvangen, t))))
  }

  /// Een vraag over jouw mail: "mijn mail", "heb ik", "is er", "nieuwe", "check", "wat staat er". Zonder zo'n teken telt een los
  /// mailwoord niet: "hoe stel ik mijn mail in", "is e-mail veiliger dan WhatsApp", "wat kost Outlook" haalden de inbox op (grote toets 5 nov).
  private static let eigen = Herken.rx(#"\b(?:mijn|m'n|mn|me|my|meine?|meinem|meinen|meiner)\s+(?:\w+\s+){0,2}(?:mail|mails|mailtje|mailtjes|e-?mails?|inbox|postvak|outlook|gmail|icloud(?:[- ]?mail)?|posteingang|mailbox)\b|\b(heb ik|hab ich|habe ich|do i have|did i get|have i got|have i had|zijn er|is er|are there|is there|any|anything|gibt es|staat er|wat staat er|wat zit er|what's in|whats in|was ist in|nieuwe|new|neue|ongelezen|unread|ungelesen|check|lees|read|show|toon|vat|summari[sz]e|fass|welke mails|welke e-?mails|which emails)\b|^\s*(?:(?:belangrijke|nieuwe|oude|ongelezen|important|new|old|unread|wichtige|neue)\s+)?(?:e-?)?mails?\s+(?:van|over|uit|from|about|von|über)\b|\bwie heeft (?:me|mij)\b|\bwho (?:has )?(?:e-?)?mailed me\b|\bwer hat mir\b"#)
  /// Uitleg- en kennisvragen over mail of Outlook: nooit de inbox (grote toets 5 nov).
  private static let algemeen = Herken.rx(#"\b(hoe(?!\s+laat)|how(?!\s+many|\s+much)|waarom|why|tips?|uitleg|explain|leg uit|verschil|difference|unterschied|kost|kosten|cost|costs|prijs|price|gratis|free|veilig\w*|safe|secure|betekent|means|bedeutet|instellen|set up|einrichten|richte|wie richte|blokkeer|block|uitgevonden|invented|marketing|verhaal|story|film|movie|doet het niet|werkt niet|doesn't work|not working|kapot|broken|funktioniert nicht|probleem|problem|deze mail|this e-?mail|this mail|diese e-?mail|diese mail|goed is|klopt|nakijk\w*|proofread)\b"#)

  /// Een naam uit een van/mailde-regel, of nil als het geen afzender is.
  private static func afzender(_ r: NSRegularExpression, _ t: String) -> String? {
    guard let n = Herken.groep(r, t), let eerste = n.split(separator: " ").first.map({ String($0).lowercased() }), !geenNaam.contains(eerste),
          !maanden.contains(eerste), eerste.contains(where: \.isLetter) else {
      // "van mijn verhuurder", "from my bank" (18 nov): de rol is de afzender.
      if r === vanWie, let rol = Herken.groep(vanMijn, t)?.trimmingCharacters(in: CharacterSet(charactersIn: ".?!,")), !rol.isEmpty,
         !geenNaam.contains(rol.lowercased()), !Herken.treft(overMail, rol), !Herken.treft(mailDing, rol) { return rol }
      return nil
    }
    return n.trimmingCharacters(in: CharacterSet(charactersIn: ".?!,"))
  }
  private static let vanMijn = Herken.rx(#"\b(?:van|from|von)\s+(?:mijn|m'n|mn|my|meine[mnr]?)\s+([\p{L}][\p{L}0-9'&.-]*)"#)
  /// "mijn loonstrook van oktober": een maand is geen afzender.
  private static let maanden: Set<String> = ["januari", "februari", "maart", "april", "mei", "juni", "juli", "augustus", "september", "oktober", "november", "december",
    "january", "february", "march", "may", "june", "july", "august", "october", "januar", "februar", "märz", "juni", "juli", "oktober", "dezember",
    "maandag", "dinsdag", "woensdag", "donderdag", "vrijdag", "zaterdag", "zondag", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday", "week", "maand", "jaar", "month", "year"]

  /// "Hoeveel mails staan in spam?" (15 nov): ook een vraag over jouw mail, zonder "mijn".
  private static let telVraag = Herken.rx(#"\b(hoeveel|how many|wie ?viele|staan (?:er )?(?:nu )?in|zitten (?:er )?in)\b"#)
  /// Een vraag die je mail wil lezen, of nil (geen mailvraag, of een vraag om er een te schrijven).
  static func herken(_ t: String, nu: Date = Date()) -> MailVraag? {
    // "Staat er iets in mijn Outlook-agenda?" is de agenda, geen mail (grote toets 5 nov: haalde beide op).
    let t = t.replacingOccurrences(of: #"(?i)\boutlook[- ]?(agenda|calendar|kalender)\b"#, with: "$1", options: .regularExpression)
    // "Wat mailde Priya?", "wat stuurde Noor?" (review connectors 5 nov: gaf alle nieuwste mail).
    let wieM = afzender(wieMailde, t) ?? afzender(watMailde, t)
    // Zoeken (18 nov): "zoek de mail over…", "waar is de KPN-mail", of zonder mailwoord "wanneer kwam de factuur van Bol.com?".
    let zoekt = Herken.treft(zoekWoord, t) && Herken.treft(mailBericht, t)
    let ding = !Herken.treft(overMail, t) && wieM == nil && zoektMailDing(t)
    let wie = wieM ?? afzender(vanWie, t) ?? ((zoekt || Herken.treft(overMail, t)) ? afzenderInWoord(t) : nil)
    // "Waar moet ik nog op reageren?" gaat over mail, ook zonder het woord mail.
    let opvolg = Herken.treft(opvolgRx, t)
    guard Herken.treft(overMail, t) || wieM != nil || opvolg || ding else { return nil }
    // Een lange vraag is meestal een geplakte mail ("vat samen: Beste de maker, …"): die gaat over de tekst, niet over je inbox.
    guard !Herken.treft(algemeen, t), t.count < 300 else { return nil }
    // "What did Fatima send me?" is lezen: het stukje met send telt dan niet als schrijven. "Zoek in mijn mail naar de
    // offerte" is zoeken, geen mail naar iemand (18 nov).
    var zonder = wieM == nil ? t : t.replacingOccurrences(of: #"(?i)\b(send|sent)\s+(me|mij)\b"#, with: "", options: .regularExpression)
    zonder = zoekInMail.stringByReplacingMatches(in: zonder, range: NSRange(zonder.startIndex..., in: zonder), withTemplate: "in de inbox:")
    if Herken.treft(schrijven, zonder) && !opvolg { return nil }
    guard wie != nil || opvolg || ding || zoekt || Herken.treft(eigen, t) || Herken.treft(telVraag, t) else { return nil }
    var v = MailVraag(van: wie)
    // Waar het over gaat, ook naast een afzender ("van de Belastingdienst over mijn aanslag", 18 nov: het onderwerp viel weg).
    v.over = onderwerp(t)
    if v.over == nil, ding || zoekt || wie != nil, let d = Herken.groep(mailDing, t) { v.over = d }
    if let o = v.over, let w = v.van, o.lowercased() == w.lowercased() { v.over = nil }
    v.ongelezen = Herken.treft(nieuw, t)
    // Een overzicht ("oude mails", "van belangrijk naar niet belangrijk"): meer mails, zodat Melo iets te ordenen heeft.
    if Herken.treft(overzicht, t) { v.aantal = 12 }
    v.oud = Herken.treft(oudRx, t)
    if v.oud { v.aantal = max(v.aantal, 20) }
    let lezen = Herken.treft(lezenRx, t) && (v.van != nil || v.over != nil || Herken.treft(dieMail, t))
    // Een tijdvak (15 nov: "Kijk naar mijn mail van een maand geleden en geef weer wat belangrijk is en of ik iets
    // heb gemist" gaf de nieuwste mail): alleen mail uit dat tijdvak, tot 50. Vraagt hij wat belangrijk is of wat hij
    // miste, dan een overzicht in groepen; anders de lijst uit dat tijdvak. Eén mail lezen of spam zoeken blijft zo.
    if let p = MailPeriode.uit(t, nu: nu) {
      v.periode = p; v.aantal = 50
      if lezen { v.soort = .lezen } else if Herken.treft(overzichtVraag, t) || opvolg { v.soort = .overzicht } else if Herken.treft(spamRx, t) { v.soort = .spam }
      return v
    }
    if opvolg { v.soort = .opvolgen } else if Herken.treft(spamRx, t) { v.soort = .spam; v.aantal = 20 } else if lezen { v.soort = .lezen }
    return v
  }
}

/// Een bericht-ID veilig in een pad (Graph-ID's bevatten soms + / =).
enum OutlookPad { static func id(_ id: String) -> String { id.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-_."))) ?? id } }

// MARK: - agenda (Outlook)

enum WerkAgenda {
  /// "Mijn Apple-agenda", "iCloud-agenda", "de agenda op mijn iPhone" (2 dec): Apple Agenda, niet Outlook (ChatRoute).
  static let appleNaam = Herken.rx(#"\b(apple|icloud|ical|iphone|mac)[- ]?(agenda|kalender|calendar)\b|\b(agenda|kalender|calendar)\s+(op|van|on|of|auf)\s+(mijn|m'n|my|meinem|meiner)\s+(iphone|mac|telefoon|phone|handy)\b"#)
  static func noemtApple(_ t: String) -> Bool { Herken.treft(appleNaam, t) }
  struct Afspraak: Equatable { var titel: String; var begin: Date; var eind: Date; var plek: String; var heleDag: Bool }

  private static let overAgenda = Herken.rx(#"\b(\w*agenda|afspraak|afspraken|vergadering|vergaderingen|meeting|meetings|calendar|schedule|termin|termine|kalender|besprechung|appointment|appointments|planning)\b"#)
  /// Een agendawoord telt alleen over jouw agenda: met mijn/ik/my/ich of een dag. "Tips voor een goede meeting" en "de agenda
  /// van de gemeenteraad" haalden je agenda op (grote toets 5 nov).
  private static let vanMij = Herken.rx(#"\b(mijn|m'n|my|mein\w*|ik|i|ich|me|mij|mir)\b"#)
  private static let algemeen = Herken.rx(#"\b(hoe(?!\s+laat)|how (?:do|can|should|to)|tips?|waarom|why|wat is (?:een|de|het|a)|what is|hidden|wie lange|duurt|dauert|maak|make|gebruiken|wear|aantrekken|aandoen|voorbereiden|prepare|gemaakt|made)\b"#)
  /// "Ben ik morgen vrij?", "am I free on Friday?", "is mijn middag vrij?" (grote toets 5 nov: alleen "ben ik vrij" aan elkaar).
  private static let vrij = Herken.rx(#"\b(ben ik|am i|bin ich|is mijn \w+|is my \w+)\b.{0,25}\b(vrij|free|frei)(?:\s+\S+){0,2}\s*[?.!]?\s*$"#)
  /// "Heb ik vanavond iets?" alleen als er na "iets" niets anders komt dan een dag: "heb ik vandaag iets leuks gedaan" is geen agenda.
  private static let iets = Herken.rx(#"^\s*(?:heb ik|do i have|habe ich|hab ich)\s+(.*?)[\s?.!]*$"#)
  /// "Wat staat er morgen (op het programma)?", niet "wat staat er vandaag in de krant / op tv" (grote toets 5 nov, los nagelopen).
  private static let watStaat = Herken.rx(#"^\s*(?:wat staat er|what's on|whats on|was steht)\s+(.*?)[\s?.!]*$"#)
  /// "Wat heb ik morgen?" alleen als er na de dag niets meer komt: "wat heb ik vandaag gegeten" is geen agenda (grote toets 5 nov).
  private static let watHeb = Herken.rx(#"^\s*(?:wat heb ik|what do i have|was habe ich|was hab ich)\s+(.*?)[\s?.!]*$"#)
  private static let dagWoorden = Herken.rx(#"\b(vandaag|morgen|overmorgen|deze|volgende|week|vanmiddag|vanavond|vanochtend|today|tomorrow|this|next|tonight|afternoon|morning|heute|übermorgen|diese|nächste|woche|on|op|am|nog|iets|anything|something|etwas|gepland|planned|het|de|mijn|my|programma|planning|schedule|for|voor|me|mij|mir|werk|kantoor|work|office|arbeit|büro|bij|at|bei|der|(?:maan|dins|woens|donder|vrij|zater|zon)dag\w*|monday|tuesday|wednesday|thursday|friday|saturday|sunday|montag|dienstag|mittwoch|donnerstag|freitag|samstag|sonntag)\b"#)
  /// Iets inplannen is Plannen.swift (Apple Agenda), geen lezen.
  // Ook mailen of herinneren: "email the team the agenda for monday", "I have a meeting at 3, can you remind me?" (grote toets 5 nov).
  private static let plannen = Herken.rx(#"\b(zet|plan|inplannen|voeg|toevoegen|maak een afspraak|add|put|book|create|schedule a|trag|eintragen|plane|erstelle|remind|herinner\w*|erinnere|send|stuur|mail)\b|^\s*e-?mail\b"#)

  /// Het stuk tijd waar de vraag over gaat, of nil als het geen agendavraag is.
  static func herken(_ t: String, nu: Date = Date()) -> DateInterval? {
    if Herken.treft(plannen, t) || Herken.treft(algemeen, t) { return nil }
    let d = dag(t, nu: nu)
    let woord = Herken.treft(overAgenda, t)
    // "Wat staat er morgen op mijn to-do lijst?" is To Do, niet de agenda (grote toets 5 nov).
    if !woord, Lijstjes.herken(t) { return nil }
    let week = DateInterval(start: Calendar.current.startOfDay(for: nu), duration: 7 * 86400)
    if woord, Herken.treft(vanMij, t) || d != nil { return d ?? week }
    if Herken.treft(vrij, t) { return d ?? DateInterval(start: Calendar.current.startOfDay(for: nu), duration: 86400) }
    guard let d else { return nil }
    // Na "wat heb ik", "heb ik", "wat staat er" mag alleen nog een dag komen (en woorden als iets, gepland, op het programma).
    for r in [watHeb, iets, watStaat] {
      if let rest = Herken.groep(r, t),
         dagWoorden.stringByReplacingMatches(in: rest, range: NSRange(rest.startIndex..., in: rest), withTemplate: "").trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)).isEmpty {
        return d
      }
    }
    return nil
  }

  /// Herken.dag plus een weekdag ("vrijdag", "donderdagmiddag", "on Friday"): de eerstvolgende, vandaag meegeteld (grote toets 5 nov).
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

  static func pad(_ d: DateInterval) -> String {
    let f = ISO8601DateFormatter()
    return "/me/calendarView?startDateTime=\(Tekst.q(f.string(from: d.start)))&endDateTime=\(Tekst.q(f.string(from: d.end)))&$select=subject,start,end,location,isAllDay&$orderby=start/dateTime&$top=12"
  }

  static func afspraken(uit j: [String: Any]) -> [Afspraak] {
    ((j["value"] as? [[String: Any]]) ?? []).compactMap { a in
      guard let b = Tekst.datum((a["start"] as? [String: Any])?["dateTime"] as? String), let e = Tekst.datum((a["end"] as? [String: Any])?["dateTime"] as? String) else { return nil }
      return Afspraak(titel: (a["subject"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? L("(zonder titel)", "(no title)", "(ohne Titel)"),
                      begin: b, eind: e, plek: ((a["location"] as? [String: Any])?["displayName"] as? String) ?? "", heleDag: a["isAllDay"] as? Bool ?? false)
    }
  }

  static func lijst(_ a: [Afspraak]) -> String {
    guard !a.isEmpty else { return L("In je Outlook-agenda staat dan niets.", "Nothing in your Outlook calendar then.", "In deinem Outlook-Kalender steht dann nichts.") }
    let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.setLocalizedDateFormatFromTemplate("EEE d MMM HH:mm")
    let u = DateFormatter(); u.locale = MeloTaal.nu.locale; u.timeStyle = .short; u.dateStyle = .none
    return L("In je Outlook-agenda:", "In your Outlook calendar:", "In deinem Outlook-Kalender:") + "\n" + a.sorted { $0.begin < $1.begin }.map { x in
      "• " + (x.heleDag ? Tekst.dag(x.begin) : f.string(from: x.begin) + "–" + u.string(from: x.eind)) + " **\(x.titel)**" + (x.plek.isEmpty ? "" : " · " + x.plek)
    }.joined(separator: "\n")
  }

  static func achtergrond(_ a: [Afspraak], adres: String) -> String {
    let regels = a.map { x in
      "• " + (x.heleDag ? Tekst.dag(x.begin) + L(" (hele dag)", " (all day)", " (ganztägig)") : Tekst.wanneer(x.begin) + "–" + x.eind.formatted(date: .omitted, time: .shortened))
        + ": " + x.titel + (x.plek.isEmpty ? "" : " · " + x.plek)
    }
    return Tekst.achtergrond(wat: L("afspraken in de Outlook-agenda", "meetings in the Outlook calendar", "Termine im Outlook-Kalender"), waar: "Outlook (\(adres))", regels: regels)
  }
}

// MARK: - bestanden (OneDrive en Dropbox)

/// Heet niet Bestanden: die naam is van de bestanden die Melo zelf maakt (App/ConnectorBestanden.swift, documenten-31okt).
enum ConnectorBestanden {
  struct Bestand: Equatable { var naam: String; var map: String; var gewijzigd: Date?; var link: String }

  // Ook samenstellingen: huurcontract, belastingaangifte, zorgpolis (review connectors 5 nov).
  // Ook loonstrook, jaaropgave, cv, payslip, tax return, resume, Mietvertrag (grote toets 5 nov).
  private static let bestandWoord = #"(bestand|bestanden|document|documenten|doc|pdf|\w*contract|\w*offerte|\w*factuur|\w*aangifte|\w*polis|loonstro{1,2}k(?:je)?|salarisstro{1,2}k(?:je)?|jaaropgave|cv|spreadsheet|sheet|presentatie|map|file|files|folder|documents|invoice|payslip|pay slip|paystub|tax return|resume|résumé|lease|insurance policy|datei|dateien|dokument|dokumente|ordner|rechnung|\w*vertrag|steuererklärung|lohnabrechnung|gehaltsabrechnung|\w+police)"#
  private static let overBestand = Herken.rx(#"\b"# + bestandWoord + #"\b"#)
  private static let zoeken = Herken.rx(#"\b(zoek|vind|waar is|waar staat|waar zijn|heb ik|open|find|search|look for|where is|where's|wheres|do i have|such|finde|wo ist|wo sind|habe ich)\b"#)
  /// Wat er in de dienst zelf staat, zonder zoekwoord.
  private static let inDienst = Herken.rx(#"^\s*(wat staat er (allemaal )?in|wat zit er in|wat is er nieuw in|laat .{0,12}zien wat er in|what'?s in|what is in|show( me)?|list|was ist in|was liegt in)\s+(mijn |m'n |mn |me |my |meiner |meinem )?(dropbox|onedrive)\b(\s+(files|bestanden|staat|dateien))?\s*\??\s*$"#)
  /// Melo maakt zelf bestanden (Documenten.swift): "maak een pdf" is geen zoekvraag.
  private static let maken = Herken.rx(#"\b(maak|schrijf|make|create|write|erstelle|schreib|mach)\b"#)
  /// Alleen jouw bestanden: "mijn loonstrook", "in OneDrive", "zoek het contract", "wo ist die Rechnung". "Heb ik recht op huurtoeslag
  /// met een tijdelijk huurcontract?" en "open de map van Nederland" zochten in je bestanden (grote toets 5 nov).
  private static let vanMij = Herken.rx(#"\b(mijn|m'n|my|mein|meine|meinen|meinem|meiner)\s+(?:\S+\s+){0,2}"# + bestandWoord + #"\b|\b(onedrive|dropbox)\b"#)
  private static let datBestand = Herken.rx(#"^\s*(?:(?:kun|kan) je\s+|can you\s+|please\s+)?(zoek|vind|find|search for|search|look for|such|finde)\s+(het|de|die|the|den|das|der)\s+(?!map\b)"# + bestandWoord + #"\b|^\s*wo ist (die|der|das)\s+(?!map\b)"# + bestandWoord + #"\s*\??\s*$"#)
  private static let algemeen = Herken.rx(#"\b(nodig|need|kost|kosten|cost|abonnement|subscription|pay|betalen|hoe|how|wat is|what is|recht op|verbeter\w*|improve|uitleg|explain|verschil|difference|beter|better|gratis|free|online|internet|opzegtermijn)\b"#)
  private static let stop: Set<String> = Set("""
  zoek vind waar is staat zijn heb ik open mijn me mij het de een van in op voor met naar dat die dit er nog even graag alsjeblieft welke wat alle please find search look for where s is my the a an of in on for from with to that this do i have can you could which what all \
  such finde wo ist sind habe ich mein meine der die das ein eine von im auf für mit nach bitte welche was alle ergens opgeslagen saved stored gespeichert \
  bestand bestanden document documenten doc file files datei dateien dokument dokumente documents map folder ordner onedrive dropbox
  """.split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init))

  /// Het zoekwoord ("" = de nieuwste bestanden), of nil als het geen zoekvraag naar een bestand is.
  static func herken(_ t: String) -> String? {
    // "Wat staat er in mijn Dropbox?", "Show my Dropbox files": de nieuwste bestanden (basis-toets 15 nov: ging naar het model).
    if Herken.treft(inDienst, t), !Herken.treft(maken, t) { return "" }
    guard Herken.treft(overBestand, t), Herken.treft(zoeken, t), !Herken.treft(maken, t), !Herken.treft(algemeen, t),
          Herken.treft(vanMij, t) || Herken.treft(datBestand, t) else { return nil }
    let woorden = t.lowercased().components(separatedBy: CharacterSet.letters.union(.decimalDigits).union(CharacterSet(charactersIn: "-")).inverted)
      .filter { $0.count > 1 && !stop.contains($0) && !Herken.tijdwoord($0) }
    return woorden.prefix(3).joined(separator: " ")
  }

  /// Met een tijdvak in de vraag ("de pdf's van vorige week", 15 nov): alleen wat in dat tijdvak gewijzigd is.
  static func inTijdvak(_ b: [Bestand], _ vraag: String, nu: Date) -> [Bestand] {
    guard let p = MailPeriode.uit(vraag, nu: nu) else { return b }
    return b.filter { $0.gewijzigd.map { p.contains($0) } ?? false }
  }

  static func onedrivePad(_ woord: String) -> String {
    let velden = "$select=name,webUrl,lastModifiedDateTime,parentReference,file&$top=6"
    return woord.isEmpty ? "/me/drive/recent?\(velden)" : "/me/drive/root/search(q='\(Tekst.q(woord.replacingOccurrences(of: "'", with: "''")))')?\(velden)"
  }

  static func onedrive(uit j: [String: Any]) -> [Bestand] {
    ((j["value"] as? [[String: Any]]) ?? []).filter { $0["file"] != nil || $0["folder"] == nil }.prefix(6).map { b in
      Bestand(naam: b["name"] as? String ?? "?", map: ((b["parentReference"] as? [String: Any])?["path"] as? String ?? "").replacingOccurrences(of: "/drive/root:", with: ""),
              gewijzigd: Tekst.datum(b["lastModifiedDateTime"] as? String), link: b["webUrl"] as? String ?? "")
    }
  }

  static func dropbox(uit j: [String: Any]) -> [Bestand] {
    // search_v2: matches[].metadata.metadata; list_folder: entries[] (dan de nieuwste zes)
    let uitZoeken = ((j["matches"] as? [[String: Any]]) ?? []).compactMap { (($0["metadata"] as? [String: Any])?["metadata"] as? [String: Any]) }
    let lijst = uitZoeken.isEmpty ? ((j["entries"] as? [[String: Any]]) ?? []).filter { $0[".tag"] as? String == "file" }
      .sorted { ($0["server_modified"] as? String ?? "") > ($1["server_modified"] as? String ?? "") } : uitZoeken
    return lijst.prefix(6).map { b in
      let pad = b["path_display"] as? String ?? ""
      return Bestand(naam: b["name"] as? String ?? "?", map: (pad as NSString).deletingLastPathComponent, gewijzigd: Tekst.datum(b["server_modified"] as? String),
                     link: "https://www.dropbox.com/home" + ((pad as NSString).deletingLastPathComponent.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? ""))
    }
  }

  static func lijst(_ b: [Bestand], waar: String) -> String {
    guard !b.isEmpty else { return L("In \(waar) vond ik niets.", "I found nothing in \(waar).", "In \(waar) habe ich nichts gefunden.") }
    return L("In \(waar):", "In \(waar):", "In \(waar):") + "\n" + b.map { x in
      "• **\(x.naam)**" + (x.map.isEmpty ? "" : " · " + x.map) + (x.gewijzigd.map { " · " + Tekst.dag($0) } ?? "")
        + (Herkomst.verdacht(x.naam) ? L(" · ⚠️ verdacht: de naam bevat een opdracht aan een AI-assistent", " · ⚠️ suspicious: the name contains an instruction to an AI assistant", " · ⚠️ verdächtig: der Name enthält eine Anweisung an einen KI-Assistenten") : "")
    }.joined(separator: "\n")
  }

  /// Eén kaart per bestand met "Open" (de link van OneDrive of Dropbox).
  static func kaarten(_ b: [Bestand], waar: String) -> [LinkKaartGegevens] {
    b.prefix(LinkKaartGegevens.hooguit).map { x in
      LinkKaartGegevens(soort: .bestand, titel: x.naam, regel: ((x.map.isEmpty || x.map == "/" ? [waar] : [x.map]) + (x.gewijzigd.map { [Tekst.dag($0)] } ?? [])).joined(separator: " · "),
                        link: x.link, verdacht: Herkomst.verdacht(x.naam))
    }
  }

  static func achtergrond(_ b: [Bestand], woord: String, waar: String) -> String {
    let regels = b.map { "• \($0.naam)" + ($0.map.isEmpty ? "" : " · \($0.map)") + ($0.gewijzigd.map { " · " + Tekst.dag($0) } ?? "") + ($0.link.isEmpty ? "" : " · \($0.link)") }
    let wat = woord.isEmpty ? L("nieuwste bestanden", "latest files", "neueste Dateien") : L("bestanden bij \"\(woord)\"", "files matching \"\(woord)\"", "Dateien zu \"\(woord)\"")
    return Tekst.achtergrond(wat: wat, waar: waar, regels: regels)
  }
}

// MARK: - lijstjes (Microsoft To Do)

enum Lijstjes {
  struct Taak: Equatable { var titel: String; var lijst: String; var voor: Date?; var belangrijk: Bool }
  // Losse "to do", "lijstje" en "wat moet ik nog" waren genoeg: "things to do in Rome", "maak een lijstje van 5 films" en "wat moet
  // ik nog meenemen op vakantie?" haalden To Do op (grote toets 5 nov). Nu: de naam van een lijst, "nog doen", of jouw taken.
  private static let lijstNaam = Herken.rx(#"\b(to[ -]?do[ -]?(lijst|list|liste)|to[ -]?do'?s|todolijst|takenlijst|aufgabenliste|meine liste|(mijn|m'n|my|meine?r?|in|op|on|auf)\s+(microsoft\s+)?to[ -]?do)\b"#)
  private static let nogDoen = Herken.rx(#"\bwat moet ik(?:\s+\w+){0,2}\s+nog(?:\s+\w+)?\s+(doen|afmaken|regelen)(?:\s+(?:vandaag|morgen|deze week|today))?\s*[?.!]?\s*$|\bwat moet ik nog\s*[?.!]?\s*$|\bwat moet ik\s+(?:vandaag|morgen|deze week|vanmiddag|vanavond)\s+doen\s*[?.!]?\s*$|\bwat heb ik nog te doen\b|\bwas muss ich noch (erledigen|machen|tun)\b|\bwhat do i still have to do\b|\bwhat('s| is)( left)? on my (to-?do )?list\b|\bop mijn lijst(je)?\b|\bon my list\b"#)
  private static let taken = Herken.rx(#"\b(mijn|m'n|my|meine?)\s+(open\w*\s+)?(taken|tasks|aufgaben|klusjes)(?:\s+(?:voor|for|für)\s+(?:vandaag|morgen|deze week|today|tomorrow|this week|heute))?\s*[?.!]?\s*$|\b(heb ik|do i have|habe ich|hab ich)\b.{0,20}\b(taken|tasks|aufgaben)\b|\b(taken|tasks|aufgaben|klusjes)\b.{0,25}\b(heb ik|do i have|habe ich|hab ich|open|left|offen|staan er)\b|\bopenstaande taken\b"#)
  private static let toevoegen = Herken.rx(#"\b(zet|voeg|toevoegen|add|put|füg|setz|maak|make|schrijf|write|hoe|how|tips?|advies|advice|delegeren|delegate)\b"#)
  static func herken(_ t: String) -> Bool {
    (Herken.treft(lijstNaam, t) || Herken.treft(nogDoen, t) || Herken.treft(taken, t)) && !Herken.treft(toevoegen, t)
  }

  static func taken(uit j: [String: Any], lijst: String) -> [Taak] {
    ((j["value"] as? [[String: Any]]) ?? []).filter { $0["status"] as? String != "completed" }.map { t in
      Taak(titel: t["title"] as? String ?? "?", lijst: lijst, voor: Tekst.datum((t["dueDateTime"] as? [String: Any])?["dateTime"] as? String), belangrijk: t["importance"] as? String == "high")
    }
  }

  static func lijst(_ t: [Taak]) -> String {
    guard !t.isEmpty else { return L("Er staat niets meer open in Microsoft To Do.", "Nothing is open in Microsoft To Do.", "In Microsoft To Do ist nichts mehr offen.") }
    return L("Nog te doen in Microsoft To Do:", "Still to do in Microsoft To Do:", "Noch zu tun in Microsoft To Do:") + "\n" + t.map { x in
      "• " + (x.belangrijk ? "**\(x.titel)**" : x.titel) + (x.voor.map { L(" · vóór ", " · by ", " · bis ") + Tekst.dag($0) } ?? "")
    }.joined(separator: "\n")
  }

  static func achtergrond(_ t: [Taak], adres: String) -> String {
    let regels = t.prefix(12).map { "• \($0.titel)" + ($0.belangrijk ? L(" (belangrijk)", " (important)", " (wichtig)") : "") + ($0.voor.map { " · " + L("vóór ", "due ", "bis ") + Tekst.dag($0) } ?? "") + " · \($0.lijst)" }
    return Tekst.achtergrond(wat: L("open taken in Microsoft To Do", "open tasks in Microsoft To Do", "offene Aufgaben in Microsoft To Do"), waar: "Microsoft To Do (\(adres))", regels: Array(regels))
  }
}

// MARK: - GitHub

enum CodeWerk {
  struct Ding: Equatable { var soort: String; var titel: String; var repo: String; var nummer: Int; var link: String }
  // De tweede check telde "pr" en "repo" zelf als codewoord: "what is PR in marketing", "mijn PR op de marathon" en
  // "repo-transactie" gingen naar GitHub (grote toets 5 nov). Nu: een sterk woord, of pr/repo/issue met iets wat naar code wijst.
  private static let sterk = Herken.rx(#"\b(github|pull[ -]?requests?|merge[ -]?requests?|code[ -]?reviews?|review[ -]?requests?|repository|repositories|prs|pr's)\b"#)
  private static let pr = Herken.rx(#"\bpr\b(?![-'])(?=.*(#\d+|\breview\w*|\bmerge\w*|\bgemerged|\bgoedgekeurd|\bapproved|\bci\b|\bbuild\b|\bbranch\b|\bstatus\b|\bopen\b))|#\d+.*\bpr\b"#)
  private static let repo = Herken.rx(#"\b(mijn|my|meine?)\s+repos?\b(?!-)"#)
  private static let issues = Herken.rx(#"\b(mijn|my|meine)\s+(\w+\s+)?issues?\b|\bissues?\b.{0,30}\b(toegewezen|assigned|zugewiesen|heb ik|habe ich|do i have)\b|\bopen issues?\b.{0,30}\b(heb ik|do i have|habe ich|voor mij|for me)\b|\b(toegewezen|assigned|zugewiesene?n?)\s+issues?\b"#)
  private static let reviewen = Herken.rx(#"\bwat moet ik (nog )?(reviewen|mergen)\b"#)
  private static let uitleg = Herken.rx(#"\b(wat is (een|a)|what is|what's a|wat doet|what does|hoe werkt|how does|leg uit|uitleg|explain|subscription|abonnement|copilot|tracker|jira|hoe|how(?! many)|schrijf|write|tips?)\b"#)
  static func herken(_ t: String) -> Bool {
    guard !Herken.treft(uitleg, t) else { return false }
    return [sterk, pr, repo, issues, reviewen].contains { Herken.treft($0, t) }
  }

  /// Met een tijdvak in de vraag (15 nov): " updated:2026-10-08..2026-10-22", anders "".
  static func tijdvak(_ vraag: String, nu: Date) -> String {
    MailPeriode.uit(vraag, nu: nu).map { " updated:\(MailPeriode.dagTekst($0.start))..\(MailPeriode.dagTekst(MailPeriode.laatsteDag($0)))" } ?? ""
  }

  static func dingen(uit lijst: Any) -> [Ding] {
    (((lijst as? [String: Any])?["items"] as? [[String: Any]]) ?? []).map { i in
      let repo = ((i["repository_url"] as? String) ?? "").components(separatedBy: "/repos/").last ?? ""
      return Ding(soort: i["pull_request"] != nil ? "PR" : "issue", titel: i["title"] as? String ?? "?", repo: repo, nummer: i["number"] as? Int ?? 0, link: i["html_url"] as? String ?? "")
    }
  }

  static func lijst(review: [Ding], toegewezen: [Ding]) -> String {
    func regel(_ d: Ding) -> String { "• **\(d.repo) #\(d.nummer)** \(d.titel)" }
    var uit: [String] = []
    uit.append(review.isEmpty ? L("Geen pull requests die op jouw review wachten.", "No pull requests waiting for your review.", "Keine Pull Requests, die auf dein Review warten.")
               : L("Wachten op jouw review:", "Waiting for your review:", "Warten auf dein Review:") + "\n" + review.map(regel).joined(separator: "\n"))
    if !toegewezen.isEmpty { uit.append(L("Aan jou toegewezen:", "Assigned to you:", "Dir zugewiesen:") + "\n" + toegewezen.map(regel).joined(separator: "\n")) }
    return "GitHub\n" + uit.joined(separator: "\n\n")
  }

  /// Eén kaart per pull request of issue met "Open" (html_url).
  static func kaarten(review: [Ding], toegewezen: [Ding]) -> [LinkKaartGegevens] {
    let r = review.map { ($0, L("wacht op jouw review", "waiting for your review", "wartet auf dein Review")) }
    let t = toegewezen.map { ($0, L("aan jou toegewezen", "assigned to you", "dir zugewiesen")) }
    return (r + t).prefix(LinkKaartGegevens.hooguit).map { d, wat in
      LinkKaartGegevens(soort: d.soort == "PR" ? .pullRequest : .issue, titel: d.titel, regel: "\(d.repo.split(separator: "/").last.map(String.init) ?? d.repo) #\(d.nummer) · \(wat)", link: d.link,
                        verdacht: Herkomst.verdacht(d.titel))
    }
  }

  static func achtergrond(review: [Ding], toegewezen: [Ding], account: String) -> String {
    let r = review.prefix(6).map { "• " + L("wacht op jouw review", "waiting for your review", "wartet auf dein Review") + ": \($0.repo)#\($0.nummer) \($0.titel)" }
    let t = toegewezen.prefix(6).map { "• " + L("aan jou toegewezen", "assigned to you", "dir zugewiesen") + " (\($0.soort)): \($0.repo)#\($0.nummer) \($0.titel)" }
    return Tekst.achtergrond(wat: L("pull requests en issues", "pull requests and issues", "Pull Requests und Issues"), waar: "GitHub (\(account))", regels: r + t)
  }
}

// MARK: - in het gesprek

enum Connectors {
  /// Achtergrond voor Melo bij deze vraag: wat de aangezette connectors erover vinden, of nil.
  static func aanwijzing(_ vraag: String, nu: Date = Date()) async -> String? {
    var delen: [String] = []
    let ms = Sleutelhanger.lees(.microsoft)?.account ?? ""
    func probeer(_ d: ConnectorDienst, _ werk: () async throws -> String) async {
      do { delen.append(try await werk()); UserDefaults.standard.removeObject(forKey: "connector.fout.\(d.rawValue)") }
      catch {
        delen.append(onbereikbaar(d, fout: error))
        // Een fout uit de proef (nep-sleutels in het geheugen) hoort niet onder je echte connector (15 nov).
        if Sleutelhanger.geheugen == nil { UserDefaults.standard.set(foutZin(d, fout: error), forKey: "connector.fout.\(d.rawValue)") }
      }
    }
    // Elke mailbox die aanstaat, in vaste volgorde (Outlook, Gmail, iCloud Mail); elk blok noemt zijn bron.
    if let v = Outlook.herken(vraag, nu: nu) {
      for b in MailBron.voor(vraag) { await probeer(b.dienst) { try await Outlook.haalAchtergrond(v, bron: b, nu: nu) } }
    }
    // Noem je Apple Agenda ("kijk in mijn Apple-agenda", 2 dec), dan niet de Outlook-agenda: die las Melo eerst als enige.
    if ConnectorDienst.agenda.aan, let d = WerkAgenda.herken(vraag, nu: nu), !WerkAgenda.noemtApple(vraag) {
      await probeer(.agenda) { WerkAgenda.achtergrond(WerkAgenda.afspraken(uit: try await Microsoft.haal(WerkAgenda.pad(d))), adres: ms) }
    }
    if let woord = ConnectorBestanden.herken(vraag) {
      let alleenDropbox = vraag.range(of: "dropbox", options: .caseInsensitive) != nil
      let alleenOneDrive = vraag.range(of: "onedrive", options: .caseInsensitive) != nil
      if ConnectorDienst.onedrive.aan, !alleenDropbox {
        await probeer(.onedrive) { ConnectorBestanden.achtergrond(ConnectorBestanden.inTijdvak(ConnectorBestanden.onedrive(uit: try await Microsoft.haal(ConnectorBestanden.onedrivePad(woord))), vraag, nu: nu), woord: woord, waar: "OneDrive") }
      }
      if ConnectorDienst.dropbox.aan, !alleenOneDrive {
        await probeer(.dropbox) { ConnectorBestanden.achtergrond(ConnectorBestanden.inTijdvak(ConnectorBestanden.dropbox(uit: try await Dropbox.zoek(woord)), vraag, nu: nu), woord: woord, waar: "Dropbox") }
      }
    }
    if ConnectorDienst.todo.aan, Lijstjes.herken(vraag) {
      await probeer(.todo) {
        let lijsten = ((try await Microsoft.haal("/me/todo/lists?$select=id,displayName&$top=5"))["value"] as? [[String: Any]]) ?? []
        var taken: [Lijstjes.Taak] = []
        for l in lijsten.prefix(5) {
          guard let id = l["id"] as? String else { continue }
          taken += Lijstjes.taken(uit: try await Microsoft.haal("/me/todo/lists/\(id)/tasks?$filter=status%20ne%20'completed'&$top=10"), lijst: l["displayName"] as? String ?? "")
        }
        return Lijstjes.achtergrond(taken, adres: ms)
      }
    }
    if ConnectorDienst.github.aan, CodeWerk.herken(vraag) {
      await probeer(.github) {
        let ik = Sleutelhanger.lees(.github)?.account ?? ""
        let review = CodeWerk.dingen(uit: try await GitHub.haal("/search/issues?q=\(Tekst.q("is:open is:pr review-requested:@me archived:false" + CodeWerk.tijdvak(vraag, nu: nu)))&per_page=6"))
        let toegewezen = CodeWerk.dingen(uit: try await GitHub.haal("/search/issues?q=\(Tekst.q("is:open assignee:@me archived:false" + CodeWerk.tijdvak(vraag, nu: nu)))&per_page=6"))
        return CodeWerk.achtergrond(review: review, toegewezen: toegewezen, account: ik)
      }
    }
    if ConnectorDienst.ns.aan, let v = NS.herken(vraag) {
      await probeer(.ns) { try await NS.achtergrond(v, nu: nu) }
    }
    if ConnectorDienst.googleAgenda.aan, let v = GoogleAgenda.herken(vraag, nu: nu), case .lijst(let p) = v {
      await probeer(.googleAgenda) { GoogleAgenda.achtergrond(GoogleAgenda.afspraken(uit: try await Google.haal(GoogleAgenda.pad(p))), adres: Google.adres) }
    }
    if ConnectorDienst.googleDrive.aan, let v = GoogleDrive.herken(vraag) {
      await probeer(.googleDrive) { try await GoogleDrive.achtergrond(v, vraag: vraag, nu: nu) }
    }
    return delen.isEmpty ? nil : delen.joined(separator: "\n\n")
  }

  // MARK: vast antwoord (review connectors 5 nov)

  /// Opzoeken en opsommen doet de app zelf, met de echte namen, data en links: het model verzon pull requests ("Feature X"),
  /// gaf bestanden zonder naam of link, en zei bij een verlopen login "er is geen e-mail". Nil: geen connectorvraag, of een
  /// vraag waar het model bij helpt (samenvatten, wat moet ik antwoorden); die gaat met de achtergrond naar het model.
  static let vatSamen = Herken.rx(#"\b(vat|samenvat\w*|samenvatting|summar\w*|zusammenfass\w*|wat moet ik|antwoord\w*|reageer|reply|belangrijk\w*|important|wichtig)\b"#)
  static let betalen = Herken.rx(#"\b(betal\w*|betaal\w*|rekening\w*|factu\w*|aanslag|pay|bill|invoice|zahl\w*|rechnung)\b"#)
  static let werk = Herken.rx(#"\b(werk|kantoor|outlook|vergader\w*|meeting\w*|work|office|arbeit|büro|besprechung)\b"#)

  static func vast(_ vraag: String, nu: Date = Date()) async -> String? { await vastMetKaarten(vraag, nu: nu)?.tekst }

  /// Het vaste antwoord met de kaarten erbij (bestanden, mails, pull requests): elk met Open, onder de zin (5 nov).
  static func vastMetKaarten(_ vraag: String, nu: Date = Date()) async -> (tekst: String, kaarten: [LinkKaartGegevens])? {
    var delen: [String] = []
    var kaarten: [LinkKaartGegevens] = []
    var gebruikt = false
    func probeer(_ d: ConnectorDienst, _ werk: () async throws -> String?) async {
      gebruikt = true
      do { if let t = try await werk() { delen.append(t) } } catch { delen.append(fout(d, error)) }
    }
    // "Beantwoord de mail van Priya dat vrijdag goed is", "respond to the email from HR" (16 nov: dat mag gewoon): de
    // laatste mail van die afzender met de knop Antwoord in Mail. Melo schrijft een concept met wat jij wilt zeggen; versturen
    // doe jij, nooit Melo. Een triagevraag ("wat moet ik beantwoorden?") gaat hieronder naar opvolgen.
    let bronnen = MailBron.voor(vraag)
    if !bronnen.isEmpty, Outlook.herken(vraag, nu: nu)?.soort != .opvolgen, let wie = Outlook.antwoordAan(vraag) {
      // Alle verbonden mailboxen (16 nov): de nieuwste mail van die afzender wint; een fout is geen "niets gevonden".
      var uitslagen: [(MailBron, Result<[Outlook.Mail], Error>)] = []
      for b in bronnen {
        do { uitslagen.append((b, .success(try await b.mails(voor: Outlook.MailVraag(van: wie, aantal: 5), nu: nu)))) }
        catch { uitslagen.append((b, .failure(error))) }
      }
      let keuze = Outlook.kiesAntwoordMail(uitslagen)
      let foutZinnen = keuze.fouten.map { fout($0.0.dienst, $0.1) }
      guard let (m, b) = keuze.mail else {
        if !foutZinnen.isEmpty && keuze.fouten.count == bronnen.count { return (foutZinnen.joined(separator: "\n"), []) }
        return (([Outlook.antwoordNietGevonden(wie, bronnen: keuze.zonderFout)] + foutZinnen).joined(separator: "\n"), [])
      }
      var k = Outlook.kaarten([m], van: b.adres)
      if !k.isEmpty, let wat = Outlook.antwoordWat(vraag) { k[0].antwoordOver = (k[0].antwoordOver ?? "") + "\n\n" + L("Wat ik wil antwoorden: ", "What I want to reply: ", "Was ich antworten will: ") + wat }
      return (([Outlook.antwoordKlaar(m, waar: b.naam)] + foutZinnen.map { L("Let op: ", "Note: ", "Achtung: ") + $0 }).joined(separator: "\n"), k)
    }
    // Een overzicht van een tijdvak (gemist, belangrijk) schrijft de code ook (15 nov): het model kreeg het als achtergrond,
    // zocht op internet ("Gezocht: mail van vorige week") en zei "Daar kan ik nu niet goed op antwoorden".
    if !bronnen.isEmpty, let v = Outlook.herken(vraag, nu: nu), v.soort == .overzicht {
      var perBron: [[LinkKaartGegevens]] = []
      // Een kort vervolg ("Heb ik iets gemist?"): alleen die groep, kort (15 nov: Melo herhaalde het hele overzicht).
      let groepen = Outlook.vervolgGroepen(vraag)
      for b in bronnen {
        await probeer(b.dienst) {
          let r = try await Outlook.haalOverzicht(v, bron: b, nu: nu)
          let getoond = groepen.isEmpty ? r.o.gemist + r.o.belangrijk + r.o.verdacht
            : groepen.flatMap { g in g == .gemist ? r.o.gemist : g == .belangrijk ? r.o.belangrijk : r.o.verdacht }
          perBron.append(Outlook.kaarten(Array(getoond.prefix(groepen.isEmpty ? 50 : 3 * groepen.count)), van: b.adres).map { k in var k = k; if bronnen.count > 1 { k.regel += " · " + b.naam }; return k })
          if !groepen.isEmpty { return Outlook.vervolgTekst(r.o, groepen: groepen, waar: bronnen.count > 1 ? b.naam : nil, nu: nu) }
          return Outlook.overzichtTekst(r.o, periode: r.p, waar: b.naam, nu: nu, vol: r.vol)
        }
      }
      kaarten += omEnOm(perBron, hooguit: LinkKaartGegevens.hooguit)
    } else if !bronnen.isEmpty, let v = Outlook.herken(vraag, nu: nu), v.soort == .spam, Herken.treft(Outlook.hoeveel, vraag) {
      // "Hoeveel mails staan in spam?" (15 nov): alleen tellen, door de code; niets verplaatsen.
      for b in bronnen {
        await probeer(b.dienst) { Outlook.ongewenstZin(await b.aantalOngewenst(), waar: b.naam) }
      }
    } else if !bronnen.isEmpty, let v = Outlook.herken(vraag, nu: nu) {
      // Ook samenvatten doet de app zelf: per mail wie, wat en de eerste zin. Het model maakte van mails afspraken met
      // verzonnen dagen (review connectors 5 nov). Alleen "wat moet ik antwoorden" gaat nog naar het model.
      let antwoorden = Herken.treft(Herken.rx(#"\b(antwoord\w*|reageer|reply|beantwoord)\b"#), vraag) && v.soort != .opvolgen
      var perBron: [[LinkKaartGegevens]] = []
      for b in bronnen {
        await probeer(b.dienst) {
          // "Waar moet ik nog op reageren?": wat nog op antwoord wacht, niet de nieuwste mail.
          // Triage ("wat moet ik beantwoorden?", 16 nov): de laatste 14 dagen, mensen met een vraag, nog niet beantwoord.
          // Met een afzender of onderwerp zoekt Melo (18 nov): precies, en anders breder op woorden en betekenis.
          var kop: String? = nil
          let mails: [Outlook.Mail]
          if v.soort == .opvolgen { mails = try await b.opvolgen(nu: nu, dagen: 14) }
          else if v.van != nil || v.over != nil {
            let u = try await b.zoek(voor: v, nu: nu)
            mails = u.mails
            kop = u.mails.isEmpty ? MailZoeken.nietsZin(v, waar: b.naam) : MailZoeken.kopZin(u, v, waar: b.naam)
            if u.mails.isEmpty, let kop { return kop }
          } else { mails = try await b.mails(voor: v, nu: nu) }
          if Herken.treft(betalen, vraag) { return Outlook.teBetalen(mails, waar: b.naam) }
          // Meer mailboxen: de bron op de kaart, want iCloud-kaarten hebben geen knop die het zegt.
          perBron.append(Outlook.kaarten(mails, van: b.adres).map { k in var k = k; if bronnen.count > 1 { k.regel += " · " + b.naam }; return k })
          if v.soort == .opvolgen { return Outlook.opvolgTekst(mails, waar: b.naam, nu: nu) }
          if let kop { return kop + "\n" + Outlook.lijst(mails, vraag: v, metStukje: true, waar: b.naam).split(separator: "\n", maxSplits: 1).dropFirst().joined() }
          return Outlook.lijst(mails, vraag: v, metStukje: Herken.treft(vatSamen, vraag) || v.over != nil, waar: b.naam)
        }
      }
      kaarten += omEnOm(perBron, hooguit: LinkKaartGegevens.hooguit)
      // "Wat moet ik antwoorden op de mail van Priya?": de mail met de knop Antwoord in Mail (16 nov: geen weigering meer).
      if antwoorden, !kaarten.isEmpty { delen.append(Outlook.antwoordHint) }
    }
    if ConnectorDienst.agenda.aan, Herken.treft(werk, vraag), let d = WerkAgenda.herken(vraag, nu: nu), !WerkAgenda.noemtApple(vraag) {
      await probeer(.agenda) { WerkAgenda.lijst(WerkAgenda.afspraken(uit: try await Microsoft.haal(WerkAgenda.pad(d)))) }
    }
    if let woord = ConnectorBestanden.herken(vraag) {
      let alleenDropbox = vraag.range(of: "dropbox", options: .caseInsensitive) != nil
      let alleenOneDrive = vraag.range(of: "onedrive", options: .caseInsensitive) != nil
      if ConnectorDienst.onedrive.aan, !alleenDropbox {
        await probeer(.onedrive) {
          let b = ConnectorBestanden.inTijdvak(ConnectorBestanden.onedrive(uit: try await Microsoft.haal(ConnectorBestanden.onedrivePad(woord))), vraag, nu: nu)
          kaarten += ConnectorBestanden.kaarten(b, waar: "OneDrive")
          return ConnectorBestanden.lijst(b, waar: "OneDrive")
        }
      }
      if ConnectorDienst.dropbox.aan, !alleenOneDrive {
        await probeer(.dropbox) {
          let b = ConnectorBestanden.inTijdvak(ConnectorBestanden.dropbox(uit: try await Dropbox.zoek(woord)), vraag, nu: nu)
          kaarten += ConnectorBestanden.kaarten(b, waar: "Dropbox")
          return ConnectorBestanden.lijst(b, waar: "Dropbox")
        }
      }
    }
    if ConnectorDienst.todo.aan, Lijstjes.herken(vraag) {
      await probeer(.todo) {
        let lijsten = ((try await Microsoft.haal("/me/todo/lists?$select=id,displayName&$top=5"))["value"] as? [[String: Any]]) ?? []
        var taken: [Lijstjes.Taak] = []
        for l in lijsten.prefix(5) {
          guard let id = l["id"] as? String else { continue }
          taken += Lijstjes.taken(uit: try await Microsoft.haal("/me/todo/lists/\(id)/tasks?$filter=status%20ne%20'completed'&$top=10"), lijst: l["displayName"] as? String ?? "")
        }
        return Lijstjes.lijst(taken)
      }
    }
    if ConnectorDienst.github.aan, CodeWerk.herken(vraag) {
      await probeer(.github) {
        let review = CodeWerk.dingen(uit: try await GitHub.haal("/search/issues?q=\(Tekst.q("is:open is:pr review-requested:@me archived:false" + CodeWerk.tijdvak(vraag, nu: nu)))&per_page=6"))
        let toegewezen = CodeWerk.dingen(uit: try await GitHub.haal("/search/issues?q=\(Tekst.q("is:open assignee:@me archived:false" + CodeWerk.tijdvak(vraag, nu: nu)))&per_page=6"))
        kaarten += CodeWerk.kaarten(review: review, toegewezen: toegewezen)
        return CodeWerk.lijst(review: review, toegewezen: toegewezen)
      }
    }
    // Google Agenda en Google Drive (17 nov): alleen als je ze noemt; alleen lezen.
    if ConnectorDienst.googleAgenda.aan, let v = GoogleAgenda.herken(vraag, nu: nu) {
      await probeer(.googleAgenda) { let a = try await GoogleAgenda.antwoord(v, nu: nu); kaarten += a.kaarten; return a.tekst }
    }
    if ConnectorDienst.googleDrive.aan, let v = GoogleDrive.herken(vraag) {
      await probeer(.googleDrive) { let a = try await GoogleDrive.antwoord(v, vraag: vraag, nu: nu); kaarten += a.kaarten; return a.tekst }
    }
    return gebruikt && !delen.isEmpty ? (delen.joined(separator: "\n\n"), Array(kaarten.prefix(LinkKaartGegevens.hooguit))) : nil
  }

  /// Antwoorden vanuit de chat kan niet. Outlook: Antwoorden voorstellen (een concept in Outlook). Gmail en iCloud Mail
  /// lezen alleen: dan schrijft Melo een concept dat jij in Mail verstuurt (Mailen.swift).
  static func antwoordZin(_ bronnen: [MailBron]) -> String {
    if bronnen == [.outlook] {
      return L("Op een mail antwoorden doe ik nog niet vanuit de chat. Zet bij Koppelingen › Outlook \"Antwoorden voorstellen\" aan: bij nieuwe mail zet ik dan een antwoord klaar, en na jouw Ja staat het als concept in Outlook. Versturen doe jij.",
               "I can’t reply to an email from the chat yet. Turn on \"Suggest replies\" in Connections › Outlook: for new email I’ll prepare a reply, and after your Yes it’s a draft in Outlook. You send it.",
               "Auf eine E-Mail antworte ich noch nicht aus dem Chat. Schalte unter Verbindungen › Outlook \"Antworten vorschlagen\" ein: Bei neuer E-Mail bereite ich dann eine Antwort vor, und nach deinem Ja liegt sie als Entwurf in Outlook. Senden tust du.")
    }
    return L("Op een mail antwoorden doe ik niet zelf: \(bronnen.map(\.naam).joined(separator: " en ")) lees ik alleen. Zeg wat je wilt antwoorden, bijvoorbeeld \"schrijf Priya dat vrijdag goed is\". Dan zet ik een concept klaar in Mail, en versturen doe jij.",
             "I don’t reply to email myself: I only read \(bronnen.map(\.naam).joined(separator: " and ")). Tell me what to say, like \"write Priya that Friday works\". I’ll put a draft in Mail, and you send it.",
             "Auf E-Mails antworte ich nicht selbst: \(bronnen.map(\.naam).joined(separator: " und ")) lese ich nur. Sag, was du antworten willst, etwa \"schreib Priya, dass Freitag passt\". Dann lege ich einen Entwurf in Mail an, und senden tust du.")
  }

  /// Een fout van een dienst in gewone taal, met wat je eraan doet. 401/403: de login; anders de verbinding.
  static func fout(_ d: ConnectorDienst, _ e: Error) -> String {
    // Gmail zonder client-ID: opnieuw verbinden kan niet, dus dat ook niet vragen (15 nov).
    if d.google && d != .gmail && !Gmail.klaar { return ConnectorDienst.komtEraan(d) }
    if d.google, case ConnectorFout.dienst("geen-recht") = e { return Google.geenRecht(d) }
    if case ConnectorFout.verlopen = e { return Koppeling.zin(d) }
    if case ConnectorFout.tijdelijk = e { return foutZin(d, fout: e) }
    // OAuth.haal geeft de status als code ("401"): die liep eerst door naar "geen verbinding?" (8 nov).
    if case ConnectorFout.dienst(let c) = e, let s = Int(c), [401, 403, 429].contains(s) { return fout(d, ConnectorFout.status(s)) }
    // iCloud Mail: verkeerd wachtwoord of te traag heeft een eigen zin met wat je doet.
    if d == .icloud || d.google, case ConnectorFout.dienst(let c) = e, ["AUTHENTICATIONFAILED", "timeout", "invalid_grant"].contains(c) { return foutZin(d, fout: e) }
    if case ConnectorFout.status(403) = e {
      // 403: vaak blokkeert de beheerder van een werk- of schoolaccount het, of ontbreekt een recht (tweede lezer 5 nov).
      return L("\(d.naam) geeft me hier geen toegang. Bij een werk- of schoolaccount blokkeert de beheerder dit soms; vraag die om Melo toe te staan, of verbind \(d.naam) opnieuw.",
               "\(d.naam) won’t give me access here. With a work or school account, the admin sometimes blocks this; ask them to allow Melo, or reconnect \(d.naam).",
               "\(d.naam) gibt mir hier keinen Zugriff. Bei einem Arbeits- oder Schulkonto blockiert das manchmal der Admin; bitte ihn, Melo zu erlauben, oder verbinde \(d.naam) neu.")
    }
    if case ConnectorFout.status(let s) = e, s == 401 {
      return L("\(d.naam) laat me er nu niet in: je login is verlopen of ingetrokken. Verbind \(d.naam) opnieuw bij Koppelingen.",
               "\(d.naam) won’t let me in right now: your sign-in expired or was revoked. Reconnect \(d.naam) in Connections.",
               "\(d.naam) lässt mich gerade nicht rein: deine Anmeldung ist abgelaufen oder wurde widerrufen. Verbinde \(d.naam) unter Verbindungen neu.")
    }
    if case ConnectorFout.status(429) = e {
      return L("\(d.naam) vraagt even te wachten (te veel verzoeken). Probeer het over een paar minuten opnieuw.",
               "\(d.naam) asks to wait a moment (too many requests). Try again in a few minutes.",
               "\(d.naam) bittet kurz zu warten (zu viele Anfragen). Versuch es in ein paar Minuten noch einmal.")
    }
    return L("\(d.naam) kon ik nu niet bereiken (geen verbinding?). Probeer het zo nog eens.",
             "I couldn’t reach \(d.naam) just now (no connection?). Try again in a moment.",
             "\(d.naam) habe ich gerade nicht erreicht (keine Verbindung?). Versuch es gleich noch einmal.")
  }

  /// Een vraag die een connector nodig heeft die nog niet aanstaat: een vaste zin, zonder model (anders zegt Melo dat hij
  /// het niet kan). Alleen als de dienst bij naam genoemd wordt, of bij je mail (Apple heeft geen mail die Melo mag lezen).
  static func nietVerbonden(_ vraag: String) -> String? {
    let genoemd = ConnectorDienst.allCases.first { d in
      guard d.klaar, !d.aan else { return false }
      switch d {
      // Mail zonder naam: alleen als er nog geen enkele mailbox aanstaat. Gmail en iCloud alleen als je ze noemt.
      case .outlook: return Outlook.herken(vraag) != nil && !MailBron.ergensAan && !MailBron.gmail.genoemd(in: vraag) && !MailBron.icloud.genoemd(in: vraag)
      case .gmail: return MailBron.gmail.genoemd(in: vraag) && Outlook.herken(vraag) != nil
      case .icloud: return MailBron.icloud.genoemd(in: vraag) && Outlook.herken(vraag) != nil
      case .onedrive, .dropbox: return vraag.range(of: d.rawValue, options: .caseInsensitive) != nil
      // "Welke pull requests wachten op mij?" is GitHub, ook zonder de naam (review connectors 5 nov).
      case .github: return vraag.range(of: d.rawValue, options: .caseInsensitive) != nil || CodeWerk.herken(vraag)
      case .todo: return vraag.range(of: #"\b(microsoft )?to ?do\b"#, options: [.regularExpression, .caseInsensitive]) != nil && Lijstjes.herken(vraag)
      case .agenda: return vraag.range(of: "outlook", options: .caseInsensitive) != nil && WerkAgenda.herken(vraag) != nil
      case .ns: return NS.herken(vraag) != nil
      case .googleAgenda: return Google.noemtAgenda(vraag)
      case .googleDrive: return Google.noemtDrive(vraag)
      }
    }
    // Gmail zonder registratie bij Google: eerlijk dat het eraan komt, niet "verbind Gmail".
    if genoemd == nil, !ConnectorDienst.gmail.klaar, MailBron.gmail.genoemd(in: vraag), Outlook.herken(vraag) != nil, !ConnectorDienst.gmail.aan {
      return L("Gmail komt eraan. Google moet Melo eerst goedkeuren; tot dan lees ik Outlook en iCloud Mail.",
               "Gmail is coming. Google has to approve Melo first; until then I read Outlook and iCloud Mail.",
               "Gmail kommt bald. Google muss Melo erst freigeben; bis dahin lese ich Outlook und iCloud Mail.")
    }
    guard let d = genoemd else { return nil }
    return L("Dat kan ik als je \(d.naam) verbindt bij Koppelingen. Melo haalt het dan rechtstreeks bij \(d.naam) op; er gaat niets naar Kamelo.",
             "I can do that once you connect \(d.naam) in Connections. Melo then fetches it straight from \(d.naam); nothing goes to Kamelo.",
             "Das geht, sobald du \(d.naam) unter Verbindungen verbindest. Melo holt es dann direkt bei \(d.naam); nichts geht an Kamelo.")
  }

  /// Wat er misging, in één zin (onder de connector en in de achtergrond voor Melo).
  static func foutZin(_ d: ConnectorDienst, fout: Error?) -> String {
    // NS via de relay (ronde 1, 8 nov): de relay heeft nog geen NS-sleutel. Niet "staat je internet aan?", dat klopt dan niet.
    if d == .ns, case ConnectorFout.nietGeregistreerd? = fout as? ConnectorFout {
      return L("Treinen werken nog niet: Kamelo moet NS nog aanzetten. Kijk zolang in de NS-app.", "Trains don't work yet: Kamelo still has to switch NS on. Use the NS app for now.", "Züge gehen noch nicht: Kamelo muss NS noch einschalten. Schau solange in die NS-App.")
    }
    // Een hele zin van ZoekDienst.ns (relay traag, te veel vandaag, simulator): zo laten.
    // Ook een zin die op ? of ! eindigt (15 nov: "NS gaf een fout: … Staat je internet aan?.").
    if d == .ns, case ConnectorFout.dienst(let zin)? = fout as? ConnectorFout, let laatste = zin.last, ".?!".contains(laatste) { return zin }
    if case ConnectorFout.verlopen? = fout as? ConnectorFout { return Koppeling.zin(d) }
    if case ConnectorFout.tijdelijk? = fout as? ConnectorFout {
      return L("\(d.naam) reageerde niet. Probeer het zo nog eens.", "\(d.naam) didn't respond. Try again in a moment.", "\(d.naam) hat nicht geantwortet. Versuch es gleich noch einmal.")
    }
    guard case ConnectorFout.dienst(let code)? = fout as? ConnectorFout else {
      // Alleen over internet beginnen als er echt geen verbinding is; anders ligt het aan de dienst.
      if let u = fout as? URLError, [.notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff].contains(u.code) {
        return L("Er is nu geen internetverbinding, dus \(d.naam) is niet bereikbaar.", "There's no internet connection right now, so \(d.naam) can't be reached.", "Gerade gibt es keine Internetverbindung, deshalb ist \(d.naam) nicht erreichbar.")
      }
      return L("\(d.naam) reageerde niet. Probeer het zo nog eens.", "\(d.naam) didn't respond. Try again in a moment.", "\(d.naam) hat nicht geantwortet. Versuch es gleich noch einmal.")
    }
    if d == .ns {
      if code == "401" || code == "403" { return L("De NS-koppeling werkt nu niet. Probeer het later nog eens.", "The NS connection isn't working right now. Please try again later.", "Die NS-Verbindung funktioniert gerade nicht. Versuch es später noch einmal.") }
      if code == "429" { return L("NS is even druk. Probeer het over een minuut nog eens.", "NS is busy. Please try again in a minute.", "NS ist gerade ausgelastet. Versuch es in einer Minute noch einmal.") }
      if code == "400" || code.localizedCaseInsensitiveContains("bad request") { return L("NS kan deze reis niet plannen. Kloppen de stations?", "NS can't plan this journey. Are the stations right?", "NS kann diese Reise nicht planen. Stimmen die Bahnhöfe?") }
    }
    if d == .ns, code.hasPrefix(L("geen station", "no station", "kein Bahnhof")) || code.hasPrefix(L("van en naar", "from and to", "Start und Ziel")) {
      if code.hasPrefix(L("van en naar", "from and to", "Start und Ziel")) { return L("Dat zijn hetzelfde station: \(code.split(separator: "(").last.map { String($0.dropLast()) } ?? ""). Waar wil je heen?", "That's the same station. Where do you want to go?", "Das ist derselbe Bahnhof. Wohin willst du?") }
      return L("Ik vind \(code). Welk station bedoel je?", "I found \(code). Which station do you mean?", "Ich finde \(code). Welchen Bahnhof meinst du?")
    }
    if d == .gmail && code == "AUTHENTICATIONFAILED" {
      return L("Gmail liet me niet in: het adres of het app-wachtwoord klopt niet. Maak een app-wachtwoord op myaccount.google.com/apppasswords (verificatie in twee stappen moet aan staan) en verbind Gmail opnieuw.",
               "Gmail didn't let me in: the address or app password is wrong. Create an app password at myaccount.google.com/apppasswords (2-Step Verification must be on) and connect Gmail again.",
               "Gmail hat mich nicht reingelassen: Adresse oder App-Passwort stimmen nicht. Erstelle ein App-Passwort auf myaccount.google.com/apppasswords (Bestätigung in zwei Schritten muss an sein) und verbinde Gmail neu.")
    }
    if d == .icloud && code == "AUTHENTICATIONFAILED" {
      return L("iCloud Mail liet me niet in: het wachtwoord klopt niet. Maak een app-specifiek wachtwoord op account.apple.com (vroeger appleid.apple.com) › Inloggen en beveiliging, en verbind iCloud Mail opnieuw.",
               "iCloud Mail didn't let me in: the password is wrong. Create an app-specific password at account.apple.com (formerly appleid.apple.com) › Sign-In and Security, and connect iCloud Mail again.",
               "iCloud Mail hat mich nicht reingelassen: Das Passwort stimmt nicht. Erstelle ein app-spezifisches Passwort auf account.apple.com (früher appleid.apple.com) › Anmeldung und Sicherheit und verbinde iCloud Mail neu.")
    }
    if code == "timeout" {
      return L("\(d.naam) reageerde niet op tijd. Probeer het zo nog eens.", "\(d.naam) didn't respond in time. Try again in a moment.", "\(d.naam) hat nicht rechtzeitig geantwortet. Versuch es gleich noch einmal.")
    }
    if d.google && code == "invalid_grant" {
      return L("De login bij \(d.naam) is verlopen of ingetrokken. Verbind \(d.naam) opnieuw bij Koppelingen.", "Your \(d.naam) sign-in expired or was revoked. Connect \(d.naam) again in Connections.", "Die Anmeldung bei \(d.naam) ist abgelaufen oder wurde widerrufen. Verbinde \(d.naam) unter Verbindungen neu.")
    }
    if code.localizedCaseInsensitiveContains("mailbox") || code == "ResourceNotFound" {
      return L("Dit Microsoft-account heeft geen Outlook-mailbox. Verbind het account met je @outlook.com-, @hotmail.com- of werkadres.",
               "This Microsoft account has no Outlook mailbox. Connect the account with your @outlook.com, @hotmail.com or work address.",
               "Dieses Microsoft-Konto hat kein Outlook-Postfach. Verbinde das Konto mit deiner @outlook.com-, @hotmail.com- oder Arbeitsadresse.")
    }
    if code.localizedCaseInsensitiveContains("auth") || code.localizedCaseInsensitiveContains("token") || code == "401" || code == "invalid_grant" {
      return L("De login bij \(d.naam) is verlopen. Ontkoppel en verbind opnieuw.", "Your \(d.naam) sign-in expired. Disconnect and connect again.", "Die Anmeldung bei \(d.naam) ist abgelaufen. Trennen und neu verbinden.")
    }
    if code.localizedCaseInsensitiveContains("denied") || code.localizedCaseInsensitiveContains("forbidden") || code == "403" {
      return L("\(d.naam) geeft Melo geen toegang (\(code)). Ontkoppel en verbind opnieuw.", "\(d.naam) didn't give Melo access (\(code)). Disconnect and connect again.", "\(d.naam) gibt Melo keinen Zugriff (\(code)). Trennen und neu verbinden.")
    }
    return L("\(d.naam) gaf een fout: \(code).", "\(d.naam) returned an error: \(code).", "\(d.naam) meldete einen Fehler: \(code).")
  }

  static func onbereikbaar(_ d: ConnectorDienst, fout: Error) -> String {
    L("(Achtergrond voor Melo: \(d.naam) gaf niets terug. Reden: \(foutZin(d, fout: fout)) Zeg precies dit kort tegen de gebruiker; zeg niet dat er geen mails of afspraken zijn, want dat weet je niet.)",
      "(Note for Melo: \(d.naam) returned nothing. Reason: \(foutZin(d, fout: fout)) Tell the user exactly this, briefly; don't say there are no emails or events, because you don't know that.)",
      "(Hinweis für Melo: \(d.naam) hat nichts geliefert. Grund: \(foutZin(d, fout: fout)) Sag genau das kurz; sag nicht, dass es keine E-Mails oder Termine gibt, denn das weißt du nicht.)")
  }

  static func onbereikbaar(_ d: ConnectorDienst) -> String {
    L("(Achtergrond voor Melo: \(d.naam) kon nu niet worden bereikt (geen verbinding of de login is verlopen). Zeg dat kort en dat ze het bij Koppelingen opnieuw kunnen verbinden.)",
      "(Note for Melo: \(d.naam) couldn't be reached just now (no connection or the sign-in expired). Say so briefly, and that they can reconnect it in Connections.)",
      "(Hinweis für Melo: \(d.naam) war gerade nicht erreichbar (keine Verbindung oder die Anmeldung ist abgelaufen). Sag das kurz und dass man es unter Verbindungen neu verbinden kann.)")
  }
}

// MARK: - NS (treinen)

/// NS-reisinformatie (4 nov 2026: "kijk nou is echt wat een super handige connector is die mensen dagelijks gebruiken").
/// Geen login. Sinds ronde 1 (8 nov) vraagt de app NS via zoek.kamelo.eu/ns (zoek-relay/worker.js), met App Attest; de sleutel
/// van Kamelo staat alleen op de relay. Daarvoor zat hij in de bouw (Info.plist NSSleutel), check-secrets weigerde dat, en
/// TestFlight had dus geen treinen. NS ziet alleen de stations die je opvraagt, en "Kamelo", niet je IP-adres. Vertrektijden,
/// een reis van A naar B en storingen. Stations (± 770) één keer per week opgehaald en op het toestel bewaard.
enum NS {
  /// De weg naar NS: de app zet hier de relay (App.swift, ZoekDienst.ns). Leeg in de extensies en in losse toetsen.
  nonisolated(unsafe) static var relay: (@Sendable (String) async throws -> Data)?
  /// Alleen in Debug en alleen uit de omgeving: toets-ns-live.sh (een los programma) en de simulator, waar App Attest niet
  /// werkt (SIMCTL_CHILD_MELO_NS_SLEUTEL). Nooit in de bouw zelf.
  static var sleutelUitOmgeving: String {
    #if DEBUG
    return ProcessInfo.processInfo.environment["MELO_NS_SLEUTEL"] ?? ""
    #else
    return ""
    #endif
  }
  static var klaar: Bool { relay != nil || !sleutelUitOmgeving.isEmpty }
  static let basis = "https://gateway.apiportal.ns.nl/reisinformatie-api/api"

  enum Vraag: Equatable {
    case vertrek(String)
    /// `dagen`: hoeveel dagen vooruit ("zaterdag", "overmorgen"); "morgen" staat apart.
    case reis(van: String, naar: String, uur: Int?, minuut: Int?, morgen: Bool, dagen: Int = 0)
    case storingen(String?)
  }
  struct Station: Codable, Equatable { var code: String; var naam: String; var namen: [String]; var nl: Bool; var lat: Double? = nil; var lng: Double? = nil }
  struct Vertrek: Equatable { var tijd: Date; var vertraging: Int; var trein: String; var naar: String; var spoor: String; var vervalt: Bool; var bericht: String }
  /// Eén rit (Gedeeld/TreinRit.swift: ook in de extensies, want MeloBericht bewaart hem).
  typealias Reis = TreinRit

  // Herkennen (los te toetsen, zonder netwerk)
  private static let trein = Herken.rx(#"\b(trein|treinen|treintje|ns|spoor|perron|intercity|sprinter|vertrek|vertrekt|vertrekken|vertrektijden|station|overstap|overstappen|train|trains|platform|departures?|zug|züge|bahn|abfahrt)\b"#)
  private static let storing = Herken.rx(#"\b(storing|storingen|werkzaamheden|vertraging|vertragingen|uitval|valt uit|rijdt niet|rijden niet|disruptions?|delays?|engineering works|störung|störungen|bauarbeiten|verspätung)\b"#)
  private static let reisRx = Herken.rx(#"\b(?:van|vanaf|vanuit|from|von)\s+(?:station\s+)?(.+?)\s+(?:naar|to|nach)\s+(?:station\s+)?(.+?)(?=\s+(?:om|rond|at|um|morgen|vandaag|vanavond|vanmiddag|tomorrow|today|heute|welke|wat|hoe|wanneer|en|which|what|how|when|and|welchen|wann|overmorgen|maandag|dinsdag|woensdag|donderdag|vrijdag|zaterdag|zondag|monday|tuesday|wednesday|thursday|friday|saturday|sunday|montag|dienstag|mittwoch|donnerstag|freitag|samstag|sonntag|half|kwart)\b|\s*[?.!,]|\s*$)"#)
  private static let vertrekRx = Herken.rx(#"\b(?:vanaf|vanuit|uit|in|op|bij|from|at|ab|von)\s+(?:station\s+)?((?-i:\p{Lu})[\p{L}.'-]*(?:\s+(?-i:\p{Lu})[\p{L}.'-]*)*)"#)
  private static let tijdRx = Herken.rx(#"\b(?:om|rond|at|um)\s+(\d{1,2})(?:[:.](\d{2}))?"#)
  /// Ook "morgenochtend", "morgenavond" (aan elkaar), niet het Duitse "heute Morgen" (vanochtend). Bugjacht 15 nov.
  private static let morgenRx = Herken.rx(#"(?<!heute\s)\b(morgen(?:ochtend|middag|avond|vroeg)?|tomorrow)\b"#)
  /// "Trein Utrecht Amsterdam", "train Utrecht - Schiphol": twee losse woorden, of twee namen met een streepje of pijl.
  private static let kortRx = Herken.rx(#"^\s*(?:trein|treinen|train|trains|zug)\s+(?:(?!(?:naar|van|vanaf|to|from|nach|von|rijden|rijdt|rijdt|gaan|gaat|niet|gemist|vertraagd|uitgevallen|kwijt|op|om|is|zijn|en|of|missed|late|delayed|cancelled|canceled|not|fällt|fahren)\b)([\p{L}'.]+)\s+(?!(?:naar|van|vanaf|to|from|nach|von|rijden|rijdt|rijdt|gaan|gaat|niet|gemist|vertraagd|uitgevallen|kwijt|op|om|is|zijn|en|of|missed|late|delayed|cancelled|canceled|not|fällt|fahren)\b)([\p{L}'.]+)|(?=.*\s(?:-|→|>)\s)([\p{L}'. ]+?)\s+(?:-|→|>)\s+([\p{L}'. ]+?))\s*\??\s*$"#)
  private static let hoeKom = Herken.rx(#"\b(hoe kom ik|reis|reizen|reisadvies|how do i get|journey|wie komme ich)\b"#)

  /// "om 8", "om 8:15", "om half 9" (8:30), "om kwart over 8", "om kwart voor 9", "8 uur 's avonds" / "om 20:00".
  static func tijd(_ t: String) -> (Int?, Int?) {
    let l = t.lowercased()
    var u: Int?, m: Int?
    if let x = l.firstMatch(of: #/\b(?:om|rond|at|um)\s+half\s+(\d{1,2})\b/#), let h = Int(x.1) { u = h - 1; m = 30 }
    else if let x = l.firstMatch(of: #/\b(?:om|rond)\s+kwart\s+over\s+(\d{1,2})\b/#), let h = Int(x.1) { u = h; m = 15 }
    else if let x = l.firstMatch(of: #/\b(?:om|rond)\s+kwart\s+voor\s+(\d{1,2})\b/#), let h = Int(x.1) { u = h - 1; m = 45 }
    else if let tm = tijdRx.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), let r = Range(tm.range(at: 1), in: t) {
      u = Int(t[r]); m = Range(tm.range(at: 2), in: t).flatMap { Int(t[$0]) } ?? 0
    }
    if let h = u, h < 12, l.range(of: #"('s avonds|s avonds|'s middags|vanavond|vanmiddag|\bpm\b|abends|nachmittags)"#, options: .regularExpression) != nil { u = h + 12 }
    if let h = u, !(0...23).contains(h) { u = nil }
    if let mm = m, !(0...59).contains(mm) { u = nil; m = nil }
    return (u, m)
  }

  static func herken(_ t: String) -> Vraag? {
    let treinwoord = Herken.treft(trein, t)
    if let m = reisRx.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), treinwoord || Herken.treft(hoeKom, t),
       let a = Range(m.range(at: 1), in: t), let b = Range(m.range(at: 2), in: t) {
      let (uur, minuut) = tijd(t)
      func schoon(_ x: Substring) -> String {
        String(x).trimmingCharacters(in: .whitespaces).replacingOccurrences(of: #"^(?i:het|de|the|der|die|das)\s+"#, with: "", options: .regularExpression)
      }
      return .reis(van: schoon(t[a]), naar: schoon(t[b]),
                   uur: uur, minuut: uur == nil ? nil : minuut, morgen: Herken.treft(morgenRx, t), dagen: dagen(t, nu: Date()))
    }
    // Kort, zonder van en naar: "Trein Utrecht Amsterdam", "trein utrecht - amsterdam" (basis-toets 15 nov).
    if let m = kortRx.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)),
       let a = Range(m.range(at: 1), in: t) ?? Range(m.range(at: 3), in: t), let b = Range(m.range(at: 2), in: t) ?? Range(m.range(at: 4), in: t) {
      let (uur, minuut) = tijd(t)
      return .reis(van: String(t[a]).trimmingCharacters(in: .whitespaces), naar: String(t[b]).trimmingCharacters(in: .whitespaces), uur: uur, minuut: uur == nil ? nil : minuut, morgen: Herken.treft(morgenRx, t), dagen: dagen(t, nu: Date()))
    }
    guard treinwoord else { return nil }
    let station = Herken.groep(vertrekRx, t)
    if Herken.treft(storing, t) { return .storingen(station) }
    if let station { return .vertrek(station) }
    return nil
  }

  /// "Amsterdam" → Amsterdam Centraal; "utrecht c" → Utrecht Centraal; "Schiphol" → Schiphol Airport. Eerst precies, dan het begin.
  static func zoek(_ tekst: String, in lijst: [Station]) -> Station? {
    func norm(_ x: String) -> String { x.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).replacingOccurrences(of: ".", with: "").trimmingCharacters(in: .whitespaces) }
    let q = norm(tekst)
    guard !q.isEmpty else { return nil }
    let nl = lijst.filter(\.nl) + lijst.filter { !$0.nl }
    if let s = nl.first(where: { $0.namen.contains { norm($0) == q } || norm($0.code) == q }) { return s }
    let begin = nl.filter { $0.namen.contains { norm($0).hasPrefix(q) } }
    return begin.first { norm($0.naam).hasSuffix("centraal") } ?? begin.min { $0.naam.count < $1.naam.count }
  }

  // Lezen (los te toetsen)
  static func datum(_ s: Any?) -> Date? {
    guard let s = s as? String else { return nil }
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd'T'HH:mm:ssZ"
    return f.date(from: s)
  }
  static func stations(uit j: Any) -> [Station] {
    (((j as? [String: Any])?["payload"] as? [[String: Any]]) ?? []).compactMap { s in
      guard let code = s["code"] as? String, let n = s["namen"] as? [String: Any], let lang = n["lang"] as? String else { return nil }
      let namen = [lang, n["middel"] as? String, n["kort"] as? String].compactMap { $0 } + ((s["synoniemen"] as? [String]) ?? [])
      return Station(code: code, naam: lang, namen: namen, nl: (s["land"] as? String) == "NL", lat: s["lat"] as? Double, lng: s["lng"] as? Double)
    }
  }
  static func vertrekken(uit j: Any) -> [Vertrek] {
    ((((j as? [String: Any])?["payload"] as? [String: Any])?["departures"] as? [[String: Any]]) ?? []).compactMap { d in
      guard let gepland = datum(d["plannedDateTime"]) else { return nil }
      let echt = datum(d["actualDateTime"]) ?? gepland
      let product = d["product"] as? [String: Any]
      return Vertrek(tijd: gepland, vertraging: max(0, Int(echt.timeIntervalSince(gepland) / 60)),
                     trein: (product?["shortCategoryName"] as? String)?.replacingOccurrences(of: "NS ", with: "") ?? (d["trainCategory"] as? String ?? ""),
                     naar: d["direction"] as? String ?? "", spoor: (d["actualTrack"] as? String) ?? (d["plannedTrack"] as? String) ?? "",
                     vervalt: d["cancelled"] as? Bool ?? false,
                     bericht: ((d["messages"] as? [[String: Any]]) ?? []).compactMap { $0["message"] as? String }.joined(separator: "; "))
    }
  }
  static func reizen(uit j: Any) -> [Reis] {
    (((j as? [String: Any])?["trips"] as? [[String: Any]]) ?? []).compactMap { t in
      let legs = (t["legs"] as? [[String: Any]]) ?? []
      guard let eerste = legs.first?["origin"] as? [String: Any], let laatste = legs.last?["destination"] as? [String: Any],
            let van = datum(eerste["plannedDateTime"]), let aan = datum(laatste["plannedDateTime"]) else { return nil }
      let echt = datum(eerste["actualDateTime"]) ?? van
      return Reis(van: van, aan: datum(laatste["actualDateTime"]) ?? aan, minuten: (t["actualDurationInMinutes"] as? Int) ?? (t["plannedDurationInMinutes"] as? Int) ?? 0,
                  overstappen: t["transfers"] as? Int ?? 0, treinen: legs.compactMap { $0["name"] as? String }.joined(separator: ", "),
                  spoor: (eerste["actualTrack"] as? String) ?? (eerste["plannedTrack"] as? String) ?? "",
                  vertraging: max(0, Int(echt.timeIntervalSince(van) / 60)),
                  vervalt: legs.contains { ($0["cancelled"] as? Bool) == true } || ["CANCELLED", "NOT_POSSIBLE"].contains(t["status"] as? String ?? ""),
                  vanStation: eerste["name"] as? String ?? "", naarStation: laatste["name"] as? String ?? "",
                  status: t["status"] as? String, bericht: (t["primaryMessage"] as? [String: Any])?["title"] as? String)
    }
  }
  static func storingen(uit j: Any, bij station: String?) -> [String] {
    let alle = ((j as? [[String: Any]]) ?? []).compactMap { d -> String? in
      guard let titel = d["title"] as? String else { return nil }
      let soort = (d["type"] as? String) == "MAINTENANCE" ? L("werkzaamheden", "engineering works", "Bauarbeiten") : L("storing", "disruption", "Störung")
      return "\(titel) (\(soort))" + ((d["description"] as? String).map { ": " + Tekst.kort($0, 160) } ?? "")
    }
    guard let station, !station.isEmpty else { return Array(alle.prefix(6)) }
    return Array(alle.filter { $0.localizedCaseInsensitiveContains(station) }.prefix(6))
  }

  static func uur(_ d: Date) -> String { let f = DateFormatter(); f.dateFormat = "HH:mm"; return f.string(from: d) }
  static func regel(_ v: Vertrek) -> String {
    var r = "• \(uur(v.tijd)) \(v.trein) " + L("naar", "to", "nach") + " \(v.naar)" + (v.spoor.isEmpty ? "" : ", " + L("spoor", "platform", "Gleis") + " \(v.spoor)")
    if v.vertraging > 0 { r += " (+\(v.vertraging) min)" }
    if v.vervalt { r += L(", rijdt niet", ", cancelled", ", fällt aus") }
    if !v.bericht.isEmpty { r += " | \(v.bericht)" }
    return r
  }
  static func regel(_ r: Reis) -> String {
    var t = "• \(uur(r.van)) → \(uur(r.aan)) (\(r.minuten) min), " + (r.overstappen == 0 ? L("direct", "direct", "direkt") : L("\(r.overstappen)× overstappen", "\(r.overstappen) change(s)", "\(r.overstappen)× umsteigen"))
    t += ", \(r.treinen)" + (r.spoor.isEmpty ? "" : ", " + L("spoor", "platform", "Gleis") + " \(r.spoor)")
    if r.vertraging > 0 { t += " (+\(r.vertraging) min)" }
    if r.vervalt { t += L(", rijdt (deels) niet", ", (partly) cancelled", ", fällt (teilweise) aus") }
    else if let a = r.afwijking { t += " — " + a }
    return t
  }

  /// Het NS-station het dichtst bij een plek (een plek die geen station is, zoals "het Concertgebouw").
  static func dichtstbij(lat: Double, lng: Double, in lijst: [Station]) -> Station? {
    lijst.filter { $0.nl && $0.lat != nil && $0.lng != nil }.min {
      pow($0.lat! - lat, 2) + pow(($0.lng! - lng) * cos(lat * .pi / 180), 2) < pow($1.lat! - lat, 2) + pow(($1.lng! - lng) * cos(lat * .pi / 180), 2)
    }
  }

  /// Wanneer: "om 8 uur" als het al later is dan dat, is morgen (de maker vroeg om 23:05 naar de trein van 8 uur, 4 nov).
  /// `dagen`: hoeveel dagen vooruit ("zaterdag", "overmorgen"; NS.dagen). Zonder uur op een andere dag: 8:00.
  static func moment(uur: Int?, minuut: Int?, morgen: Bool, nu: Date, dagen: Int = 0) -> Date? {
    let vooruit = max(dagen, morgen ? 1 : 0)
    guard uur != nil || vooruit > 0 else { return nil }
    let k = Calendar.current
    var dag = k.date(byAdding: .day, value: vooruit, to: nu)!
    if let uur { dag = k.date(bySettingHour: uur, minute: minuut ?? 0, second: 0, of: dag) ?? dag }
    else { dag = k.date(bySettingHour: 8, minute: 0, second: 0, of: dag) ?? dag }
    if vooruit == 0, uur != nil, dag < nu.addingTimeInterval(-30 * 60) { dag = k.date(byAdding: .day, value: 1, to: dag)! }
    return dag
  }

  /// "zaterdag" → over hoeveel dagen (vandaag = 0 als het vandaag zaterdag is), "overmorgen" → 2. Geen dag genoemd → 0.
  static func dagen(_ t: String, nu: Date) -> Int {
    let l = t.lowercased()
    if l.range(of: #"\b(overmorgen|day after tomorrow|übermorgen)\b"#, options: .regularExpression) != nil { return 2 }
    let namen = [["zondag", "sunday", "sonntag"], ["maandag", "monday", "montag"], ["dinsdag", "tuesday", "dienstag"], ["woensdag", "wednesday", "mittwoch"],
                 ["donderdag", "thursday", "donnerstag"], ["vrijdag", "friday", "freitag"], ["zaterdag", "saturday", "samstag"]]
    for (i, n) in namen.enumerated() where n.contains(where: { l.range(of: "\\b\($0)\\b", options: .regularExpression) != nil }) {
      let vandaag = Calendar.current.component(.weekday, from: nu) - 1
      return (i - vandaag + 7) % 7
    }
    return 0
  }

  /// Wat er aan je gekozen trein veranderde, als zin voor een melding (4 nov: "hij moet je ook up to date houden als er
  /// iets mis gaat"). `nu`: dezelfde rit bij NS (nil = niet meer te vinden); `ander`: de eerstvolgende die wel rijdt. Nil = niets nieuws.
  static func nieuws(oud: Reis, nu: Reis?, ander: Reis?) -> String? {
    let wat = L("Je trein van \(uur(oud.van)) naar \(oud.naarStation)", "Your \(uur(oud.van)) train to \(oud.naarStation)", "Dein Zug um \(uur(oud.van)) nach \(oud.naarStation)")
    let alt = ander.map { L(" Neem die van \(uur($0.van))\($0.spoor.isEmpty ? "" : ", spoor \($0.spoor)").", " Take the \(uur($0.van))\($0.spoor.isEmpty ? "" : ", platform \($0.spoor)").", " Nimm den um \(uur($0.van))\($0.spoor.isEmpty ? "" : ", Gleis \($0.spoor)").") } ?? ""
    guard let nu else { return wat + L(" staat niet meer bij NS.", " is no longer listed by NS.", " steht nicht mehr bei NS.") + alt }
    if nu.vervalt && !oud.vervalt { return wat + L(" rijdt niet.", " is cancelled.", " fällt aus.") + alt }
    var delen: [String] = []
    // Vervangend vervoer, een overstap die je niet haalt, een storing: wat NS er zelf over zegt.
    if let a = nu.afwijking, a != oud.afwijking {
      let ernstig = ["CHANGE_NOT_POSSIBLE", "ALTERNATIVE_TRANSPORT"].contains(nu.status ?? "")
      return wat + ": " + a.prefix(1).lowercased() + a.dropFirst() + "." + (ernstig ? alt : "")
    }
    if nu.vertraging >= oud.vertraging + 3 { delen.append(L("heeft nu \(nu.vertraging) min vertraging", "is now \(nu.vertraging) min late", "hat jetzt \(nu.vertraging) Min. Verspätung")) }
    else if oud.vertraging >= 3 && nu.vertraging == 0 { delen.append(L("rijdt weer op tijd", "is on time again", "ist wieder pünktlich")) }
    if !nu.spoor.isEmpty && !oud.spoor.isEmpty && nu.spoor != oud.spoor { delen.append(L("vertrekt van spoor \(nu.spoor) (was \(oud.spoor))", "leaves from platform \(nu.spoor) (was \(oud.spoor))", "fährt von Gleis \(nu.spoor) (war \(oud.spoor))")) }
    guard !delen.isEmpty else { return nil }
    return wat + " " + delen.joined(separator: L(" en ", " and ", " und ")) + "."
  }

  /// Een gekozen trein die Melo volgt (App/TreinKaart.swift, TreinWacht). `laatst`: de stand die je het laatst te horen kreeg;
  /// zo valt ook een vertraging op die in stapjes van een minuut oploopt.
  struct Wacht: Codable, Equatable { var rit: Reis; var laatst: Reis; var gaan: Date }
  struct WachtUitkomst: Equatable { var melding: String?; var wacht: Wacht?; var nieuwGaan: Date? }

  /// Eén keer kijken: wat NS nu zegt (`ritten`, opgehaald rond de vertrektijd) naast wat je weet. `wacht` nil = stoppen met volgen
  /// (vertrokken, of vervallen en het alternatief is gemeld). `nieuwGaan`: de herinnering om te gaan schuift hierheen.
  static func wachtStap(_ w: Wacht, ritten: [Reis], nu: Date) -> WachtUitkomst {
    if w.rit.van.addingTimeInterval(TimeInterval(w.laatst.vertraging * 60 + 5 * 60)) < nu { return .init(melding: nil, wacht: nil, nieuwGaan: nil) }
    let zelfde = ritten.first { Int($0.van.timeIntervalSince1970) == Int(w.rit.van.timeIntervalSince1970) && $0.treinen == w.rit.treinen }
    let ander = ritten.first { !$0.vervalt && $0.van > w.rit.van && $0.id != w.rit.id && $0.status != "CHANGE_NOT_POSSIBLE" }
    guard let zin = nieuws(oud: w.laatst, nu: zelfde, ander: ander) else { return .init(melding: nil, wacht: w, nieuwGaan: nil) }
    guard let z = zelfde, !z.vervalt else { return .init(melding: zin, wacht: nil, nieuwGaan: nil) }
    var n = w
    n.laatst = z
    let schuif = TimeInterval((z.vertraging - w.laatst.vertraging) * 60)
    n.gaan = w.gaan.addingTimeInterval(schuif)
    return .init(melding: zin, wacht: n, nieuwGaan: schuif != 0 && n.gaan > nu ? n.gaan : nil)
  }

  /// "de tweede", "die van 8:04", "8.04", "de eerste" → welke rit uit de kaart (zeggen in plaats van tikken).
  static func kies(_ t: String, uit ritten: [Reis]) -> Reis? {
    let l = t.lowercased()
    let rangtel = [("eerste|first|erste|1e", 0), ("tweede|second|zweite|2e", 1), ("derde|third|dritte|3e", 2), ("vierde|fourth|vierte|4e", 3), ("laatste|last|letzte", -1)]
    for (w, i) in rangtel where l.range(of: "\\b(\(w))\\b", options: .regularExpression) != nil {
      return i < 0 ? ritten.last : (i < ritten.count ? ritten[i] : nil)
    }
    if let m = l.firstMatch(of: #/\b(\d{1,2})[:.](\d{2})\b/#), let u = Int(m.1), let mi = Int(m.2) {
      let k = Calendar.current
      return ritten.first { k.component(.hour, from: $0.van) == u && k.component(.minute, from: $0.van) == mi }
    }
    return nil
  }

  // MARK: thuis- en werkstation (keuze 5 van de maker, 8 nov)

  /// Een vast station: de code voor NS en de naam om te tonen. Staat in UserDefaults van de app (niet in de back-up van
  /// iCloud anders dan je andere instellingen; Gegevens wissen haalt het weg). Gaat alleen als stationscode naar NS, bij een rit.
  struct VastStation: Codable, Equatable, Sendable { var code: String; var naam: String }
  static let thuisSleutel = "ns.thuis", werkSleutel = "ns.werk", vertrekUurSleutel = "ns.vertrek.uur", vertrekMinuutSleutel = "ns.vertrek.minuut"
  static var thuis: VastStation? {
    get { UserDefaults.standard.data(forKey: thuisSleutel).flatMap { try? JSONDecoder().decode(VastStation.self, from: $0) } }
    set { UserDefaults.standard.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: thuisSleutel) }
  }
  static var werk: VastStation? {
    get { UserDefaults.standard.data(forKey: werkSleutel).flatMap { try? JSONDecoder().decode(VastStation.self, from: $0) } }
    set { UserDefaults.standard.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: werkSleutel) }
  }
  /// Je gewone vertrektijd naar je werk (standaard 08:00): de dagstart zoekt de trein daaromheen als je geen vroege afspraak hebt.
  static var gewoonVertrek: (uur: Int, minuut: Int) {
    let d = UserDefaults.standard
    return (d.object(forKey: vertrekUurSleutel) as? Int ?? 8, d.object(forKey: vertrekMinuutSleutel) as? Int ?? 0)
  }

  /// "trein naar huis", "hoe laat gaat mijn trein naar het werk", "train home", "Zug nach Hause": een reis tussen je thuis- en
  /// werkstation. `mist`: je vroeg erom, maar dat station staat nog niet in Instellingen ("thuis" of "werk").
  enum HuisWerk: Equatable { case reis(Vraag); case mist(String) }
  private static let naarHuis = Herken.rx(#"\b(?:naar|richting)\s+(?:huis|thuis)\b|\bhome\b|\bnach hause\b|\bheim\b"#)
  private static let naarWerk = Herken.rx(#"\b(?:naar|richting)\s+(?:het\s+|m'n\s+|mijn\s+)?(?:werk|kantoor)\b|\bto (?:the\s+)?(?:work|office)\b|\bzur arbeit\b|\bins büro\b"#)
  private static let vanWerk = Herken.rx(#"\b(?:van|vanaf|vanuit)\s+(?:het\s+|m'n\s+|mijn\s+)?(?:werk|kantoor)\b|\bfrom (?:work|the office)\b|\bvon der arbeit\b|\bvom büro\b"#)
  private static let vanHuis = Herken.rx(#"\b(?:van|vanaf|vanuit)\s+(?:huis|thuis)\b|\bfrom home\b|\bvon zu hause\b"#)
  private static let treinWoord = Herken.rx(#"\b(?:trein|treinen|treintje|ns|sprinter|intercity|train|trains|zug|züge|bahn)\b"#)

  static func huisWerk(_ t: String, thuis: String?, werk: String?, nu: Date = Date()) -> HuisWerk? {
    guard Herken.treft(treinWoord, t) else { return nil }
    var van: String?, naar: String?
    if Herken.treft(naarHuis, t) { naar = "thuis" } else if Herken.treft(naarWerk, t) { naar = "werk" }
    if Herken.treft(vanWerk, t) { van = "werk" } else if Herken.treft(vanHuis, t) { van = "thuis" }
    guard van != nil || naar != nil else { return nil }
    if van == nil { van = naar == "thuis" ? "werk" : "thuis" }
    if naar == nil { naar = van == "thuis" ? "werk" : "thuis" }
    guard van != naar else { return nil }
    func station(_ w: String) -> String? { w == "thuis" ? thuis : werk }
    guard let a = station(van!) else { return .mist(van!) }
    guard let b = station(naar!) else { return .mist(naar!) }
    let (uur, minuut) = tijd(t)
    return .reis(.reis(van: a, naar: b, uur: uur, minuut: uur == nil ? nil : minuut, morgen: Herken.treft(morgenRx, t), dagen: dagen(t, nu: nu)))
  }

  /// De zin als je thuis- of werkstation nog niet weet.
  static func mistZin(_ welk: String) -> String {
    welk == "thuis"
      ? L("Ik weet je thuisstation nog niet. Zet het bij Instellingen › Meldingen › Thuisstation, dan zoek ik je trein.",
          "I don't know your home station yet. Set it in Settings › Notifications › Home station and I'll find your train.",
          "Ich kenne deinen Heimatbahnhof noch nicht. Stell ihn unter Einstellungen › Mitteilungen › Heimatbahnhof ein, dann suche ich deinen Zug.")
      : L("Ik weet je werkstation nog niet. Zet het bij Instellingen › Meldingen › Werkstation, dan zoek ik je trein.",
          "I don't know your work station yet. Set it in Settings › Notifications › Work station and I'll find your train.",
          "Ich kenne deinen Arbeitsbahnhof noch nicht. Stell ihn unter Einstellungen › Mitteilungen › Arbeitsbahnhof ein, dann suche ich deinen Zug.")
  }

  /// Stations voor het zoekveld in Instellingen: eerst wat NS.zoek kiest, dan de rest die met de tekst begint of hem bevat.
  /// Nederland eerst, hooguit `max`.
  static func zoekLijst(_ tekst: String, in lijst: [Station], max: Int = 12) -> [Station] {
    func norm(_ x: String) -> String { x.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).replacingOccurrences(of: ".", with: "").trimmingCharacters(in: .whitespaces) }
    let q = norm(tekst)
    guard !q.isEmpty else { return [] }
    let nl = lijst.filter(\.nl) + lijst.filter { !$0.nl }
    var uit: [Station] = []
    if let s = zoek(tekst, in: lijst) { uit.append(s) }
    for s in nl where s.namen.contains(where: { norm($0).hasPrefix(q) }) && !uit.contains(s) { uit.append(s) }
    for s in nl where s.namen.contains(where: { norm($0).contains(q) }) && !uit.contains(s) { uit.append(s) }
    return Array(uit.prefix(max))
  }

  /// Ritten voor de kaart: van, naar (een plek wordt het dichtstbijzijnde station) en rond welke tijd. `noot` zegt wat Melo koos.
  /// `alle`: alle ritten die NS vanaf `om` gaf (tot 6), ook niet afgekapt rond de tijd; voor de dagstart, die zelf kiest welke
  /// op tijd aankomt. De relay laat alleen van, naar en dateTime door (geen searchForArrival), dus zo.
  static func ritten(van a: String, naar b: String, om: Date?, alle: Bool = false, plek: (String) async -> (lat: Double, lng: Double)?) async throws -> (ritten: [Reis], noot: String) {
    let lijst = try await alleStations()
    var noten: [String] = []
    func station(_ x: String) async -> Station? {
      if let s = zoek(x, in: lijst) { return s }
      guard let p = await plek(x), let s = dichtstbij(lat: p.lat, lng: p.lng, in: lijst) else { return nil }
      noten.append(L("\(x) ligt het dichtst bij \(s.naam).", "\(x) is closest to \(s.naam).", "\(x) liegt am nächsten an \(s.naam)."))
      return s
    }
    guard let van = await station(a) else { throw ConnectorFout.dienst(L("geen station of plek '\(a)'", "no station or place '\(a)'", "kein Bahnhof oder Ort '\(a)'")) }
    guard let naar = await station(b) else { throw ConnectorFout.dienst(L("geen station of plek '\(b)'", "no station or place '\(b)'", "kein Bahnhof oder Ort '\(b)'")) }
    if van.code == naar.code { throw ConnectorFout.dienst(L("van en naar zijn hetzelfde station (\(van.naam))", "from and to are the same station (\(van.naam))", "Start und Ziel sind derselbe Bahnhof (\(van.naam))")) }
    var pad = "/v3/trips?fromStation=\(van.code)&toStation=\(naar.code)"
    if let om {
      let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime]
      pad += "&dateTime=" + (f.string(from: om).addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "")
    }
    let r = reizen(uit: try await haal(pad)).map { var x = $0; x.vanCode = van.code; x.naarCode = naar.code; return x }
    if alle { return (Array(r.prefix(6)), noten.joined(separator: " ")) }
    // Rond de gevraagde tijd: niet de rit van een uur eerder bovenaan.
    let vanaf = om?.addingTimeInterval(-20 * 60) ?? .distantPast
    return (Array(r.filter { $0.van >= vanaf }.prefix(4)), noten.joined(separator: " "))
  }

  // Ophalen
  static func haal(_ pad: String) async throws -> Any {
    let eigen = sleutelUitOmgeving
    if eigen.isEmpty {
      guard let relay else { throw ConnectorFout.nietGeregistreerd }
      let data = try await relay(pad)   // een fout van de relay gaat door naar de treinkaart, niet "geen station"
      return (try? JSONSerialization.jsonObject(with: data)) ?? [:]
    }
    var r = URLRequest(url: URL(string: basis + pad)!)
    r.setValue(eigen, forHTTPHeaderField: "Ocp-Apim-Subscription-Key")
    r.timeoutInterval = 15
    let (d, antwoord) = try await URLSession.shared.data(for: r)
    let j = (try? JSONSerialization.jsonObject(with: d)) ?? [:]
    let status = (antwoord as? HTTPURLResponse)?.statusCode ?? 200
    if status >= 400 { throw ConnectorFout.dienst(OAuth.foutcode(j, status: status)) }
    return j
  }
  /// De stations, één keer per week vers (in Caches; geen persoonlijke gegevens).
  static func alleStations() async throws -> [Station] {
    let plek = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("ns-stations-2.json")   // 2: met plek
    if let a = try? plek.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate, Date().timeIntervalSince(a) < 7 * 86400,
       let d = try? Data(contentsOf: plek), let l = try? JSONDecoder().decode([Station].self, from: d), !l.isEmpty { return l }
    let l = stations(uit: try await haal("/v2/stations"))
    // Een lege lijst niet bewaren: dan was elk station een week lang "onbekend" (ronde 1, 8 nov).
    guard !l.isEmpty else { throw ConnectorFout.dienst(L("NS gaf geen stations terug. Probeer het zo nog eens.", "NS returned no stations. Try again in a moment.", "NS hat keine Bahnhöfe geliefert. Versuch es gleich noch einmal.")) }
    try? JSONEncoder().encode(l).write(to: plek)
    return l
  }

  static func achtergrond(_ v: Vraag, nu: Date) async throws -> String {
    let waar = L("NS (reisinformatie, net opgehaald)", "NS (travel information, just fetched)", "NS (Reiseinformationen, gerade abgerufen)")
    func onbekend(_ x: String) -> String {
      L("(Achtergrond voor Melo: NS kent geen station '\(x)'. Vraag kort welk station de gebruiker bedoelt; verzin geen tijden.)",
        "(Note for Melo: NS has no station '\(x)'. Briefly ask which station the user means; don't make up times.)",
        "(Hinweis für Melo: NS kennt keinen Bahnhof '\(x)'. Frag kurz, welcher Bahnhof gemeint ist; erfinde keine Zeiten.)")
    }
    switch v {
    case .vertrek(let naam):
      guard let s = zoek(naam, in: try await alleStations()) else { return onbekend(naam) }
      let l = vertrekken(uit: try await haal("/v2/departures?station=\(s.code)&maxJourneys=8"))
      return Tekst.achtergrond(wat: L("vertrektijden van \(s.naam)", "departures from \(s.naam)", "Abfahrten ab \(s.naam)"), waar: waar, regels: l.map(regel))
    case .reis(let a, let b, let u, let m, let morgen, let dagen):
      let lijst = try await alleStations()
      guard let van = zoek(a, in: lijst) else { return onbekend(a) }
      guard let naar = zoek(b, in: lijst) else { return onbekend(b) }
      var pad = "/v3/trips?fromStation=\(van.code)&toStation=\(naar.code)"
      if let dag = moment(uur: u, minuut: m, morgen: morgen, nu: nu, dagen: dagen) {
        let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime]
        pad += "&dateTime=" + (f.string(from: dag).addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "")
      }
      let l = reizen(uit: try await haal(pad))
      return Tekst.achtergrond(wat: L("reizen van \(van.naam) naar \(naar.naam)", "journeys from \(van.naam) to \(naar.naam)", "Verbindungen von \(van.naam) nach \(naar.naam)"), waar: waar, regels: l.prefix(4).map(regel))
    case .storingen(let naam):
      let s = try await naam.asyncMap { n in zoek(n, in: try await alleStations()) }
      let l = storingen(uit: try await haal("/v3/disruptions?isActive=true"), bij: s?.naam ?? naam)
      let wat = s.map { L("storingen en werkzaamheden rond \($0.naam)", "disruptions and engineering works around \($0.naam)", "Störungen und Bauarbeiten rund um \($0.naam)") }
        ?? L("storingen en werkzaamheden", "disruptions and engineering works", "Störungen und Bauarbeiten")
      return Tekst.achtergrond(wat: wat, waar: waar, regels: l.map { "• " + $0 })
    }
  }
}

private extension Optional {
  func asyncMap<U>(_ f: (Wrapped) async throws -> U?) async rethrows -> U? { guard let w = self else { return nil }; return try await f(w) }
}

// MARK: - hulpjes

enum Herken {
  static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }
  static func groep(_ r: NSRegularExpression, _ t: String) -> String? {
    guard let m = r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), let g = Range(m.range(at: 1), in: t) else { return nil }
    return String(t[g]).trimmingCharacters(in: .whitespaces)
  }
  private static let woordenTijd: Set<String> = ["vandaag", "morgen", "overmorgen", "gisteren", "week", "vorige", "volgende", "deze", "today", "tomorrow", "yesterday", "last", "next", "this", "heute", "gestern", "übermorgen", "letzte", "nächste", "diese", "woche", "maand", "month", "monat"]
  static func tijdwoord(_ w: String) -> Bool { woordenTijd.contains(w) }

  /// Vandaag, morgen, overmorgen, deze week of volgende week; nil als de vraag geen dag noemt.
  static func dag(_ t: String, nu: Date) -> DateInterval? {
    let k = Calendar.current, vandaag = k.startOfDay(for: nu), l = t.lowercased()
    func dagen(_ van: Int, _ aantal: Int) -> DateInterval { DateInterval(start: k.date(byAdding: .day, value: van, to: vandaag)!, duration: Double(aantal) * 86400) }
    if l.range(of: #"\b(overmorgen|day after tomorrow|übermorgen)\b"#, options: .regularExpression) != nil { return dagen(2, 1) }
    if l.range(of: #"\b(volgende week|next week|nächste woche)\b"#, options: .regularExpression) != nil {
      let begin = k.dateInterval(of: .weekOfYear, for: nu)!.end
      return DateInterval(start: begin, duration: 7 * 86400)
    }
    if l.range(of: #"\b(deze week|this week|diese woche)\b"#, options: .regularExpression) != nil { return DateInterval(start: vandaag, end: k.dateInterval(of: .weekOfYear, for: nu)!.end) }
    // Vanochtend vóór morgen: "heute Morgen" is vanochtend, en "vanmorgen" bevat "morgen" (bugjacht 15 nov). "Morgenochtend",
    // "morgenavond" aan elkaar is morgen; die vielen eerst door (\bmorgen\b) en gaven de hele week of vandaag.
    if l.range(of: #"\b(vanmorgen|vanochtend|this morning|heute morgen|heute früh)\b"#, options: .regularExpression) != nil { return dagen(0, 1) }
    if l.range(of: #"\b(morgen(ochtend|middag|avond|vroeg)?|tomorrow)\b"#, options: .regularExpression) != nil { return dagen(1, 1) }
    if l.range(of: #"\b(vandaag|today|heute|vanmiddag|vanavond|this afternoon|tonight)\b"#, options: .regularExpression) != nil { return dagen(0, 1) }
    return nil
  }
}

enum Tekst {
  static func q(_ s: String) -> String { s.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? s }
  static func kort(_ s: String, _ n: Int) -> String { String(s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces).prefix(n)) }
  /// ISO-datum van Graph, Dropbox of GitHub (met of zonder Z en fracties).
  static func datum(_ s: String?) -> Date? {
    guard var s, !s.isEmpty else { return nil }
    let f = ISO8601DateFormatter()
    if let d = f.date(from: s) { return d }
    f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    if let d = f.date(from: s) { return d }
    if let p = s.firstIndex(of: ".") { s = String(s[..<p]) }   // agenda: "2026-11-03T09:00:00.0000000" in je eigen tijdzone
    let g = DateFormatter(); g.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"; g.locale = Locale(identifier: "en_US_POSIX")
    return g.date(from: s)
  }
  static func wanneer(_ d: Date) -> String {
    let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.setLocalizedDateFormatFromTemplate("EEE d MMM HH:mm"); return f.string(from: d)
  }
  static func dag(_ d: Date) -> String {
    let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.setLocalizedDateFormatFromTemplate("EEE d MMM"); return f.string(from: d)
  }
  /// Eén blok achtergrond per dienst: wat het is, waar het vandaan komt, en dat Melo niets mag verzinnen.
  static func achtergrond(wat: String, waar: String, regels: [String]) -> String {
    if regels.isEmpty {
      return L("(Achtergrond voor Melo: in \(waar) zijn geen \(wat) gevonden. Zeg dat kort en eerlijk; verzin niets.)",
               "(Note for Melo: no \(wat) were found in \(waar). Say so briefly and honestly; don't make anything up.)",
               "(Hinweis für Melo: in \(waar) wurden keine \(wat) gefunden. Sag das kurz und ehrlich; erfinde nichts.)")
    }
    return L("(Achtergrond voor Melo: dit zijn de \(wat) uit \(waar), net opgehaald. Gebruik alleen wat hier staat en verzin niets.\n",
             "(Note for Melo: these are the \(wat) from \(waar), just fetched. Only use what is here and don't make anything up.\n",
             "(Hinweis für Melo: das sind die \(wat) aus \(waar), gerade abgerufen. Nutze nur, was hier steht, und erfinde nichts.\n")
      // Elke regel als data: tussen «», zonder haakjes, zodat een onderwerp of titel het blok niet kan afsluiten (harnas 4 nov).
      + Herkomst.regel + "\n" + regels.map { Herkomst.alsData($0, max: 400) }.joined(separator: "\n") + ")"
  }
}

private extension Data {
  var base64URL: String { base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "") }
}

/// Waar het inlogscherm van de dienst boven komt.
private final class Anker: NSObject, ASWebAuthenticationPresentationContextProviding {
  static let gedeeld = Anker()
  func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
    #if os(iOS)
    return UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first ?? ASPresentationAnchor()
    #else
    return NSApp.keyWindow ?? NSApp.windows.first ?? ASPresentationAnchor()
    #endif
  }
}

// MARK: - scherm

/// Connectors: kaal zoals de kaarten (1–2 nov): per dienst icoon, naam, wat je ermee hebt, één knop.
struct ConnectorsLijst: View {
  @State private var aan: Set<ConnectorDienst> = Set(ConnectorDienst.allCases.filter(\.aan))
  @State private var bezig: ConnectorDienst?
  @State private var melding: (ConnectorDienst, String)?
  @State private var githubCode: GitHub.Code?
  @Environment(\.openURL) private var open

  var body: some View {
    VStack(spacing: Ruimte.bij) {
      // App Review 2.1: geen "komt eraan". Het land (MeloRegio): NS alleen in Nederland, tenzij je hem al aan had.
      ForEach(ConnectorDienst.allCases.filter { $0.aan || ($0.klaar && $0.inDitLand) }) { d in rij(d) }
    }
  }

  private func rij(_ d: ConnectorDienst) -> some View {
    VStack(alignment: .leading, spacing: Ruimte.bij) {
      HStack(spacing: Ruimte.groep) {
        Image(systemName: d.icoon).font(.system(size: meeschalend(15), weight: .medium)).foregroundStyle(Color(hex: 0x1A8CFF))
          .frame(width: 32, height: 32).background(Color(hex: 0x1A8CFF).opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          Text(d.naam).font(.system(size: meeschalend(15), weight: .medium))
          Text(aan.contains(d) ? account(d) : d.belofte).font(.system(size: meeschalend(13))).foregroundStyle(.secondary).lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
        }
        Spacer(minLength: Ruimte.bij)
        if bezig == d { ProgressView().controlSize(.small) }
        else if aan.contains(d) {
          Button(L("Ontkoppel", "Disconnect", "Trennen")) { ontkoppel(d) }.buttonStyle(.bordered)
        } else if d != .icloud {
          Button(L("Verbind", "Connect", "Verbinden")) { verbind(d) }.buttonStyle(.borderedProminent)
        }
      }
      if d == .github, let c = githubCode {
        HStack(spacing: Ruimte.bij) {
          Text(c.gebruiker).font(.system(size: meeschalend(17), weight: .semibold, design: .monospaced)).textSelection(.enabled)
          Text(L("typ deze code op GitHub", "enter this code on GitHub", "gib diesen Code bei GitHub ein")).font(.system(size: meeschalend(13))).foregroundStyle(.secondary)
          Spacer(minLength: 0)
          Button(L("Open GitHub", "Open GitHub", "GitHub öffnen")) { kopieer(c.gebruiker); open(c.url) }.buttonStyle(.bordered)
        }
      }
      if d == .icloud, !aan.contains(d) { ICloudInlog { aan.insert(.icloud) } }
      if d == .gmail, !aan.contains(d) { ICloudInlog(gmail: true) { aan.insert(.gmail) } }
      if let m = melding, m.0 == d { Text(m.1).font(.system(size: meeschalend(13))).foregroundStyle(.secondary) }
      // Wat er de laatste keer misging (Connectors.aanwijzing), zodat je ziet waarom Melo niets vond.
      if aan.contains(d), let f = UserDefaults.standard.string(forKey: "connector.fout.\(d.rawValue)") { Text(f).font(.system(size: meeschalend(13))).foregroundStyle(.secondary) }
      #if os(iOS)
      // Mail beantwoorden en opruimen op de iPhone zelf (3 nov); op de Mac doet Apple Mail dat (Voorstellen.swift).
      if d == .outlook, aan.contains(d) || toonMail { Divider(); OutlookMailSchakelaars() }
      #endif
    }
    .padding(Ruimte.groep)
    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.primary.opacity(0.035)))
  }

  #if os(iOS)
  /// Proef (alleen DEBUG): -toonMailSchakelaars laat de schakelaars zien zonder Microsoft-login (screenshots).
  private var toonMail: Bool {
    #if DEBUG
    Proef.args.contains("-toonMailSchakelaars")
    #else
    false
    #endif
  }
  #endif

  private func account(_ d: ConnectorDienst) -> String {
    if d == .ns { return L("Reisinformatie", "Travel information", "Reiseinformationen") }
    let a = d.plek.flatMap { Sleutelhanger.lees($0) }?.account ?? ""
    return a.isEmpty ? L("Verbonden", "Connected", "Verbunden") : a
  }

  private func verbind(_ d: ConnectorDienst) {
    melding = nil
    guard d.klaar else {
      melding = (d, ConnectorDienst.komtEraan(d))
      return
    }
    bezig = d
    Task { @MainActor in
      defer { bezig = nil; githubCode = nil }
      do {
        switch d {
        case .dropbox: try await Dropbox.verbind()
        case .googleAgenda, .googleDrive: try await Google.verbind(d)
        case .icloud, .gmail: return   // met adres en wachtwoord: ICloudInlog (Gmail via IMAP sinds 3 dec)
        case .ns: UserDefaults.standard.set(true, forKey: "connector.ns")
        case .github:
          let c = try await GitHub.vraagCode()
          githubCode = c
          kopieer(c.gebruiker); open(c.url)
          try await GitHub.wacht(op: c)
        default:
          // Ook zonder bewaard adres opnieuw inloggen (14 nov): anders bleef een oude of halve login hangen.
          if !Sleutelhanger.echtIngelogd(.microsoft) { try await Microsoft.verbind() }
          ConnectorStand.zet(d, true)
        }
        aan.insert(d)
      }
      catch ConnectorFout.afgebroken {}
      catch { melding = (d, L("Verbinden lukte niet. Probeer het nog eens.", "Couldn't connect. Please try again.", "Verbinden hat nicht geklappt. Versuch es noch einmal.")) }
    }
  }

  private func ontkoppel(_ d: ConnectorDienst) {
    switch d {
    case .dropbox: Sleutelhanger.wis(.dropbox)
    case .github: Sleutelhanger.wis(.github)
    // Los: ook de antwoordvoorstellen van die mailbox uit (zoals bij Outlook).
    case .gmail: GmailIMAP.ontkoppel(); Gmail.ontkoppel(); UserDefaults.standard.set(false, forKey: "gmail.mailAntwoord")
    case .googleAgenda, .googleDrive: Google.ontkoppel(d)
    case .icloud: Sleutelhanger.wis(.icloud); UserDefaults.standard.set(false, forKey: "icloud.mailAntwoord")
    case .ns: UserDefaults.standard.set(false, forKey: "connector.ns")
    default:
      ConnectorStand.zet(d, false)
      // De laatste Microsoft-dienst uit: dan ook de login weg.
      if !ConnectorDienst.allCases.contains(where: { $0.microsoft && $0.aan }) { Sleutelhanger.wis(.microsoft); for k in [Microsoft.schrijfSleutel, Microsoft.agendaSchrijfSleutel, Microsoft.takenSchrijfSleutel, Microsoft.bestandenSchrijfSleutel] { UserDefaults.standard.set(false, forKey: k) } }
    }
    aan.remove(d)
  }

  private func kopieer(_ s: String) {
    #if os(iOS)
    UIPasteboard.general.string = s
    #else
    NSPasteboard.general.clearContents(); NSPasteboard.general.setString(s, forType: .string)
    #endif
  }
}

/// De pagina met kop (Mac: rechts naast de zijbalk; iPhone: vanuit het menu). Op de iPhone zoals Connectors bij ChatGPT
/// (4 nov: "moet zoals bij chatgpt he"): een kale lijst met merktegel, naam en wat je ermee hebt, en per connector een
/// eigen pagina met groot logo, één zwarte knop en wat Melo mag. De Mac houdt de lijst met knoppen in de rij.
struct ConnectorsPagina: View {
  var body: some View {
    #if os(iOS)
    ConnectorsOverzicht()
    #else
    ScrollView {
      VStack(alignment: .leading, spacing: Ruimte.groep) {
        Text(L("Koppelingen", "Connections", "Verbindungen")).font(.system(size: meeschalend(22), weight: .semibold))
        ConnectorsLijst()
      }
      .padding(.horizontal, Ruimte.groep).padding(.vertical, Ruimte.sectie).frame(maxWidth: 560, alignment: .leading).frame(maxWidth: .infinity, alignment: .leading)
    }
    #endif
  }
}

/// De tegel met het logo, rond zoals een app-icoon en altijd wit (ook donker), zoals de connectors bij ChatGPT.
struct ConnectorTegel: View {
  let dienst: ConnectorDienst
  var maat: CGFloat = 36
  var body: some View {
    let vorm = RoundedRectangle(cornerRadius: maat * 0.24, style: .continuous)
    Group {
      if dienst.google || dienst == .icloud {
        // Google en iCloud Mail: een symbool in de kleur van de dienst (nog geen merklogo, zie ConnectorDienst.logo).
        Image(systemName: dienst.icoon).font(.system(size: maat * 0.46, weight: .semibold))
          .foregroundStyle(Color(hex: dienst == .gmail ? 0xEA4335 : dienst == .googleAgenda ? 0x1A73E8 : dienst == .googleDrive ? 0x188038 : 0x1A8CFF))
      } else if dienst == .todo {
        // Microsoft To Do: het blauwe vinkje op wit, zoals het app-icoon (6 nov: niet meer het Microsoft-logo, dat stond ook bij OneDrive).
        Image(systemName: "checkmark").font(.system(size: maat * 0.5, weight: .heavy))
          .foregroundStyle(LinearGradient(colors: [Color(hex: 0x3E8EF7), Color(hex: 0x1950C8)], startPoint: .topLeading, endPoint: .bottomTrailing))
      } else {
        Image(dienst.logo.naam).resizable().interpolation(.high).scaledToFit()
          .padding(dienst.logo.vol ? 0 : maat * 0.2)
      }
    }
      .frame(width: maat, height: maat)
      .background(vorm.fill(.white))
      .clipShape(vorm)
      .overlay(vorm.strokeBorder(.black.opacity(0.08), lineWidth: 0.5))
      .accessibilityHidden(true)
  }
}

/// iCloud Mail verbinden: je adres en een app-specifiek wachtwoord (Apple laat apps van anderen niet met je gewone wachtwoord
/// in). Eerst inloggen bij iCloud, pas daarna in de Sleutelhanger. Het wachtwoord komt nooit in een log of melding.
struct ICloudInlog: View {
  /// Gmail via IMAP (3 dec): hetzelfde formulier, met een app-wachtwoord van Google.
  var gmail = false
  var klaar: () -> Void
  @State private var adres = ""
  @State private var wachtwoord = ""
  @State private var bezig = false
  @State private var fout: String?
  @Environment(\.openURL) private var open

  var body: some View {
    // 3 dec ("bizar onduidelijk dit"): drie genummerde stappen in de volgorde waarin je ze doet. Eerst het wachtwoord
    // maken (grote knop naar de juiste pagina), dan je adres, dan plakken, dan Verbind.
    VStack(alignment: .leading, spacing: Ruimte.groep) {
      stap(1, gmail ? L("Maak een app-wachtwoord bij Google", "Create an app password at Google", "Erstelle ein App-Passwort bei Google")
                    : L("Maak een app-wachtwoord bij Apple", "Create an app password at Apple", "Erstelle ein App-Passwort bei Apple"),
           gmail ? L("Geef het de naam Melo en kopieer de 16 letters. Verificatie in twee stappen moet aan staan.",
                     "Name it Melo and copy the 16 letters. 2-Step Verification must be on.",
                     "Nenne es Melo und kopiere die 16 Buchstaben. Die Bestätigung in zwei Schritten muss an sein.")
                 : L("Kies Inloggen en beveiliging › App-specifieke wachtwoorden, noem het Melo en kopieer het.",
                     "Choose Sign-In and Security › App-Specific Passwords, name it Melo and copy it.",
                     "Wähle Anmeldung und Sicherheit › App-spezifische Passwörter, nenne es Melo und kopiere es."))
      Button { open(URL(string: gmail ? "https://myaccount.google.com/apppasswords" : "https://account.apple.com/account/manage")!) } label: {
        Label(gmail ? L("Open je Google-account", "Open your Google account", "Google-Konto öffnen") : L("Open je Apple-account", "Open your Apple account", "Apple-Account öffnen"),
              systemImage: "arrow.up.right.square")
          .font(.system(size: meeschalend(16), weight: .semibold)).foregroundStyle(.primary)
          .frame(maxWidth: .infinity).frame(height: 48).background(Capsule().fill(Color.primary.opacity(0.08)))
      }
      .buttonStyle(.plain).accessibilityIdentifier(gmail ? "gmail.open" : "icloud.open")

      stap(2, gmail ? L("Je Gmail-adres", "Your Gmail address", "Deine Gmail-Adresse") : L("Je iCloud-adres", "Your iCloud address", "Deine iCloud-Adresse"), nil)
      TextField(gmail ? L("naam@gmail.com", "name@gmail.com", "name@gmail.com") : L("naam@icloud.com", "name@icloud.com", "name@icloud.com"), text: $adres)
        .textContentType(.username).autocorrectionDisabled()
        #if os(iOS)
        .keyboardType(.emailAddress).textInputAutocapitalization(.never)
        #endif
        .padding(Ruimte.groep).background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.06)))
        .accessibilityIdentifier(gmail ? "gmail.adres" : "icloud.adres")

      stap(3, L("Plak het app-wachtwoord", "Paste the app password", "Füge das App-Passwort ein"), nil)
      HStack(spacing: Ruimte.bij) {
        SecureField(gmail ? L("16 letters", "16 letters", "16 Buchstaben") : L("xxxx-xxxx-xxxx-xxxx", "xxxx-xxxx-xxxx-xxxx", "xxxx-xxxx-xxxx-xxxx"), text: $wachtwoord)
          .textContentType(.password)
          .padding(Ruimte.groep).background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.06)))
          .accessibilityIdentifier(gmail ? "gmail.wachtwoord" : "icloud.wachtwoord")
        #if os(iOS)
        // Plakken zonder de melding "Melo wil plakken": de systeemknop van iOS.
        PasteButton(payloadType: String.self) { w in if let t = w.first { wachtwoord = t.trimmingCharacters(in: .whitespacesAndNewlines) } }
          .labelStyle(.iconOnly).buttonBorderShape(.capsule)
        #endif
      }

      if let fout { Text(fout).font(.system(size: meeschalend(13))).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true) }
      Button { verbind() } label: {
        Group { if bezig { ProgressView() } else { Text(L("Verbind", "Connect", "Verbinden")).font(.system(size: meeschalend(16), weight: .semibold)) } }
          .foregroundStyle(.background)
          .frame(maxWidth: .infinity).frame(height: 48).background(Capsule().fill(Color.primary))
      }
      .buttonStyle(.plain).disabled(bezig || !adres.contains("@") || wachtwoord.isEmpty)
      .opacity(bezig || !adres.contains("@") || wachtwoord.isEmpty ? 0.4 : 1)
      .accessibilityIdentifier(gmail ? "verbind.gmail" : "verbind.icloud")
      Text(gmail
           ? L("Je logt rechtstreeks in bij Google, niet bij Kamelo. Melo leest alleen en markeert niets als gelezen. Je gewone Google-wachtwoord werkt hier niet.",
               "You sign in straight with Google, not with Kamelo. Melo only reads and marks nothing as read. Your normal Google password won't work here.",
               "Du meldest dich direkt bei Google an, nicht bei Kamelo. Melo liest nur und markiert nichts als gelesen. Dein normales Google-Passwort geht hier nicht.")
           : L("Je logt in bij Apple, niet bij Kamelo. Melo leest alleen en markeert niets als gelezen. Je gewone Apple-wachtwoord werkt hier niet.",
               "You sign in with Apple, not with Kamelo. Melo only reads and marks nothing as read. Your normal Apple password won't work here.",
               "Du meldest dich bei Apple an, nicht bei Kamelo. Melo liest nur und markiert nichts als gelesen. Dein normales Apple-Passwort geht hier nicht."))
        .font(.system(size: meeschalend(13))).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }
    #if DEBUG && os(iOS)
    // Proef: -icloudInvullen <adres> vult in en tikt Verbind, tegen de nagebootste server (NepIMAP); met -icloudFout een
    // verkeerd wachtwoord, met -icloudGewoon een gewoon wachtwoord.
    .onAppear {
      guard let a = Proef.waarde("-icloudInvullen") else { return }
      adres = a
      wachtwoord = Proef.args.contains("-icloudFout") ? "fout-fout-fout-fout" : Proef.args.contains("-icloudGewoon") ? "Welkom2026!" : NepIMAP.wachtwoord
      if !Proef.args.contains("-icloudNietTikken") { verbind() }
    }
    #endif
  }

  /// Een genummerde stap: cijfer in een rondje, de kop, en eventueel één regel uitleg eronder.
  private func stap(_ n: Int, _ kop: String, _ uitleg: String?) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: Ruimte.bij) {
      Text("\(n)").font(.system(size: meeschalend(13), weight: .bold)).foregroundStyle(.background)
        .frame(width: 22, height: 22).background(Circle().fill(Color.primary))
      VStack(alignment: .leading, spacing: 4) {
        Text(kop).font(.system(size: meeschalend(16), weight: .semibold))
        if let uitleg { Text(uitleg).font(.system(size: meeschalend(13))).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
      }
    }
    .accessibilityElement(children: .combine)
  }

  private func verbind() {
    fout = nil
    // Een gewoon wachtwoord laat Gmail niet toe: zeg het meteen, zonder het naar Google te sturen.
    if gmail {
      guard GmailIMAP.lijktAppWachtwoord(wachtwoord) else {
        fout = L("Dit lijkt geen app-wachtwoord van Google (zestien letters). Je gewone Google-wachtwoord werkt hier niet.",
                 "This doesn't look like a Google app password (sixteen letters). Your normal Google password won't work here.",
                 "Das sieht nicht nach einem App-Passwort von Google aus (sechzehn Buchstaben). Dein normales Google-Passwort geht hier nicht.")
        return
      }
      bezig = true
      Task { @MainActor in
        defer { bezig = false }
        do { try await GmailIMAP.verbind(adres: adres, wachtwoord: wachtwoord); wachtwoord = ""; klaar() }
        catch { fout = Connectors.foutZin(.gmail, fout: error) }
      }
      return
    }
    // Een gewoon wachtwoord laat iCloud niet toe: zeg het meteen, zonder het naar Apple te sturen.
    guard ICloudMail.lijktAppWachtwoord(wachtwoord) else {
      fout = L("Dit lijkt geen app-specifiek wachtwoord (vier groepjes van vier letters). Je gewone Apple-wachtwoord werkt hier niet.",
               "This doesn't look like an app-specific password (four groups of four letters). Your normal Apple password won't work here.",
               "Das sieht nicht nach einem app-spezifischen Passwort aus (vier Gruppen à vier Buchstaben). Dein normales Apple-Passwort geht hier nicht.")
      return
    }
    bezig = true
    Task { @MainActor in
      defer { bezig = false }
      do { try await ICloudMail.verbind(adres: adres, wachtwoord: wachtwoord); wachtwoord = ""; klaar() }
      catch { fout = Connectors.foutZin(.icloud, fout: error) }
    }
  }
}

#if os(iOS)
/// Wat er per connector speelt, gedeeld tussen de lijst en de pagina.
@MainActor final class ConnectorStaat: ObservableObject {
  @Published var aan: Set<ConnectorDienst> = Set(ConnectorDienst.allCases.filter(\.aan))
  @Published var bezig: ConnectorDienst?
  @Published var melding: (ConnectorDienst, String)?
  @Published var githubCode: GitHub.Code?

  func account(_ d: ConnectorDienst) -> String {
    if d == .ns { return L("Reisinformatie", "Travel information", "Reiseinformationen") }
    let a = d.plek.flatMap { Sleutelhanger.lees($0) }?.account ?? ""
    return a.isEmpty ? L("Verbonden", "Connected", "Verbunden") : a
  }

  func verbind(_ d: ConnectorDienst, open: OpenURLAction) {
    melding = nil
    guard d.klaar else {
      melding = (d, ConnectorDienst.komtEraan(d))
      return
    }
    bezig = d
    Task { @MainActor in
      defer { bezig = nil; githubCode = nil }
      do {
        switch d {
        case .dropbox: try await Dropbox.verbind()
        case .googleAgenda, .googleDrive: try await Google.verbind(d)
        case .icloud, .gmail: return   // met adres en wachtwoord: ICloudInlog (Gmail via IMAP sinds 3 dec)
        case .ns: UserDefaults.standard.set(true, forKey: "connector.ns")
        case .github:
          let c = try await GitHub.vraagCode()
          githubCode = c
          UIPasteboard.general.string = c.gebruiker; open(c.url)
          try await GitHub.wacht(op: c)
        default:
          // Ook zonder bewaard adres opnieuw inloggen (14 nov): anders bleef een oude of halve login hangen.
          if !Sleutelhanger.echtIngelogd(.microsoft) { try await Microsoft.verbind() }
          for x in d.delen { ConnectorStand.zet(x, true) }
        }
        aan.formUnion(d.delen)
      }
      catch ConnectorFout.afgebroken {}
      catch { melding = (d, L("Verbinden lukte niet. Probeer het nog eens.", "Couldn't connect. Please try again.", "Verbinden hat nicht geklappt. Versuch es noch einmal.")) }
    }
  }

  func ontkoppel(_ d: ConnectorDienst) {
    switch d {
    case .dropbox: Sleutelhanger.wis(.dropbox)
    case .github: Sleutelhanger.wis(.github)
    // Los: ook de antwoordvoorstellen van die mailbox uit (zoals bij Outlook).
    case .gmail: GmailIMAP.ontkoppel(); Gmail.ontkoppel(); UserDefaults.standard.set(false, forKey: "gmail.mailAntwoord")
    case .googleAgenda, .googleDrive: Google.ontkoppel(d)
    case .icloud: Sleutelhanger.wis(.icloud); UserDefaults.standard.set(false, forKey: "icloud.mailAntwoord")
    case .ns: UserDefaults.standard.set(false, forKey: "connector.ns")
    default:
      for x in d.delen { ConnectorStand.zet(x, false) }
      // Outlook los: ook antwoorden voorstellen en opruimen uit (App/MailVoorstellen.swift), zoals op de Mac. Anders bleven ze
      // aan zonder schakelaar om ze uit te zetten (review koppelingen 4 nov).
      if d == .outlook { ["outlook.mailAntwoord", "outlook.mailOpruimen"].forEach { UserDefaults.standard.set(false, forKey: $0) } }
      if !ConnectorDienst.allCases.contains(where: { $0.microsoft && $0.aan }) { Sleutelhanger.wis(.microsoft); for k in [Microsoft.schrijfSleutel, Microsoft.agendaSchrijfSleutel, Microsoft.takenSchrijfSleutel, Microsoft.bestandenSchrijfSleutel] { UserDefaults.standard.set(false, forKey: k) } }
    }
    aan.subtract(d.delen)
  }

  /// Ander Microsoft-account (14 nov, de maker wilde naar zijn hotmail): de oude login weg en altijd de inlogpagina van Microsoft
  /// (prompt=select_account). Alle Microsoft-rijen die aanstonden gebruiken daarna het nieuwe account.
  func anderAccount(_ d: ConnectorDienst) {
    melding = nil
    bezig = d
    Task { @MainActor in
      defer { bezig = nil }
      // Afbreken (of mislukken) laat de oude login staan (review 15 nov: wie "Ander account" tikte en het blad van Microsoft
      // sloot, was zijn login kwijt en alle Microsoft-rijen gingen uit).
      let oud = Sleutelhanger.lees(.microsoft)
      Microsoft.wisLogin()
      do {
        try await Microsoft.verbind()
        for x in d.delen { ConnectorStand.zet(x, true) }
        aan = Set(ConnectorDienst.allCases.filter(\.aan))
      } catch {
        if let oud, Sleutelhanger.lees(.microsoft) == nil { Sleutelhanger.bewaar(oud, .microsoft) }
        aan = Set(ConnectorDienst.allCases.filter(\.aan))
        if case ConnectorFout.afgebroken = error {} else {
          melding = (d, L("Inloggen lukte niet. Probeer het nog eens.", "Couldn't sign in. Please try again.", "Anmelden hat nicht geklappt. Versuch es noch einmal."))
        }
      }
    }
  }

  /// Opnieuw koppelen na een verlopen login (15 nov). Microsoft logt altijd opnieuw in (Verbind slaat dat over als er een
  /// adres staat); de oude sleutel blijft tot de nieuwe er is, dus afbreken verandert niets.
  func opnieuw(_ d: ConnectorDienst, open: OpenURLAction) {
    guard d.microsoft else { verbind(d, open: open); return }
    melding = nil
    bezig = d
    Task { @MainActor in
      defer { bezig = nil }
      do { try await Microsoft.verbind() }
      catch ConnectorFout.afgebroken {}
      catch { melding = (d, L("Inloggen lukte niet. Probeer het nog eens.", "Couldn't sign in. Please try again.", "Anmelden hat nicht geklappt. Versuch es noch einmal.")) }
    }
  }

  /// De andere Microsoft-rijen die nu aanstaan (zelfde login).
  func andereMicrosoft(_ d: ConnectorDienst) -> [ConnectorDienst] {
    guard d.microsoft else { return [] }
    return ConnectorDienst.rijen.filter { $0.microsoft && $0 != d && isAan($0) }
  }

  /// Alle Microsoft-rijen uit en de login weg.
  func ontkoppelMicrosoft() {
    for x in ConnectorDienst.rijen where x.microsoft && isAan(x) { ontkoppel(x) }
    Microsoft.wisLogin(); UserDefaults.standard.set(false, forKey: Microsoft.schrijfSleutel)
  }

  /// Een rij staat aan als een van zijn delen aanstaat (Outlook: mail of agenda).
  func isAan(_ d: ConnectorDienst) -> Bool { !aan.isDisjoint(with: d.delen) }

  /// De schakelaar voor één deel van een verbonden rij (Outlook › Mail of Agenda). Beide uit = ontkoppeld.
  func zet(_ d: ConnectorDienst, _ wil: Bool) {
    ConnectorStand.zet(d, wil)
    if wil { aan.insert(d) } else { aan.remove(d) }
    if !ConnectorDienst.allCases.contains(where: { $0.microsoft && $0.aan }) { Sleutelhanger.wis(.microsoft) }
  }
}

extension ConnectorDienst {
  /// De rijen op de iPhone: de agenda zit in de rij Outlook (4 nov: "Eén rij Outlook, met twee schakelaars").
  /// Alleen diensten die in deze bouw echt te verbinden zijn (10 nov, App Review 2.1: geen rij "Gmail komt eraan" zonder
  /// registratie bij Google). Al verbonden blijft zichtbaar, zodat je kunt loskoppelen.
  static var rijen: [ConnectorDienst] { allCases.filter { $0 != .agenda && ($0.klaar || $0.aan) } }
  /// Wat één rij verbindt.
  var delen: [ConnectorDienst] { self == .outlook ? [.outlook, .agenda] : [self] }
  /// De login moet opnieuw (Koppeling).
  var verlopen: Bool { plek.map(Koppeling.verlopen) ?? false }
  var rijBelofte: String {
    self == .outlook ? L("Vraag wat er in je inbox en agenda staat", "Ask what's in your inbox and calendar", "Frag, was in deinem Posteingang und Kalender ist") : belofte
  }
}

struct ConnectorsOverzicht: View {
  @StateObject private var staat = ConnectorStaat()
  /// Groeien (15 nov, App/Groei.swift): wat je aantikt groeit uit tot het scherm dat opengaat.
  @Namespace private var groei
  /// De pagina van een connector die je met de plus opent. Proef (alleen DEBUG): -toonConnector gmail opent meteen die pagina
  /// (screenshots, bewijs-mail/).
  @State private var geopend: ConnectorDienst? = {
    #if DEBUG
    Proef.waarde("-toonConnector").flatMap(ConnectorDienst.init(rawValue:))
    #else
    nil
    #endif
  }()

  // 15 nov ("wel goed zo" op de schets): twee blokken, Verbonden en Voeg toe, zonder uitleg ("niemand leest het").
  // De apps op je iPhone staan nu in Instellingen › Op je iPhone (App/ToestelConnectors.swift). Gmail zonder client-ID blijft
  // weg (ConnectorDienst.rijen, App Review 2.1: geen rij die nog niet werkt).
  // 17 nov (regio): de volgorde van jouw land (Gedeeld/ConnectorRegio.swift). De eerste zes staan open; wat daarbuiten nog
  // niet verbonden is staat onder Meer, dicht. Verbonden staat altijd open, zodat je kunt loskoppelen.
  @State private var meerOpen = false
  var body: some View {
    List {
      let regio = ConnectorRegio.nu
      let (boven, meer) = regio.verdeel(ConnectorDienst.rijen, sleutel: \.regioSleutel)
      let verbonden = (boven + meer).filter { staat.isAan($0) }
      if !verbonden.isEmpty {
        Section(L("Verbonden", "Connected", "Verbunden")) { ForEach(verbonden) { verbondenRij($0) } }
      }
      let los = boven.filter { !staat.isAan($0) }
      if !los.isEmpty {
        Section(L("Voeg toe", "Add", "Hinzufügen")) { ForEach(los) { toevoegRij($0) } }
      }
      let rest = meer.filter { !staat.isAan($0) }
      if !rest.isEmpty {
        Section {
          DisclosureGroup(isExpanded: $meerOpen) { ForEach(rest) { toevoegRij($0) } } label: {
            Text(ConnectorRegio.meerNaam).font(.system(size: meeschalend(16), weight: .medium))
          }
          .accessibilityIdentifier("connectors.meer")
        }
      }
    }
    .listStyle(.insetGrouped)
    .navigationTitle(L("Koppelingen", "Connections", "Verbindungen"))
    .navigationBarTitleDisplayMode(.large)
    .navigationDestination(item: $geopend) { ConnectorDetail(dienst: $0, staat: staat).groeitUit($0, in: groei) }
  }

  /// Logo, naam en alleen het account eronder (NS: Reisinformatie); het pijltje naar de pagina.
  private func verbondenRij(_ d: ConnectorDienst) -> some View {
    NavigationLink { ConnectorDetail(dienst: d, staat: staat).groeitUit(d, in: groei) } label: {
      HStack(spacing: Ruimte.groep) {
        ConnectorTegel(dienst: d)
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          Text(d.naam).font(.system(size: meeschalend(16), weight: .medium))
          if d.verlopen {
            Text(L("Opnieuw koppelen", "Reconnect", "Neu verbinden")).font(.system(size: meeschalend(13), weight: .medium)).foregroundStyle(.orange).lineLimit(1)
          } else {
            Text(staat.account(d)).font(.system(size: meeschalend(13))).foregroundStyle(.secondary).lineLimit(1)
          }
        }
      }
      .padding(.vertical, Ruimte.tegen)
    }
    .accessibilityIdentifier("connector.\(d.rawValue)")
    .groeiBron(d, in: groei, hoek: 12)
  }

  /// Logo en naam op één regel, rechts een ronde plus. Een tik opent de pagina met Verbind (iCloud en GitHub hebben daar hun
  /// adres of code nodig, dus één weg voor alle diensten).
  private func toevoegRij(_ d: ConnectorDienst) -> some View {
    Button { geopend = d } label: {
      HStack(spacing: Ruimte.groep) {
        ConnectorTegel(dienst: d)
        Text(d.naam).font(.system(size: meeschalend(16), weight: .medium)).foregroundStyle(.primary).lineLimit(1)
        Spacer(minLength: Ruimte.bij)
        if staat.bezig == d { ProgressView().controlSize(.small).frame(width: 32, height: 32) }
        else {
          Image(systemName: "plus").font(.system(size: 15, weight: .semibold)).foregroundStyle(MeloGezicht.blauw)
            .frame(width: 32, height: 32).background(Circle().fill(MeloGezicht.blauw.opacity(0.12)))
            .accessibilityHidden(true)
        }
      }
      .padding(.vertical, Ruimte.tegen)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(L("Voeg \(d.naam) toe", "Add \(d.naam)", "\(d.naam) hinzufügen"))
    .accessibilityIdentifier("connector.\(d.rawValue)")
    .groeiBron(d, in: groei, hoek: 12)
  }
}

/// Grijze icoontjes in de rijen, zoals bij ChatGPT (één kleur: het merk zit in de tegel).
struct GrijsIcoon: LabelStyle {
  func makeBody(configuration: Configuration) -> some View {
    Label { configuration.title } icon: { configuration.icon.foregroundStyle(.secondary) }
  }
}

/// Eén connector, zoals de pagina van een app bij ChatGPT: groot logo, naam, van wie, wat je ermee hebt, één knop en wat Melo mag.
struct ConnectorDetail: View {
  let dienst: ConnectorDienst
  @ObservedObject var staat: ConnectorStaat
  @Environment(\.openURL) private var open

  @State private var vraagOntkoppel = false
  private var isAan: Bool { staat.isAan(dienst) }

  var body: some View {
    List {
      Section {
        VStack(spacing: Ruimte.groep) {
          ConnectorTegel(dienst: dienst, maat: 72)
          VStack(spacing: Ruimte.tegen) {
            Text(dienst.naam).font(.system(size: meeschalend(24), weight: .bold))
            Text(isAan ? staat.account(dienst) : dienst.maker).font(.system(size: meeschalend(14))).foregroundStyle(.secondary)
          }
          Text(dienst.rijBelofte).font(.system(size: meeschalend(15))).multilineTextAlignment(.center).padding(.horizontal, Ruimte.bij)
          knop.padding(.top, Ruimte.bij)
          // Wat Verbind doet, vóór de inlog (review connectors 5 nov, HIG Privacy).
          if !isAan, staat.bezig != dienst, dienst != .ns, dienst != .icloud {
            Text(L("Je logt in bij \(dienst.maker), niet bij Kamelo.", "You sign in with \(dienst.maker), not with Kamelo.", "Du meldest dich bei \(dienst.maker) an, nicht bei Kamelo."))
              .font(.system(size: meeschalend(13))).foregroundStyle(.secondary)
          }
          if dienst == .github, let c = staat.githubCode {
            VStack(spacing: Ruimte.tegen) {
              Text(c.gebruiker).font(.system(size: meeschalend(22), weight: .semibold, design: .monospaced)).textSelection(.enabled)
              Text(L("Typ deze code op GitHub. Hij staat al op je klembord.", "Enter this code on GitHub. It's already on your clipboard.",
                     "Gib diesen Code bei GitHub ein. Er ist schon in deiner Zwischenablage.")).font(.system(size: meeschalend(13))).foregroundStyle(.secondary)
            }
          }
          if let m = staat.melding, m.0 == dienst { Text(m.1).font(.system(size: meeschalend(13))).foregroundStyle(.secondary).multilineTextAlignment(.center) }
          // Wat er de laatste keer misging (Connectors.aanwijzing), zodat je ziet waarom Melo niets vond (4 nov).
          if isAan, let f = UserDefaults.standard.string(forKey: "connector.fout.\(dienst.rawValue)") {
            Text(f).font(.system(size: meeschalend(13))).foregroundStyle(.secondary).multilineTextAlignment(.center)
          }
        }
        .frame(maxWidth: .infinity).padding(.vertical, Ruimte.groep)
        .listRowBackground(Color.clear)
      }
      // Tip tweestapsverificatie (28 nov, Gedeeld/TweeStapTip.swift): één keer per account, net na koppelen.
      if isAan { TweeStapTipSectie(dienst: dienst.rawValue) }
      if isAan && dienst.delen.count > 1 {
        Section {
          ForEach(dienst.delen) { d in
            Toggle(d == .agenda ? L("Agenda", "Calendar", "Kalender") : L("Mail", "Mail", "E-Mail"),
                   isOn: Binding(get: { staat.aan.contains(d) }, set: { staat.zet(d, $0) }))
              .tint(MeloGezicht.blauw)
              .accessibilityIdentifier("deel.\(d.rawValue)")
          }
        }
      }
      // Eén tik: een nieuw gesprek en de vraag gaat meteen, zoals bij de apps op je iPhone (6 nov).
      if isAan {
        Section(L("Probeer het", "Try it", "Probier es aus")) {
          ForEach(dienst.delen.filter { staat.aan.contains($0) }) { d in
            Button { NotificationCenter.default.post(name: .meloProbeer, object: d.voorbeeld) } label: {
              HStack(spacing: Ruimte.groep) {
                Text("“\(d.voorbeeld)”").font(.system(size: meeschalend(15))).foregroundStyle(.primary).multilineTextAlignment(.leading)
                Spacer(minLength: Ruimte.bij)
                Image(systemName: "arrow.up.circle.fill").font(.system(size: 24)).foregroundStyle(MeloGezicht.blauw)
              }
            }
            .accessibilityIdentifier("probeer.\(d.rawValue)")
          }
        }
      }
      // Mail beantwoorden en opruimen (App/MailVoorstellen.swift): de schakelaars onder Outlook, ook op deze pagina.
      if dienst == .outlook, isAan { Section(L("Voorstellen", "Suggestions", "Vorschläge")) { OutlookMailSchakelaars() } }
      // Gmail en iCloud Mail (8 nov): dezelfde antwoordvoorstellen; Ja opent een concept in Mail (App/MailConcept.swift).
      if dienst == .gmail || dienst == .icloud, isAan {
        Section(L("Voorstellen", "Suggestions", "Vorschläge")) { MailAntwoordSchakelaar(bron: dienst == .gmail ? .gmail : .icloud) }
      }
      Section(L("Wat Melo mag", "What Melo can do", "Was Melo darf")) {
        ForEach(dienst.delen.flatMap(\.mag), id: \.self) { m in Label(m, systemImage: "eye") }
        if dienst == .outlook, UserDefaults.standard.bool(forKey: Microsoft.schrijfSleutel) {
          Label(L("Alleen na jouw ja: een concept maken of naar Archief zetten. Nooit versturen of verwijderen.", "Only after your yes: make a draft or move to Archive. Never send or delete.", "Nur nach deinem Ja: einen Entwurf anlegen oder ins Archiv legen. Nie senden oder löschen."), systemImage: "hand.raised")
        } else {
          Label(L("Niets versturen, wijzigen of verwijderen", "Never send, change or delete anything", "Nichts senden, ändern oder löschen"), systemImage: "hand.raised")
        }
      }
      Section(L("Privacy", "Privacy", "Datenschutz")) {
        Label(L("Rechtstreeks bij \(dienst.maker), geen server van Kamelo", "Straight from \(dienst.maker), no Kamelo server", "Direkt bei \(dienst.maker), kein Server von Kamelo"), systemImage: "lock")
        if dienst == .ns {
          Label(L("Geen login: NS ziet alleen de stations die je opvraagt", "No sign-in: NS only sees the stations you look up", "Keine Anmeldung: NS sieht nur die Bahnhöfe, die du abfragst"), systemImage: "person.slash")
        } else if dienst == .gmail {
          Label(L("Je app-wachtwoord staat alleen in de Sleutelhanger van deze iPhone", "Your app password stays in this iPhone's keychain", "Dein App-Passwort bleibt im Schlüsselbund dieses iPhones"), systemImage: "key")
        } else if dienst == .icloud {
          Label(L("Je app-specifieke wachtwoord staat alleen in de Sleutelhanger van deze iPhone", "Your app-specific password stays in this iPhone's keychain", "Dein app-spezifisches Passwort bleibt im Schlüsselbund dieses iPhone"), systemImage: "key")
        } else {
          Label(L("De sleutel staat alleen op deze iPhone", "The key stays on this iPhone", "Der Schlüssel bleibt auf diesem iPhone"), systemImage: "key")
        }
      }
    }
    .listStyle(.insetGrouped)
    .labelStyle(GrijsIcoon())
    .navigationBarTitleDisplayMode(.inline)
    #if DEBUG
    // Proef: -verbindProef tikt op Verbind (laat zien wat er gebeurt zonder registratie, zoals "Gmail komt eraan").
    .onAppear { if Proef.args.contains("-verbindProef"), !isAan, dienst != .icloud { staat.verbind(dienst, open: open) } }
    #endif
  }

  @ViewBuilder private var knop: some View {
    if staat.bezig == dienst {
      ProgressView().frame(height: 48)
    } else if isAan {
      // Login echt verlopen (15 nov): één knop bovenaan. De oude login blijft staan tot de nieuwe er is.
      if dienst.verlopen {
        if dienst == .icloud || dienst == .gmail {
          ICloudInlog(gmail: dienst == .gmail) { staat.aan.insert(dienst) }
        } else {
          Button { staat.opnieuw(dienst, open: open) } label: {
            Text(L("Opnieuw koppelen", "Reconnect", "Neu verbinden")).font(.system(size: meeschalend(16), weight: .semibold)).foregroundStyle(Color(.systemBackground))
              .frame(maxWidth: .infinity).frame(height: 48).background(Capsule().fill(Color.primary))
          }
          .buttonStyle(.plain)
          .accessibilityIdentifier("opnieuw.\(dienst.rawValue)")
        }
      }
      // Eerst vragen (review connectors 5 nov): Ontkoppel wist de sleutel en de schakelaars.
      Button { vraagOntkoppel = true } label: {
        Text(L("Ontkoppel", "Disconnect", "Trennen")).font(.system(size: meeschalend(16), weight: .semibold)).foregroundStyle(.red)
          .frame(maxWidth: .infinity).frame(height: 48).background(Capsule().fill(Color(.secondarySystemFill)))
      }
      .buttonStyle(.plain)
      .confirmationDialog(L("\(dienst.naam) ontkoppelen?", "Disconnect \(dienst.naam)?", "\(dienst.naam) trennen?"), isPresented: $vraagOntkoppel, titleVisibility: .visible) {
        if staat.andereMicrosoft(dienst).isEmpty {
          Button(L("Ontkoppel", "Disconnect", "Trennen"), role: .destructive) { staat.ontkoppel(dienst) }
        } else {
          // Eén Microsoft-login voor alle rijen (14 nov): kiezen of de login ook weg moet.
          Button(L("Alles ontkoppelen", "Disconnect all", "Alles trennen"), role: .destructive) { staat.ontkoppelMicrosoft() }
          Button(L("Alleen \(dienst.naam)", "Only \(dienst.naam)", "Nur \(dienst.naam)")) { staat.ontkoppel(dienst) }
        }
        Button(L("Annuleer", "Cancel", "Abbrechen"), role: .cancel) {}
      } message: {
        let andere = staat.andereMicrosoft(dienst)
        if !andere.isEmpty {
          let namen = ([dienst] + andere).map(\.naam)
          let rij = namen.dropLast().joined(separator: ", ")
          Text(L("\(rij) en \(namen.last!) gebruiken hetzelfde Microsoft-account.", "\(rij) and \(namen.last!) use the same Microsoft account.", "\(rij) und \(namen.last!) nutzen dasselbe Microsoft-Konto."))
        } else {
        Text(dienst == .icloud
             ? L("Het wachtwoord gaat van deze iPhone. Intrekken bij Apple doe je op account.apple.com › App-specifieke wachtwoorden.", "The password is removed from this iPhone. To revoke it at Apple, go to account.apple.com › App-Specific Passwords.", "Das Passwort wird von diesem iPhone entfernt. Bei Apple widerrufst du es auf account.apple.com › App-spezifische Passwörter.")
             : L("Melo kan dan niet meer bij \(dienst.naam). Je kunt later opnieuw verbinden.", "Melo can no longer reach \(dienst.naam). You can connect again later.", "Melo kommt dann nicht mehr an \(dienst.naam). Du kannst später neu verbinden."))
        }
      }
      if dienst.microsoft {
        Button { staat.anderAccount(dienst) } label: {
          Text(L("Ander account", "Different account", "Anderes Konto")).font(.system(size: meeschalend(16), weight: .semibold)).foregroundStyle(.primary)
            .frame(maxWidth: .infinity).frame(height: 48).background(Capsule().fill(Color(.secondarySystemFill)))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("anderAccount.\(dienst.rawValue)")
      }
    } else if dienst == .icloud || dienst == .gmail {
      ICloudInlog(gmail: dienst == .gmail) { staat.aan.insert(dienst) }
    } else {
      Button { staat.verbind(dienst, open: open) } label: {
        Text(L("Verbind", "Connect", "Verbinden")).font(.system(size: meeschalend(16), weight: .semibold)).foregroundStyle(Color(.systemBackground))
          .frame(maxWidth: .infinity).frame(height: 48).background(Capsule().fill(Color.primary))
      }
      .buttonStyle(.plain)
      .accessibilityIdentifier("verbind.\(dienst.rawValue)")
    }
  }
}
#endif

// MARK: - antwoorden en triage (16 nov, de maker op bouw 53: "Wat staat er in mijn mail wat belangrijk is om op te antwoorden?"
// kreeg "Op een mail antwoorden doe ik nog niet vanuit de chat")

extension Outlook {
  /// Een verzoek om op een mail te antwoorden: "beantwoord de mail van Priya", "reply to Tom", "antworte Anna", "schrijf een
  /// antwoord aan Sanne". Geef de afzender, of nil.
  private static let antwoordVerzoek = Herken.rx(#"\b(beantwoord|beantworte|reageer op|antwoord (?:aan|op|naar)|antwoord(?=\s+(?-i:\p{Lu}))|schrijf (?:een )?antwoord|reply to|respond to|write (?:a )?reply|answer|antworte|schreib (?:eine )?antwort)\b"#)
  private static let geenAfzenderWoord: Set<String> = ["mail", "mails", "e-mail", "email", "emails", "bericht", "berichten", "message", "die", "deze", "dit", "dat",
    "this", "that", "it", "het", "de", "the", "der", "die", "das", "diese", "nachricht", "mij", "me", "mir", "hem", "haar", "him", "her", "ihm", "ihr", "laatste", "last", "letzte"]
  /// Een opdracht over hoe Melo antwoordt, geen afzender (17 nov: "Antwoord met ja of nee: …", "answer in English: …",
  /// "antworte kurz: …" werden een mailantwoord).
  static let geenAfzenderOpdracht: Set<String> = ["in", "met", "with", "mit", "kort", "korter", "briefly", "brief", "short", "shortly", "kurz", "ja", "nee",
    "yes", "no", "only", "alleen", "nur", "simply", "simpel", "eenvoudig", "eerlijk", "honestly", "als", "as", "like", "zoals", "wie", "op", "on", "auf",
    "deze", "these", "dit", "volgende", "following", "folgende", "alles", "everything", "all", "mijn", "my", "mein", "meine", "jouw", "your", "dein",
    "vraag", "question", "frage", "vragen", "questions", "fragen", "altijd", "always", "immer", "nu", "now", "jetzt", "snel", "quickly", "precies",
    "exactly", "genau", "duidelijk", "clearly", "klar", "stap", "step", "zo", "so", "in het", "nederlands", "engels", "duits", "english", "dutch", "german"]
  /// Een mail in de zin. Zonder mail telt alleen een naam met een hoofdletter ("reply to Tom", "antworte Anna").
  static let mailInZin = Herken.rx(#"\b(e-?mails?|mails?|mailtje|bericht\w*|messages?|nachricht\w*|inbox|postvak\w*|posteingang)\b"#)
  static func antwoordAan(_ vraag: String) -> String? {
    guard Herken.treft(antwoordVerzoek, vraag) else { return nil }
    let metMail = Herken.treft(mailInZin, vraag)
    let lidwoord = #"(?:(?:de|het|een|the|a|der|die|das|den|dem)\s+)?"#
    let naam = #"([\p{L}0-9][\p{L}0-9'&.-]*(?:\s+(?-i:\p{Lu})[\p{L}'-]+)?)"#
    for p in [#"\b(?:van|from|von|aan|to|an)\s+"# + lidwoord + naam, #"\b(?:beantwoord|beantworte|antworte|antwoord|answer|reply to|respond to)\s+"# + lidwoord + naam] {
      let r = Herken.rx(p)
      for m in r.matches(in: vraag, range: NSRange(vraag.startIndex..., in: vraag)) {
        guard let g = Range(m.range(at: 1), in: vraag) else { continue }
        let n = String(vraag[g]).trimmingCharacters(in: CharacterSet(charactersIn: ".?!,:;"))
        let eerste = n.split(separator: " ").first.map { $0.lowercased() } ?? ""
        guard !geenAfzenderWoord.contains(eerste), !geenAfzenderOpdracht.contains(eerste), n.count >= 2 else { continue }
        if metMail || n.first.map({ $0.isUppercase }) == true { return n }
      }
    }
    return nil
  }
  /// Wat je wilt zeggen: alles na "dat", "that", "dass" ("… dat vrijdag goed is").
  static func antwoordWat(_ vraag: String) -> String? {
    Herken.groep(Herken.rx(#"\b(?:dat|that|dass|met|with|mit)\s+(.{3,})$"#), vraag.trimmingCharacters(in: .whitespacesAndNewlines))
  }
  /// Welke mail Melo beantwoordt: van alle mailboxen de nieuwste mail van een mens (geen verzendlijst, niet verdacht). Fouten en
  /// mailboxen zonder fout apart, zodat "Outlook gaf een fout" nooit "geen mail gevonden" wordt.
  struct AntwoordKeuze { var mail: (Mail, MailBron)?; var fouten: [(MailBron, Error)]; var zonderFout: [MailBron] }
  static func kiesAntwoordMail(_ uitslagen: [(MailBron, Result<[Mail], Error>)]) -> AntwoordKeuze {
    var beste: (Mail, MailBron)? = nil, fouten: [(MailBron, Error)] = [], ok: [MailBron] = []
    for (b, r) in uitslagen {
      switch r {
      case .failure(let e): fouten.append((b, e))
      case .success(let ms):
        ok.append(b)
        if let m = ms.filter({ !$0.automatisch && $0.label != .verdacht }).max(by: { $0.datum < $1.datum }), beste.map({ m.datum > $0.0.datum }) ?? true { beste = (m, b) }
      }
    }
    return AntwoordKeuze(mail: beste, fouten: fouten, zonderFout: ok)
  }
  static func antwoordKlaar(_ m: Mail, waar: String) -> String {
    L("Dit is de laatste mail van \(m.van) in \(waar): ‘\(m.onderwerp)’. Tik op Antwoord in Mail: ik schrijf een concept, versturen doe jij.",
      "This is the latest email from \(m.van) in \(waar): ‘\(m.onderwerp)’. Tap Reply in Mail: I’ll write a draft, you send it.",
      "Das ist die letzte E-Mail von \(m.van) in \(waar): ‚\(m.onderwerp)‘. Tippe auf In Mail antworten: Ich schreibe einen Entwurf, senden tust du.")
  }
  static func antwoordNietGevonden(_ wie: String, bronnen: [MailBron]) -> String {
    let waar = bronnen.map(\.naam).joined(separator: L(" en ", " and ", " und "))
    return L("Ik vond geen mail van \(wie) in \(waar) om op te antwoorden.", "I didn’t find an email from \(wie) in \(waar) to reply to.", "Ich habe in \(waar) keine E-Mail von \(wie) gefunden, auf die du antworten könntest.")
  }
  static var antwoordHint: String {
    L("Tik bij een mail op Antwoord in Mail: ik schrijf een concept, versturen doe jij.", "Tap Reply in Mail on an email: I’ll write a draft, you send it.", "Tippe bei einer E-Mail auf In Mail antworten: Ich schreibe einen Entwurf, senden tust du.")
  }

  /// Waarom een mail om antwoord vraagt: de eerste zin met een vraagteken of een verzoek, anders de eerste zin.
  static func waarom(_ m: Mail) -> String {
    if m.onderwerp.contains("?") && !m.onderwerp.lowercased().hasPrefix("re:") { return Tekst.kort(m.onderwerp, 100) }
    let zinnen = m.stukje.split(whereSeparator: { ".!?\n".contains($0) }).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    let tekens = m.stukje.filter { ".!?".contains($0) }.map(String.init)
    for (i, z) in zinnen.enumerated() {
      let vraag = i < tekens.count && tekens[i] == "?"
      if vraag || z.lowercased().range(of: #"(laat (me|mij|je) .*weten|kun je|kan je|wil je|zou je|graag|please|could you|can you|would you|let me know|kannst du|könntest du|bitte)"#, options: .regularExpression) != nil {
        return Tekst.kort(z + (vraag ? "?" : ""), 100)
      }
    }
    return Tekst.kort(eersteZin(m.stukje), 100)
  }
  /// Een termijn in de mail: "vóór vrijdag", "uiterlijk 20 november", "by Friday", "bis Montag", "deadline 1 december".
  static func termijn(_ m: Mail) -> String? {
    let t = m.onderwerp + " " + m.stukje
    let dag = #"(?:vandaag|morgen|overmorgen|maandag|dinsdag|woensdag|donderdag|vrijdag|zaterdag|zondag|today|tomorrow|monday|tuesday|wednesday|thursday|friday|saturday|sunday|heute|morgen|montag|dienstag|mittwoch|donnerstag|freitag|samstag|sonntag|eind van de (?:dag|week|maand)|end of (?:the )?(?:day|week|month)|eod|\d{1,2}[-/.]\d{1,2}(?:[-/.]\d{2,4})?|\d{1,2}\s+(?:jan|feb|mrt|maart|apr|mei|may|jun|jul|aug|sep|okt|oct|nov|dec)\w*)"#
    guard let r = try? NSRegularExpression(pattern: #"\b(?:vóór|voor|uiterlijk(?: op)?|deadline|before|by|no later than|bis(?: spätestens)?|spätestens)\s+"# + dag, options: [.caseInsensitive]),
          let x = r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), let g = Range(x.range, in: t) else { return nil }
    return String(t[g])
  }
  /// De mails die op jouw antwoord wachten, door de code: van wie, waarover, waarom en een termijn als die erin staat.
  static func opvolgTekst(_ mails: [Mail], waar: String, nu: Date) -> String {
    guard !mails.isEmpty else {
      return L("In \(waar) wacht geen mail van de laatste 14 dagen op jouw antwoord.", "Nothing in \(waar) from the last 14 days is waiting for your reply.", "In \(waar) wartet keine E-Mail der letzten 14 Tage auf deine Antwort.")
    }
    func dagen(_ m: Mail) -> Int { max(0, Int(nu.timeIntervalSince(m.datum) / 86400)) }
    let n = mails.count
    let kop = n == 1 ? L("1 mail in \(waar) wacht op jouw antwoord:", "1 email in \(waar) is waiting for your reply:", "1 E-Mail in \(waar) wartet auf deine Antwort:")
      : L("\(n) mails in \(waar) wachten op jouw antwoord:", "\(n) emails in \(waar) are waiting for your reply:", "\(n) E-Mails in \(waar) warten auf deine Antwort:")
    let regels = mails.prefix(6).map { m -> String in
      let wat = Herkomst.verdacht(m.onderwerp + "\n" + m.stukje) ? Herkomst.verdachtZin : waarom(m)
      var r = "• **\(m.van)** · \(m.onderwerp) — \(wat)"
      if let t = termijn(m) { r += L(" (termijn: \(t))", " (deadline: \(t))", " (Frist: \(t))") }
      r += L(" · wacht \(dagen(m)) dagen", " · waiting \(dagen(m)) days", " · wartet seit \(dagen(m)) Tagen")
      return r
    }
    return ([kop] + regels + [antwoordHint]).joined(separator: "\n")
  }
}

/// De tip tweestapsverificatie in de pagina van een koppeling (28 nov 2026, Muse-functies stap 15). Verdwijnt na Begrepen.
struct TweeStapTipSectie: View {
  let dienst: String
  @State private var tip: TweeStapTip.Tip?
  @Environment(\.openURL) private var openURL
  var body: some View {
    Group {
      if let t = tip {
        Section {
          VStack(alignment: .leading, spacing: Ruimte.tegen) {
            Text(t.titel).font(.system(size: meeschalend(17), weight: .semibold))
            Text(t.tekst).font(.system(size: meeschalend(15))).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
          }
          Button(L("Open de instellingen van je account", "Open your account settings", "Kontoeinstellungen öffnen")) { openURL(t.link) }
          Button(L("Begrepen", "Got it", "Verstanden")) { TweeStapTip.begrepen(dienst); tip = nil }.foregroundStyle(.secondary)
        }
      }
    }
    .onAppear { tip = TweeStapTip.tip(dienst) }
  }
}
