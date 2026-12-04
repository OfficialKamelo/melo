// Connectors op de Mac (5 nov 2026: "dit zijn connectors. laat gwn alle connectors zien net zoals ze op claude doen",
// met de Plug-ins van Codex als voorbeeld, en "we mogen echt wel meer dingen toevoegen aan connectors"). Eén overzicht van
// alles waar Melo bij kan: de apps van Apple op deze Mac (Koppelingen.swift, Plannen.swift, Voorstellen.swift), browsers en
// internet, en de diensten met een login (Connectors.swift). Per connector het echte app-icoon, één regel wat je ermee hebt,
// rechts + of Aan. Een klik opent de instellingen en een voorbeeldvraag die je in een nieuwe chat zet.
// Alleen wat Melo echt kan; nieuwe connectors komen in `MacConnector.alle`.
import SwiftUI
import EventKit
import Contacts
import Photos

enum MacConnector: String, CaseIterable, Identifiable {
  case agenda, herinneringen, contacten, fotos, kaarten, muziek, notities, opdrachten, weer, mail
  case safari, browsers, zoeken, whatsapp
  case outlook, outlookAgenda, googleAgenda, googleDrive, onedrive, todo, dropbox, github, ns
  var id: String { rawValue }

  enum Groep: CaseIterable { case mac, internet, diensten
    var naam: String {
      switch self {
      case .mac: L("Op deze Mac", "On this Mac", "Auf diesem Mac")
      case .internet: L("Browsers en internet", "Browsers and internet", "Browser und Internet")
      case .diensten: L("Diensten", "Services", "Dienste")
      }
    }
    var uitleg: String {
      switch self {
      case .mac: L("De apps van Apple. Melo leest ze hier; er gaat niets naar Kamelo.", "Apple’s apps. Melo reads them here; nothing goes to Kamelo.", "Die Apps von Apple. Melo liest sie hier; nichts geht an Kamelo.")
      case .internet: L("Alleen wat jij aanzet of goedkeurt gaat naar buiten.", "Only what you turn on or approve goes out.", "Nur was du einschaltest oder bestätigst, geht nach draußen.")
      case .diensten: L("Je logt in bij de dienst zelf. Melo haalt het daar op en leest het op deze Mac, zonder server van Kamelo ertussen. Alleen lezen.", "You sign in with the service itself. Melo fetches from there and reads it on this Mac, with no Kamelo server in between. Read only.", "Du meldest dich beim Dienst selbst an. Melo holt es dort ab und liest es auf diesem Mac, ohne Server von Kamelo dazwischen. Nur lesen.")
      }
    }
  }

