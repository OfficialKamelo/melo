// Connectors (2 nov 2026: "alr make this possible", "make this like a thing above automations called connectors";
// daarna "doe maar" voor Agenda, OneDrive en To Do, en "deze ook" voor Dropbox en GitHub).
// Diensten buiten dit apparaat die Melo mag lezen. Je logt in bij de dienst zelf, in Melo (OAuth met PKCE of de device flow
// van GitHub, zonder SDK en zonder geheim), Melo haalt het rechtstreeks bij die dienst op en het model op dit apparaat leest
// het. Er staat geen server van Kamelo tussen. Alleen lezen: Melo verstuurt, wijzigt of verwijdert niets.
// - Microsoft (één login): Outlook (mail), Outlook-agenda, OneDrive en Microsoft To Do, via Microsoft Graph.
// - Google (één login, 15 nov voor de Mac): Gmail, Google Agenda en Google Drive, in Google.swift.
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
  case outlook, agenda, googleAgenda, googleDrive, onedrive, todo, dropbox, github, ns
  var id: String { rawValue }
  var naam: String {
    switch self {
    case .outlook: "Outlook"
    case .agenda: L("Outlook-agenda", "Outlook Calendar", "Outlook-Kalender")
    case .googleAgenda: L("Google Agenda", "Google Calendar", "Google Kalender")
    case .googleDrive: "Google Drive"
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
    case .googleAgenda: L("Vraag wanneer je tijd hebt", "Ask when you're free", "Frag, wann du Zeit hast")
    case .googleDrive: L("Vind elk bestand in je Drive met één vraag", "Find any file in your Drive with one question", "Finde jede Datei in deinem Drive mit einer Frage")
    case .onedrive: L("Vind elk bestand met één vraag", "Find any file with one question", "Finde jede Datei mit einer Frage")
    case .todo: L("Vraag wat er nog op je lijstje staat", "Ask what's still on your list", "Frag, was noch auf deiner Liste steht")
    case .dropbox: L("Zoek in je Dropbox zonder te zoeken", "Search your Dropbox without searching", "Durchsuche deine Dropbox ohne Suchen")
    case .github: L("Vraag welke pull requests op je wachten", "Ask which pull requests are waiting for you", "Frag, welche Pull Requests auf dich warten")
    case .ns: L("Vraag wanneer je trein gaat", "Ask when your train leaves", "Frag, wann dein Zug fährt")
    }
  }
  var icoon: String {
    switch self {
    case .outlook: "envelope"
    case .agenda: "calendar"
    case .googleAgenda: "calendar"
    case .googleDrive: "folder.fill"
    case .onedrive: "cloud"
    case .todo: "checklist"
    case .dropbox: "shippingbox"
    case .github: "chevron.left.forwardslash.chevron.right"
    case .ns: "tram.fill"
    }
  }
  var microsoft: Bool { [.outlook, .agenda, .onedrive, .todo].contains(self) }
  /// Waar de sleutel staat (nil: NS, geen login).
  var plek: Sleutelhanger.Plek? {
    if microsoft { return .microsoft }
    if google { return .google }
    switch self { case .dropbox: return .dropbox; case .github: return .github; default: return nil }
  }
  /// Het echte logo, van Brandfetch (4 nov: "gebruik de echte logo's via brandfetch"), in App/Assets.xcassets. Brandfetch heeft
  /// geen eigen logo voor de agenda, OneDrive en To Do: die krijgen het Outlook-logo of dat van Microsoft. vol = het logo is zelf al
  /// een tegel en vult hem helemaal.
  var logo: (naam: String, vol: Bool) {
    switch self {
    case .outlook, .agenda: ("LogoOutlook", true)
    case .onedrive, .todo: ("LogoMicrosoft", false)
    case .googleAgenda, .googleDrive: ("", false)   // nog geen merklogo nagekeken op de regels van Google: ConnectorTegel tekent een symbool
    case .dropbox: ("LogoDropbox", true)
    case .github: ("LogoGitHub", false)   // 13 nov: de officiële Invertocat (brand.github.com, GitHub_Logos.zip), zwart, ongewijzigd; GitHub staat logo bij een koppeling toe
    case .ns: ("LogoNS", true)   // het NS-logo (Wikimedia Commons) op NS-geel, zoals het app-icoon van NS
    }
  }
  var maker: String { microsoft ? "Microsoft" : google ? "Google" : self == .dropbox ? "Dropbox" : self == .ns ? "NS" : "GitHub" }
  /// Wat Melo bij deze dienst mag, in gewone woorden (de rechten uit docs/melo-ios/CONNECTORS.md).
  var mag: [String] {
    switch self {
    case .outlook: [L("Je mail lezen", "Read your email", "Deine E-Mails lesen")]
    case .agenda: [L("Je afspraken lezen", "Read your meetings", "Deine Termine lesen")]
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
  var klaar: Bool { microsoft ? Microsoft.klaar : google ? Google.klaar : self == .dropbox ? Dropbox.klaar : self == .ns ? NS.klaar : GitHub.klaar }
  /// De login moet opnieuw (Koppeling).
  var verlopen: Bool {
    switch self {
    case .ns: false
    case .dropbox: Koppeling.verlopen(.dropbox)
    case .github: Koppeling.verlopen(.github)
    case .googleAgenda, .googleDrive: Koppeling.verlopen(.google)
    default: Koppeling.verlopen(.microsoft)
    }
  }
  /// Staat hij aan? Bij Microsoft: ingelogd én deze dienst aangezet (één login, per dienst je eigen keuze).
  var aan: Bool {
    switch self {
    case .dropbox: Sleutelhanger.lees(.dropbox) != nil
    case .github: Sleutelhanger.lees(.github) != nil
    case .ns: UserDefaults.standard.bool(forKey: "connector.ns")   // geen login: NS kent jou niet
    // Google: ingelogd, door jou aangezet én bij Google toegestaan (je kunt een recht uitvinken op het scherm van Google).
    // Zonder client-ID nooit aan, ook niet als er van een toets een sleutel staat.
    case .googleAgenda, .googleDrive: Google.klaar && Google.heeft(self) && DienstStand.aan(rawValue)
    default: Sleutelhanger.lees(.microsoft) != nil && DienstStand.aan(rawValue)
    }
  }
}

/// Of een Microsoft-dienst aanstaat (connector.outlook, .agenda, .onedrive, .todo in UserDefaults). Een toets zet ze in het
/// geheugen (16 nov, zoals ConnectorStand.geheugen in melo-ios; op de Mac is ConnectorStand het scherm).
enum DienstStand {
  nonisolated(unsafe) static var geheugen: [String: Bool]? = nil
  static func aan(_ naam: String) -> Bool { geheugen.map { $0[naam] ?? false } ?? UserDefaults.standard.bool(forKey: "connector.\(naam)") }
  static func zet(_ naam: String, _ wil: Bool) {
    if geheugen != nil { geheugen?[naam] = wil; return }
    UserDefaults.standard.set(wil, forKey: "connector.\(naam)")
  }
}

/// De Mac kent geen aparte toets van 1000 (melo-ios Droog in Talen.swift): hier is "droog" hetzelfde als een proef of toets
/// (JouwRegels.inProef). Elke schrijvende aanroep via OAuth.haal vertrekt dan niet (16 nov).
enum Droog {
  static var aan: Bool { JouwRegels.inProef }
  /// Dropbox leest met POST: deze routes veranderen niets.
  static let dropboxLezen = ["users/get_current_account", "files/search_v2", "files/search/continue_v2", "files/list_folder", "files/list_folder/continue",
                             "files/get_metadata", "files/get_temporary_link", "sharing/list_shared_links"]
  static func schrijft(_ url: String, body: Data?, methode: String?) -> Bool {
    let m = (methode ?? (body == nil ? "GET" : "POST")).uppercased()
    if m == "GET" { return false }
    if m == "POST", let r = url.range(of: "api.dropboxapi.com/2/") { return !dropboxLezen.contains(String(url[r.upperBound...])) }
    return true
  }
}

// MARK: - sleutelhanger

/// `rechten`: de scopes die de dienst gaf (Google: per connector apart, je kunt er een uitvinken). Optioneel, zodat oude
/// sleutels gewoon blijven werken.
struct Sleutels: Codable, Sendable, Equatable { var toegang: String; var vernieuw: String; var tot: Date; var account: String; var rechten: String? = nil }

enum Sleutelhanger {
  enum Plek: String { case microsoft, dropbox, github, google }
  /// Alleen voor toetsen (toets-google.sh): de sleutels in het geheugen, nooit in de echte Sleutelhanger. nil = de echte.
  /// Geen startargument zet dit aan (15 nov, iPhone: een proef overschreef zo echte logins met nep-sleutels).
  nonisolated(unsafe) static var geheugen: [Plek: Sleutels]? = nil
  /// De oude Sleutelhanger 'Inloggen' (tot 15 nov). Daar hangt elk item aan de handtekening van de bouw die het maakte: na een
  /// bouw met een andere handtekening (Xcode, TestFlight, App Store, kamelo.eu) gaf macOS het niet meer zonder wachtwoordvraag,
  /// en zonder venster leek de koppeling weg (15 nov: "koppelingen mogen niet wegvallen"). Zie SLEUTEL.md.
  private static func basis(_ p: Plek) -> [String: Any] {
    [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "eu.kamelo.melo.connector", kSecAttrAccount as String: p.rawValue]
  }
  /// De data protection keychain: geen toegangslijst per handtekening en nooit een wachtwoordvraag. Werkt alleen met
  /// keychain-access-groups (Melo.entitlements); zonder (de bouw van kamelo.eu) geeft macOS errSecMissingEntitlement en
  /// blijft Melo bij de oude Sleutelhanger.
  private static func modern(_ p: Plek) -> [String: Any] {
    var q = basis(p); q[kSecUseDataProtectionKeychain as String] = true; return q
  }
  static func lees(_ p: Plek) -> Sleutels? {
    if let g = geheugen { return g[p] }
    var q = modern(p); q[kSecReturnData as String] = true
    var uit: CFTypeRef?
    if Sleutelkast.kopieer(q as CFDictionary, &uit) == errSecSuccess, let d = uit as? Data, let s = try? JSONDecoder().decode(Sleutels.self, from: d) { return s }
    // Nog in de oude Sleutelhanger: zonder venster lezen en meenemen. Het oude item blijft staan (een bouw zonder
    // keychain-access-groups leest het nog), het nieuwe gaat voor.
    var oudQ = basis(p); oudQ[kSecReturnData as String] = true
    var oudUit: CFTypeRef?
    guard zonderVraag({ Sleutelkast.kopieer(oudQ as CFDictionary, &oudUit) }) == errSecSuccess, let d = oudUit as? Data,
          let s = try? JSONDecoder().decode(Sleutels.self, from: d) else { return nil }
    _ = schrijf(d, modern(p))
    return s
  }
  /// Eerst bijwerken, anders toevoegen (zoals de iPhone, D-20): wissen en dan toevoegen liet bij een mislukte toevoeging
  /// niets achter, en dan was je uitgelogd.
  @discardableResult static func bewaar(_ s: Sleutels, _ p: Plek) -> Bool {
    if geheugen != nil { geheugen?[p] = s; Koppeling.inOrde(p); return true }
    guard let d = try? JSONEncoder().encode(s) else { return false }
    var status = schrijf(d, modern(p))
    if status == errSecMissingEntitlement { status = zonderVraag { schrijf(d, basis(p)) } }
    else if status == errSecSuccess { _ = zonderVraag { schrijf(d, basis(p)) } }   // de oude ook bij, voor een bouw zonder groep
    if status != errSecSuccess { print("[Sleutelhanger] \(p.rawValue) niet bewaard: \(status)") }
    if status == errSecSuccess { Koppeling.inOrde(p) }
    return status == errSecSuccess
  }
  private static func schrijf(_ d: Data, _ q: [String: Any]) -> OSStatus {
    var status = Sleutelkast.werkBij(q as CFDictionary, [kSecValueData as String: d] as CFDictionary)
    if status == errSecItemNotFound {
      var nieuw = q; nieuw[kSecValueData as String] = d
      if q[kSecUseDataProtectionKeychain as String] != nil { nieuw[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly }
      status = Sleutelkast.voegToe(nieuw as CFDictionary, nil)
    }
    return status
  }
  static func wis(_ p: Plek) {
    Koppeling.inOrde(p)
    if geheugen != nil { geheugen?[p] = nil; return }
    Sleutelkast.wis(modern(p) as CFDictionary)
    _ = zonderVraag { Sleutelkast.wis(basis(p) as CFDictionary) }
  }
  /// Zonder dit toont macOS bij de oude Sleutelhanger het venster "Melo wil gebruikmaken van …"; nu faalt het stil (zoals
  /// Sleutel in Geheugen.swift).
  private static func zonderVraag(_ doe: () -> OSStatus) -> OSStatus {
    Sleutelkast.zonderVraag(doe)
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
    if items.first(where: { $0.name == "error" })?.value == "access_denied" { throw ConnectorFout.afgebroken }
    if let staat, items.first(where: { $0.name == "state" })?.value != staat { throw ConnectorFout.geenCode }
    guard let code = items.first(where: { $0.name == "code" })?.value else { throw ConnectorFout.geenCode }
    return code
  }

  /// POST met formuliervelden, antwoord als JSON.
#if TOETS
  /// Alleen in de swiftc-toetsen (-D TOETS, 17 nov, zoals melo-ios): elke aanroep naar een dienst gaat hierheen, zodat een toets
  /// ziet welke verzoeken er echt zouden vertrekken en nagebootste antwoorden of fouten geeft. Nooit het netwerk.
  nonisolated(unsafe) static var nep: ((_ methode: String, _ url: String, _ body: Data?) throws -> Any)? = nil
#endif
  static func formulier(_ url: String, _ velden: [String: String], headers: [String: String] = [:]) async throws -> [String: Any] {
#if TOETS
    if let nep { return try nep("POST", url, velden.map { "\($0.key)=\($0.value)" }.sorted().joined(separator: "&").data(using: .utf8)) as? [String: Any] ?? [:] }
#endif
    var r = URLRequest(url: URL(string: url)!)
    r.httpMethod = "POST"
    r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
    r.setValue("application/json", forHTTPHeaderField: "Accept")
    headers.forEach { r.setValue($0.value, forHTTPHeaderField: $0.key) }
    r.httpBody = velden.map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "")" }.joined(separator: "&").data(using: .utf8)
    let (d, _) = try await Verkeer.data(r)
    return (try? JSONSerialization.jsonObject(with: d)) as? [String: Any] ?? [:]
  }

  static func sleutels(uit j: [String: Any], vorige: Sleutels? = nil, account: String = "") throws -> Sleutels {
    guard let t = j["access_token"] as? String else { throw ConnectorFout.dienst(j["error_description"] as? String ?? j["error"] as? String ?? "geen token") }
    // GitHub geeft geen einde (een sleutel van een OAuth-app blijft geldig tot je hem intrekt): dan tien jaar.
    let tienJaar: Double = 315_360_000
    let getal = (j["expires_in"] as? NSNumber)?.doubleValue
    let tekst = Double(j["expires_in"] as? String ?? "")
    let duur: Double = getal ?? tekst ?? tienJaar
    return Sleutels(toegang: t, vernieuw: j["refresh_token"] as? String ?? vorige?.vernieuw ?? "", tot: Date().addingTimeInterval(duur - 60),
                    account: vorige?.account ?? account, rechten: j["scope"] as? String ?? vorige?.rechten)
  }

  /// GET met een toegangssleutel; antwoord als JSON (object of lijst).
  /// `methode`: PATCH voor een mail als gelezen of met vlag (MailActies.swift, 15 nov); anders POST met een body, GET zonder.
  static func haal(_ url: String, _ t: String, headers: [String: String] = [:], body: Data? = nil, methode: String? = nil) async throws -> Any {
    // Proef of toets (Droog.aan: -droog, -toets1000, MELO_TOETS, 16 nov, gelijk met melo-ios): nooit iets veranderen bij
    // Outlook, OneDrive, Dropbox of GitHub. Lezen mag (GET, en de leesroutes van Dropbox die POST gebruiken).
    if Droog.aan, Droog.schrijft(url, body: body, methode: methode) {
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
    let (d, antwoord) = try await Verkeer.data(r)
    let j = (try? JSONSerialization.jsonObject(with: d)) ?? [:]
    // Een fout van de dienst (verlopen login, geen mailbox) is geen lege lijst: anders zei Melo "geen mails gevonden"
    // terwijl Microsoft weigerde (4 nov: "hz doet ie niks").
    let status = (antwoord as? HTTPURLResponse)?.statusCode ?? 200
    if status >= 400 || (j as? [String: Any])?["error"] != nil { throw ConnectorFout.dienst(foutcode(j, status: status)) }
    return j
  }

  /// GET met een toegangssleutel; het antwoord zoals het is (een geëxporteerd Google-document, een pdf). Hooguit `max` bytes.
  static func ruw(_ url: String, _ t: String, max: Int = 10_000_000) async throws -> Data {
    var r = URLRequest(url: URL(string: url)!)
    r.setValue("Bearer \(t)", forHTTPHeaderField: "Authorization")
    r.timeoutInterval = 20
    let (d, antwoord) = try await Verkeer.data(r)
    let status = (antwoord as? HTTPURLResponse)?.statusCode ?? 200
    if status >= 400 { throw ConnectorFout.dienst(foutcode((try? JSONSerialization.jsonObject(with: d)) ?? [:], status: status)) }
    return d.count > max ? d.prefix(max) : d
  }

  /// "MailboxNotEnabledForRESTAPI", "InvalidAuthenticationToken", "401" … uit het antwoord van Graph, Dropbox of GitHub.
  static func foutcode(_ j: Any, status: Int) -> String {
    if status == 401 { return "401" }   // verlopen of ingetrokken login, bij elke dienst (GitHub zegt "Bad credentials")
    let o = j as? [String: Any]
    if let e = o?["error"] as? [String: Any] { return (e["code"] as? String) ?? (e[".tag"] as? String) ?? "\(status)" }
    return (o?["error"] as? String) ?? (o?["error_summary"] as? String) ?? (o?["message"] as? String) ?? "\(status)"
  }
}

/// Alle verzoeken van de connectors gaan hierlangs. `nep` alleen in toetsen (toets-google.sh): dan geen netwerk.
enum Verkeer {
  nonisolated(unsafe) static var nep: ((URLRequest) async throws -> (Data, URLResponse))? = nil
  /// Alleen voor toetsen (17 nov): elk verzoek dat écht het netwerk op zou gaan. Zo bewijst een toets dat een proef geen
  /// echte dienst raakt (toets-tokenvernieuwing.sh).
  nonisolated(unsafe) static var echtGezien: ((URLRequest) -> Void)? = nil
  static func data(_ r: URLRequest) async throws -> (Data, URLResponse) {
    if let nep { return try await nep(r) }
    echtGezien?(r)
    return try await URLSession.shared.data(for: r)
  }
}

// MARK: - koppelingen die blijven (15 nov 2026: "koppelingen mogen niet wegvallen, dat is de grootste klacht bij concurrenten")

/// Of een login echt verlopen is. Alleen als de dienst het zelf zegt: invalid_grant bij het vernieuwen, of 401 ook met een
/// verse sleutel. Een netwerkfout, een fout van de server of een wifi-inlogpagina is tijdelijk: dan blijft alles staan en
/// probeert de volgende vraag het opnieuw. Melo wist hier nooit een sleutel; Connectors toont "Opnieuw koppelen" en het
/// antwoord in de chat zegt het. Weg zodra iets weer lukt, je opnieuw koppelt of ontkoppelt.
enum Koppeling {
  static func sleutel(_ p: Sleutelhanger.Plek) -> String { "connector.verlopen.\(p.rawValue)" }
  static func verlopen(_ p: Sleutelhanger.Plek) -> Bool { UserDefaults.standard.bool(forKey: sleutel(p)) }
  static func zetVerlopen(_ p: Sleutelhanger.Plek) {
    UserDefaults.standard.set(true, forKey: sleutel(p))
  }
  static func inOrde(_ p: Sleutelhanger.Plek) {
    guard verlopen(p) else { return }
    UserDefaults.standard.removeObject(forKey: sleutel(p))
  }

  /// Wat de dienst terugzegt als alleen opnieuw inloggen helpt (OAuth 2.0; Microsoft ook bij MFA of nieuwe toestemming).
  static let opnieuwInloggen: Set<String> = ["invalid_grant", "interaction_required", "consent_required", "login_required"]

  static func zin(_ d: ConnectorDienst) -> String {
    L("Je login bij \(d.naam) is verlopen. Klik bij Koppelingen › \(d.naam) op Opnieuw koppelen.",
      "Your \(d.naam) sign-in expired. In Connectors › \(d.naam), click Reconnect.",
      "Deine Anmeldung bei \(d.naam) ist abgelaufen. Unter Connectors › \(d.naam) klicke auf Neu verbinden.")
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
  /// Categorie tokenvernieuwing (17 nov, review bouw 89): een technische vernieuwing van je login, geen handeling namens jou.
  /// Daarom geen kaart en geen Poort.mag. Wel: in een proef (-droog, toetsen) nooit naar de echte dienst, want Microsoft
  /// vervangt bij elke vernieuwing de refresh token. Alleen een nagebootste transportlaag (Verkeer.nep) mag dan antwoorden.
  /// Gekeurd door harnas/check-netwerk.mjs (categorie "tokenvernieuwing") en toets-tokenvernieuwing.sh.
  static func vernieuw(_ url: String, _ velden: [String: String], vorige: Sleutels, plek p: Sleutelhanger.Plek) async throws -> Sleutels {
    if Droog.aan, Verkeer.nep == nil {
      print("[Droog] niet vernieuwd: \(url.split(separator: "?").first ?? "")")
      throw ConnectorFout.tijdelijk
    }
    var laatste: Error = ConnectorFout.tijdelijk
    for poging in 0..<2 {
      if poging > 0 { try await Task.sleep(for: .seconds(2)) }
      do {
        var r = URLRequest(url: URL(string: url)!)
        r.httpMethod = "POST"; r.timeoutInterval = 20
        r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        r.setValue("application/json", forHTTPHeaderField: "Accept")
        r.httpBody = velden.map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "")" }.joined(separator: "&").data(using: .utf8)
        let (d, antwoord) = try await Verkeer.data(r)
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

  /// `html`: de tekst van een mail als HTML (28 nov, Buitenschoon): als tekst zet Graph verborgen HTML (wit op wit, grootte
  /// nul) gewoon mee in de tekst; als HTML kan Buitenschoon.uitHTML het eruit laten.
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
    /// De map (parentFolderId van Graph) en of de mail in Ongewenst staat (alleen bij mail uit een tijdvak, MailPeriode.swift).
    var map = ""
    var ongewenst = false
  }
  /// Wat je wilt (4 nov: "moet ook oude mails kunnen lezen en snappen. follow ups kunnen geven op belangrijke mails",
  /// "spam onderscheiden"): een lijst, wat je nog moet opvolgen, wat spam of phishing is, of één mail echt lezen.
  /// `overzicht` (15 nov): mail uit een tijdvak in groepen (gemist, belangrijk, kan weg, verdacht), MailPeriode.swift.
  enum Soort: Equatable { case lijst, opvolgen, spam, lezen, overzicht }
  /// `periode`: het tijdvak uit de vraag ("van een maand geleden", "vorige week"); nil = de nieuwste mail, zoals altijd.
  struct MailVraag: Equatable { var van: String? = nil; var over: String? = nil; var ongelezen = false; var aantal = 6; var soort: Soort = .lijst; var oud = false; var periode: DateInterval? = nil }

  /// Het antwoord van Graph (`value` met berichten) als mails.
  static func mails(uit j: [String: Any], eigen: [String] = []) -> [Mail] {
    ((j["value"] as? [[String: Any]]) ?? []).map { m in
      let afz = (m["from"] as? [String: Any])?["emailAddress"] as? [String: Any]
      let adres = (afz?["address"] as? String) ?? ""
      // Buitenschoon (28 nov): afzender, onderwerp en stukje zonder onzichtbare tekens en zonder nieuwe regels.
      let naam = (afz?["name"] as? String).map { Buitenschoon.schoonKort($0, mail: true) }.flatMap { $0.isEmpty ? nil : $0 } ?? (adres.isEmpty ? "?" : adres)
      let onderwerp = (m["subject"] as? String).map { Buitenschoon.schoonKort($0, mail: true) }.flatMap { $0.isEmpty ? nil : $0 } ?? L("(geen onderwerp)", "(no subject)", "(kein Betreff)")
      let stukje = Tekst.kort(Buitenschoon.schoonKort((m["bodyPreview"] as? String) ?? "", mail: true), 180)
      let belangrijk = (m["importance"] as? String) == "high" || ((m["flag"] as? [String: Any])?["flagStatus"] as? String) == "flagged"
      let afzender = adres.isEmpty ? naam : "\(naam) <\(adres)>"
      Keurder.afzender(afzender)
      return Mail(van: naam, onderwerp: onderwerp, datum: Tekst.datum(m["receivedDateTime"] as? String) ?? Date(), stukje: stukje,
                  gelezen: m["isRead"] as? Bool ?? true, belangrijk: belangrijk, id: (m["id"] as? String) ?? "",
                  gesprek: (m["conversationId"] as? String) ?? "",
                  label: MailRegels.label(afzender: afzender, onderwerp: onderwerp, stukje: stukje, belangrijk: belangrijk,
                                          overig: (m["inferenceClassification"] as? String) == "other", eigen: eigen),
                  map: (m["parentFolderId"] as? String) ?? "")
    }
  }

  /// Wat je nog moet opvolgen: een vraag of belangrijke mail van een mens waarop je in hetzelfde gesprek nog niets stuurde.
  /// `verstuurd`: per gesprek wanneer je er het laatst iets in stuurde (Verzonden items). Belangrijkste en oudste eerst.
  static func opvolgen(_ inbox: [Mail], verstuurd: [String: Date]) -> [Mail] {
    inbox.filter { m in
      (m.label == .vraag || m.label == .belangrijk) && (m.gesprek.isEmpty || (verstuurd[m.gesprek] ?? .distantPast) < m.datum)
    }
    .sorted { ($0.label == .vraag ? 0 : 1, $0.datum) < ($1.label == .vraag ? 0 : 1, $1.datum) }
    .prefix(6).map { $0 }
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
    // Een tijdvak: alle mappen (ook gearchiveerd), zonder concepten; Verwijderde items en Ongewenst haalt mailsInTijdvak eruit.
    // Van iemand of over iets: $search kan niet samen met $filter, dus dan zoeken en het tijdvak in de code.
    if let p = v.periode, v.van == nil, v.over == nil {
      let (a, b) = MailPeriode.graph(p)
      let filter = "receivedDateTime ge \(a) and receivedDateTime lt \(b) and isDraft eq false" + (v.ongelezen ? " and isRead eq false" : "")
      return "/me/messages?$filter=\(Tekst.q(filter))&$orderby=receivedDateTime%20desc&$select=\(selectie),parentFolderId&$top=\(v.aantal)"
    }
    if let wie = v.van { return "/me/messages?$search=\(Tekst.q("\"from:\(wie)\""))&\(velden)" }
    if let wat = v.over { return "/me/messages?$search=\(Tekst.q("\"\(wat)\""))&\(velden)" }
    if v.ongelezen { return "/me/mailFolders/inbox/messages?$filter=isRead%20eq%20false&$orderby=receivedDateTime%20desc&\(velden)" }
    // Oude mails: ook wat al gearchiveerd is (alle mappen), niet alleen de inbox.
    if v.oud { return "/me/messages?$filter=isDraft%20eq%20false&$orderby=receivedDateTime%20desc&\(velden)" }
    return "/me/mailFolders/inbox/messages?$orderby=receivedDateTime%20desc&\(velden)"
  }

  static let selectie = "id,conversationId,subject,from,receivedDateTime,bodyPreview,isRead,importance,flag,inferenceClassification"
  /// Een opdracht aan een AI-assistent in een mail (sinds 28 nov ook op de Mac: Herkomst.swift is gelijk aan de iPhone); apart
  /// zodat MailPeriode.swift hetzelfde bestand is als op de iPhone.
  static func opdrachtInMail(_ t: String) -> Bool { Herkomst.verdacht(t) }

  /// De mails bij een vraag. Met een tijdvak: alleen wat erin valt, zonder Verwijderde items; Ongewenst alleen met
  /// `metOngewenst` (gemarkeerd, voor het overzicht).
  static func mailsInTijdvak(_ v: MailVraag, eigen: [String], metOngewenst: Bool = false) async throws -> [Mail] {
    var lijst = mails(uit: try await Microsoft.haal(pad(voor: v)), eigen: eigen)
    guard let p = v.periode else { return lijst }
    let ongewenst = (try? await Microsoft.haal("/me/mailFolders/junkemail?$select=id"))?["id"] as? String
    let verwijderd = (try? await Microsoft.haal("/me/mailFolders/deleteditems?$select=id"))?["id"] as? String
    lijst = mappen(lijst, ongewenst: ongewenst, verwijderd: verwijderd).filter { p.contains($0.datum) }
    if !metOngewenst { lijst.removeAll { $0.ongewenst } }
    return lijst
  }
  static func regel(_ m: Mail, kort: Bool = false) -> String {
    "• \(Tekst.wanneer(m.datum)) · \(m.van)\(m.gelezen ? "" : L(" (ongelezen)", " (unread)", " (ungelesen)"))\(etiket(m.label)): \(m.onderwerp) | \(kort ? Tekst.kort(m.stukje, 100) : m.stukje)"
  }

  static func achtergrond(_ mails: [Mail], vraag v: MailVraag, adres: String, waar: String? = nil) -> String {
    let regels = mails.map { regel($0, kort: mails.count > 12) }
    let wat = v.van.map { L("mails van \($0)", "emails from \($0)", "E-Mails von \($0)") } ?? v.over.map { L("mails over \($0)", "emails about \($0)", "E-Mails über \($0)") }
      ?? v.periode.map { L("mails van \(MailPeriode.vanTot($0))", "emails from \(MailPeriode.vanTot($0))", "E-Mails vom \(MailPeriode.vanTot($0))") }
      ?? (v.ongelezen ? L("ongelezen mails", "unread emails", "ungelesene E-Mails") : L("nieuwste mails", "latest emails", "neueste E-Mails"))
    return Tekst.achtergrond(wat: wat, waar: waar ?? "Outlook (\(adres))", regels: regels)
  }

  /// Wat haalAchtergrond van een mailbox nodig heeft: Outlook hieronder, Gmail in Google.swift (15 nov). Zo zeggen beide
  /// mailboxen precies hetzelfde tegen Melo.
  struct Mailbox {
    var waar: String
    var lijst: (MailVraag) async throws -> [Mail]
    /// Mail van de laatste drie weken die nog op jouw antwoord wacht (al door `opvolgen(_:verstuurd:)`).
    var opvolgen: (Date) async throws -> [Mail]
    var ongewenst: () async throws -> [Mail]
    var ongewenstMap: String
    var tekst: (Mail) async throws -> String
    /// Outlook: het overzicht in groepen leest ook Verzonden en Ongewenst bij Microsoft (MailPeriode.swift). Gmail niet (16 nov).
    var outlook = false
  }

  static func outlookBox(adres: String) -> Mailbox {
    let eigen = [adres].filter { !$0.isEmpty }
    return Mailbox(
      waar: "Outlook (\(adres))",
      lijst: { v in try await mailsInTijdvak(v, eigen: eigen) },   // met een tijdvak alleen wat erin valt (15 nov)
      opvolgen: { nu in
        let sinds = ISO8601DateFormatter().string(from: nu.addingTimeInterval(-21 * 86400))
        let inbox = mails(uit: try await Microsoft.haal("/me/mailFolders/inbox/messages?$filter=\(Tekst.q("receivedDateTime ge \(sinds)"))&$select=\(selectie)&$top=40"), eigen: eigen)
        let weg = verstuurd(uit: try await Microsoft.haal("/me/mailFolders/sentitems/messages?$select=conversationId,sentDateTime&$orderby=sentDateTime%20desc&$top=60"))
        return opvolgen(inbox, verstuurd: weg)
      },
      ongewenst: { mails(uit: try await Microsoft.haal("/me/mailFolders/junkemail/messages?$select=\(selectie)&$top=10"), eigen: eigen) },
      ongewenstMap: L(" (in Ongewenste e-mail)", " (in Junk Email)", " (im Junk-Ordner)"),
      tekst: { m in
        let j = try await Microsoft.haal("/me/messages/\(OutlookPad.id(m.id))?$select=subject,from,receivedDateTime,uniqueBody", html: true)
        return MailRegels.zonderCitaat(Buitenschoon.schoon(((j["uniqueBody"] as? [String: Any])?["content"] as? String) ?? "", mail: true))
      },
      outlook: true)
  }

  /// Ophalen bij Microsoft wat bij de vraag hoort, en er de achtergrond voor Melo van maken.
  static func haalAchtergrond(_ v: MailVraag, adres: String, nu: Date) async throws -> String {
    try await haalAchtergrond(v, in: outlookBox(adres: adres), adres: adres, nu: nu)
  }

  static func haalAchtergrond(_ v: MailVraag, in box: Mailbox, adres: String, nu: Date) async throws -> String {
    let waar = box.waar
    switch v.soort {
    case .overzicht:
      // Mail uit het tijdvak in groepen (MailPeriode.swift); Ongewenst uit dezelfde vraag telt als verdacht.
      let p = v.periode ?? DateInterval(start: nu.addingTimeInterval(-30 * 86400), end: nu)
      // Gmail (16 nov): het overzicht uit de eigen lijst, zonder Verzonden; nooit de mail van Outlook.
      guard box.outlook else {
        let alle = try await box.lijst(v)
        return overzichtAchtergrond(groepeer(alle, verstuurd: nil), periode: p, waar: waar, adres: adres, nu: nu, vol: alle.count >= v.aantal)
      }
      let eigen = [adres].filter { !$0.isEmpty }
      let alle = try await mailsInTijdvak(v, eigen: eigen, metOngewenst: true)
      var weg: [String: Date]? = nil
      if alle.contains(where: { !$0.ongewenst && ($0.label == .vraag || $0.label == .belangrijk) }) {
        let a = ISO8601DateFormatter().string(from: p.start)
        weg = (try? await Microsoft.haal("/me/mailFolders/sentitems/messages?$filter=\(Tekst.q("sentDateTime ge \(a)"))&$select=conversationId,sentDateTime&$top=100")).map { verstuurd(uit: $0) }
      }
      return overzichtAchtergrond(groepeer(alle, verstuurd: weg ?? (alle.isEmpty ? [:] : nil)), periode: p, waar: "Outlook", adres: adres, nu: nu, vol: alle.count >= v.aantal)
    case .opvolgen:
      let open = try await box.opvolgen(nu)
      let regels = open.map { m in regel(m) + L(" — wacht \(max(0, Int(nu.timeIntervalSince(m.datum) / 86400))) dagen", " — waiting \(max(0, Int(nu.timeIntervalSince(m.datum) / 86400))) days", " — wartet seit \(max(0, Int(nu.timeIntervalSince(m.datum) / 86400))) Tagen") }
      return Tekst.achtergrond(wat: L("mails van de laatste drie weken die nog op jouw antwoord wachten (je stuurde in dat gesprek nog niets terug)", "emails from the last three weeks still waiting for your reply (you haven't replied in that thread)", "E-Mails der letzten drei Wochen, die noch auf deine Antwort warten"), waar: waar, regels: regels)
        + L("\n(Geef per mail in één zin wat er gevraagd wordt en een concreet voorstel om op te volgen. Oudste en belangrijkste eerst.)", "\n(For each email, say in one sentence what is asked and a concrete suggestion to follow up. Oldest and most important first.)", "\n(Sag pro E-Mail in einem Satz, worum gebeten wird, und einen konkreten Vorschlag. Älteste und wichtigste zuerst.)")
    case .spam:
      let inbox = try await box.lijst(v)
      let junk = (try? await box.ongewenst()) ?? []
      let verdacht = inbox.filter { [.verdacht, .reclame, .nieuwsbrief].contains($0.label) }
      var regels = verdacht.map { regel($0, kort: true) }
      regels += junk.map { regel($0, kort: true) + box.ongewenstMap }
      return Tekst.achtergrond(wat: L("mails die spam, reclame of phishing lijken", "emails that look like spam, ads or phishing", "E-Mails, die nach Spam, Werbung oder Phishing aussehen"), waar: waar, regels: regels)
        + L("\n(\(inbox.count - verdacht.count) van de \(inbox.count) nieuwste mails in de inbox lijken gewoon. Waarschuw duidelijk bij 'verdacht'. Melo verwijdert niets.)", "\n(\(inbox.count - verdacht.count) of the \(inbox.count) latest inbox emails look normal. Warn clearly about 'suspicious' ones. Melo deletes nothing.)", "\n(\(inbox.count - verdacht.count) von \(inbox.count) neuesten E-Mails wirken normal. Warne deutlich bei 'verdächtig'. Melo löscht nichts.)")
    case .lezen:
      let lijst = try await box.lijst(v)
      var tekst = achtergrond(lijst, vraag: v, adres: adres, waar: waar)
      if let eerste = lijst.first, !eerste.id.isEmpty {
        let inhoud = try await box.tekst(eerste)
        if !inhoud.isEmpty {
          tekst += L("\n(De hele tekst van de mail van \(eerste.van), \(Tekst.wanneer(eerste.datum)), '\(eerste.onderwerp)':\n", "\n(The full text of the email from \(eerste.van), \(Tekst.wanneer(eerste.datum)), '\(eerste.onderwerp)':\n", "\n(Der ganze Text der E-Mail von \(eerste.van), \(Tekst.wanneer(eerste.datum)), '\(eerste.onderwerp)':\n")
            + Tekst.kort(inhoud, 1400) + ")"
        }
      }
      return tekst
    case .lijst:
      let lijst = try await box.lijst(v)
      var tekst = achtergrond(lijst, vraag: v, adres: adres, waar: waar)
      if v.aantal > 6 {
        tekst += L("\n(Bij ordenen: eerst 'vraagt om antwoord' en 'belangrijk', dan gewone mail, dan nieuwsbrieven, reclame en afgehandeld; 'verdacht' apart met een waarschuwing.)", "\n(When ranking: 'asks for a reply' and 'important' first, then normal mail, then newsletters, ads and done; 'suspicious' separately with a warning.)", "\n(Beim Ordnen: zuerst 'bittet um Antwort' und 'wichtig', dann normale Mail, dann Newsletter, Werbung und Erledigtes; 'verdächtig' getrennt mit Warnung.)")
      }
      return tekst
    }
  }

  private static let overMail = Herken.rx(#"\b(mail|mails|mailtje|mailtjes|e-?mails?|inbox|postvak|outlook|gemaild|ge-?maild|emailed|mailed|posteingang)\b"#)
  /// Gmail telt alleen als je mailbox ("in mijn Gmail"), niet "een mailadres aanmaken bij Gmail" (15 nov).
  private static let gmailLezen = Herken.rx(#"\b(mijn|m'n|my|meine?m?|in|uit|from|aus)\s+(gmail|google ?mail|googlemail)\b"#)
  /// Schrijven of sturen is Mailen.swift (een concept), geen lezen.
  private static let schrijven = Herken.rx(#"\b(schrijf|stuur|verstuur|opstellen|beantwoord|write|send|draft|reply|compose|schreib|schick|sende|antworte)\b|\bmail (aan|naar|to|an)\b"#)
  private static let vanWie = Herken.rx(#"\b(?:van|from|von)\s+((?-i:\p{Lu})[\p{L}'-]+(?:\s+(?-i:\p{Lu})[\p{L}'-]+)?)"#)   // (?-i:): "van belangrijk" is geen naam (4 nov)
  private static let wieMailde = Herken.rx(#"\b(?:heeft|had|did|hat)\s+((?-i:\p{Lu})[\p{L}'-]+)\s+(?:me\s+|mij\s+|mir\s+)?(?:al\s+|nog\s+|schon\s+)?(?:gemaild|ge-?maild|emailed|mailed|email(?:ed)?\s+me|gemailt)"#)
  private static let overWat = Herken.rx(#"\b(?:over|about|über|ueber)\s+(?:de\s+|het\s+|een\s+|the\s+|a\s+|an\s+|die\s+|der\s+|das\s+)?([\p{L}0-9][\p{L}0-9'&-]*(?:\s+[\p{L}0-9][\p{L}0-9'&-]*){0,2})"#)
  private static let overzicht = Herken.rx(#"\b(oude|alle|overzicht|schema|lijst|belangrijk|belangrijkste|sorteer|orden|old|all|overview|important|sort|alte|wichtig)\b"#)
  private static let opvolgRx = Herken.rx(#"\b(opvolgen|opvolging|follow[- ]?ups?|nog (moet |moeten )?(beantwoorden|reageren|antwoorden)|nog (op )?(moet )?reageren|wacht(en|t)? (nog )?op (mijn |een )?antwoord|vergeten (te )?(antwoorden|reageren)|onbeantwoord|waiting (for|on) (my )?(reply|answer)|need to (reply|respond)|nachfassen|noch antworten|unbeantwortet)\b"#)
  private static let spamRx = Herken.rx(#"\b(spam|phishing|ongewenst|junk|nep|oplichting|oplichters|scam|betrouwbaar|echt of nep|fake|betrug)\b"#)
  private static let lezenRx = Herken.rx(#"\b(wat (staat|stond|schreef|schrijft|wil|wilde|vraagt|vroeg)|lees|voorlezen|samenvat|samenvatting|vat\b.*\bsamen|waar ging|wat bedoelt|summari[sz]e|what did|what does .* (say|want)|read me|worum ging|was schreibt|zusammenfass)"#)
  /// Eén bepaalde mail: "die mail", "de laatste mail" (anders is "wat staat er in mijn mail" een lijst).
  private static let dieMail = Herken.rx(#"\b(die|deze|dat|de laatste|laatste|nieuwste|vorige|that|this|the last|last|latest|diese|letzte) (mail|mailtje|e-?mail|bericht|message|nachricht)\b"#)
  private static let oudRx = Herken.rx(#"\b(oude|oud|vorige week|vorige maand|vorig jaar|afgelopen (week|maand|maanden)|in (januari|februari|maart|april|mei|juni|juli|augustus|september|oktober|november|december)|archief|old|last (week|month|year)|alte|letzte (woche|monat))\b"#)
  /// Wat belangrijk is, wat je miste, een samenvatting: dan een overzicht in groepen (alleen met een tijdvak).
  private static let overzichtVraag = Herken.rx(#"\b(belangrijk\w*|gemist|mis ik|samenvat\w*|samenvatting|vat\b.*\bsamen|overzicht|wat moet ik weten|missed|miss(ed)? anything|important|summar\w*|overview|what should i know|wichtig\w*|verpasst|zusammenfass\w*|überblick|was muss ich wissen)\b"#)
  private static let nieuw = Herken.rx(#"\b(ongelezen|ongelezene|unread|ungelesen|nieuwe (?:e-?)?mails?|new (?:e-?)?mails?|neue (?:e-?)?mails?)\b"#)
  private static let geenNaam: Set<String> = ["Outlook", "Microsoft", "Melo", "Mail", "Inbox", "Gmail", "Google", "Vandaag", "Today", "Heute", "Gisteren", "Yesterday", "Gestern"]

  /// Een vraag die je mail wil lezen, of nil (geen mailvraag, of een vraag om er een te schrijven).
  static func herken(_ t: String, nu: Date = Date()) -> MailVraag? {
    let wieM = Herken.groep(wieMailde, t)
    let wie = wieM ?? Herken.groep(vanWie, t).flatMap { geenNaam.contains($0) ? nil : $0 }
    // "Waar moet ik nog op reageren?" gaat over mail, ook zonder het woord mail.
    let opvolg = Herken.treft(opvolgRx, t)
    guard Herken.treft(overMail, t) || Herken.treft(gmailLezen, t) || wieM != nil || opvolg else { return nil }
    if Herken.treft(schrijven, t) && !opvolg { return nil }
    var v = MailVraag(van: wie)
    if v.van == nil, let o = Herken.groep(overWat, t), !Herken.treft(overMail, o) {
      // "vat de mail over de offerte samen": "samen" hoort bij het werkwoord, niet bij het onderwerp.
      let staart: Set<String> = ["samen", "op", "door", "na", "even", "eens", "maar", "nog", "please", "zusammen", "mal", "for", "me", "mij"]
      var w = o.split(separator: " ").map(String.init)
      while let l = w.last, w.count > 1, staart.contains(l.lowercased()) { w.removeLast() }
      v.over = w.joined(separator: " ")
    }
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

  private static let overAgenda = Herken.rx(#"\b(agenda|afspraak|afspraken|vergadering|vergaderingen|meeting|meetings|calendar|schedule|termin|termine|kalender|besprechung)\b"#)
  private static let watStaat = Herken.rx(#"\b(wat staat er|wat heb ik|heb ik iets|ben ik vrij|what's on|whats on|what do i have|am i free|do i have anything|was steht|was habe ich|habe ich etwas|bin ich frei)\b"#)
  /// Iets inplannen is Plannen.swift (Apple Agenda), geen lezen.
  private static let plannen = Herken.rx(#"\b(zet|plan|inplannen|voeg|toevoegen|maak een afspraak|add|put|book|create|schedule a|trag|eintragen|plane|erstelle)\b"#)

  /// Het stuk tijd waar de vraag over gaat, of nil als het geen agendavraag is.
  static func herken(_ t: String, nu: Date = Date()) -> DateInterval? {
    guard Herken.treft(overAgenda, t) || Herken.treft(watStaat, t) && Herken.dag(t, nu: nu) != nil else { return nil }
    if Herken.treft(plannen, t) { return nil }
    return Herken.dag(t, nu: nu) ?? DateInterval(start: Calendar.current.startOfDay(for: nu), duration: 7 * 86400)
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

  static func achtergrond(_ a: [Afspraak], adres: String, google: Bool = false) -> String {
    let regels = a.map { x in
      "• " + (x.heleDag ? Tekst.dag(x.begin) + L(" (hele dag)", " (all day)", " (ganztägig)") : Tekst.wanneer(x.begin) + "–" + x.eind.formatted(date: .omitted, time: .shortened))
        + ": " + x.titel + (x.plek.isEmpty ? "" : " · " + x.plek)
    }
    if google { return Tekst.achtergrond(wat: L("afspraken in Google Agenda (hoofdagenda)", "events in Google Calendar (primary calendar)", "Termine im Google Kalender (Hauptkalender)"), waar: "Google Agenda (\(adres))", regels: regels) }
    return Tekst.achtergrond(wat: L("afspraken in de Outlook-agenda", "meetings in the Outlook calendar", "Termine im Outlook-Kalender"), waar: "Outlook (\(adres))", regels: regels)
  }
}

// MARK: - bestanden (OneDrive en Dropbox)

/// Heet niet Bestanden: die naam is van de bestanden die Melo zelf maakt (App/ConnectorBestanden.swift, documenten-31okt).
enum ConnectorBestanden {
  struct Bestand: Equatable { var naam: String; var map: String; var gewijzigd: Date?; var link: String }

  // Gelijk aan melo-ios (17 nov): even breed als de iPhone.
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

  static func achtergrond(_ b: [Bestand], woord: String, waar: String) -> String {
    let regels = b.map { "• \($0.naam)" + ($0.map.isEmpty ? "" : " · \($0.map)") + ($0.gewijzigd.map { " · " + Tekst.dag($0) } ?? "") + ($0.link.isEmpty ? "" : " · \($0.link)") }
    let wat = woord.isEmpty ? L("nieuwste bestanden", "latest files", "neueste Dateien") : L("bestanden bij \"\(woord)\"", "files matching \"\(woord)\"", "Dateien zu \"\(woord)\"")
    return Tekst.achtergrond(wat: wat, waar: waar, regels: regels)
  }
}

// MARK: - lijstjes (Microsoft To Do)

enum Lijstjes {
  struct Taak: Equatable { var titel: String; var lijst: String; var voor: Date?; var belangrijk: Bool }
  private static let overLijst = Herken.rx(#"\b(to ?do|todo|to-do|takenlijst|todolijst|to-?do-?lijst|lijstje|wat moet ik nog|what do i still have to do|what's on my list|whats on my list|my list|was muss ich noch|meine liste|aufgabenliste)\b"#)
  private static let toevoegen = Herken.rx(#"\b(zet|voeg|toevoegen|add|put|füg|setz)\b"#)
  static func herken(_ t: String) -> Bool { Herken.treft(overLijst, t) && !Herken.treft(toevoegen, t) }

  static func taken(uit j: [String: Any], lijst: String) -> [Taak] {
    ((j["value"] as? [[String: Any]]) ?? []).filter { $0["status"] as? String != "completed" }.map { t in
      Taak(titel: t["title"] as? String ?? "?", lijst: lijst, voor: Tekst.datum((t["dueDateTime"] as? [String: Any])?["dateTime"] as? String), belangrijk: t["importance"] as? String == "high")
    }
  }

  static func achtergrond(_ t: [Taak], adres: String) -> String {
    let regels = t.prefix(12).map { "• \($0.titel)" + ($0.belangrijk ? L(" (belangrijk)", " (important)", " (wichtig)") : "") + ($0.voor.map { " · " + L("vóór ", "due ", "bis ") + Tekst.dag($0) } ?? "") + " · \($0.lijst)" }
    return Tekst.achtergrond(wat: L("open taken in Microsoft To Do", "open tasks in Microsoft To Do", "offene Aufgaben in Microsoft To Do"), waar: "Microsoft To Do (\(adres))", regels: Array(regels))
  }
}

// MARK: - GitHub

enum CodeWerk {
  struct Ding: Equatable { var soort: String; var titel: String; var repo: String; var nummer: Int; var link: String }
  // Gelijk aan melo-ios (17 nov): een sterk woord, of pr/repo/issue met iets wat naar code wijst.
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

  static func achtergrond(review: [Ding], toegewezen: [Ding], account: String) -> String {
    let r = review.prefix(6).map { "• " + L("wacht op jouw review", "waiting for your review", "wartet auf dein Review") + ": \($0.repo)#\($0.nummer) \($0.titel)" }
    let t = toegewezen.prefix(6).map { "• " + L("aan jou toegewezen", "assigned to you", "dir zugewiesen") + " (\($0.soort)): \($0.repo)#\($0.nummer) \($0.titel)" }
    return Tekst.achtergrond(wat: L("pull requests en issues", "pull requests and issues", "Pull Requests und Issues"), waar: "GitHub (\(account))", regels: r + t)
  }
}

// MARK: - in het gesprek

/// Mail.app (MailMac.swift, 13 nov) haakt hier in bij de start van de app (App.swift). Los, zodat toets-connectors.sh
/// zonder Mail.app en AppleScript bouwt.
enum MailAppHaak {
  nonisolated(unsafe) static var neemt: ((String) -> Bool)? = nil
  nonisolated(unsafe) static var achtergrond: ((String) async -> String?)? = nil
}

enum Connectors {
  /// Achtergrond voor Melo bij deze vraag: wat de aangezette connectors erover vinden, of nil.
  static func aanwijzing(_ vraag: String, nu: Date = Date()) async -> String? {
    if Proef.zonderKoppelingen { return nil }
    var delen: [String] = []
    let ms = Sleutelhanger.lees(.microsoft)?.account ?? ""
    func probeer(_ d: ConnectorDienst, _ werk: () async throws -> String) async {
      do { delen.append(try await werk()); UserDefaults.standard.removeObject(forKey: "connector.fout.\(d.rawValue)") }
      catch {
        delen.append(onbereikbaar(d, fout: error))
        UserDefaults.standard.set(foutZin(d, fout: error), forKey: "connector.fout.\(d.rawValue)")
      }
    }
    if ConnectorDienst.outlook.aan, let v = Outlook.herken(vraag, nu: nu) {
      await probeer(.outlook) { try await Outlook.haalAchtergrond(v, adres: ms, nu: nu) }
    }
    // Zonder Outlook: Mail.app op deze Mac (13 nov, MailMac.swift), alleen lezen. Gmail op de Mac gaat ook via Mail (17 nov).
    if let t = await MailAppHaak.achtergrond?(vraag) { delen.append(t) }
    // Google Agenda staat onderaan (alleen als je hem noemt); hier de Outlook-agenda.
    // Noem je Apple Agenda ("kijk in mijn Apple-agenda", 2 dec), dan niet de Outlook-agenda: die las Melo eerst als enige.
    if ConnectorDienst.agenda.aan, let d = WerkAgenda.herken(vraag, nu: nu), vraag.range(of: "google", options: .caseInsensitive) == nil, !WerkAgenda.noemtApple(vraag) {
      await probeer(.agenda) { WerkAgenda.achtergrond(WerkAgenda.afspraken(uit: try await Microsoft.haal(WerkAgenda.pad(d))), adres: ms) }
    }
    if let woord = ConnectorBestanden.herken(vraag) {
      // Noem je een dienst ("in mijn Dropbox", "op Google Drive"), dan alleen die. Met een tijdvak alleen wat erin valt (15 nov).
      // Google Drive staat onderaan (GoogleDrive.herken, 17 nov).
      let genoemd: Set<ConnectorDienst> = Set([(ConnectorDienst.dropbox, "dropbox"), (.onedrive, "onedrive")]
        .filter { vraag.range(of: #"\b"# + $0.1, options: [.regularExpression, .caseInsensitive]) != nil }
        .map(\.0))
      func mag(_ d: ConnectorDienst) -> Bool { d.aan && (genoemd.isEmpty || genoemd.contains(d)) }
      if mag(.onedrive) {
        await probeer(.onedrive) { ConnectorBestanden.achtergrond(ConnectorBestanden.inTijdvak(ConnectorBestanden.onedrive(uit: try await Microsoft.haal(ConnectorBestanden.onedrivePad(woord))), vraag, nu: nu), woord: woord, waar: "OneDrive") }
      }
      if mag(.dropbox) {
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
    // Google Agenda en Google Drive (17 nov, Google.swift): alleen als je ze noemt; alleen lezen.
    if ConnectorDienst.googleAgenda.aan, let v = GoogleAgenda.herken(vraag, nu: nu) {
      await probeer(.googleAgenda) { try await GoogleAgenda.aanwijzing(v, nu: nu) }
    }
    if ConnectorDienst.googleDrive.aan, let v = GoogleDrive.herken(vraag) {
      await probeer(.googleDrive) { try await GoogleDrive.aanwijzing(v, vraag: vraag, nu: nu) }
    }
    return delen.isEmpty ? nil : delen.joined(separator: "\n\n")
  }

  /// Een vraag die een connector nodig heeft die nog niet aanstaat: een vaste zin, zonder model (anders zegt Melo dat hij
  /// het niet kan). Alleen als de dienst bij naam genoemd wordt, of bij je mail (Apple heeft geen mail die Melo mag lezen).
  static func nietVerbonden(_ vraag: String) -> String? {
    let genoemd = ConnectorDienst.allCases.first { d in
      guard d.klaar, !d.aan else { return false }
      switch d {
      case .outlook: return Outlook.herken(vraag) != nil && MailAppHaak.neemt?(vraag) != true   // Mail.app kan het ook (MailMac.swift, 13 nov)
      case .onedrive, .dropbox, .github: return vraag.range(of: d.rawValue, options: .caseInsensitive) != nil
      case .todo: return vraag.range(of: #"\b(microsoft )?to ?do\b"#, options: [.regularExpression, .caseInsensitive]) != nil && Lijstjes.herken(vraag)
      case .agenda: return vraag.range(of: "outlook", options: .caseInsensitive) != nil && WerkAgenda.herken(vraag) != nil
      case .ns: return NS.herken(vraag) != nil
      case .googleAgenda: return Google.noemtAgenda(vraag)
      case .googleDrive: return Google.noemtDrive(vraag)
      }
    }
    guard let d = genoemd else { return nil }
    if d == .ns {
      return L("Dat kan ik als je NS verbindt bij Koppelingen. Melo vraagt het dan via Kamelo bij NS: NS ziet Kamelo en de stations, niet jou, en Kamelo bewaart niets.",
               "I can do that once you connect NS in Connections. Melo then asks NS through Kamelo: NS sees Kamelo and the stations, not you, and Kamelo keeps nothing.",
               "Das geht, sobald du NS unter Verbindungen verbindest. Melo fragt NS dann über Kamelo: NS sieht Kamelo und die Bahnhöfe, nicht dich, und Kamelo speichert nichts.")
    }
    return L("Dat kan ik als je \(d.naam) verbindt bij Koppelingen. Melo haalt het dan rechtstreeks bij \(d.naam) op; er gaat niets naar Kamelo.",
             "I can do that once you connect \(d.naam) in Connections. Melo then fetches it straight from \(d.naam); nothing goes to Kamelo.",
             "Das geht, sobald du \(d.naam) unter Verbindungen verbindest. Melo holt es dann direkt bei \(d.naam); nichts geht an Kamelo.")
  }

  /// Wat er misging, in één zin (onder de connector en in de achtergrond voor Melo).
  static func foutZin(_ d: ConnectorDienst, fout: Error?) -> String {
    if case ConnectorFout.verlopen? = fout as? ConnectorFout { return Koppeling.zin(d) }
    if case ConnectorFout.tijdelijk? = fout as? ConnectorFout {
      return L("\(d.naam) reageerde niet. Probeer het zo nog eens.", "\(d.naam) didn't respond. Try again in a moment.", "\(d.naam) hat nicht geantwortet. Versuch es gleich noch einmal.")
    }
    guard case ConnectorFout.dienst(let code)? = fout as? ConnectorFout else {
      return L("\(d.naam) was niet bereikbaar. Staat je internet aan?", "\(d.naam) couldn't be reached. Are you online?", "\(d.naam) war nicht erreichbar. Bist du online?")
    }
    if d == .ns {
      if code == "ns-mac-nog-niet" { return NS.nogNiet }
      if code == "ns-traag" || code.hasPrefix("ns-5") { return L("NS reageert nu niet. Probeer het over een paar minuten nog eens, of kijk in de NS-app.", "NS isn't responding right now. Try again in a few minutes, or check the NS app.", "NS antwortet gerade nicht. Versuch es in ein paar Minuten noch einmal oder schau in die NS-App.") }
      if code == "ns-leeg" { return L("NS gaf een leeg antwoord. Probeer het zo nog eens.", "NS returned an empty answer. Please try again shortly.", "NS hat eine leere Antwort geliefert. Versuch es gleich noch einmal.") }
      if code == "401" || code == "403" { return L("De NS-koppeling werkt nu niet. Probeer het later nog eens.", "The NS connection isn't working right now. Please try again later.", "Die NS-Verbindung funktioniert gerade nicht. Versuch es später noch einmal.") }
      if code == "429" { return L("NS is even druk. Probeer het over een minuut nog eens.", "NS is busy. Please try again in a minute.", "NS ist gerade ausgelastet. Versuch es in einer Minute noch einmal.") }
      if code == "400" || code.localizedCaseInsensitiveContains("bad request") { return L("NS kan deze reis niet plannen. Kloppen de stations?", "NS can't plan this journey. Are the stations right?", "NS kann diese Reise nicht planen. Stimmen die Bahnhöfe?") }
    }
    if d == .ns, code.hasPrefix(L("geen station", "no station", "kein Bahnhof")) || code.hasPrefix(L("van en naar", "from and to", "Start und Ziel")) {
      if code.hasPrefix(L("van en naar", "from and to", "Start und Ziel")) { return L("Dat zijn hetzelfde station: \(code.split(separator: "(").last.map { String($0.dropLast()) } ?? ""). Waar wil je heen?", "That's the same station. Where do you want to go?", "Das ist derselbe Bahnhof. Wohin willst du?") }
      return L("Ik vind \(code). Welk station bedoel je?", "I found \(code). Which station do you mean?", "Ich finde \(code). Welchen Bahnhof meinst du?")
    }
    if d.google, code == "geen-recht" { return Google.geenRecht(d) }
    if d.google, code == "403" || code.localizedCaseInsensitiveContains("insufficient") || code.localizedCaseInsensitiveContains("PERMISSION_DENIED") {
      return Google.geenRecht(d)
    }
    if d.google, code == "invalid_grant" {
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
/// Geen login: de app vraagt NS via zoek.kamelo.eu/ns-mac (sinds 8 nov; de sleutel van Kamelo staat alleen op de relay).
/// NS ziet Kamelo en de stations die je opvraagt, niet jou. Vertrektijden, een reis van A naar B en
/// storingen. Stations (± 770) één keer per week opgehaald en op het toestel bewaard.
enum NS {
  /// Sinds 8 nov (af-mac) staat er geen NS-sleutel meer in de app: check-secrets weigert een bouw met de sleutel, en een
  /// sleutel in de app is van iedereen. De Mac vraagt NS via zoek.kamelo.eu/ns-mac (de relay van de iPhone, maar zonder
  /// App Attest: een grens per IP-adres bij Cloudflare, zoals /zoek-mac). Alleen vier vaste vragen kunnen door. NS ziet
  /// Kamelo, niet jou; de relay bewaart niets. Zolang /ns-mac niet live staat, zegt Melo eerlijk dat treinen op de Mac nog
  /// niet werken (foutZin, "ns-mac-nog-niet").
  static let relay = URL(string: "https://zoek.kamelo.eu/ns-mac")!
  /// Alleen in Debug en alleen uit de omgeving: toets-ns-live.sh (een los programma) rechtstreeks tegen NS. Nooit in de bouw.
  static var sleutelUitOmgeving: String {
    #if DEBUG
    return ProcessInfo.processInfo.environment["MELO_NS_SLEUTEL"] ?? ""
    #else
    return ""
    #endif
  }
  /// Zolang zoek.kamelo.eu/ns-mac niet live staat (8 nov): eerlijk, met wat je nu wel kunt.
  static var nogNiet: String {
    L("Treinen werken op de Mac nog niet: de koppeling met NS komt in een volgende versie. Kijk tot dan in de NS-app of op ns.nl.",
      "Trains don't work on the Mac yet: the NS connection is coming in a later version. Until then, check the NS app or ns.nl.",
      "Züge funktionieren auf dem Mac noch nicht: die NS-Verbindung kommt in einer späteren Version. Schau bis dahin in die NS-App oder auf ns.nl.")
  }
  /// Altijd: de relay is de weg. Of /ns-mac al live staat, blijkt pas bij de eerste vraag.
  static var klaar: Bool { true }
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

  /// Ritten voor de kaart: van, naar (een plek wordt het dichtstbijzijnde station) en rond welke tijd. `noot` zegt wat Melo koos.
  static func ritten(van a: String, naar b: String, om: Date?, plek: (String) async -> (lat: Double, lng: Double)?) async throws -> (ritten: [Reis], noot: String) {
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
    // Rond de gevraagde tijd: niet de rit van een uur eerder bovenaan.
    let vanaf = om?.addingTimeInterval(-20 * 60) ?? .distantPast
    return (Array(r.filter { $0.van >= vanaf }.prefix(4)), noten.joined(separator: " "))
  }

  // Ophalen
  static func haal(_ pad: String) async throws -> Any {
    let r: URLRequest
    let sleutel = sleutelUitOmgeving
    if !sleutel.isEmpty {
      var x = URLRequest(url: URL(string: basis + pad)!)
      x.setValue(sleutel, forHTTPHeaderField: "Ocp-Apim-Subscription-Key")
      r = x
    } else { r = verzoek(pad) }
    var v = r; v.timeoutInterval = 15
    let (d, antwoord) = try await sessie.data(for: v)
    let status = (antwoord as? HTTPURLResponse)?.statusCode ?? 0
    if let fout = fout(status: status, data: d, viaRelay: sleutel.isEmpty) { throw fout }
    guard let j = try? JSONSerialization.jsonObject(with: d) else { throw ConnectorFout.dienst("ns-leeg") }
    return j
  }
  /// Wat er naar de relay gaat: alleen het pad (een van de vier vragen). Geen sleutel, geen cookies, geen naam van deze Mac.
  static func verzoek(_ pad: String) -> URLRequest {
    var r = URLRequest(url: relay)
    r.httpMethod = "POST"
    r.setValue("application/json", forHTTPHeaderField: "Content-Type")
    r.setValue("MeloMac", forHTTPHeaderField: "User-Agent")
    r.httpBody = try? JSONSerialization.data(withJSONObject: ["pad": pad])
    return r
  }
  static let sessie: URLSession = {
    let c = URLSessionConfiguration.ephemeral
    c.httpCookieStorage = nil; c.httpShouldSetCookies = false; c.urlCache = nil
    return URLSession(configuration: c)
  }()
  /// Het antwoord van de relay (of NS) als fout, met een code die foutZin in een zin met een vervolgstap omzet.
  /// 404 van de relay: /ns-mac staat nog niet live.
  static func fout(status: Int, data: Data, viaRelay: Bool) -> ConnectorFout? {
    if (200..<300).contains(status) { return nil }
    let j = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    let code = j?["fout"] as? String ?? ""
    if viaRelay {
      switch status {
      case 404: return .dienst("ns-mac-nog-niet")
      case 503 where code == "ns-sleutel": return .dienst("ns-mac-nog-niet")
      case 429: return .dienst("429")
      case 504: return .dienst("ns-traag")
      case 502: return .dienst("ns-\(j?["status"] as? Int ?? 502)")
      default: return .dienst("\(status)")
      }
    }
    return .dienst(OAuth.foutcode(j ?? [:], status: status))
  }
  /// De stations, één keer per week vers (in Caches; geen persoonlijke gegevens).
  static func alleStations() async throws -> [Station] {
    let plek = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("ns-stations-2.json")   // 2: met plek
    if let a = try? plek.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate, Date().timeIntervalSince(a) < 7 * 86400,
       let d = try? Data(contentsOf: plek), let l = try? JSONDecoder().decode([Station].self, from: d), !l.isEmpty { return l }
    let l = stations(uit: try await haal("/v2/stations"))
    // Een lege lijst (fout of vreemd antwoord) niet een week bewaren: dan zei Melo zeven dagen "geen station" (ronde 1, iPhone).
    guard !l.isEmpty else { throw ConnectorFout.dienst("ns-leeg") }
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
      // Google zonder client-ID: geen rij (App Review 2.1, zoals de iPhone).
      ForEach(ConnectorDienst.allCases.filter { !$0.google || $0.klaar || $0.aan }) { d in rij(d) }
    }
  }

  private func rij(_ d: ConnectorDienst) -> some View {
    VStack(alignment: .leading, spacing: Ruimte.bij) {
      HStack(spacing: Ruimte.groep) {
        Image(systemName: d.icoon).font(.system(size: 15, weight: .medium)).foregroundStyle(Color(hex: 0x1A8CFF))
          .frame(width: 32, height: 32).background(Color(hex: 0x1A8CFF).opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          Text(d.naam).font(.system(size: 15, weight: .medium))
          Text(aan.contains(d) ? account(d) : d.belofte).font(.system(size: 13)).foregroundStyle(.secondary).lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
        }
        Spacer(minLength: Ruimte.bij)
        if bezig == d { ProgressView().controlSize(.small) }
        else if aan.contains(d) {
          Button(L("Ontkoppel", "Disconnect", "Trennen")) { ontkoppel(d) }.buttonStyle(.bordered)
        } else {
          Button(L("Verbind", "Connect", "Verbinden")) { verbind(d) }.buttonStyle(.borderedProminent)
        }
      }
      if d == .github, let c = githubCode {
        HStack(spacing: Ruimte.bij) {
          Text(c.gebruiker).font(.system(size: 17, weight: .semibold, design: .monospaced)).textSelection(.enabled)
          Text(L("typ deze code op GitHub", "enter this code on GitHub", "gib diesen Code bei GitHub ein")).font(.system(size: 13)).foregroundStyle(.secondary)
          Spacer(minLength: 0)
          Button(L("Open GitHub", "Open GitHub", "GitHub öffnen")) { kopieer(c.gebruiker); open(c.url) }.buttonStyle(.bordered)
        }
      }
      if let m = melding, m.0 == d { Text(m.1).font(.system(size: 13)).foregroundStyle(.secondary) }
      // Wat er de laatste keer misging (Connectors.aanwijzing), zodat je ziet waarom Melo niets vond.
      if aan.contains(d), let f = UserDefaults.standard.string(forKey: "connector.fout.\(d.rawValue)") { Text(f).font(.system(size: 13)).foregroundStyle(.secondary) }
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
    let a = d.plek.flatMap { Sleutelhanger.lees($0)?.account } ?? ""
    return a.isEmpty ? L("Verbonden", "Connected", "Verbunden") : a
  }

  private func verbind(_ d: ConnectorDienst) {
    melding = nil
    guard d.klaar else {
      melding = (d, d.google ? L("\(d.naam) komt eraan. Google moet Melo eerst goedkeuren.", "\(d.naam) is coming. Google has to approve Melo first.", "\(d.naam) kommt bald. Google muss Melo erst freigeben.")
                             : L("\(d.naam) verbinden komt in een volgende versie.", "Connecting \(d.naam) is coming in a later version.", "\(d.naam) verbinden kommt in einer späteren Version."))
      return
    }
    bezig = d
    Task { @MainActor in
      defer { bezig = nil; githubCode = nil }
      do {
        switch d {
        case .dropbox: try await Dropbox.verbind()
        case .googleAgenda, .googleDrive: try await Google.verbind(d)
        case .ns: UserDefaults.standard.set(true, forKey: "connector.ns")
        case .github:
          let c = try await GitHub.vraagCode()
          githubCode = c
          kopieer(c.gebruiker); open(c.url)
          try await GitHub.wacht(op: c)
        default:
          if (Sleutelhanger.lees(.microsoft)?.account ?? "").isEmpty { try await Microsoft.verbind() }   // ook zonder bewaard adres opnieuw inloggen (14 nov)
          UserDefaults.standard.set(true, forKey: "connector.\(d.rawValue)")
        }
        aan.insert(d)
      }
      catch ConnectorFout.afgebroken {}
      catch ConnectorFout.dienst(let c) where c == "geen-recht" { melding = (d, Google.geenRecht(d)) }
      catch { melding = (d, L("Verbinden lukte niet. Probeer het nog eens.", "Couldn't connect. Please try again.", "Verbinden hat nicht geklappt. Versuch es noch einmal.")) }
    }
  }

  private func ontkoppel(_ d: ConnectorDienst) {
    switch d {
    case .dropbox: Sleutelhanger.wis(.dropbox)
    case .github: Sleutelhanger.wis(.github)
    case .googleAgenda, .googleDrive: Google.ontkoppel(d)
    case .ns: UserDefaults.standard.set(false, forKey: "connector.ns")
    default:
      UserDefaults.standard.set(false, forKey: "connector.\(d.rawValue)")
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
        Text(L("Koppelingen", "Connections", "Verbindungen")).font(.system(size: 22, weight: .semibold))
        ConnectorsLijst()
      }
      .padding(32).frame(maxWidth: 560, alignment: .leading).frame(maxWidth: .infinity, alignment: .leading)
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
    if dienst.logo.naam.isEmpty {
      // Google (15 nov): nog geen merklogo; een teken in de kleur van de dienst op de witte tegel.
      Image(systemName: dienst.icoon).font(.system(size: maat * 0.42, weight: .medium))
        .foregroundStyle(Color(hex: dienst == .googleDrive ? 0x34A853 : 0x4285F4))
        .frame(width: maat, height: maat)
        .background(vorm.fill(.white))
        .overlay(vorm.strokeBorder(.black.opacity(0.08), lineWidth: 0.5))
        .accessibilityHidden(true)
    } else {
    Image(dienst.logo.naam).resizable().interpolation(.high).scaledToFit()
      .padding(dienst.logo.vol ? 0 : maat * 0.2)
      .frame(width: maat, height: maat)
      .background(vorm.fill(.white))
      .clipShape(vorm)
      .overlay(vorm.strokeBorder(.black.opacity(0.08), lineWidth: 0.5))
      .accessibilityHidden(true)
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
    let a = Sleutelhanger.lees(d.microsoft ? .microsoft : d.google ? .google : d == .dropbox ? .dropbox : .github)?.account ?? ""
    return a.isEmpty ? L("Verbonden", "Connected", "Verbunden") : a
  }

  func verbind(_ d: ConnectorDienst, open: OpenURLAction) {
    melding = nil
    guard d.klaar else {
      melding = (d, L("\(d.naam) verbinden komt in een volgende versie.", "Connecting \(d.naam) is coming in a later version.", "\(d.naam) verbinden kommt in einer späteren Version."))
      return
    }
    bezig = d
    Task { @MainActor in
      defer { bezig = nil; githubCode = nil }
      do {
        switch d {
        case .dropbox: try await Dropbox.verbind()
        case .googleAgenda, .googleDrive: try await Google.verbind(d)
        case .ns: UserDefaults.standard.set(true, forKey: "connector.ns")
        case .github:
          let c = try await GitHub.vraagCode()
          githubCode = c
          UIPasteboard.general.string = c.gebruiker; open(c.url)
          try await GitHub.wacht(op: c)
        default:
          if (Sleutelhanger.lees(.microsoft)?.account ?? "").isEmpty { try await Microsoft.verbind() }   // ook zonder bewaard adres opnieuw inloggen (14 nov)
          for x in d.delen { UserDefaults.standard.set(true, forKey: "connector.\(x.rawValue)") }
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
    case .googleAgenda, .googleDrive: Google.ontkoppel(d)
    case .ns: UserDefaults.standard.set(false, forKey: "connector.ns")
    default:
      for x in d.delen { UserDefaults.standard.set(false, forKey: "connector.\(x.rawValue)") }
      // Outlook los: ook antwoorden voorstellen en opruimen uit (App/MailVoorstellen.swift), zoals op de Mac. Anders bleven ze
      // aan zonder schakelaar om ze uit te zetten (review koppelingen 4 nov).
      if d == .outlook { ["outlook.mailAntwoord", "outlook.mailOpruimen"].forEach { UserDefaults.standard.set(false, forKey: $0) } }
      if !ConnectorDienst.allCases.contains(where: { $0.microsoft && $0.aan }) { Sleutelhanger.wis(.microsoft); for k in [Microsoft.schrijfSleutel, Microsoft.agendaSchrijfSleutel, Microsoft.takenSchrijfSleutel, Microsoft.bestandenSchrijfSleutel] { UserDefaults.standard.set(false, forKey: k) } }
    }
    aan.subtract(d.delen)
  }

  /// Een rij staat aan als een van zijn delen aanstaat (Outlook: mail of agenda).
  func isAan(_ d: ConnectorDienst) -> Bool { !aan.isDisjoint(with: d.delen) }

  /// De schakelaar voor één deel van een verbonden rij (Outlook › Mail of Agenda). Beide uit = ontkoppeld.
  func zet(_ d: ConnectorDienst, _ wil: Bool) {
    UserDefaults.standard.set(wil, forKey: "connector.\(d.rawValue)")
    if wil { aan.insert(d) } else { aan.remove(d) }
    if !ConnectorDienst.allCases.contains(where: { $0.microsoft && $0.aan }) { Sleutelhanger.wis(.microsoft) }
  }
}

extension ConnectorDienst {
  /// De rijen op de iPhone: de agenda zit in de rij Outlook (4 nov: "Eén rij Outlook, met twee schakelaars").
  static var rijen: [ConnectorDienst] { allCases.filter { $0 != .agenda } }
  /// Wat één rij verbindt.
  var delen: [ConnectorDienst] { self == .outlook ? [.outlook, .agenda] : [self] }
  var rijBelofte: String {
    self == .outlook ? L("Vraag wat er in je inbox en agenda staat", "Ask what's in your inbox and calendar", "Frag, was in deinem Posteingang und Kalender ist") : belofte
  }
}

struct ConnectorsOverzicht: View {
  @StateObject private var staat = ConnectorStaat()

  var body: some View {
    List {
      Section {
        Text(L("Melo leest rechtstreeks bij de dienst, zonder server van Kamelo ertussen. Alleen lezen.",
               "Melo reads straight from the service, with no Kamelo server in between. Read only.",
               "Melo liest direkt beim Dienst, ohne Server von Kamelo dazwischen. Nur lesen."))
          .font(.system(size: 14)).foregroundStyle(.secondary)
          .listRowBackground(Color.clear).listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 4, trailing: 4))
      }
      let verbonden = ConnectorDienst.rijen.filter { staat.isAan($0) }
      if !verbonden.isEmpty {
        Section(L("Verbonden", "Connected", "Verbunden")) { ForEach(verbonden) { rij($0) } }
      }
      Section(verbonden.isEmpty ? "" : L("Meer connectors", "More connectors", "Weitere Connectors")) {
        ForEach(ConnectorDienst.rijen.filter { !staat.isAan($0) }) { rij($0) }
      }
      // De apps op je iPhone en zoeken op het web (App/ToestelConnectors.swift, 5 nov: gelijk met Melo voor Mac).
      ToestelConnectorsSecties()
    }
    .listStyle(.insetGrouped)
    .listSectionSpacing(.compact)
    .navigationTitle(L("Koppelingen", "Connections", "Verbindungen"))
    .navigationBarTitleDisplayMode(.large)
  }

  private func rij(_ d: ConnectorDienst) -> some View {
    NavigationLink { ConnectorDetail(dienst: d, staat: staat) } label: {
      HStack(spacing: Ruimte.groep) {
        ConnectorTegel(dienst: d)
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          Text(d.naam).font(.system(size: 16, weight: .medium))
          Text(staat.isAan(d) ? staat.account(d) : d.rijBelofte).font(.system(size: 13)).foregroundStyle(.secondary).lineLimit(1)
        }
      }
      .padding(.vertical, Ruimte.tegen)
    }
    .accessibilityIdentifier("connector.\(d.rawValue)")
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

  private var isAan: Bool { staat.isAan(dienst) }

  var body: some View {
    List {
      Section {
        VStack(spacing: Ruimte.groep) {
          ConnectorTegel(dienst: dienst, maat: 72)
          VStack(spacing: Ruimte.tegen) {
            Text(dienst.naam).font(.system(size: 24, weight: .bold))
            Text(isAan ? staat.account(dienst) : dienst.maker).font(.system(size: 14)).foregroundStyle(.secondary)
          }
          Text(dienst.rijBelofte).font(.system(size: 15)).multilineTextAlignment(.center).padding(.horizontal, Ruimte.bij)
          knop.padding(.top, Ruimte.bij)
          if dienst == .github, let c = staat.githubCode {
            VStack(spacing: Ruimte.tegen) {
              Text(c.gebruiker).font(.system(size: 22, weight: .semibold, design: .monospaced)).textSelection(.enabled)
              Text(L("Typ deze code op GitHub. Hij staat al op je klembord.", "Enter this code on GitHub. It's already on your clipboard.",
                     "Gib diesen Code bei GitHub ein. Er ist schon in deiner Zwischenablage.")).font(.system(size: 13)).foregroundStyle(.secondary)
            }
          }
          if let m = staat.melding, m.0 == dienst { Text(m.1).font(.system(size: 13)).foregroundStyle(.secondary).multilineTextAlignment(.center) }
          // Wat er de laatste keer misging (Connectors.aanwijzing), zodat je ziet waarom Melo niets vond (4 nov).
          if isAan, let f = UserDefaults.standard.string(forKey: "connector.fout.\(dienst.rawValue)") {
            Text(f).font(.system(size: 13)).foregroundStyle(.secondary).multilineTextAlignment(.center)
          }
        }
        .frame(maxWidth: .infinity).padding(.vertical, Ruimte.groep)
        .listRowBackground(Color.clear)
      }
      if isAan && dienst.delen.count > 1 {
        Section {
          ForEach(dienst.delen) { d in
            Toggle(d == .agenda ? L("Agenda", "Calendar", "Kalender") : L("Mail", "Mail", "E-Mail"),
                   isOn: Binding(get: { staat.aan.contains(d) }, set: { staat.zet(d, $0) }))
              .accessibilityIdentifier("deel.\(d.rawValue)")
          }
        }
      }
      // Mail beantwoorden en opruimen (App/MailVoorstellen.swift): de schakelaars onder Outlook, ook op deze pagina.
      if dienst == .outlook, isAan { Section(L("Voorstellen", "Suggestions", "Vorschläge")) { OutlookMailSchakelaars() } }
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
        } else {
          Label(L("De sleutel staat alleen op deze iPhone", "The key stays on this iPhone", "Der Schlüssel bleibt auf diesem iPhone"), systemImage: "key")
        }
      }
    }
    .listStyle(.insetGrouped)
    .labelStyle(GrijsIcoon())
    .navigationBarTitleDisplayMode(.inline)
  }

  @ViewBuilder private var knop: some View {
    if staat.bezig == dienst {
      ProgressView().frame(height: 48)
    } else if isAan {
      Button { staat.ontkoppel(dienst) } label: {
        Text(L("Ontkoppel", "Disconnect", "Trennen")).font(.system(size: 16, weight: .semibold)).foregroundStyle(.red)
          .frame(maxWidth: .infinity).frame(height: 48).background(Capsule().fill(Color(.secondarySystemFill)))
      }
      .buttonStyle(.plain)
    } else {
      Button { staat.verbind(dienst, open: open) } label: {
        Text(L("Verbind", "Connect", "Verbinden")).font(.system(size: 16, weight: .semibold)).foregroundStyle(Color(.systemBackground))
          .frame(maxWidth: .infinity).frame(height: 48).background(Capsule().fill(Color.primary))
      }
      .buttonStyle(.plain)
      .accessibilityIdentifier("verbind.\(dienst.rawValue)")
    }
  }
}
#endif
