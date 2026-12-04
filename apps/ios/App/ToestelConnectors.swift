// De apps op je iPhone als connectors (5 nov 2026: "hz hebben we dit niet allemaal ook op telefoon?", daarna
// "Ja, gelijktrekken" met Melo voor Mac, ConnectorsOverzicht.swift daar). Onder de diensten met een login (Gedeeld/Connectors.swift)
// staan nu ook de apps van Apple die Melo al kan gebruiken (Plannen, Gedeeld/Koppelingen.swift, Gezondheid, Woning) en zoeken op
// het web. Geen login en geen server van Kamelo. Met de echte app-iconen (5 nov: "gebruik de correcte logo's"): een app
// kan de iconen van andere apps niet opvragen, dus ze staan in App/Assets.xcassets (App<Naam>, uit de apps van macOS 26, die
// gelijk zijn aan iOS). Gezondheid staat niet op de Mac: die tegel tekent de app zelf (wit met een rood hart, zoals het icoon).
import SwiftUI
import EventKit
import Contacts
import Photos

extension Notification.Name {
  /// "Probeer het" bij een connector: App/Chat.swift opent een nieuw gesprek en stuurt de vraag (object: de tekst).
  static let meloProbeer = Notification.Name("meloProbeer")
}

enum ToestelConnector: String, CaseIterable, Identifiable {
  case agenda, herinneringen, contacten, fotos, bestanden, pakketten, kaarten, muziek, notities, opdrachten, weer, woning, zoeken
#if MELO_GEZONDHEID
  case gezondheid   // App Review 2.5.1 (10 nov): Gezondheid alleen in een bouw met MELO_GEZONDHEID
#endif
  var id: String { rawValue }
  var naam: String {
    switch self {
    case .agenda: L("Agenda", "Calendar", "Kalender")
    case .herinneringen: L("Herinneringen", "Reminders", "Erinnerungen")
    case .contacten: L("Contacten", "Contacts", "Kontakte")
    case .fotos: L("Foto’s", "Photos", "Fotos")
    case .bestanden: L("Bestanden en iCloud Drive", "Files and iCloud Drive", "Dateien und iCloud Drive")
    case .pakketten: L("Pakketten", "Parcels", "Pakete")
    case .kaarten: L("Kaarten", "Maps", "Karten")
    case .muziek: L("Muziek", "Music", "Musik")
    case .notities: L("Notities", "Notes", "Notizen")
    case .opdrachten: L("Opdrachten", "Shortcuts", "Kurzbefehle")
    case .weer: L("Weer", "Weather", "Wetter")
    case .woning: L("Woning", "Home", "Home")
#if MELO_GEZONDHEID
    case .gezondheid: L("Gezondheid", "Health", "Health")
#endif
    case .zoeken: L("Zoeken op het web", "Web search", "Websuche")
    }
  }
  var belofte: String {
    switch self {
    case .agenda: L("Afspraken zien en inplannen", "See and plan events", "Termine sehen und planen")
    case .herinneringen: L("Een herinnering op het juiste moment", "A reminder at the right time", "Eine Erinnerung zur richtigen Zeit")
    case .contacten: L("Verjaardagen, nummers en adressen", "Birthdays, numbers and addresses", "Geburtstage, Nummern und Adressen")
    case .fotos: L("Vind een foto met één zin", "Find a photo with one sentence", "Finde ein Foto mit einem Satz")
    case .bestanden: L("Zoek in je eigen mappen, ook in iCloud", "Search your own folders, iCloud too", "Durchsuche deine Ordner, auch in iCloud")
    case .pakketten: L("Waar is je pakket, van PostNL tot DHL", "Where's your parcel, PostNL to DHL", "Wo ist dein Paket, von DHL bis UPS")
    case .kaarten: L("Hoe lang je onderweg bent", "How long the trip takes", "Wie lange du unterwegs bist")
    case .muziek: L("Zet muziek op", "Put on some music", "Musik abspielen")
    case .notities: L("Zet iets in je notities", "Put something in your notes", "Etwas in deine Notizen schreiben")
    case .opdrachten: L("Start je eigen opdrachten", "Run your own shortcuts", "Starte deine Kurzbefehle")
    case .weer: L("Jas of geen jas", "Coat or no coat", "Jacke oder keine Jacke")
    case .woning: L("Lampen aan of uit, na jouw ja", "Lights on or off, after your yes", "Licht an oder aus, nach deinem Ja")
#if MELO_GEZONDHEID
    case .gezondheid: L("Je slaap en stappen, alleen lezen", "Your sleep and steps, read only", "Dein Schlaf und deine Schritte, nur lesen")
#endif
    case .zoeken: L("Actuele antwoorden, elke zoekterm eerst langs jou", "Up-to-date answers, every query past you first", "Aktuelle Antworten, jede Suche erst an dich")
    }
  }
  var voorbeeld: String {
    switch self {
    case .agenda: L("Wat staat er morgen in mijn agenda?", "What’s on my calendar tomorrow?", "Was steht morgen in meinem Kalender?")
    case .herinneringen: L("Herinner me morgen om 9 uur aan de tandarts", "Remind me tomorrow at 9 about the dentist", "Erinnere mich morgen um 9 an den Zahnarzt")
    case .contacten: L("Wanneer is mama jarig?", "When is mum’s birthday?", "Wann hat Mama Geburtstag?")
    case .fotos: L("Zoek foto’s van het strand", "Find photos of the beach", "Such Fotos vom Strand")
    case .bestanden: L("Zoek mijn huurcontract", "Find my rental contract", "Such meinen Mietvertrag")
    case .pakketten: L("Waar is mijn pakket?", "Where is my parcel?", "Wo ist mein Paket?")
    case .kaarten: L("Hoe lang fiets ik naar het station?", "How long does it take to cycle to the station?", "Wie lange radle ich zum Bahnhof?")
    case .muziek: L("Zet wat rustige muziek op", "Put on some calm music", "Spiel ruhige Musik")
    case .notities: L("Notitie: boodschappen voor zaterdag", "Note: groceries for Saturday", "Notiz: Einkauf für Samstag")
    case .opdrachten: L("Start mijn opdracht Naar huis", "Run my shortcut Going home", "Starte meinen Kurzbefehl Nach Hause")
    case .weer: L("Moet ik morgen een jas aan?", "Do I need a coat tomorrow?", "Brauche ich morgen eine Jacke?")
    case .woning: L("Doe de lampen in de woonkamer uit", "Turn off the living room lights", "Mach das Licht im Wohnzimmer aus")
#if MELO_GEZONDHEID
    case .gezondheid: L("Hoe heb ik deze week geslapen?", "How did I sleep this week?", "Wie habe ich diese Woche geschlafen?")
#endif
    case .zoeken: L("Wat is het laatste nieuws over de verkiezingen?", "What’s the latest news on the election?", "Was gibt es Neues zur Wahl?")
    }
  }
  /// Het echte icoon in Assets.xcassets, of nil (Gezondheid, Zoeken: dan het teken hieronder).
  /// Geen nagemaakte iconen van de apps van Apple meer (10 nov, App Review 5.2.5): altijd het teken hieronder (SF Symbol op de
  /// kleur van de app). De oude App<Naam>-afbeeldingen staan nog in Assets.xcassets maar worden niet getoond.
  var icoon: String? { nil }
  /// Teken en kleur voor wat geen icoon heeft.
  var teken: String {
    switch self {
    case .agenda: "calendar"
    case .herinneringen: "list.bullet"
    case .contacten: "person.crop.circle.fill"
    case .fotos: "photo.on.rectangle.angled"
    case .bestanden: "folder.fill"
    case .pakketten: "shippingbox.fill"
    case .kaarten: "map.fill"
    case .muziek: "music.note"
    case .notities: "note.text"
    case .opdrachten: "square.2.layers.3d.fill"
    case .weer: "cloud.sun.fill"
    case .woning: "house.fill"
#if MELO_GEZONDHEID
    case .gezondheid: "heart.fill"
#endif
    case .zoeken: "globe"
    }
  }
  var kleur: [Color] {
    switch self {
    case .agenda: [.red, Color(red: 0.9, green: 0.2, blue: 0.2)]
    case .herinneringen: [.orange, Color(red: 0.95, green: 0.45, blue: 0.1)]
    case .contacten: [Color(white: 0.62), Color(white: 0.48)]
    case .fotos: [.yellow, .orange, .pink]
    case .bestanden: [Color(red: 0.3, green: 0.65, blue: 1), Color(red: 0.1, green: 0.45, blue: 0.95)]
    case .pakketten: [Color(red: 0.75, green: 0.55, blue: 0.35), Color(red: 0.6, green: 0.4, blue: 0.22)]
    case .kaarten: [.green, Color(red: 0.1, green: 0.6, blue: 0.35)]
    case .muziek: [Color(red: 1, green: 0.35, blue: 0.45), Color(red: 0.95, green: 0.2, blue: 0.3)]
    case .notities: [.yellow, Color(red: 0.95, green: 0.75, blue: 0.1)]
    case .opdrachten: [.pink, .purple, .indigo]
    case .weer: [Color(red: 0.35, green: 0.7, blue: 1), Color(red: 0.1, green: 0.45, blue: 0.95)]
    case .woning: [.orange, Color(red: 1, green: 0.6, blue: 0.1)]
#if MELO_GEZONDHEID
    case .gezondheid: [.white, .white]
#endif
    case .zoeken: [MeloGezicht.blauw, MeloGezicht.blauw]
    }
  }