  var groep: Groep {
    switch self {
    case .agenda, .herinneringen, .contacten, .fotos, .kaarten, .muziek, .notities, .opdrachten, .weer, .mail: .mac
    case .safari, .browsers, .zoeken, .whatsapp: .internet
    default: .diensten
    }
  }
  /// De dienst met login uit Connectors.swift.
  var dienst: ConnectorDienst? {
    switch self {
    case .outlook: .outlook
    case .outlookAgenda: .agenda
    case .googleAgenda: .googleAgenda
    case .googleDrive: .googleDrive
    case .onedrive: .onedrive
    case .todo: .todo
    case .dropbox: .dropbox
    case .github: .github
    case .ns: .ns
    default: nil
    }
  }
  /// Alleen wat deze bouw heeft (Mail en WhatsApp: kamelo.eu-versie) en wat op deze Mac kan (browsers die er staan).
  @MainActor func zichtbaar(_ b: Browsers) -> Bool {
    switch self {
#if !MELO_WHATSAPP
    case .mail, .whatsapp: return false
#endif
    case .browsers: return !b.gevonden.isEmpty
    // NS heeft een sleutel nodig die niet in een downloadbare app hoort (check-secrets, 5 nov); tot die via een andere weg
    // komt, staat NS niet op de Mac.
    // En alleen in Nederland (het land van Melo, MeloRegio, 17 nov), tenzij hij al aan staat.
    case .ns: return NS.klaar && (MeloRegio.code == "NL" || (dienst?.aan ?? false))
    // Google zonder client-ID in deze bouw (16 nov): geen rij die niet werkt, zoals de iPhone na App Review 2.1 (10 nov).
    // Al verbonden blijft zichtbaar, zodat je kunt loskoppelen.
    case .googleAgenda, .googleDrive: return Google.klaar || (dienst?.aan ?? false)
    default: return true
    }
  }
  @MainActor func naam(_ b: Browsers) -> String {
    if let d = dienst { return d.naam }
    switch self {
    case .agenda: return L("Agenda", "Calendar", "Kalender")
    case .herinneringen: return L("Herinneringen", "Reminders", "Erinnerungen")
    case .contacten: return L("Contacten", "Contacts", "Kontakte")
    case .fotos: return L("Foto’s", "Photos", "Fotos")
    case .kaarten: return L("Kaarten", "Maps", "Karten")
    case .muziek: return L("Muziek", "Music", "Musik")
    case .notities: return L("Notities", "Notes", "Notizen")
    case .opdrachten: return L("Opdrachten", "Shortcuts", "Kurzbefehle")
    case .weer: return L("Weer", "Weather", "Wetter")
    case .mail: return "Mail"
    case .safari: return "Safari"
    case .browsers:
      let n = b.gevonden.map(\.naam)
      return n.count == 1 ? n[0] : n.dropLast().joined(separator: ", ") + L(" en ", " and ", " und ") + (n.last ?? "")
    case .zoeken: return L("Zoeken op het web", "Web search", "Websuche")
    case .whatsapp: return "WhatsApp"
    default: return ""
    }
  }
  /// Wat je ermee hebt, niet wat het is (zoals ConnectorDienst.belofte).
  var belofte: String {
    if let d = dienst { return d.belofte }
    switch self {
    case .agenda: return L("Afspraken zien en inplannen", "See and plan events", "Termine sehen und planen")
    case .herinneringen: return L("Een herinnering op het juiste moment", "A reminder at the right time", "Eine Erinnerung zur richtigen Zeit")
    case .contacten: return L("Verjaardagen, nummers en adressen", "Birthdays, numbers and addresses", "Geburtstage, Nummern und Adressen")
    case .fotos: return L("Vind een foto met één zin", "Find a photo with one sentence", "Finde ein Foto mit einem Satz")
    case .kaarten: return L("Hoe lang je onderweg bent", "How long the trip takes", "Wie lange du unterwegs bist")
    case .muziek: return L("Zet muziek op", "Put on some music", "Musik abspielen")
    case .notities: return L("Zet iets in je notities", "Put something in your notes", "Etwas in deine Notizen schreiben")
    case .opdrachten: return L("Start je eigen opdrachten", "Run your own shortcuts", "Starte deine Kurzbefehle")
    case .weer: return L("Jas of geen jas", "Coat or no coat", "Jacke oder keine Jacke")
    case .mail: return L("Antwoorden klaarzetten en je inbox netjes", "Draft replies and keep your inbox tidy", "Antworten vorbereiten und Posteingang aufräumen")
    case .safari, .browsers: return L("Vraag Melo over de pagina die je leest", "Ask Melo about the page you’re reading", "Frag Melo zur Seite, die du liest")
    case .zoeken: return L("Actuele antwoorden, elke zoekterm eerst langs jou", "Up-to-date answers, every query past you first", "Aktuelle Antworten, jede Suche erst an dich")
    case .whatsapp: return L("Melo in WhatsApp, ook als je weg bent", "Melo in WhatsApp, even when you’re out", "Melo in WhatsApp, auch unterwegs")
    default: return ""
    }
  }
  /// Een vraag om mee te beginnen (uit de toetsen en docs/melo-ios/CONNECTORS.md).
  var voorbeeld: String? {
    switch self {
    case .agenda: L("Wat staat er morgen in mijn agenda?", "What’s on my calendar tomorrow?", "Was steht morgen in meinem Kalender?")
    case .herinneringen: L("Herinner me morgen om 9 uur aan de tandarts", "Remind me tomorrow at 9 about the dentist", "Erinnere mich morgen um 9 an den Zahnarzt")
    case .contacten: L("Wanneer is mama jarig?", "When is mum’s birthday?", "Wann hat Mama Geburtstag?")
    case .fotos: L("Zoek foto’s van het strand", "Find photos of the beach", "Such Fotos vom Strand")
    case .kaarten: L("Hoe lang fiets ik naar het station?", "How long does it take to cycle to the station?", "Wie lange radle ich zum Bahnhof?")
    case .muziek: L("Zet wat rustige muziek op", "Put on some calm music", "Spiel ruhige Musik")
    case .notities: L("Notitie: boodschappen voor zaterdag", "Note: groceries for Saturday", "Notiz: Einkauf für Samstag")
    case .opdrachten: L("Start mijn opdracht Naar huis", "Run my shortcut Going home", "Starte meinen Kurzbefehl Nach Hause")
    case .weer: L("Moet ik morgen een jas aan?", "Do I need a coat tomorrow?", "Brauche ich morgen eine Jacke?")
    case .outlook: L("Wat staat er in mijn inbox?", "What’s in my inbox?", "Was ist in meinem Posteingang?")
    case .outlookAgenda: L("Wat staat er morgen op mijn werk?", "What’s on at work tomorrow?", "Was steht morgen bei der Arbeit an?")
    case .googleAgenda: L("Wanneer heb ik deze week een uur vrij in mijn Google Agenda?", "When am I free for an hour this week in my Google Calendar?", "Wann habe ich diese Woche eine Stunde frei in meinem Google Kalender?")
    case .googleDrive: L("Zoek de offerte in mijn Google Drive", "Find the quote in my Google Drive", "Such das Angebot in meinem Google Drive")
    case .onedrive: L("Vind het contract van vorige week", "Find last week’s contract", "Finde den Vertrag von letzter Woche")
    case .todo: L("Wat moet ik nog doen?", "What do I still need to do?", "Was muss ich noch tun?")
    case .googleAgenda: L("Wat staat er morgen in mijn Google Agenda?", "What’s in my Google Calendar tomorrow?", "Was steht morgen in meinem Google Kalender?")
    case .googleDrive: L("Zoek de offerte in mijn Google Drive", "Find the quote in my Google Drive", "Such das Angebot in meinem Google Drive")
    case .dropbox: L("Waar is de factuur van maart?", "Where is the March invoice?", "Wo ist die Rechnung vom März?")
    case .github: L("Welke pull requests wachten op mij?", "Which pull requests are waiting for me?", "Welche Pull Requests warten auf mich?")
    case .ns: L("Hoe laat gaat de trein van Utrecht naar Amsterdam?", "When does the train from Utrecht to Amsterdam leave?", "Wann fährt der Zug von Utrecht nach Amsterdam?")
    default: nil
    }
  }
  /// Het app-icoon van de Mac als die app er staat, anders een teken.
  var bundels: [String] {
    switch self {
    case .agenda: ["com.apple.iCal"]
    case .herinneringen: ["com.apple.reminders"]
    case .contacten: ["com.apple.AddressBook"]
    case .fotos: ["com.apple.Photos"]
    case .kaarten: ["com.apple.Maps"]
    case .muziek: ["com.apple.Music"]
    case .notities: ["com.apple.Notes"]
    case .opdrachten: ["com.apple.shortcuts"]
    case .weer: ["com.apple.weather"]
    case .mail: ["com.apple.mail"]
    case .safari: ["com.apple.Safari"]
    case .browsers: ["com.google.Chrome", "com.microsoft.edgemac", "org.mozilla.firefox"]
    case .whatsapp: ["net.whatsapp.WhatsApp"]
    case .outlook, .outlookAgenda: ["com.microsoft.Outlook"]
    case .onedrive: ["com.microsoft.OneDrive"]
    case .todo: ["com.microsoft.to-do-mac"]
    case .dropbox: ["com.getdropbox.dropbox"]
    case .github: ["com.github.GitHubClient"]
    case .ns: []
    case .zoeken: []
    case .googleAgenda, .googleDrive: []   // geen app op de Mac; de tegel tekent het symbool (ConnectorTegel)
    }
  }
  /// De apps waarvan de tegel het echte icoon van deze Mac toont (13 nov: "doe A en C"). In de bouw voor kamelo.eu
  /// (MELO_DIRECT, gaat niet langs App Review) alle apps, ook die van Apple. In de App Store-bouw geen iconen van Apple
  /// (App Review 5.2.5, 10 nov) en van anderen alleen waar hun merkregels het toestaan; de rest krijgt het teken hieronder.
  var iconBundels: [String] {
#if MELO_DIRECT
    bundels
#else
    bundels.filter { MacConnector.merkMagIcoon.contains($0) }
#endif
  }
  /// Apps van anderen waarvan de merkregels een ongewijzigd logo toestaan om te laten zien dat Melo ermee werkt.
  /// 13 nov: WhatsApp (meta.com/brand/resources/whatsapp, officiële bestanden, ongewijzigd). Niet: Microsoft (Edge, Outlook, OneDrive,
  /// To Do: licentie nodig), Google Chrome (alleen na goedkeuring), Firefox (Mozilla: alleen in tekst), GitHub Desktop (dienst-tegel).
  static let merkMagIcoon: Set<String> = ["net.whatsapp.WhatsApp"]
  var teken: String {
    switch self {
    case .zoeken: "globe"
    case .whatsapp: "message"
    // 17 nov: zonder app-icoon (App Store-bouw, App Review 5.2.5) stond hier "app", een leeg blokje. Nu een teken per app.
    case .agenda: "calendar"
    case .herinneringen: "checklist"
    case .contacten: "person.crop.circle"
    case .fotos: "photo.on.rectangle"
    case .kaarten: "map"
    case .muziek: "music.note"
    case .notities: "note.text"
    case .opdrachten: "square.2.layers.3d"
    case .weer: "cloud.sun"
    case .mail: "envelope"
    case .safari: "safari"
    case .browsers: "globe.europe.africa"
    default: dienst?.icoon ?? "app"
    }
  }
}

/// Wat aan staat, opnieuw bekeken als de pagina verschijnt of de app weer voor komt.
@MainActor final class ConnectorStand: ObservableObject {
  @Published var aan: Set<MacConnector> = []
  @Published var bezig: MacConnector?
  @Published var melding: (MacConnector, String)?
  @Published var githubCode: GitHub.Code?

  func kijk(_ b: Browsers) {
    var a: Set<MacConnector> = [.kaarten, .muziek, .notities, .opdrachten, .weer]   // werken meteen; toestemming pas bij de eerste vraag
    if EKEventStore.authorizationStatus(for: .event) == .fullAccess { a.insert(.agenda) }
    if EKEventStore.authorizationStatus(for: .reminder) == .fullAccess { a.insert(.herinneringen) }
    if CNContactStore.authorizationStatus(for: .contacts) == .authorized { a.insert(.contacten) }
    if [.authorized, .limited].contains(PHPhotoLibrary.authorizationStatus(for: .readWrite)) { a.insert(.fotos) }
    let d = UserDefaults.standard
    if d.bool(forKey: "waVoorstelMail") || d.bool(forKey: "waVoorstelMailAntwoord") || d.bool(forKey: "waVoorstelMailOpruimen") { a.insert(.mail) }
    if b.safariAan == true { a.insert(.safari) }
    if b.aan { a.insert(.browsers) }
    if d.bool(forKey: Zoeken.instelling) { a.insert(.zoeken) }
#if MELO_WHATSAPP
    if WhatsAppMac.gedeeld.gekoppeld { a.insert(.whatsapp) }
#endif
    for c in MacConnector.allCases { if let s = c.dienst, s.aan { a.insert(c) } }
    aan = a
  }

  /// De + van een connector. Wat een keuze nodig heeft (Mail, zoeken, WhatsApp) opent de instellingen (`open`).
  func verbind(_ c: MacConnector, _ b: Browsers, open: @escaping (MacConnector) -> Void, url: @escaping (URL) -> Void) {
    melding = nil
    switch c {
    case .agenda: Task { _ = try? await EKEventStore().requestFullAccessToEvents(); kijk(b) }
    case .herinneringen: Task { _ = try? await EKEventStore().requestFullAccessToReminders(); kijk(b) }
    case .contacten: Task { _ = try? await CNContactStore().requestAccess(for: .contacts); kijk(b) }
    case .fotos: Task { _ = await PHPhotoLibrary.requestAuthorization(for: .readWrite); kijk(b) }
    case .safari: b.openSafari()
    case .browsers: b.zet(true); kijk(b)
    case .mail, .zoeken, .whatsapp, .kaarten, .muziek, .notities, .opdrachten, .weer: open(c)
    default: if let d = c.dienst { verbind(d, c, b, url: url) }
    }
  }

  /// Inloggen bij een dienst (zoals ConnectorsLijst in Connections.swift).
  private func verbind(_ d: ConnectorDienst, _ c: MacConnector, _ b: Browsers, url: @escaping (URL) -> Void) {
    guard d.klaar else {
      melding = (c, d.google ? L("\(d.naam) komt eraan. Google moet Melo eerst goedkeuren.", "\(d.naam) is coming. Google has to approve Melo first.", "\(d.naam) kommt bald. Google muss Melo erst freigeben.")
                             : L("\(d.naam) verbinden komt in een volgende versie.", "Connecting \(d.naam) is coming in a later version.", "\(d.naam) verbinden kommt in einer späteren Version."))
      return
    }
    bezig = c
    Task { @MainActor in
      defer { bezig = nil; githubCode = nil; kijk(b) }
      do {
        switch d {
        case .dropbox: try await Dropbox.verbind()
        // NS kent geen login (zoals de iPhone); viel eerst in default en opende de inlogpagina van Microsoft (17 nov).
        case .ns: UserDefaults.standard.set(true, forKey: "connector.ns")
        case .googleAgenda, .googleDrive: try await Google.verbind(d)
        case .github:
          let code = try await GitHub.vraagCode()
          githubCode = code
          NSPasteboard.general.clearContents(); NSPasteboard.general.setString(code.gebruiker, forType: .string)
          url(code.url)
          try await GitHub.wacht(op: code)
        default:
          if (Sleutelhanger.lees(.microsoft)?.account ?? "").isEmpty { try await Microsoft.verbind() }   // ook zonder bewaard adres opnieuw inloggen (14 nov)
          UserDefaults.standard.set(true, forKey: "connector.\(d.rawValue)")
        }
      }
      catch ConnectorFout.afgebroken {}
      catch ConnectorFout.dienst(let code) where code == "geen-recht" { melding = (c, Google.geenRecht(d)) }
      catch { melding = (c, L("Verbinden lukte niet. Probeer het nog eens.", "Couldn't connect. Please try again.", "Verbinden hat nicht geklappt. Versuch es noch einmal.")) }
    }
  }

  func ontkoppel(_ d: ConnectorDienst, _ b: Browsers) {
    switch d {
    case .dropbox: Sleutelhanger.wis(.dropbox)
    case .github: Sleutelhanger.wis(.github)
    case .googleAgenda, .googleDrive: Google.ontkoppel(d)
    default:
      UserDefaults.standard.set(false, forKey: "connector.\(d.rawValue)")
      if !ConnectorDienst.allCases.contains(where: { $0.microsoft && $0.aan }) { Sleutelhanger.wis(.microsoft) }
    }
    kijk(b)
  }

  /// Ander Microsoft-account (14 nov, de maker wilde naar zijn hotmail): de oude login weg en altijd de inlogpagina van Microsoft
  /// (prompt=select_account). De Microsoft-diensten die aanstonden gebruiken daarna het nieuwe account. Google net zo (15 nov).
  func anderAccount(_ d: ConnectorDienst, _ c: MacConnector, _ b: Browsers) {
    melding = nil
    bezig = c
    if d.google { anderGoogle(d, c, b); return }
    Task { @MainActor in
      defer { bezig = nil; kijk(b) }
      // Afbreken (of mislukken) laat de oude login staan (review 15 nov, zelfde als de iPhone).
      let oud = Sleutelhanger.lees(.microsoft)
      func terug() { if let oud, Sleutelhanger.lees(.microsoft) == nil { Sleutelhanger.bewaar(oud, .microsoft) } }
      Microsoft.wisLogin()
      do {
        try await Microsoft.verbind()
        UserDefaults.standard.set(true, forKey: "connector.\(d.rawValue)")
      }
      catch ConnectorFout.afgebroken { terug() }
      catch { terug(); melding = (c, L("Inloggen lukte niet. Probeer het nog eens.", "Couldn't sign in. Please try again.", "Anmelden hat nicht geklappt. Versuch es noch einmal.")) }
    }
  }

  /// Ander Google-account: met alle Google-diensten die aanstonden opnieuw inloggen, zonder hint. Afbreken laat de oude
  /// login staan; lukt het met een ander account, dan trekt Melo de oude login in bij Google.
  private func anderGoogle(_ d: ConnectorDienst, _ c: MacConnector, _ b: Browsers) {
    Task { @MainActor in
      defer { bezig = nil; kijk(b) }
      let oud = Sleutelhanger.lees(.google)
      do {
        try await Google.verbind(d, nieuwAccount: true)
        if let oud, oud.account.caseInsensitiveCompare(Google.adres) != .orderedSame { Google.trekIn(oud) }
      }
      catch ConnectorFout.afgebroken {}
      catch { melding = (c, L("Inloggen lukte niet. Probeer het nog eens.", "Couldn't sign in. Please try again.", "Anmelden hat nicht geklappt. Versuch es noch einmal.")) }
    }
  }

  /// Opnieuw koppelen na een verlopen login (15 nov). Microsoft en Google loggen altijd opnieuw in; de oude sleutel blijft tot
  /// de nieuwe er is, dus afbreken verandert niets.
  func opnieuw(_ d: ConnectorDienst, _ c: MacConnector, _ b: Browsers, url: @escaping (URL) -> Void) {
    guard d.microsoft || d.google else { verbind(d, c, b, url: url); return }
    melding = nil
    bezig = c
    Task { @MainActor in
      defer { bezig = nil; kijk(b) }
      do { if d.google { try await Google.verbind(d, opnieuw: true) } else { try await Microsoft.verbind() } }
      catch ConnectorFout.afgebroken {}
      catch { melding = (c, L("Inloggen lukte niet. Probeer het nog eens.", "Couldn't sign in. Please try again.", "Anmelden hat nicht geklappt. Versuch es noch einmal.")) }
    }
  }