  enum Stand { case aan, uit, geweigerd, meteen }
  /// Wat iOS ons laat weten. Kaarten, Opdrachten, Weer, Woning en Gezondheid: werkt meteen (Muziek: Apple Music, 17 nov); iOS vraagt toestemming bij
  /// de eerste vraag (Gezondheid zegt nooit of lezen mag).
  var stand: Stand {
    switch self {
    case .agenda: Self.ek(.event)
    case .herinneringen: Self.ek(.reminder)
    case .contacten:
      switch CNContactStore.authorizationStatus(for: .contacts) { case .authorized, .limited: .aan; case .denied, .restricted: .geweigerd; default: .uit }
    case .fotos:
      switch PHPhotoLibrary.authorizationStatus(for: .readWrite) { case .authorized, .limited: .aan; case .denied, .restricted: .geweigerd; default: .uit }
    case .zoeken: UserDefaults.standard.bool(forKey: Zoeken.instelling) ? .aan : .uit
    // Apple Music (17 nov, Gedeeld/AppleMuziek.swift): de echte stand van Media en Apple Music.
    case .muziek:
      switch AppleMuziek.echt.toegang() { case .toegestaan: .aan; case .geweigerd, .beperkt: .geweigerd; case .nietGevraagd: .uit }
    default: .meteen
    }
  }
  private static func ek(_ t: EKEntityType) -> Stand {
    switch EKEventStore.authorizationStatus(for: t) { case .fullAccess, .writeOnly: .aan; case .denied, .restricted: .geweigerd; default: .uit }
  }
  func vraagToegang() async {
    switch self {
    case .agenda: _ = try? await EKEventStore().requestFullAccessToEvents()
    case .herinneringen: _ = try? await EKEventStore().requestFullAccessToReminders()
    case .contacten: _ = try? await CNContactStore().requestAccess(for: .contacts)
    case .fotos: _ = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
    case .muziek: _ = await AppleMuziek.vraagToegang()
#if MELO_GEZONDHEID
    case .gezondheid: _ = await Gezondheid.toestemming()
#endif
    default: break
    }
  }
}