  /// De andere diensten met dezelfde login (Microsoft of Google) die nu aanstaan.
  static func andereZelfdeLogin(_ d: ConnectorDienst) -> [ConnectorDienst] {
    guard d.microsoft || d.google else { return [] }
    return ConnectorDienst.allCases.filter { $0.plek == d.plek && $0 != d && $0.aan }
  }

  /// Alle diensten met deze login uit en de login weg (Google: ook ingetrokken bij Google).
  func ontkoppelAlles(_ d: ConnectorDienst, _ b: Browsers) {
    if d.google { Google.ontkoppelAlles(); kijk(b); return }
    for x in ConnectorDienst.allCases where x.microsoft { UserDefaults.standard.set(false, forKey: "connector.\(x.rawValue)") }
    Microsoft.wisLogin(); UserDefaults.standard.set(false, forKey: Microsoft.schrijfSleutel)
    kijk(b)
  }

  static func account(_ d: ConnectorDienst) -> String {
    let a = d.plek.flatMap { Sleutelhanger.lees($0)?.account } ?? ""
    return a.isEmpty ? L("Verbonden", "Connected", "Verbunden") : a
  }
}

/// De pagina Connectors: kop met zoeken, per groep een raster van twee kolommen (drie op een heel breed venster, één op een smal). `kop`: false in Instellingen (daar staat de kop al).
struct ConnectorsOverzicht: View {
  var kop = true
  @EnvironmentObject var melo: Melo
  @EnvironmentObject var browsers: Browsers
  @StateObject private var stand = ConnectorStand()
  @State private var zoek = ""
  @State private var detail: MacConnector?
  /// De groepen onder Meer staan open (17 nov, regio).
  @State private var meerOpen = false
  /// Groeien (15 nov, Groei.swift): de instellingen van een connector groeien uit zijn tegel.
  @Namespace private var groei
  @Environment(\.openURL) private var openURL
  /// Kolommen van minstens 380 pt: twee op een gewoon venster, drie op een heel breed, één op een smal. Zo past de uitleg in de rij.
  static let kolommen = [GridItem(.adaptive(minimum: 380), spacing: 32, alignment: .leading)]
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        if kop {
          HStack(alignment: .center, spacing: Ruimte.groep) {
            Text(L("Koppelingen", "Connections", "Verbindungen")).font(.system(size: 22, weight: .semibold)).tracking(-0.3)
            Spacer(minLength: Ruimte.groep)
            zoekVeld.frame(maxWidth: 260)
          }
          Text(L("Koppel je apps en diensten, zodat Melo ermee kan werken.", "Connect your apps and services so Melo can work with them.", "Verbinde deine Apps und Dienste, damit Melo damit arbeiten kann."))
            .font(.system(size: 13)).foregroundStyle(.secondary).padding(.top, Ruimte.tegen)
        } else {
          zoekVeld.frame(maxWidth: 260).padding(.top, Ruimte.groep)
        }
        if let c = stand.githubCode {
          HStack(spacing: Ruimte.bij) {
            Text(c.gebruiker).font(.system(size: 17, weight: .semibold, design: .monospaced)).textSelection(.enabled)
            Text(L("Typ deze code op GitHub (hij staat al op je klembord)", "Enter this code on GitHub (it’s on your clipboard)", "Gib diesen Code bei GitHub ein (er ist in deiner Zwischenablage)")).font(.system(size: 13)).foregroundStyle(.secondary)
            Spacer(minLength: 0)
            Button(L("Open GitHub", "Open GitHub", "GitHub öffnen")) { openURL(c.url) }.buttonStyle(RandKnop())
          }
          .padding(Ruimte.groep).background(Color.meloBlauw.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous)).padding(.top, Ruimte.groep)
        }
        // 17 nov (regio, ConnectorRegio.swift): zonder zoekterm eerst de zes van jouw land, dan de groepen met de rest onder
        // Meer (dicht). Met een zoekterm alles zoals eerst, zodat zoeken alles vindt. Niets verdwijnt.
        let zoekt = !zoek.trimmingCharacters(in: .whitespaces).isEmpty
        let verdeling = ConnectorRegio.nu.verdeel(MacConnector.allCases.filter { $0.zichtbaar(browsers) }, sleutel: \.rawValue)
        if !zoekt, !verdeling.boven.isEmpty {
          LazyVGrid(columns: ConnectorsOverzicht.kolommen, alignment: .leading, spacing: Ruimte.tegen) {
            ForEach(verdeling.boven) { c in tegel(c) }
          }
          .padding(.top, Ruimte.sectie)
          if !verdeling.meer.isEmpty {
            Button { withAnimation(Beweging.snel) { meerOpen.toggle() } } label: {
              HStack(spacing: Ruimte.bij) {
                Text(ConnectorRegio.meerNaam).font(.system(size: 15, weight: .semibold))
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).rotationEffect(.degrees(meerOpen ? 90 : 0))
              }
              .contentShape(Rectangle())
            }
            .buttonStyle(.plain).padding(.top, Ruimte.sectie)
            .accessibilityIdentifier("connectors.meer")
          }
        }
        ForEach(MacConnector.Groep.allCases, id: \.self) { g in
          let lijst = MacConnector.allCases.filter { $0.groep == g && $0.zichtbaar(browsers) && past($0) && (zoekt || meerOpen && verdeling.meer.contains($0)) }
          if !lijst.isEmpty {
            Text(g.naam).font(.system(size: 15, weight: .semibold)).padding(.top, Ruimte.sectie)
            Text(g.uitleg).font(.system(size: 12)).foregroundStyle(.secondary).padding(.top, Ruimte.tegen).fixedSize(horizontal: false, vertical: true)
            Divider().padding(.top, Ruimte.bij)
            LazyVGrid(columns: ConnectorsOverzicht.kolommen, alignment: .leading, spacing: Ruimte.tegen) {
              ForEach(lijst) { c in tegel(c) }
            }
            .padding(.top, Ruimte.bij)
          }
        }
#if MELO_DIRECT
        MCPSectie(zoek: zoek.trimmingCharacters(in: .whitespaces))   // je eigen MCP-servers (MCP.swift, proef 5 nov)