/// Het teken van een app van de iPhone, zo groot als de tegel van een dienst (ConnectorTegel).
struct ToestelTegel: View {
  let c: ToestelConnector
  var maat: CGFloat = 36
  var body: some View {
    let vorm = RoundedRectangle(cornerRadius: maat * 0.24, style: .continuous)
    if let i = c.icoon {
      Image(i).resizable().interpolation(.high).scaledToFit().frame(width: maat, height: maat).clipShape(vorm).accessibilityHidden(true)
    } else {
    Image(systemName: c.teken).font(.system(size: maat * 0.46, weight: .semibold))
      .foregroundStyle(c.rawValue == "gezondheid" ? AnyShapeStyle(Color.red) : AnyShapeStyle(Color.white))
      .frame(width: maat, height: maat)
      .background(vorm.fill(LinearGradient(colors: c.kleur, startPoint: .top, endPoint: .bottom)))
      .overlay(vorm.strokeBorder(.black.opacity(0.08), lineWidth: 0.5))
      .accessibilityHidden(true)
    }
  }
}

@MainActor extension ToestelConnector {
  /// De apps op de pagina Op je iPhone (15 nov, schets "wel goed zo"): weg uit Connectors, naar Instellingen › Verbindingen.
  static var opJeIPhone: [ToestelConnector] { [.agenda, .herinneringen, .contacten, .fotos, .bestanden, .pakketten, .kaarten, .muziek, .notities] }
  /// De rest, als tweede blok eronder zonder kop (15 nov): niets mag onvindbaar worden, ook de schakelaar van zoeken niet.
  static var ookInMelo: [ToestelConnector] { allCases.filter { !opJeIPhone.contains($0) && $0 != .zoeken } + [.zoeken] }