#endif
        if MacConnector.allCases.allSatisfy({ !($0.zichtbaar(browsers) && past($0)) }) {
          Text(L("Niets gevonden.", "Nothing found.", "Nichts gefunden.")).font(.system(size: 13)).foregroundStyle(.secondary).padding(.top, 32)
        }
      }
      .padding(.horizontal, kop ? 48 : 0).padding(.top, kop ? 30 : 0).padding(.bottom, Ruimte.los)
      .frame(maxWidth: kop ? 1000 : .infinity, alignment: .leading)
      .frame(maxWidth: .infinity, alignment: kop ? .center : .leading)
    }
    .scrollIndicators(.never)
    .onAppear { browsers.kijkSafari(); stand.kijk(browsers) }
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in browsers.kijkSafari(); stand.kijk(browsers) }
    .onChange(of: browsers.safariAan) { stand.kijk(browsers) }
    .groeiBlad(item: $detail, in: groei, dicht: { stand.kijk(browsers) }) { c in
      ConnectorDetail(c: c, stand: stand) { Groei.doe { detail = nil }; stand.kijk(browsers) }
    }
  }

  var zoekVeld: some View {
    HStack(spacing: Ruimte.bij) {
      Image(systemName: "magnifyingglass").font(.system(size: 12)).foregroundStyle(.secondary)
      TextField(L("Connectors zoeken", "Search connectors", "Connectors suchen"), text: $zoek).textFieldStyle(.plain).font(.system(size: 13))
    }
    .padding(.horizontal, 12).padding(.vertical, 7)
    .overlay(Capsule().strokeBorder(Color.primary.opacity(0.14)))
  }

  func past(_ c: MacConnector) -> Bool {
    let z = zoek.trimmingCharacters(in: .whitespaces)
    return z.isEmpty || c.naam(browsers).localizedCaseInsensitiveContains(z) || c.belofte.localizedCaseInsensitiveContains(z)
  }

  func tegel(_ c: MacConnector) -> some View {
    MacConnectorTegel(c: c, naam: c.naam(browsers), aan: stand.aan.contains(c), bezig: stand.bezig == c,
                   melding: stand.melding.flatMap { $0.0 == c ? $0.1 : nil },
                   open: { Groei.doe { detail = c } },
                   verbind: { stand.verbind(c, browsers, open: { d in Groei.doe { detail = d } }, url: { openURL($0) }) })
      .groeiBron(c.id, open: detail?.id == c.id, in: groei)
  }
}

/// Eén connector: icoon, naam, één regel, rechts + of Aan. De hele tegel opent de instellingen.
struct MacConnectorTegel: View {
  let c: MacConnector, naam: String, aan: Bool, bezig: Bool, melding: String?
  let open: () -> Void, verbind: () -> Void
  @State private var boven = false
  var body: some View {
    HStack(spacing: Ruimte.groep) {
      ConnectorIcoon(c: c, grootte: 34)
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        Text(naam).font(.system(size: 13.5, weight: .medium)).lineLimit(1)
        Text(melding ?? c.belofte).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
      }
      Spacer(minLength: Ruimte.bij)
      if bezig { ProgressView().controlSize(.small) }
      else if ConnectorDetail.schakelbaar.contains(c) && !KoppelSchakel.aan(c.rawValue) { Text(L("Uit", "Off", "Aus")).font(.system(size: 12)).foregroundStyle(.secondary) }
      else if aan, c.dienst?.verlopen == true { Text(L("Opnieuw koppelen", "Reconnect", "Neu verbinden")).font(.system(size: 12, weight: .medium)).foregroundStyle(.orange) }
      else if aan { Text(L("Aan", "On", "An")).font(.system(size: 12)).foregroundStyle(.secondary) }
      else {
        Button(action: verbind) {
          Image(systemName: "plus").font(.system(size: 14, weight: .medium)).frame(width: 28, height: 28).contentShape(Rectangle())
        }
        .buttonStyle(.plain).foregroundStyle(.secondary)
        .help(L("Verbind \(naam)", "Connect \(naam)", "\(naam) verbinden"))
      }
    }
    .padding(.horizontal, Ruimte.bij).padding(.vertical, Ruimte.bij)
    .background(boven ? Color.primary.opacity(0.04) : .clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    .contentShape(Rectangle()).onHover { boven = $0 }
    .onTapGesture(perform: open)
    .padding(.horizontal, -10)
  }
}

/// Het app-icoon van de Mac, of als die app er niet staat een blauw blokje met een teken (WhatsApp: het officiële glyph op wit).
struct ConnectorIcoon: View {
  let c: MacConnector
  var grootte: CGFloat = 34
  var body: some View {
    // Diensten: het echte logo, zoals op de iPhone (ConnectorTegel in Connections.swift, Brandfetch, 4 nov).
    if let d = c.dienst { ConnectorTegel(dienst: d, maat: grootte) }
    else if let pad = c.iconBundels.lazy.compactMap({ NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }).first {
      Image(nsImage: NSWorkspace.shared.icon(forFile: pad.path)).resizable().frame(width: grootte, height: grootte)
    } else if c == .whatsapp {
      // 15 nov: WhatsApp staat niet op deze Mac. Dan het officiële groene glyph van Meta (WhatsApp Brand Resource Center,
      // Digital_Glyph_Green_RGB_2026, ongewijzigd; de maker accepteerde de merkregels) klein op een witte tegel, zoals ConnectorTegel.
      let vorm = RoundedRectangle(cornerRadius: grootte * 0.24, style: .continuous)
      Image("LogoWhatsApp").resizable().interpolation(.high).scaledToFit()
        .padding(grootte * 0.2)
        .frame(width: grootte, height: grootte)
        .background(vorm.fill(.white))
        .clipShape(vorm)
        .overlay(vorm.strokeBorder(.black.opacity(0.08), lineWidth: 0.5))
        .accessibilityHidden(true)
    } else {
      Image(systemName: c.teken).font(.system(size: grootte * 0.42, weight: .medium)).foregroundStyle(Color(hex: 0x1A8CFF))
        .frame(width: grootte * 0.84, height: grootte * 0.84)
        .background(Color(hex: 0x1A8CFF).opacity(0.12), in: RoundedRectangle(cornerRadius: grootte * 0.22, style: .continuous))
        .frame(width: grootte, height: grootte)
    }
  }
}

/// De instellingen van één connector, met een voorbeeldvraag om in een nieuwe chat te zetten.
struct ConnectorDetail: View {
  let c: MacConnector
  @ObservedObject var stand: ConnectorStand
  let sluit: () -> Void
  @EnvironmentObject var melo: Melo
  @EnvironmentObject var browsers: Browsers
  @AppStorage("instOnderdeel") var instOnderdeel: InstOnderdeel = .algemeen
  @Environment(\.openURL) private var openURL
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: Ruimte.groep) {
        ConnectorIcoon(c: c, grootte: 44)
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          Text(c.naam(browsers)).font(.system(size: 17, weight: .semibold))
          Text(c.belofte).font(.system(size: 13)).foregroundStyle(.secondary)
        }
        Spacer()
        Button(L("Klaar", "Done", "Fertig"), action: sluit).buttonStyle(RandKnop()).keyboardShortcut(.defaultAction)
      }
      InstVorm { inhoud }.frame(minHeight: 140)
    }
    .padding(32).frame(width: 560).frame(minHeight: 260, alignment: .top)
  }

  /// De apps van Apple die je aan of uit zet (5 nov: "met die connectors moet je gwn aan en uit kunnen zetten").
  static let schakelbaar: Set<MacConnector> = [.agenda, .herinneringen, .contacten, .fotos, .kaarten, .muziek, .notities, .opdrachten, .weer, .mail]
  @State private var schakel = true
  @State private var vraagOntkoppel = false

  @ViewBuilder var inhoud: some View {
    if Self.schakelbaar.contains(c) {
      Section {
        Toggle(isOn: Binding(get: { schakel }, set: { schakel = $0; KoppelSchakel.zet(c.rawValue, $0); stand.kijk(browsers) })) {
          Text(L("Melo gebruikt \(c.naam(browsers))", "Melo uses \(c.naam(browsers))", "Melo nutzt \(c.naam(browsers))"))
          Text(L("Uit: Melo laat \(c.naam(browsers)) met rust, ook als je erom vraagt.", "Off: Melo leaves \(c.naam(browsers)) alone, even when you ask.", "Aus: Melo lässt \(c.naam(browsers)) in Ruhe, auch wenn du fragst.")).font(.system(size: 12)).foregroundStyle(.secondary)
        }
        .toggleStyle(RijSchakel())
        .onAppear { schakel = KoppelSchakel.aan(c.rawValue) }
      }
      if c == .notities && schakel { NotitiesMacSectie() }
    }
    switch c {
    case .agenda:
      Section { AgendaKeuze() }
      // Google Agenda via Agenda van Apple (16 nov, hele markt): staat hij erin, dan leest Melo hem al.
      Text(L("Je Google-agenda doet ook mee als die in Agenda staat: Agenda › Instellingen › Accounts.",
             "Your Google calendar works too if it's in Calendar: Calendar › Settings › Accounts.",
             "Dein Google Kalender ist auch dabei, wenn er in Kalender steht: Kalender › Einstellungen › Accounts."))
        .font(.system(size: 12)).foregroundStyle(.secondary)
#if MELO_WHATSAPP
    case .mail: Section { InstMail() }
    case .whatsapp:
      Section {
        InstRij(titel: "WhatsApp", uitleg: L("Koppelen en je abonnement staan in Instellingen › WhatsApp.", "Linking and your plan are in Settings › WhatsApp.", "Verknüpfen und dein Abo findest du in Einstellungen › WhatsApp.")) {
          Button(L("Open", "Open", "Öffnen")) { instOnderdeel = .whatsapp; melo.keuze = .instellingen; sluit() }
        }
      }
#endif
    case .zoeken: Section { ZoekSchakelaar() }
    case .safari:
      Section {
        InstRij(titel: "Safari", uitleg: browsers.safariAan == true ? L("Melo zit in Safari.", "Melo is in Safari.") : L("Zet Melo aan in Safari → Instellingen → Extensies.", "Turn on Melo in Safari → Settings → Extensions.")) {
          if browsers.safariAan != true { Button(L("Open Safari", "Open Safari")) { browsers.openSafari() } }
          else { InstStand(tekst: L("Aan", "On")) }
        }
      }
    case .browsers:
      Section {
        Toggle(isOn: Binding(get: { browsers.aan }, set: { browsers.zet($0); stand.kijk(browsers) })) {
          Text(c.naam(browsers))
          Text(L("Met de Melo-extensie. Vraag Melo opent deze app.", "With the Melo extension. Ask Melo opens this app.")).font(.system(size: 12)).foregroundStyle(.secondary)
        }
        .toggleStyle(RijSchakel())
      }
    default:
      if let d = c.dienst {
        Section {
          InstRij(titel: d.aan ? (d.verlopen ? L("Login verlopen", "Sign-in expired", "Anmeldung abgelaufen") : ConnectorStand.account(d)) : L("Niet verbonden", "Not connected", "Nicht verbunden"),
                  uitleg: c.rechtDienst == nil ? L("Alleen lezen: Melo verstuurt, wijzigt of verwijdert niets.", "Read only: Melo sends, changes or deletes nothing.", "Nur lesen: Melo sendet, ändert oder löscht nichts.")
                                     : L("Wat Melo hier mag, staat onder Rechten.", "What Melo may do here is under Permissions.", "Was Melo hier darf, steht unter Rechte.")) {
            if d.aan, d.verlopen {
              Button(L("Opnieuw koppelen", "Reconnect", "Neu verbinden")) { stand.opnieuw(d, c, browsers, url: { openURL($0) }) }
                .buttonStyle(.borderedProminent).disabled(stand.bezig == c)
            }
            if d.aan, d.microsoft || d.google {
              Button(L("Ander account", "Different account", "Anderes Konto")) { stand.anderAccount(d, c, browsers) }.disabled(stand.bezig == c)
            }
            if d.aan {
              Button(L("Ontkoppel", "Disconnect", "Trennen"), role: .destructive) {
                if ConnectorStand.andereZelfdeLogin(d).isEmpty { stand.ontkoppel(d, browsers) } else { vraagOntkoppel = true }
              }
            } else if !d.klaar {
              InstStand(tekst: L("Komt eraan", "Coming soon", "Kommt bald"))
            } else {
              // 17 nov (bouw 88: "kan niet eens verbinden"): het blad zei "Niet verbonden" zonder knop; alleen de +
              // op de tegel verbond. Nu ook hier, met dezelfde route als de +.
              if stand.bezig == c { ProgressView().controlSize(.small) }
              else {
                Button(L("Verbind", "Connect", "Verbinden")) { stand.verbind(c, browsers, open: { _ in }, url: { openURL($0) }) }
                  .buttonStyle(.borderedProminent)
              }
            }
          }
          .confirmationDialog(L("\(d.naam) ontkoppelen?", "Disconnect \(d.naam)?", "\(d.naam) trennen?"), isPresented: $vraagOntkoppel, titleVisibility: .visible) {
            // Eén login voor alle diensten van Microsoft of Google (14 en 15 nov): kiezen of de login ook weg moet.
            Button(L("Alles ontkoppelen", "Disconnect all", "Alles trennen"), role: .destructive) { stand.ontkoppelAlles(d, browsers) }
            Button(L("Alleen \(d.naam)", "Only \(d.naam)", "Nur \(d.naam)")) { stand.ontkoppel(d, browsers) }
            Button(L("Annuleer", "Cancel", "Abbrechen"), role: .cancel) {}
          } message: {
            let namen = ([d] + ConnectorStand.andereZelfdeLogin(d)).map(\.naam)
            let rij = namen.dropLast().joined(separator: ", ")
            Text(L("\(rij) en \(namen.last!) gebruiken hetzelfde \(d.maker)-account.", "\(rij) and \(namen.last!) use the same \(d.maker) account.", "\(rij) und \(namen.last!) nutzen dasselbe \(d.maker)-Konto."))
          }
          if let m = stand.melding, m.0 == c { Text(m.1).font(.system(size: 12)).foregroundStyle(.secondary) }
          // Tip tweestapsverificatie (28 nov, TweeStapTip.swift): één keer per account, net na koppelen.
          if d.aan, !d.verlopen { TweeStapTipRij(dienst: d.rawValue) }
        }
      } else {
        if [.herinneringen, .contacten, .fotos].contains(c), !stand.aan.contains(c), schakel {
          Section {
            InstRij(titel: L("Toegang", "Access", "Zugriff"), uitleg: L("macOS vraagt één keer of Melo erbij mag.", "macOS asks once whether Melo may use it.", "macOS fragt einmal, ob Melo darauf zugreifen darf.")) {
              Button(L("Geef toegang", "Allow", "Erlauben")) { stand.verbind(c, browsers, open: { _ in }, url: { _ in }) }
            }
          }
        }
      }
    }
    // Rechten per koppeling (28 nov, RechtenSectie.swift): lezen, maken, versturen na ja; de poort dwingt ze af.
    RechtenSectie(c: c, lezen: Self.schakelbaar.contains(c) ? schakel : (c.dienst?.aan ?? stand.aan.contains(c)))
    if let v = c.voorbeeld {
      Section {
        // Eén klik: een nieuwe chat en de vraag gaat meteen (5 nov: "op 1 ding tikken en het gebeurt in de chat").
        InstRij(titel: "“\(v)”", uitleg: L("Stelt deze vraag in een nieuwe chat.", "Asks this in a new chat.", "Stellt diese Frage in einem neuen Chat.")) {
          Button(L("Probeer", "Try it", "Ausprobieren")) {
            melo.nieuw(); if case .gesprek(let id)? = melo.keuze { melo.chat(id)?.send(v) }; sluit()
          }
          .disabled(Self.schakelbaar.contains(c) && !schakel)
        }
      } header: { Text(L("Probeer het", "Try it", "Probier es aus")) }
    }
  }
}