  enum Rijstand { case aan, beperkt, kiesMap, uit }
  /// Wat rechts in de rij staat. Uit: de schakelaar staat uit, of iOS gaf (nog) geen toegang.
  var rijstand: Rijstand {
    // Bestanden en iCloud Drive is Mijn mappen (13 nov): aan zodra je een map koos.
    if self == .bestanden { return MijnMappenStand.gedeeld.eigenMappen ? .aan : .kiesMap }
    // Zoeken heeft zijn eigen schakelaar (Zoeken.instelling), geen KoppelSchakel.
    if self == .zoeken { return stand == .aan ? .aan : .uit }
    if !KoppelSchakel.aan(rawValue) { return .uit }
    if self == .fotos, PHPhotoLibrary.authorizationStatus(for: .readWrite) == .limited { return .beperkt }
    switch stand { case .aan, .meteen: return .aan; case .uit, .geweigerd: return .uit }
  }
  var rijstandNaam: String {
    switch rijstand {
    case .aan: L("Aan", "On", "An")
    case .beperkt: L("Beperkt", "Limited", "Eingeschränkt")
    case .kiesMap: L("Kies een map", "Choose a folder", "Ordner wählen")
    case .uit: L("Uit", "Off", "Aus")
    }
  }
  /// Hoeveel apps Melo nu mag gebruiken (aan of beperkt), voor de rij in Instellingen. Het tweede blok telt alleen mee als hij aan staat.
  static var aantalAan: Int {
    opJeIPhone.filter { $0.rijstand == .aan || $0.rijstand == .beperkt }.count + ookInMelo.filter { $0.rijstand == .aan }.count
  }
}