#if MELO_DIRECT
// MARK: - MCP-servers (proef, MCP.swift)

/// Je eigen MCP-servers onder de vaste connectors: per server een tegel, en een tegel om er een toe te voegen.
struct MCPSectie: View {
  let zoek: String
  @ObservedObject private var mcp = MCP.gedeeld
  @AppStorage("meloAI") private var ai = "automatisch"
  @AppStorage("instOnderdeel") var instOnderdeel: InstOnderdeel = .algemeen
  @EnvironmentObject var melo: Melo
  @State private var nieuw = false
  @State private var detail: MCPServer?
  var body: some View {
    let lijst = mcp.servers.filter { zoek.isEmpty || $0.naam.localizedCaseInsensitiveContains(zoek) }
    if zoek.isEmpty || !lijst.isEmpty {
      HStack(spacing: Ruimte.bij) {
        Text(L("MCP-servers", "MCP servers", "MCP-Server")).font(.system(size: 15, weight: .semibold))
        Text(L("Proef", "Beta", "Test")).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
          .padding(.horizontal, 6).padding(.vertical, 2).overlay(Capsule().strokeBorder(Color.primary.opacity(0.18)))
      }
      .padding(.top, Ruimte.sectie)
      Text(L("Elke dienst die MCP spreekt, op internet of op deze Mac. Wat Melo aan een server vraagt, gaat naar die server.",
             "Any service that speaks MCP, online or on this Mac. What Melo asks a server goes to that server.",
             "Jeder Dienst, der MCP spricht, im Internet oder auf diesem Mac. Was Melo einen Server fragt, geht an diesen Server."))
        .font(.system(size: 12)).foregroundStyle(.secondary).padding(.top, Ruimte.tegen).fixedSize(horizontal: false, vertical: true)
      Divider().padding(.top, Ruimte.bij)
      if mcp.opSlot {
        Label(L("Je lijst met MCP-servers kon niet worden geopend. Er is niets gewist, en wat je nu toevoegt wordt niet bewaard.",
                "Your list of MCP servers couldn’t be opened. Nothing was deleted, and servers you add now aren’t saved.",
                "Deine Liste der MCP-Server konnte nicht geöffnet werden. Es wurde nichts gelöscht, und was du jetzt hinzufügst, wird nicht gespeichert."),
              systemImage: "lock")
          .font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).padding(.top, Ruimte.bij)
      }
      // Automatisch neemt Gemma voor een vraag aan een MCP-server (Specialisten.swift), als Gemma er staat.
      if ai == "apple" || !Gemma.gedeeld.opgehaald {
        HStack(spacing: Ruimte.bij) {
          Image(systemName: "info.circle").foregroundStyle(.secondary)
          Text(L("MCP werkt met Gemma 4. De AI van Apple is te klein om tools van anderen te kiezen.", "MCP works with Gemma 4. Apple’s AI is too small to pick other people’s tools.", "MCP funktioniert mit Gemma 4. Die KI von Apple ist zu klein, um fremde Tools zu wählen."))
            .font(.system(size: 12)).foregroundStyle(.secondary)
          Spacer(minLength: Ruimte.bij)
          Button(L("Kies Gemma 4", "Choose Gemma 4", "Gemma 4 wählen")) { instOnderdeel = .ai; melo.keuze = .instellingen }.buttonStyle(RandKnop())
        }
        .padding(.top, Ruimte.bij)
      }
      LazyVGrid(columns: ConnectorsOverzicht.kolommen, alignment: .leading, spacing: Ruimte.tegen) {
        ForEach(lijst) { s in MCPTegel(s: s) { detail = s } }
        if zoek.isEmpty { MCPNieuwTegel { nieuw = true } }
      }
      .padding(.top, Ruimte.bij)
      .sheet(isPresented: $nieuw) { MCPNieuw { nieuw = false } }
      .sheet(item: $detail) { s in MCPDetail(id: s.id) { detail = nil } }
    }
  }
}

struct MCPTegel: View {
  let s: MCPServer
  let open: () -> Void
  @ObservedObject private var mcp = MCP.gedeeld
  @State private var boven = false
  var body: some View {
    HStack(spacing: Ruimte.groep) {
      MCPTeken(s: s)
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        Text(s.naam).font(.system(size: 13.5, weight: .medium)).lineLimit(1)
        Text(stand).font(.system(size: 12)).foregroundStyle(mcp.fout[s.id] == nil ? Color.secondary : Color.red).lineLimit(1)
      }
      Spacer(minLength: Ruimte.bij)
      if mcp.bezig.contains(s.id) { ProgressView().controlSize(.small) }
      else { Text(s.aan ? L("Aan", "On", "An") : L("Uit", "Off", "Aus")).font(.system(size: 12)).foregroundStyle(.secondary) }
    }
    .padding(.horizontal, Ruimte.bij).padding(.vertical, Ruimte.bij)
    .background(boven ? Color.primary.opacity(0.04) : .clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    .contentShape(Rectangle()).onHover { boven = $0 }.onTapGesture(perform: open)
    .padding(.horizontal, -10)
  }
  var stand: String {
    if !mcp.magStarten(s) { return L("Wacht op jouw goedkeuring", "Waiting for your approval", "Wartet auf deine Freigabe") }
    if let f = mcp.fout[s.id] { return f }
    if mcp.bezig.contains(s.id) { return L("Verbinden…", "Connecting…", "Verbinden…") }
    guard let t = mcp.tools[s.id] else { return s.opInternet ? L("Op internet", "Online", "Im Internet") : L("Op deze Mac", "On this Mac", "Auf diesem Mac") }
    return t.count == 1 ? L("1 tool", "1 tool", "1 Tool") : L("\(t.count) tools", "\(t.count) tools", "\(t.count) Tools")
  }
}

struct MCPTeken: View {
  let s: MCPServer
  var grootte: CGFloat = 34
  var body: some View {
    Image(systemName: s.opInternet ? "globe" : "terminal").font(.system(size: grootte * 0.4, weight: .medium)).foregroundStyle(Color(hex: 0x1A8CFF))
      .frame(width: grootte * 0.84, height: grootte * 0.84)
      .background(Color(hex: 0x1A8CFF).opacity(0.12), in: RoundedRectangle(cornerRadius: grootte * 0.22, style: .continuous))
      .frame(width: grootte, height: grootte)
  }
}

struct MCPNieuwTegel: View {
  let doe: () -> Void
  @State private var boven = false
  var body: some View {
    HStack(spacing: Ruimte.groep) {
      Image(systemName: "plus").font(.system(size: 14, weight: .medium)).foregroundStyle(.secondary)
        .frame(width: 34, height: 34).overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.primary.opacity(0.18), style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        Text(L("Voeg een MCP-server toe", "Add an MCP server", "MCP-Server hinzufügen")).font(.system(size: 13.5, weight: .medium))
        Text(L("Een adres of een opdracht", "An address or a command", "Eine Adresse oder ein Befehl")).font(.system(size: 12)).foregroundStyle(.secondary)
      }
      Spacer(minLength: 0)
    }
    .padding(.horizontal, Ruimte.bij).padding(.vertical, Ruimte.bij)
    .background(boven ? Color.primary.opacity(0.04) : .clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    .contentShape(Rectangle()).onHover { boven = $0 }.onTapGesture(perform: doe)
    .padding(.horizontal, -10)
  }
}