/// De rij in Instellingen › Verbindingen: "Op je iPhone", rechts hoeveel er aan staan.
struct OpJeIPhoneRij: View {
  @State private var aantal = ToestelConnector.aantalAan
  @Environment(\.scenePhase) private var fase
  var body: some View {
    NavigationLink { ToestelConnectorsPagina() } label: {
      InstRijInhoud(icoon: "iphone", tint: Color(.systemGray), titel: L("Op je iPhone", "On your iPhone", "Auf deinem iPhone"),
                    waarde: L("\(aantal) aan", "\(aantal) on", "\(aantal) an")) { InstPijl() }
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier("opJeIPhone")
    .onAppear { aantal = ToestelConnector.aantalAan }
    .onChange(of: fase) { if fase == .active { aantal = ToestelConnector.aantalAan } }
  }
}

/// Op je iPhone: de apps van je iPhone die Melo gebruikt, elk met zijn stand en een pijltje naar de pagina. Geen uitleg.
/// Eerst de negen van de schets, daaronder Opdrachten, Weer, Woning, Gezondheid (waar gebouwd) en Zoeken op het web.
struct ToestelConnectorsPagina: View {
  /// Opnieuw tekenen als je terugkomt van een pagina of uit Instellingen van iOS (de stand komt van iOS, niet uit @State).
  @State private var ververs = 0
  @Environment(\.scenePhase) private var fase
  /// Groeien (15 nov, App/Groei.swift): wat je aantikt groeit uit tot het scherm dat opengaat.
  @Namespace private var groei
  var body: some View {
    List {
      Section { ForEach(ToestelConnector.opJeIPhone) { rij($0) } }
      Section { ForEach(ToestelConnector.ookInMelo) { rij($0) } }
    }
    .id(ververs)
    .listStyle(.insetGrouped)
    .navigationTitle(L("Op je iPhone", "On your iPhone", "Auf deinem iPhone"))
    .navigationBarTitleDisplayMode(.inline)
    .onAppear { ververs += 1 }
    .onChange(of: fase) { if fase == .active { ververs += 1 } }
  }
  private func rij(_ c: ToestelConnector) -> some View {
    NavigationLink {
      // Bestanden en iCloud Drive (13 nov): dat is Mijn mappen (App/MijnMappenScherm.swift), daar kies je de mappen.
      Group { if c == .bestanden { MijnMappenScherm() } else { ToestelConnectorDetail(c: c) } }
        .groeitUit(c, in: groei)
    } label: {
      HStack(spacing: Ruimte.groep) {
        ToestelTegel(c: c)
        Text(c.naam).font(.system(size: meeschalend(16), weight: .medium)).lineLimit(1)
        Spacer(minLength: Ruimte.bij)
        Text(c.rijstandNaam).font(.system(size: meeschalend(15))).foregroundStyle(.secondary).lineLimit(1)
      }
      .padding(.vertical, Ruimte.tegen)
    }
    .accessibilityIdentifier("toestel.\(c.rawValue)")
    .groeiBron(c, in: groei, hoek: 12)
  }
}

/// Eén app, zoals de pagina van een dienst: groot teken, naam, wat je ermee hebt, toegang, en een vraag om mee te beginnen.
struct ToestelConnectorDetail: View {
  let c: ToestelConnector
  @State private var stand: ToestelConnector.Stand = .uit
  @State private var aan = true
  @State private var beperkt = false
  @Environment(\.openURL) private var open
  @Environment(\.scenePhase) private var fase
  var body: some View {
    List {
      Section {
        VStack(spacing: Ruimte.groep) {
          ToestelTegel(c: c, maat: 72)
          VStack(spacing: Ruimte.tegen) {
            Text(c.naam).font(.system(size: meeschalend(24), weight: .bold))
            Text(c == .zoeken ? "DuckDuckGo" : c == .notities ? "Melo" : c == .pakketten ? "PostNL · DHL · DPD · GLS · UPS" : "Apple").font(.system(size: meeschalend(14))).foregroundStyle(.secondary)
          }
          Text(c.belofte).font(.system(size: meeschalend(15))).multilineTextAlignment(.center).padding(.horizontal, Ruimte.bij)
          knop.padding(.top, Ruimte.bij)
        }
        .frame(maxWidth: .infinity).padding(.vertical, Ruimte.bij)
        .listRowBackground(Color.clear)
      }
      // Aan of uit (5 nov: "met die connectors moet je gwn aan en uit kunnen zetten"); zoeken heeft zijn eigen schakelaar.
      if c != .zoeken {
        Section {
          Toggle(isOn: Binding(get: { aan }, set: { aan = $0; KoppelSchakel.zet(c.rawValue, $0) })) {
            Text(L("Melo gebruikt \(c.naam)", "Melo uses \(c.naam)", "Melo nutzt \(c.naam)"))
          }
          .tint(MeloGezicht.blauw)
          .accessibilityIdentifier("schakel.\(c.rawValue)")
        } footer: { Text(L("Uit: Melo laat \(c.naam) met rust, ook als je erom vraagt.", "Off: Melo leaves \(c.naam) alone, even when you ask.", "Aus: Melo lässt \(c.naam) in Ruhe, auch wenn du fragst.")) }
      }
      if c == .opdrachten && aan { MijnOpdrachtenSectie() }
      if c == .notities && aan { NotitiesSectie() }
      // Beperkte toegang (13 nov): zeggen dat Melo maar een deel ziet, en meer laten kiezen in het venster van iOS.
      if c == .fotos && aan && beperkt {
        Section {
          Text(L("Je gaf Melo een deel van je foto's", "You gave Melo some of your photos", "Du hast Melo einen Teil deiner Fotos gegeben"))
          Button(L("Kies foto's", "Choose photos", "Fotos auswählen")) { FotoBron.kiesMeer() }.accessibilityIdentifier("kiesFotos")
        } footer: { Text(L("Melo zoekt alleen in de foto's die je kiest.", "Melo only searches the photos you choose.", "Melo sucht nur in den Fotos, die du auswählst.")) }
      }
      if c == .pakketten { PakkettenScherm() }
      // Google Agenda zonder Google-koppeling (16 nov, hele markt): staat je Google-agenda in Agenda van Apple, dan leest Melo
      // hem al. Dat wist bijna niemand.
      if c == .agenda {
        Section {
          Label(L("Je Google-agenda doet ook mee als die in Agenda staat: Instellingen › Agenda › Accounts.",
                  "Your Google calendar works too if it's in Calendar: Settings › Calendar › Accounts.",
                  "Dein Google Kalender ist auch dabei, wenn er in Kalender steht: Einstellungen › Kalender › Accounts."), systemImage: "calendar.badge.plus")
            .font(.system(size: meeschalend(14))).foregroundStyle(.secondary)
        }
      }
      if c == .zoeken { Section { ZoekSchakelaar() } footer: { Text(L("Alleen de zoekterm die jij goedkeurt gaat naar DuckDuckGo.", "Only the query you approve goes to DuckDuckGo.", "Nur der Suchbegriff, den du bestätigst, geht an DuckDuckGo.")) } }
      // Eén tik: een nieuw gesprek en de vraag gaat meteen (5 nov: "dat je op 1 ding hoeft te tikken en het gebeurt in de chat").
      Section(L("Probeer het", "Try it", "Probier es aus")) {
        Button { NotificationCenter.default.post(name: .meloProbeer, object: c.voorbeeld) } label: {
          HStack(spacing: Ruimte.groep) {
            Text("“\(c.voorbeeld)”").font(.system(size: meeschalend(15))).foregroundStyle(.primary).multilineTextAlignment(.leading)
            Spacer(minLength: Ruimte.bij)
            Image(systemName: "arrow.up.circle.fill").font(.system(size: 24)).foregroundStyle(MeloGezicht.blauw)
          }
        }
        .disabled(c != .zoeken && !aan)
        .accessibilityIdentifier("probeer.\(c.rawValue)")
      }
      Section {
        Label(c == .zoeken ? L("Melo vraagt het elke keer eerst.", "Melo asks you first every time.", "Melo fragt dich jedes Mal zuerst.")
              : c == .pakketten ? L("Je pakketten blijven op je iPhone. Alleen als je DHL-status aanzet, gaat de code via Kamelo naar DHL.", "Your parcels stay on your iPhone. Only if you turn on DHL status does the code go to DHL via Kamelo.", "Deine Pakete bleiben auf deinem iPhone. Nur wenn du den DHL-Status einschaltest, geht die Nummer über Kamelo an DHL.")
                           : L("Kamelo kan het niet lezen.", "Kamelo can’t read it.", "Kamelo kann es nicht lesen."),
              systemImage: "lock").labelStyle(GrijsIcoon()).font(.system(size: meeschalend(14)))
      }
    }
    .listStyle(.insetGrouped)
    .navigationBarTitleDisplayMode(.inline)
    .onAppear { stand = c.stand; aan = KoppelSchakel.aan(c.rawValue); beperkt = c == .fotos && PHPhotoLibrary.authorizationStatus(for: .readWrite) == .limited }
    .onChange(of: fase) { if fase == .active { stand = c.stand; beperkt = c == .fotos && PHPhotoLibrary.authorizationStatus(for: .readWrite) == .limited } }
  }
  @ViewBuilder var knop: some View {
    switch stand {
    case .aan: Label(L("Aan", "On", "An"), systemImage: "checkmark").font(.system(size: meeschalend(15), weight: .medium)).foregroundStyle(.secondary)
    case .meteen: Text(L("Werkt meteen. Melo vraagt toestemming als je er de eerste keer om vraagt.", "Works right away. Melo asks for permission the first time you ask for it.", "Funktioniert sofort. Melo fragt um Erlaubnis, wenn du zum ersten Mal danach fragst."))
        .font(.system(size: meeschalend(15))).foregroundStyle(.secondary).multilineTextAlignment(.center)
    case .uit:
      if c != .zoeken {
        // App Review 5.1.1: vóór de vraag van iOS alleen Doorgaan.
        Button { Task { await c.vraagToegang(); stand = c.stand } } label: { Text(L("Doorgaan", "Continue", "Weiter")).frame(minWidth: 160) }
          .buttonStyle(.borderedProminent).controlSize(.large).tint(MeloGezicht.blauw)
      }
    case .geweigerd:
      Button { if let u = URL(string: UIApplication.openSettingsURLString) { open(u) } } label: { Text(L("Zet aan in Instellingen", "Turn on in Settings", "In Einstellungen aktivieren")).frame(minWidth: 160) }
        .buttonStyle(.bordered).controlSize(.large)
    }
  }
}