/// Een server toevoegen: naam, adres of opdracht, en eventueel een token.
struct MCPNieuw: View {
  let sluit: () -> Void
  @State private var naam = ""
  @State private var adres = ""
  @State private var token = ""
  var body: some View {
    VStack(alignment: .leading, spacing: Ruimte.groep) {
      Text(L("MCP-server toevoegen", "Add MCP server", "MCP-Server hinzufügen")).font(.system(size: 17, weight: .semibold))
      veld(L("Naam", "Name", "Name"), "DeepWiki", $naam)
      veld(L("Adres of opdracht", "Address or command", "Adresse oder Befehl"), "https://mcp.deepwiki.com/mcp", $adres)
      Text(L("Op internet: het https-adres van de server. Op deze Mac: de opdracht die de server start, zoals npx -y @modelcontextprotocol/server-everything.",
             "Online: the server’s https address. On this Mac: the command that starts the server, like npx -y @modelcontextprotocol/server-everything.",
             "Im Internet: die https-Adresse des Servers. Auf diesem Mac: der Befehl, der den Server startet, etwa npx -y @modelcontextprotocol/server-everything."))
        .font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      if adres.lowercased().hasPrefix("http") {
        VStack(alignment: .leading, spacing: Ruimte.bij) {
          Text(L("Token (als de server erom vraagt)", "Token (if the server asks for one)", "Token (falls der Server einen will)")).font(.system(size: 12, weight: .medium))
          SecureField("", text: $token).textFieldStyle(.roundedBorder)
          Text(L("Staat in de sleutelhanger van deze Mac.", "Kept in this Mac’s keychain.", "Liegt im Schlüsselbund dieses Macs.")).font(.system(size: 11)).foregroundStyle(.secondary)
        }
      } else if !adres.isEmpty {
        // De hele opdracht in beeld: "Voeg toe" keurt precies deze opdracht goed (MCP.voegToe).
        VStack(alignment: .leading, spacing: Ruimte.bij) {
          Text(L("Melo start deze opdracht op deze Mac. Voeg alleen een server toe die je vertrouwt.", "Melo runs this command on this Mac. Only add a server you trust.", "Melo führt diesen Befehl auf diesem Mac aus. Füge nur Server hinzu, denen du vertraust."))
            .font(.system(size: 12)).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
          Text(adres.trimmingCharacters(in: .whitespacesAndNewlines)).font(.system(size: 12, design: .monospaced)).textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      HStack {
        Spacer()
        Button(L("Annuleer", "Cancel", "Abbrechen"), action: sluit).buttonStyle(RandKnop()).keyboardShortcut(.cancelAction)
        Button(L("Voeg toe", "Add", "Hinzufügen")) {
          MCP.gedeeld.voegToe(naam: naam.isEmpty ? (URL(string: adres)?.host ?? "MCP") : naam, adres: adres, token: token, goedgekeurd: true); sluit()
        }
        .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
        .disabled(adres.trimmingCharacters(in: .whitespaces).isEmpty)
      }
    }
    .padding(32).frame(width: 520)
  }
  func veld(_ titel: String, _ voorbeeld: String, _ w: Binding<String>) -> some View {
    VStack(alignment: .leading, spacing: Ruimte.bij) {
      Text(titel).font(.system(size: 12, weight: .medium))
      TextField(voorbeeld, text: w).textFieldStyle(.roundedBorder)
    }
  }
}

/// Eén server: aan of uit, de tools die hij heeft, opnieuw verbinden of weghalen.
struct MCPDetail: View {
  let id: UUID
  let sluit: () -> Void
  @ObservedObject private var mcp = MCP.gedeeld
  var body: some View {
    if let s = mcp.servers.first(where: { $0.id == id }) {
      VStack(alignment: .leading, spacing: 0) {
        HStack(spacing: Ruimte.groep) {
          MCPTeken(s: s, grootte: 44)
          VStack(alignment: .leading, spacing: Ruimte.tegen) {
            Text(s.naam).font(.system(size: 17, weight: .semibold))
            Text(s.adres).font(.system(size: 12, design: .monospaced)).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle).textSelection(.enabled)
          }
          Spacer()
          Button(L("Klaar", "Done", "Fertig"), action: sluit).buttonStyle(RandKnop()).keyboardShortcut(.defaultAction)
        }
        InstVorm {
          Section {
            Toggle(isOn: Binding(get: { s.aan }, set: { mcp.zet(id, aan: $0) })) {
              Text(L("Melo mag deze server gebruiken", "Melo may use this server", "Melo darf diesen Server nutzen"))
              Text(L("Alleen met Gemma 4. Hooguit \(MCPKluis.maxTools) tools van al je servers samen.", "Only with Gemma 4. At most \(MCPKluis.maxTools) tools across all your servers.", "Nur mit Gemma 4. Höchstens \(MCPKluis.maxTools) Tools aller Server zusammen.")).font(.system(size: 12)).foregroundStyle(.secondary)
            }
            .toggleStyle(RijSchakel())
            if !mcp.magStarten(s) {
              // Een opdracht die je nog niet goedkeurde (van voor 5 nov, uit UserDefaults): eerst zien, dan pas starten.
              VStack(alignment: .leading, spacing: Ruimte.bij) {
                Text(L("Melo start deze opdracht pas als jij hem goedkeurt", "Melo only runs this command once you approve it", "Melo startet diesen Befehl erst, wenn du ihn freigibst"))
                  .font(.system(size: 13, weight: .medium))
                Text(s.adres).font(.system(size: 12, design: .monospaced)).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                Button(L("Sta deze opdracht toe", "Allow this command", "Diesen Befehl erlauben")) { mcp.keurGoed(id) }.buttonStyle(RandKnop())
              }
            }
            if let f = mcp.fout[id] {
              InstRij(titel: L("Verbinden lukte niet", "Couldn’t connect", "Verbinden fehlgeschlagen"), uitleg: f) {
                Button(L("Opnieuw", "Retry", "Erneut")) { Task { await mcp.vernieuw(id) } }
              }
            }
          }
          Section {
            if mcp.bezig.contains(id) { ProgressView().controlSize(.small) }
            ForEach(mcp.tools[id] ?? []) { t in
              VStack(alignment: .leading, spacing: Ruimte.tegen) {
                Text(t.naam).font(.system(size: 13, weight: .medium, design: .monospaced))
                if !t.uitleg.isEmpty { Text(t.uitleg).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(3).fixedSize(horizontal: false, vertical: true) }
              }
            }
          } header: { Text(L("Tools", "Tools", "Tools")) }
          Section {
            InstRij(titel: L("Opnieuw verbinden", "Reconnect", "Neu verbinden"), uitleg: L("Haalt de tools opnieuw op.", "Fetches the tools again.", "Holt die Tools neu.")) {
              Button(L("Ververs", "Refresh", "Aktualisieren")) { Task { await mcp.vernieuw(id) } }
            }
            InstRij(titel: L("Weghalen", "Remove", "Entfernen"), uitleg: L("De server en zijn token gaan van deze Mac.", "The server and its token are removed from this Mac.", "Server und Token werden von diesem Mac entfernt.")) {
              Button(L("Haal weg", "Remove", "Entfernen"), role: .destructive) { mcp.verwijder(id); sluit() }
            }
          }
        }
        .frame(minHeight: 260)
      }
      .padding(32).frame(width: 580).frame(minHeight: 380, alignment: .top)
    }
  }
}
#endif
