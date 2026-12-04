// Instellingen (26 okt 2026), achter je profiel rechtsboven. Zoals op de Mac (werkmappen/melo-mac-yourai, Instellingen.swift,
// commit 52f9a07; de maker wees op de instellingen van ElevenLabs): een grote kop met één regel eronder, tabs, en rijen met links
// de naam en wat het doet, rechts een witte knop met een dunne rand of een schakelaar, met dunne lijnen ertussen. Op de
// iPhone zijn de tabs een gesegmenteerde rij. Wat hier staat, stond eerder onderaan Over jou; Over jou zelf (wat Melo weet)
// blijft achter Face ID. Geen link om buiten de App Store te kopen (docs/melo-ios/PRO-UITROL.md, App Review 3.1.1).
import SwiftUI

enum InstTab: String, CaseIterable, Identifiable {
  case privacy, meldingen, verbindingen, upgrade, over
  var id: String { rawValue }
  var naam: String {
    switch self {
    case .privacy: L("Privacy", "Privacy", "Datenschutz")
    case .meldingen: L("Meldingen", "Alerts", "Hinweise")
    case .verbindingen: L("Verbindingen", "Connections", "Verbindungen")
    case .upgrade: "Upgrade"
    case .over: L("Over", "About", "Über")
    }
  }
  /// Upgrade alleen als Melo Pro te koop is in deze build (Plus.teKoop), en dan alleen via de App Store. Verbindingen (alleen
  /// WhatsApp, met Upgrade) alleen als WhatsApp of Plus in deze build kan: anders opent "Koppel" een leeg upgradescherm, en
  /// dat keurt App Review af als onaffe functie (2.1; 29 okt, voor de App Store-build zonder Plus en WhatsApp).
  static var zichtbaar: [InstTab] { allCases.filter { ($0 != .upgrade || Plus.teKoop) && ($0 != .verbindingen || Plus.teKoop || whatsappInBouw) } }
  static var whatsappInBouw: Bool {
#if MELO_WHATSAPP
    true
#else
    false
#endif
  }
}

/// Een subpagina van Instellingen (9 nov laat: "setting design cleaner ... werk meer met groepen waar je kan doorklikken").
enum InstPagina: Hashable { case privacy, ai, meldingen, stem, over, stemKiezer, beginscherm, regels, toestemmingen }

struct InstellingenScherm: View {
  @Environment(\.dismiss) private var dismiss
  @AppStorage(Bewaard.instelling) private var bewaren = true
  /// Melo leert je ritme (18 nov, Gedeeld/Patronen.swift): standaard aan; uit wist wat Melo leerde.
  @AppStorage(Patronen.instelling) private var patronenAan = true
  @AppStorage(ProactiefInstelling.dagstart) private var dagstart = false
  /// Antwoorden voorlezen (9 nov: "gesprekken voorlezen altijd uit, kan je in de onboarding kiezen"): standaard uit.
  @AppStorage(Spraak.antwoordenVoorlezen) private var voorlezen = false
  /// De takenmotor (proef, App/TaakWereld.swift): standaard aan (13 nov). En of je vragen voor de meetset op deze iPhone blijven (uit).
  @AppStorage(TaakmotorIPhone.instelling) private var takenmotor = true
  @AppStorage(TaakmotorIPhone.logInstelling) private var takenLog = false
  @ObservedObject private var bewaard = Bewaard.gedeeld
  @ObservedObject private var plus = Plus.gedeeld
  @ObservedObject private var groot = GrootModel.gedeeld
  @ObservedObject private var beeld = EigenBeeld.gedeeld
  @State private var plusOpen = false
  /// Kies je plan en Herstel aankopen buiten de onboarding (2 dec, App Review 3.1.1).
  @State private var koopOpen = false
  @State private var herstelMelding: String?
  @State private var overJou = false
  @State private var vraagWis = false
  @State private var vraagGegevens = false
  @State private var vraagWissen = false
  @State private var achterkant = false
  @State private var apparaten = false
  /// "Zeg het bij vergrendelen" (8 nov, af-schermuit): standaard uit (SPRAAK-SCHERM-UIT.md, "Gebouwd (8 nov)").
  @AppStorage(Spraakgesprek.zinBijSlot) private var zinBijSlot = false
  /// De naam van de stem rechts in de rij Stem; opnieuw gelezen als je terugkomt uit de lijst.
  @State private var stemNaam: String?
  /// Waar je bent: de lijst, of een subpagina. De rondleiding van de eerste start zet dit zelf (App/Rondleiding.swift).
  @State private var pad: [InstPagina] = []
  /// Taal en land (TaalRegio.swift).
  @State private var taalOpen = false
  @ObservedObject private var taalRegio = TaalRegioStand.gedeeld
  /// Groeien (15 nov, App/Groei.swift): elke rij groeit uit tot zijn pagina of blad. Melo Pro opent uit twee rijen.
  @Namespace private var groei
  @State private var plusVan: String?
  @ObservedObject private var rondleiding = RondleidingStand.gedeeld
  /// Jouw regels (15 nov, App/RegelsScherm.swift): het aantal actieve rechts in de rij.
  @ObservedObject private var regels = RegelsStand.gedeeld
#if MELO_WHATSAPP
  @ObservedObject private var wa = WhatsApp.gedeeld
  @State private var whatsapp = false
#endif

  private var versie: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }

  var body: some View {
    NavigationStack(path: $pad) {
      // 9 nov laat: zoals Instellingen van iOS. Bovenaan een korte lijst groepen (rond icoon, naam, één woord, pijltje); elke
      // groep opent een eigen pagina. Rustig: kaarten op grijs, grijze kopjes, uitleg alleen waar het eerlijk moet.
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          Text(L("Instellingen", "Settings", "Einstellungen")).font(.system(size: meeschalend(32), weight: .bold)).tracking(-0.4)
            .padding(.leading, Ruimte.tegen)
            .accessibilityAddTraits(.isHeader)
          InstKaart {
            // Over jou opent met Face ID (OverJouScherm).
            InstPijlRij(icoon: "person.fill", tint: InstKleur.blauw, titel: L("Over jou", "About you", "Über dich"),
                        uitleg: L("Wat Melo over je weet. Open met Face ID.", "What Melo knows about you. Opens with Face ID.", "Was Melo über dich weiß. Öffnet mit Face ID.")) { overJou = true }
              .accessibilityIdentifier("overJou")
              .groeiBron("overJou", in: groei, hoek: 12)
          }
          // Je apparaten (canvas v150): welke apparaten je chats kunnen lezen.
          InstKaart(kop: L("Je account", "Your account", "Dein Konto")) {
            InstPijlRij(icoon: "laptopcomputer.and.iphone", tint: InstKleur.blauw, titel: L("Je apparaten", "Your devices", "Deine Geräte"),
                        uitleg: L("Welke apparaten je chats kunnen lezen", "Which devices can read your chats", "Welche Geräte deine Chats lesen können")) { apparaten = true }
          }
          // Kopjes boven de groepen (15 nov, spacing-mockup): Over jou en Over Melo zonder kopje.
          InstKaart(kop: L("Hoe Melo werkt", "How Melo works", "Wie Melo arbeitet")) {
            groep(.privacy, "hand.raised.fill", InstKleur.blauw, L("Privacy", "Privacy", "Datenschutz"),
                  bewaren ? L("Bewaard", "Kept", "Gespeichert") : L("Uit", "Off", "Aus"))
            // Toestemmingen (15 nov, App/EersteStart.swift): hetzelfde scherm als "Geef Melo alles in één keer".
            groep(.toestemmingen, "checkmark.shield.fill", InstKleur.blauw, L("Toestemmingen", "Permissions", "Berechtigungen"), nil)
              .functieTip(.toestemmingen)   // Nieuw in Melo
            // Taal en land (17 nov, TaalRegio.swift): hetzelfde blad als de pil op het welkomscherm.
            InstPijlRij(icoon: "globe", tint: InstKleur.blauw, titel: L("Taal en land", "Language and region", "Sprache und Land"),
                        waarde: taalRegio.tekst) { taalOpen = true }
              .accessibilityIdentifier("taalRegio")
              .functieTip(.taalRegio)   // Nieuw in Melo (NieuwInMelo.swift)
            groep(.ai, "cpu", InstKleur.blauw, "AI", L("Op je iPhone", "On your iPhone", "Auf dem iPhone"))
            // Wat Melo nooit doet, in jouw woorden (15 nov, Gedeeld/JouwRegels.swift): de poort leest het vóór elke actie.
            groep(.regels, "checklist", InstKleur.blauw, L("Regels", "Rules", "Regeln"), "\(regels.actief.count)")
            groep(.meldingen, "bell.fill", InstKleur.teal, L("Meldingen", "Notifications", "Mitteilungen"),
                  dagstart ? L("Aan", "On", "An") : L("Uit", "Off", "Aus"))
            // Welke kaarten het beginscherm toont (14 nov, App/StartWidgets.swift).
            groep(.beginscherm, "square.grid.2x2.fill", InstKleur.blauw, L("Beginscherm", "Start screen", "Startbildschirm"), nil)
            groep(.stem, "waveform", InstKleur.groen, L("Stem en spraak", "Voice and speech", "Stimme und Sprache"),
                  voorlezen ? (stemNaam ?? L("Aan", "On", "An")) : L("Uit", "Off", "Aus"))
            // Snel iets vragen (30 okt): Actieknop of twee tikken op de achterkant; een blad met de stappen.
            InstPijlRij(icoon: "bolt.fill", tint: InstKleur.oranje, titel: L("Snel iets vragen", "Quick question", "Schnell fragen"),
                        waarde: AchterkantUitleg.actieknop ? L("Actieknop", "Action button", "Aktionstaste") : L("Achterkant", "Back Tap", "Rückseite")) { achterkant = true }
              .accessibilityIdentifier("praatAchterkant")
              .groeiBron("snel", in: groei, hoek: 12)
              .functieTip(.snelVragen)
          }
          // Verbindingen. Op je iPhone (15 nov): de apps van je iPhone, eerst onderaan Connectors (App/ToestelConnectors.swift);
          // altijd zichtbaar, ook in een bouw zonder WhatsApp en Pro.
          InstKaart(kop: L("Koppelingen en Pro", "Connections and Pro", "Verbindungen und Pro")) {
            if InstTab.zichtbaar.contains(.verbindingen) { verbindingen }
            OpJeIPhoneRij()
            if InstTab.zichtbaar.contains(.upgrade) { upgrade }
            InstPijlRij(icoon: "sparkles", tint: InstKleur.blauw, titel: L("Kies je plan", "Choose your plan", "Wähle deinen Plan")) { koopOpen = true }
              .accessibilityIdentifier("kiesJePlan")
            InstPijlRij(icoon: "arrow.clockwise", tint: InstKleur.blauw, titel: L("Herstel aankopen", "Restore purchases", "Käufe wiederherstellen")) {
              Task { let s = await KluisToegang.herstel(); herstelMelding = s == .ok ? L("Je abonnement is hersteld.", "Your subscription has been restored.", "Dein Abo wurde wiederhergestellt.") : KluisToegang.klaarTekst(s, plan: "Pro", testFlight: false).regel }
            }
              .accessibilityIdentifier("herstelAankopen")
          }
          // Muse-functies (28 nov, App/MuseInstellingen.swift): naam, rechten, je gegevens, probleem melden.
          MuseInstKaart()
          InstKaart {
            groep(.over, "info", InstKleur.oranje, L("Over Melo", "About Melo", "Über Melo"), versie)
          }
        }
        .padding(.horizontal, Ruimte.groep).padding(.top, Ruimte.bij).padding(.bottom, Ruimte.los)
      }
      .scrollIndicators(.never)
      .background(Color(.systemGroupedBackground))
      .tipFocusLaag()
      .accessibilityIdentifier("instellingen")
      .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("Klaar", "Done", "Fertig")) { dismiss() }.fontWeight(.semibold).disabled(rondleiding.bezig) } }
      .navigationBarTitleDisplayMode(.inline)
      .navigationDestination(for: InstPagina.self) { pagina($0).groeitUit($0, in: groei) }
      .navigationDestination(isPresented: $apparaten) { StrakApparaten() }
      .task {
        guard Proef.args.contains("-toonStem") else { return }
        try? await Task.sleep(for: .seconds(1))
        pad = [.stem, .stemKiezer]
      }
#if DEBUG
      .task {
        // Screenshots: meteen een subpagina (-instPagina privacy|ai|meldingen|stem|over).
        let p: [String: InstPagina] = ["privacy": .privacy, "ai": .ai, "meldingen": .meldingen, "stem": .stem, "over": .over, "toestemmingen": .toestemmingen]
        if let w = Proef.waarde("-instPagina"), let d = p[w] { pad = [d] }
        // -instPagina snel: het blad Snel iets vragen open (screenshots van het dekkende blad, 10 nov).
        if Proef.waarde("-instPagina") == "snel" { try? await Task.sleep(for: .seconds(1)); achterkant = true }
      }
#endif
    }
    .onAppear { Stem.vergeet(); stemNaam = Self.stemNaamNu(); MeloTips.bladOpen = true }
    .onDisappear { MeloTips.bladOpen = false }
    // De rondleiding: per stap de juiste pagina open.
    .onChange(of: rondleiding.stap?.doel, initial: true) { _, d in
      guard rondleiding.fase == .instellingen, let d else { return }
      let doel: InstPagina? = switch d { case .bewaren: .privacy; case .jeDag: .meldingen; case .stem: .stem; default: nil }
      if let doel, pad != [doel] { withAnimation(Beweging.snel) { pad = [doel] } }
    }
    .interactiveDismissDisabled(rondleiding.bezig)
    .sheet(isPresented: $plusOpen, onDismiss: { plusVan = nil }) { PlusScherm().groeitUit(plusVan, in: groei) }
    .sheet(isPresented: $koopOpen) { KluisKoopBlad() }
    .alert(herstelMelding ?? "", isPresented: Binding(get: { herstelMelding != nil }, set: { if !$0 { herstelMelding = nil } })) {
      Button(L("Oké", "OK", "OK")) { herstelMelding = nil }
    }
    .sheet(isPresented: $overJou) { OverJouScherm().groeitUit("overJou", in: groei) }
    .sheet(isPresented: $taalOpen) { TaalRegioBlad().presentationDetents([.medium, .large]) }
    // Dekkend (10 nov): een half blad is op iOS 26 van glas en de rijen van Instellingen schemerden door de tekst.
    .sheet(isPresented: $achterkant) {
      AchterkantUitleg().groeitUit("snel", in: groei).presentationDetents([.medium]).presentationBackground(Color(.systemBackground))
    }
#if MELO_WHATSAPP
    .sheet(isPresented: $whatsapp) { WhatsAppScherm().groeitUit("whatsapp", in: groei) }
#endif
    .confirmationDialog(L("Wat wil je wissen?", "What do you want to delete?", "Was möchtest du löschen?"), isPresented: $vraagWissen, titleVisibility: .visible) {
      if !bewaard.lijst.isEmpty || !bewaard.mappen.isEmpty {
        Button(L("Alle gesprekken", "All chats", "Alle Gespräche"), role: .destructive) { volgende { vraagWis = true } }
          .accessibilityIdentifier("gesprekkenWissen")
      }
      Button(L("Alle gegevens", "All data", "Alle Daten"), role: .destructive) { volgende { vraagGegevens = true } }
        .accessibilityIdentifier("gegevensWissen")
    }
    .confirmationDialog(L("Alle gesprekken en mappen wissen?", "Delete all chats and folders?", "Alle Gespräche und Ordner löschen?"), isPresented: $vraagWis, titleVisibility: .visible) {
      Button(L("Wis alles", "Delete all", "Alles löschen"), role: .destructive) { bewaard.wisAlles() }
    } message: {
      Text(L("Ze staan alleen op deze iPhone. Er is geen kopie.", "They are only on this iPhone. There is no copy.", "Sie sind nur auf diesem iPhone. Es gibt keine Kopie."))
    }
    .confirmationDialog(L("Alle gegevens wissen?", "Delete all data?", "Alle Daten löschen?"), isPresented: $vraagGegevens, titleVisibility: .visible) {
      Button(L("Wis alles", "Delete everything", "Alles löschen"), role: .destructive) {
        Task { if await GegevensWissen.alles() { dismiss() } }
      }
    } message: {
      // WhatsApp alleen noemen als het in de bouw zit (15 nov, App Review 2.3.1: geen functies noemen die er niet zijn).
#if MELO_WHATSAPP
      Text(L("Alles wat Melo van je bewaart gaat van deze iPhone af: gesprekken, Over jou, papieren, taken, WhatsApp en je instellingen. Er is geen kopie. Daarna begint Melo opnieuw.",
             "Everything Melo keeps about you is removed from this iPhone: chats, About you, papers, tasks, WhatsApp and your settings. There is no copy. Melo then starts fresh.",
             "Alles, was Melo über dich speichert, wird von diesem iPhone entfernt: Gespräche, Über dich, Papiere, Aufgaben, WhatsApp und deine Einstellungen. Es gibt keine Kopie. Danach fängt Melo neu an."))
#else
      Text(L("Alles wat Melo van je bewaart gaat van deze iPhone af: gesprekken, Over jou, papieren, taken en je instellingen. Er is geen kopie. Daarna begint Melo opnieuw.",
             "Everything Melo keeps about you is removed from this iPhone: chats, About you, papers, tasks and your settings. There is no copy. Melo then starts fresh.",
             "Alles, was Melo über dich speichert, wird von diesem iPhone entfernt: Gespräche, Über dich, Papiere, Aufgaben und deine Einstellungen. Es gibt keine Kopie. Danach fängt Melo neu an."))
#endif
    }
  }

  /// De tweede vraag pas als de eerste keuze weg is: twee confirmationDialogs direct na elkaar slaat iOS soms over.
  private func volgende(_ doe: @escaping () -> Void) {
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: doe)
  }

  // MARK: groepen en pagina's

  /// Een groep in de lijst: rond icoon, naam, één woord rechts en een pijltje; opent de pagina.
  private func groep(_ p: InstPagina, _ icoon: String, _ tint: Color, _ titel: String, _ waarde: String?) -> some View {
    NavigationLink(value: p) {
      InstRijInhoud(icoon: icoon, tint: tint, titel: titel, waarde: waarde) { InstPijl() }
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier("groep-" + String(describing: p))
    .groeiBron(p, in: groei, hoek: 12)
  }

  @ViewBuilder private func pagina(_ p: InstPagina) -> some View {
    switch p {
    case .regels:
      RegelsScherm()
    case .beginscherm:
      BeginschermInstellingen()
    case .toestemmingen:
      GeefToegang(vanInstellingen: true) { if !pad.isEmpty { pad.removeLast() } }
    case .privacy:
      InstPaginaScherm(titel: L("Privacy", "Privacy", "Datenschutz")) {
        InstKaart(voet: L("Gesprekken en foto's blijven versleuteld op deze iPhone. Niet in iCloud en niet bij Kamelo.",
                          "Chats and photos stay encrypted on this iPhone. Not in iCloud and not with Kamelo.",
                          "Gespräche und Fotos bleiben verschlüsselt auf diesem iPhone. Nicht in iCloud und nicht bei Kamelo.")) {
          InstSchakelRij(icoon: "bubble.left.and.bubble.right.fill", tint: InstKleur.blauw,
                         titel: L("Gesprekken bewaren", "Keep chats", "Gespräche speichern"),
                         // Sinds 8 nov ook de foto's die je meestuurt (keuze van de maker): dat staat in de regel onder de groep.
                         uitleg: L("Met de foto's die je meestuurt. Versleuteld, alleen op deze iPhone.", "Including photos you send. Encrypted, only on this iPhone.", "Mit den Fotos, die du mitschickst. Verschlüsselt, nur auf diesem iPhone."),
                         aan: $bewaren)
            .functieTip(.bewaren)   // App/FunctieTips.swift
            .rondleidingDoel(.bewaren)
          // Wissen (9 nov: één rij, pas in de keuze daaronder de twee rode knoppen, elk met nog een bevestiging).
          InstPijlRij(icoon: "trash.fill", tint: InstKleur.blauw, titel: L("Wissen", "Delete", "Löschen"),
                      uitleg: L("Gesprekken of al je gegevens van deze iPhone halen.", "Remove chats or all your data from this iPhone.", "Gespräche oder alle Daten von diesem iPhone entfernen.")) { vraagWissen = true }
            .accessibilityIdentifier("wissen")
            .functieTip(.wissen)
        }
        // Je ritme (18 nov, Gedeeld/Patronen.swift): alleen wat voor soort vraag en wanneer, op deze iPhone.
        InstKaart(voet: L("Melo onthoudt alleen wat voor vraag je stelde en wanneer, nooit de tekst. Op deze iPhone. Uitzetten wist het.",
                          "Melo only remembers what kind of question you asked and when, never the text. On this iPhone. Turning it off deletes it.",
                          "Melo merkt sich nur, welche Art Frage du wann gestellt hast, nie den Text. Auf diesem iPhone. Ausschalten löscht es.")) {
          InstSchakelRij(icoon: "clock.arrow.circlepath", tint: InstKleur.blauw,
                         titel: L("Melo leert je ritme", "Melo learns your rhythm", "Melo lernt deinen Rhythmus"),
                         uitleg: L("Een voorstel op het moment dat je het meestal vraagt.", "A suggestion at the moment you usually ask.", "Ein Vorschlag zu dem Zeitpunkt, an dem du meistens fragst."),
                         aan: $patronenAan)
            .onChange(of: patronenAan) { _, aan in if !aan { Patronen.gedeeld.wis(); Automatiseren.gedeeld.wis() } }
        }
        // iCloud-sync (12 nov, App/ICloudSync.swift): standaard uit, geheugen en Melo-map, nooit gesprekken.
        ICloudSyncKaart()
      }
    case .ai:
      InstPaginaScherm(titel: "AI") {
        InstKaart(voet: L("Werkt ook zonder internet.", "Works offline too.", "Geht auch ohne Internet.")) {
          // Zonder Apple Intelligence het kleine model (KleinModel.swift): dan zeggen we dat, niet "de AI van Apple".
          InstRij(icoon: "cpu", tint: InstKleur.blauw, titel: L("Je vragen", "Your questions", "Deine Fragen"),
                  uitleg: KleinModel.eigen(AIStand.nu)
                    ? L("\(KleinModel.naam) rekent op deze iPhone.", "\(KleinModel.naam) works it out on this iPhone.", "\(KleinModel.naam) rechnet auf diesem iPhone.")
                    : L("De AI van Apple rekent op deze iPhone.", "Apple’s AI works it out on this iPhone.", "Die KI von Apple rechnet auf diesem iPhone."),
                  waarde: KleinModel.eigen(AIStand.nu) ? KleinModel.naam : "Apple") { EmptyView() }
          // Moeilijke vragen naar Gemma 4 E4B op dit toestel (29 okt, GrootModel.swift en Router.swift).
          if GrootModel.past && !(KleinModel.groot && KleinModel.eigen(AIStand.nu)) { SlimmerRij(model: groot) }
          // Spraak en plaatjes: grotere modellen pas na een tik op Haal op, met de grootte erbij (App Review 4.2.3(ii), 10 nov).
          if VozOor.kentTaal { SpraakModelRij() }
          if EigenBeeld.past { BeeldModelRij(model: beeld) }
          // Wiskunde (Phi-4-mini-reasoning, optioneel) en Herkennen (EmbeddingGemma, altijd aan), App/Specialisten.swift, 10 nov.
          if GrootModel.past { WiskundeRij() }
          HerkennenRij()
        }
        // De takenmotor (12 nov, proef): Melo maakt een opdracht af (afspraak, herinnering, concept, Mee bezig, Opdracht), elke
        // actie pas na Doe het. Alleen met het eigen model (Gemma 4 E4B).
        InstKaart(voet: L("Elke actie zie je eerst op een kaart, en gebeurt pas als je op Ja tikt. Je vragen bewaren gaat nergens heen; uitzetten wist ze.",
                          "You see every action on a card first, and it only happens when you tap Yes. Keeping your questions sends nothing anywhere; turning it off deletes them.",
                          "Jede Aktion siehst du zuerst auf einer Karte, und sie passiert erst, wenn du auf Ja tippst. Deine Fragen bleiben auf dem Gerät; Ausschalten löscht sie.")) {
          InstSchakelRij(icoon: "checklist", tint: InstKleur.blauw,
                         titel: L("Melo doet het voor je (proef)", "Melo does it for you (test)", "Melo erledigt es für dich (Test)"),
                         uitleg: L("Afspraken, herinneringen, concepten en Mee bezig. Werkt met \(KleinModel.naam).", "Events, reminders, drafts and In progress. Works with \(KleinModel.naam).", "Termine, Erinnerungen, Entwürfe und In Arbeit. Mit \(KleinModel.naam)."),
                         aan: $takenmotor)
          if takenmotor {
            InstSchakelRij(icoon: "text.badge.checkmark", tint: InstKleur.blauw,
                           titel: L("Bewaar mijn vragen voor de meetset", "Keep my questions for testing", "Meine Fragen für Tests behalten"),
                           uitleg: L("Alleen op deze iPhone, met de taak die Melo koos.", "Only on this iPhone, with the task Melo picked.", "Nur auf diesem iPhone, mit der Aufgabe, die Melo gewählt hat."),
                           aan: $takenLog)
              .onChange(of: takenLog) { _, aan in if !aan { TaakLog.wis() } }
          }
        }
      }
    case .meldingen:
      InstPaginaScherm(titel: L("Meldingen", "Notifications", "Mitteilungen")) {
        InstKaart(voet: L("Bij Vluchten gaat alleen het vluchtnummer naar Schiphol (via Kamelo) en adsb.lol, bij een trein alleen de stationscode naar NS.",
                          "For Flights only the flight number goes to Schiphol (via Kamelo) and adsb.lol; for a train only the station code goes to NS.",
                          "Bei Flügen geht nur die Flugnummer an Schiphol (über Kamelo) und adsb.lol, bei einem Zug nur der Bahnhofscode an NS.")) { MeldingenTab() }
      }
    case .stem:
      InstPaginaScherm(titel: L("Stem en spraak", "Voice and speech", "Stimme und Sprache")) {
        InstKaart { praten }
      }
    case .over:
      InstPaginaScherm(titel: L("Over Melo", "About Melo", "Über Melo")) {
        InstKaart { over }
        InstKaart { MeldenRij() }   // 28 nov: Probleem melden (App/MuseInstellingen.swift)
#if MELO_UITNODIGEN
        InstKaart { UitnodigenRijen() }   // 28 nov: stap 16, alleen met de vlag
#endif
        // Alleen het nummer, klein en grijs onderaan (31 okt: "in grijs, beetje transparant gwn 1.1").
        Text("Melo " + versie).font(.system(size: meeschalend(15))).foregroundStyle(.tertiary)
          .frame(maxWidth: .infinity).padding(.top, Ruimte.sectie)
          .accessibilityIdentifier("versie")
      }
    case .stemKiezer:
      StemKiezer()
    }
  }

  /// Verbindingen (29 okt: "alleen whatsapp bij verbindingen zetten en als je daarop klikt dan vraagt ie voor een
  /// upgrade"). Zoeken op het web, Let op botsingen en Agenda en Herinneringen staan hier niet meer: zoeken en botsingen
  /// staan vanzelf aan (Zoeken.standaard, Voorstellen.standaard) en iOS vraagt zelf om je agenda.
  private var verbindingen: some View {
    InstPijlRij(icoon: "message.fill", tint: InstKleur.groen, titel: "WhatsApp",
                waarde: whatsappGekoppeld ? L("Gekoppeld", "Linked", "Verknüpft") : L("Met Upgrade", "With Upgrade", "Mit Upgrade")) { whatsappTik() }
      .accessibilityIdentifier("whatsapp")
      .groeiBron("whatsapp", in: groei, hoek: 12)
      .functieTip(.whatsapp)
  }

  private var whatsappGekoppeld: Bool {
#if MELO_WHATSAPP
    wa.gekoppeld
#else
    false
#endif
  }

  /// WhatsApp hoort bij Upgrade: zonder Plus eerst het scherm om te upgraden, met Plus de koppeling.
  private func whatsappTik() {
#if MELO_WHATSAPP
    if plus.actief || wa.gekoppeld { whatsapp = true; return }
#endif
    plusVan = "whatsapp"; plusOpen = true
  }

  private var upgrade: some View {
    VStack(spacing: 0) {
      // Review 9 nov: overal "Melo Pro" (was Plus), in de rij van de nieuwe Instellingen.
      InstPijlRij(icoon: "star.fill", tint: InstKleur.amber, titel: "Melo Pro",
                  waarde: plus.actief ? L("Aan", "On", "Aktiv") : nil) { plusVan = "pro"; plusOpen = true }
        .accessibilityIdentifier("plus")
        .groeiBron("pro", in: groei, hoek: 12)
        .functieTip(.pro)
      NavigationLink { MijnPapierenScherm().groeitUit("papieren", in: groei) } label: {
        InstRijInhoud(icoon: "doc.text.fill", tint: InstKleur.amber, titel: L("Mijn papieren", "My papers", "Meine Papiere"),
                      uitleg: L("Brieven en uitslagen, achter Face ID.", "Letters and results, behind Face ID.", "Briefe und Befunde, hinter Face ID.")) { InstPijl() }
      }
      .buttonStyle(.plain)
      .groeiBron("papieren", in: groei, hoek: 12)
      .functieTip(.papieren)
      // Mijn mappen (11 nov): zoeken in je eigen mappen en de Melo-map in Bestanden. Gratis.
      NavigationLink { MijnMappenScherm().groeitUit("mappen", in: groei) } label: {
        InstRijInhoud(icoon: "folder.fill", tint: InstKleur.teal, titel: L("Mijn mappen", "My folders", "Meine Ordner"),
                      uitleg: L("Melo zoekt in je mappen, op je iPhone.", "Melo searches your folders, on your iPhone.", "Melo sucht in deinen Ordnern.")) { InstPijl() }
      }
      .buttonStyle(.plain)
      .groeiBron("mappen", in: groei, hoek: 12)
      // Mac koppelen (17 nov, App/MacKoppelScherm.swift): één scan, daarna praten ze rechtstreeks via je wifi.
      NavigationLink { MacKoppelScherm() } label: {
        InstRijInhoud(icoon: "laptopcomputer", tint: InstKleur.teal, titel: L("Mac koppelen", "Pair Mac", "Mac koppeln"),
                      uitleg: L("Taken doen op je Mac, met één scan.", "Do tasks on your Mac, with one scan.", "Aufgaben auf deinem Mac, mit einem Scan.")) { InstPijl() }
      }
      .buttonStyle(.plain)
      .accessibilityIdentifier("instMacKoppelen")
    }
  }

  private var praten: some View {
    VStack(spacing: 0) {
      // Antwoorden voorlezen (9 nov laat): standaard uit. Praten met Melo (de golf) antwoordt altijd hardop, los hiervan.
      // De rij Stem staat sinds 10 nov altijd hier (ook met voorlezen uit): het gesprek spreekt ook, en de natuurlijke stem
      // (Supertonic) haal je daar op.
      VStack(spacing: 0) {
        InstSchakelRij(icoon: "speaker.wave.2.fill", tint: InstKleur.groen,
                       titel: L("Antwoorden voorlezen", "Read answers aloud", "Antworten vorlesen"),
                       uitleg: L("Melo leest elk antwoord hardop voor.", "Melo reads every answer out loud.", "Melo liest jede Antwort laut vor."),
                       aan: $voorlezen)
          .accessibilityIdentifier("voorlezenSchakel")
        // De stem (Gedeeld/Stem.swift, App/StemKiezer.swift): rechts de stem van nu, een tik opent de lijst met alle stemmen.
        NavigationLink(value: InstPagina.stemKiezer) {
          InstRijInhoud(icoon: "waveform", tint: InstKleur.groen, titel: L("Stem", "Voice", "Stimme"), waarde: stemNaam) { InstPijl() }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("stem")
        .groeiBron(InstPagina.stemKiezer, in: groei, hoek: 12)
        .functieTip(.stem)
      }
      .rondleidingDoel(.stem)
      .animation(Beweging.groei, value: voorlezen)
      // Doorpraten met het scherm uit (8 nov): Melo luistert verder als je de iPhone op slot zet. Met deze schakelaar zegt
      // Melo dat één keer per gesprek hardop. Standaard uit.
      InstSchakelRij(icoon: "lock.fill", tint: InstKleur.groen,
                     titel: L("Zeg het bij vergrendelen", "Say it when locking", "Beim Sperren ansagen"),
                     uitleg: L("Melo praat door met het scherm uit. Aan: Melo zegt dan één keer \"Ik luister verder\".",
                               "Melo keeps talking with the screen off. On: Melo says \"I'm still listening\" once.",
                               "Melo spricht bei ausgeschaltetem Bildschirm weiter. An: Melo sagt einmal \"Ich höre weiter zu\"."),
                     aan: $zinBijSlot)
        .accessibilityIdentifier("zinBijSlot")
    }
  }

  private var over: some View {
    VStack(spacing: 0) {
      // Het privacybeleid moet ook in de app te vinden zijn (App Review 5.1.1(i)). Opent Safari.
      Link(destination: privacyBeleid) {
        InstRijInhoud(icoon: "hand.raised.fill", tint: InstKleur.oranje, titel: L("Privacybeleid", "Privacy policy", "Datenschutzerklärung")) {
          Image(systemName: "arrow.up.right").font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(Color(.tertiaryLabel))
        }
      }
      .buttonStyle(.plain)
      .accessibilityIdentifier("privacybeleid")
      // Licenties (10 nov, stem-supertonic): Supertonic (MIT + OpenRAIL-M) en ONNX Runtime (MIT) vragen dat hun licentie met
      // de app meegaat; OpenRAIL-M wil ook dat je de gebruiksregels ziet. App/Licenties.txt.
      NavigationLink { Licenties().groeitUit("licenties", in: groei) } label: {
        InstRijInhoud(icoon: "doc.plaintext.fill", tint: InstKleur.oranje, titel: L("Licenties", "Licences", "Lizenzen")) { InstPijl() }
      }
      .buttonStyle(.plain)
      .accessibilityIdentifier("licenties")
      .groeiBron("licenties", in: groei, hoek: 12)
    }
  }

  /// De naam rechts in de rij Stem: de natuurlijke stem als die aan staat, anders die van Apple.
  static func stemNaamNu() -> String? {
    let taal = Spraak.taal.identifier
    if Spreekstem.actief(taal: taal) { return Spreekstem.naam(Spreekstem.stem) }
    return Stem.beste(taal)?.name
  }
}

/// Melo meldt zich uit zichzelf (8 nov, App/Proactief.swift, App/VluchtKaart.swift). Elk onderdeel een eigen schakelaar.
/// Aanzetten vraagt pas dan om meldingen, agenda en locatie.
struct MeldingenTab: View {
  @AppStorage(ProactiefInstelling.dagstart) private var dagstart = false
  @AppStorage(ProactiefInstelling.uur) private var uur = 7
  @AppStorage(ProactiefInstelling.minuut) private var minuut = 30
  @AppStorage(ProactiefInstelling.regen) private var regen = false
  @AppStorage(ProactiefInstelling.vlucht) private var vlucht = true
  @ObservedObject private var vluchten = VluchtVolgen.gedeeld
  /// Thuis- en werkstation (keuze 5, 8 nov): voor de trein in je dag en "trein naar huis" in de chat.
  @State private var thuis = NS.thuis
  @State private var werk = NS.werk
  @State private var kiest: String?
  @AppStorage(NS.vertrekUurSleutel) private var vertrekUur = 8
  @AppStorage(NS.vertrekMinuutSleutel) private var vertrekMinuut = 0
  private var vertrek: Binding<Date> {
    Binding(get: { Calendar.current.date(bySettingHour: vertrekUur, minute: vertrekMinuut, second: 0, of: Date()) ?? Date() },
            set: { let c = Calendar.current.dateComponents([.hour, .minute], from: $0); vertrekUur = c.hour ?? 8; vertrekMinuut = c.minute ?? 0 })
  }

  private var tijd: Binding<Date> {
    Binding(get: { Calendar.current.date(bySettingHour: uur, minute: minuut, second: 0, of: Date()) ?? Date() },
            set: { let c = Calendar.current.dateComponents([.hour, .minute], from: $0); uur = c.hour ?? 7; minuut = c.minute ?? 30 })
  }

  var body: some View {
    VStack(spacing: 0) {
      VStack(spacing: 0) {
      // Je ochtend (18 nov, was Je dag): nu ook mail en pakketten, en per deel aan of uit (Gedeeld/Ochtend.swift).
      InstSchakelRij(icoon: "sun.max.fill", tint: InstKleur.teal, titel: L("Je ochtend", "Your morning", "Dein Morgen"),
                     uitleg: L("Niets te melden? Dan geen melding.", "Nothing to report? Then no notification.", "Nichts los? Dann keine Mitteilung."),
                     aan: $dagstart)
        .accessibilityIdentifier("dagstartSchakel")
        .functieTip(.jeDag)
      if dagstart {
        InstRij(icoon: "clock.fill", tint: InstKleur.teal, titel: L("Hoe laat", "What time", "Uhrzeit"), uitleg: nil) {
          DatePicker("", selection: tijd, displayedComponents: .hourAndMinute).labelsHidden()
        }
        ForEach(Ochtend.Deel.allCases, id: \.self) { OchtendDeelRij(deel: $0) }
      }
      }
      .rondleidingDoel(.jeDag)   // de rondleiding: schakelaar en tijd samen (App/Rondleiding.swift)
      InstSchakelRij(icoon: "cloud.rain.fill", tint: InstKleur.teal, titel: L("Regen", "Rain", "Regen"),
                     uitleg: L("Een melding als het binnen het uur gaat regenen en je de deur uit moet. Hooguit één per dagdeel.",
                               "A notification when rain starts within the hour and you have to go out. At most one per part of the day.",
                               "Eine Mitteilung, wenn es innerhalb einer Stunde regnet und du raus musst. Höchstens eine pro Tageszeit."),
                     aan: $regen)
        .accessibilityIdentifier("regenSchakel")
      InstSchakelRij(icoon: "airplane", tint: InstKleur.teal, titel: L("Vluchten", "Flights", "Flüge"),
                     uitleg: L("Na Volg op een vluchtkaart: een melding bij vertraging, gate, boarding, annulering en landing. Alleen het vluchtnummer gaat naar Schiphol (via Kamelo) en adsb.lol.",
                               "After Follow on a flight card: a notification for delays, gate, boarding, cancellation and landing. Only the flight number goes to Schiphol (via Kamelo) and adsb.lol.",
                               "Nach Folgen auf einer Flugkarte: eine Mitteilung bei Verspätung, Gate, Boarding, Annullierung und Landung. Nur die Flugnummer geht an Schiphol (über Kamelo) und adsb.lol."),
                     aan: $vlucht)
        .accessibilityIdentifier("vluchtSchakel")
      ForEach(vluchten.lijst, id: \.stand.nummer) { w in
        InstRij(icoon: "airplane.departure", tint: InstKleur.teal, titel: w.stand.nummer.naam,
                waarde: [w.stand.van, w.stand.naar].compactMap { $0 }.count == 2 ? "\(w.stand.van!) → \(w.stand.naar!)" : VluchtKaart.dag(w.stand.datum)) {
          Button(L("Stop", "Stop", "Stopp")) { vluchten.stop(w.stand.nummer) }.buttonStyle(RandKnop())
        }
      }
    }
    .sheet(isPresented: Binding(get: { kiest != nil }, set: { if !$0 { kiest = nil } })) {
      StationKiezer(titel: kiest == "thuis" ? L("Thuisstation", "Home station", "Heimatbahnhof") : L("Werkstation", "Work station", "Arbeitsbahnhof"),
                    wis: (kiest == "thuis" ? thuis : werk) == nil ? nil : {
                      if kiest == "thuis" { NS.thuis = nil; thuis = nil } else { NS.werk = nil; werk = nil }
                      kiest = nil
                      Task { await DagstartMelding.kijk(nu: Date()) }
                    }) { s in
        if kiest == "thuis" { NS.thuis = s; thuis = s } else { NS.werk = s; werk = s }
        kiest = nil
        Task { await DagstartMelding.kijk(nu: Date()) }
      }
      .presentationDetents([.large])
    }
    .onChange(of: dagstart) { _, aan in Task { if aan { await DagstartMelding.zetAan() } else { await DagstartMelding.kijk(nu: Date()) } } }
    .onChange(of: vertrekUur) { _, _ in Task { await DagstartMelding.kijk(nu: Date()) } }
    .onChange(of: vertrekMinuut) { _, _ in Task { await DagstartMelding.kijk(nu: Date()) } }
    .onChange(of: uur) { _, _ in Task { await DagstartMelding.kijk(nu: Date()); TakenLijst.gedeeld.plan() } }
    .onChange(of: minuut) { _, _ in Task { await DagstartMelding.kijk(nu: Date()); TakenLijst.gedeeld.plan() } }
    .onChange(of: regen) { _, aan in Task { if aan { await RegenWacht.zetAan() } else { TakenLijst.gedeeld.plan() } } }
    .onChange(of: vlucht) { _, _ in TakenLijst.gedeeld.plan() }
  }
}

extension MeldingenTab {
  /// Een station: een rij met de naam rechts (of "Kies"), een tik opent de lijst; daar staat ook Wis als er een gekozen is.
  @ViewBuilder fileprivate func stationRij(_ welk: String, _ titel: String, _ s: NS.VastStation?) -> some View {
    InstPijlRij(icoon: welk == "thuis" ? "house.fill" : "briefcase.fill", tint: InstKleur.teal, titel: titel,
                uitleg: welk == "thuis"
                  ? L("Voor de trein in je dag en \"trein naar huis\". Werkt met de NS-koppeling.", "For the train in your day and \"train home\". Works with the NS connection.", "Für den Zug in deinem Tag und \"Zug nach Hause\". Geht mit der NS-Verbindung.")
                  : L("Voor \"trein naar mijn werk\". Alleen de stationscode gaat naar NS, als je een trein vraagt.", "For \"train to work\". Only the station code goes to NS, when you ask for a train.", "Für \"Zug zur Arbeit\". Nur der Bahnhofscode geht an NS, wenn du nach einem Zug fragst."),
                waarde: s?.naam ?? L("Kies", "Choose", "Wählen")) { kiest = welk }
      .accessibilityIdentifier(welk == "thuis" ? "thuisstation" : "werkstation")
  }
}

/// Zoeken in de stationslijst van NS (NS.alleStations, een week bewaard), zoals NS.zoek: "utrecht c" geeft Utrecht Centraal.
struct StationKiezer: View {
  let titel: String
  /// Wis het gekozen station (9 nov: stond eerst als knop in de rij van Instellingen).
  var wis: (() -> Void)? = nil
  let kies: (NS.VastStation) -> Void
  @Environment(\.dismiss) private var weg
  @State private var tekst = ""
  @State private var lijst: [NS.Station] = []
  @State private var fout: String?
  @FocusState private var focus: Bool
  var body: some View {
    NavigationStack {
      VStack(alignment: .leading, spacing: 0) {
        HStack(spacing: Ruimte.bij) {
          Image(systemName: "magnifyingglass").foregroundStyle(.tertiary)
          TextField(L("Zoek een station", "Search a station", "Bahnhof suchen"), text: $tekst).focused($focus).autocorrectionDisabled()
            .accessibilityIdentifier("stationZoek")
        }
        .font(.system(size: meeschalend(17))).padding(.horizontal, 14).frame(height: 44)
        .background(Capsule().fill(Color(.tertiarySystemFill)))
        .padding(.horizontal, Ruimte.groep).padding(.vertical, Ruimte.groep)
        if let fout {
          Text(fout).font(.system(size: meeschalend(15))).foregroundStyle(.secondary).padding(.horizontal, Ruimte.groep)
        } else if lijst.isEmpty {
          ProgressView().frame(maxWidth: .infinity).padding(.top, Ruimte.sectie)
        }
        List(NS.zoekLijst(tekst, in: lijst), id: \.code) { s in
          Button { kies(NS.VastStation(code: s.code, naam: s.naam)) } label: {
            HStack { Text(s.naam).foregroundStyle(.primary); Spacer(); Text(s.code).font(.system(size: meeschalend(15))).foregroundStyle(.tertiary) }
          }
          .accessibilityIdentifier("station-" + s.code)
        }
        .listStyle(.plain)
      }
      .navigationTitle(titel).navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .topBarLeading) { Button(L("Annuleer", "Cancel", "Abbrechen")) { weg() } }
        if let wis { ToolbarItem(placement: .topBarTrailing) { Button(L("Wis", "Clear", "Löschen"), role: .destructive) { wis() }.accessibilityIdentifier("stationWis") } }
      }
    }
    .task {
      focus = true
      do { lijst = try await NS.alleStations() } catch { fout = Connectors.foutZin(.ns, fout: error) }
#if DEBUG
      if let z = Proef.waarde("-stationZoek") { tekst = z }
#endif
    }
  }
}

// MARK: de bouwstenen, zoals op de Mac (InstRij, RandKnop, RijSchakel)

/// De zes kameleontinten voor de ronde iconen in Instellingen: één tint per groep (9 nov: "zes kameleontinten"). Eerst
/// rustig (OKLCH L .58 C .14, zoals de kameleon in studio/remotion/src/woordwiel/Woordwiel.tsx); daarna "kleurtjes moeten wat
/// vibranter": OKLCH L ≈ .64 met zoveel kleur als sRGB toelaat (C .15–.20), blauw = het Melo-blauw. Wit erop ongeveer 3:1 of meer.
enum InstKleur {
  static let blauw = Color(hex: 0x1A8CFF)
  static let teal = Color(hex: 0x00A7A8)
  static let groen = Color(hex: 0x25AB3A)
  static let amber = Color(hex: 0xC57800)
  static let oranje = Color(hex: 0xE15F0A)
  static let roze = Color(hex: 0xE64887)
}

/// Een rond icoon in een kameleontint met een wit teken, zoals in het voorbeeld van 9 nov.
struct InstIcoon: View {
  let naam: String
  let tint: Color
  var body: some View {
    Image(systemName: naam).font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(.white)
      .frame(width: 34, height: 34).background(Circle().fill(tint))
      .accessibilityHidden(true)
  }
}

/// Het pijltje rechts in een rij die iets opent.
struct InstPijl: View {
  var body: some View {
    Image(systemName: "chevron.right").font(.system(size: meeschalend(14), weight: .semibold)).foregroundStyle(Color(.tertiaryLabel))
  }
}

/// Een kaart in Instellingen (9 nov laat, zoals iOS): rijen op een witte kaart met dunne lijnen ertussen, op grijs; optioneel een
/// grijs kopje erboven en één regel uitleg eronder.
struct InstKaart<Inhoud: View>: View {
  var kop: String? = nil
  var voet: String? = nil
  @ViewBuilder var inhoud: Inhoud
  var body: some View {
    VStack(alignment: .leading, spacing: Ruimte.bij) {
      if let kop {
        Text(kop).font(.system(size: meeschalend(15), weight: .medium)).foregroundStyle(Color(.secondaryLabel))
          .padding(.leading, Ruimte.groep).accessibilityAddTraits(.isHeader)
      }
      VStack(spacing: 0) {
        Group(subviews: inhoud) { rijen in
          ForEach(rijen) { r in
            r
            // De lijn begint waar de tekst begint: icoon (34) plus de ruimte erna.
            if r.id != rijen.last?.id { Divider().padding(.leading, 34 + Ruimte.groep) }
          }
        }
      }
      .padding(.horizontal, Ruimte.groep)
      .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
      if let voet {
        Text(voet).font(.system(size: meeschalend(15))).foregroundStyle(Color(.secondaryLabel))
          .fixedSize(horizontal: false, vertical: true).padding(.horizontal, Ruimte.groep)
      }
    }
    .padding(.top, Ruimte.sectie)
  }
}

/// Een subpagina van Instellingen: kaarten op grijs, de titel klein bovenin. In de rondleiding van de eerste start ligt die
/// hierover (App/Rondleiding.swift), en is Terug weg tot de rondleiding klaar is.
struct InstPaginaScherm<Inhoud: View>: View {
  let titel: String
  @ViewBuilder var inhoud: Inhoud
  @ObservedObject private var rondleiding = RondleidingStand.gedeeld
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) { inhoud }
        .buttonStyle(RandKnop())
        .padding(.horizontal, Ruimte.groep).padding(.bottom, Ruimte.los)
    }
    .scrollIndicators(.never)
    .scrollDisabled(rondleiding.fase == .instellingen)
    .background(Color(.systemGroupedBackground))
    .rondleiding(.instellingen)
    .tipFocusLaag()
    .navigationTitle(titel)
    .navigationBarTitleDisplayMode(.inline)
    .navigationBarBackButtonHidden(rondleiding.fase == .instellingen)
  }
}

/// Een groep in Instellingen: een klein grijs kopje, de rijen, en hooguit één regel uitleg eronder.
struct InstGroep<Inhoud: View>: View {
  let kop: String
  var voet: String? = nil
  @ViewBuilder var inhoud: Inhoud
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(kop).font(.system(size: meeschalend(14), weight: .medium)).foregroundStyle(Color(.secondaryLabel))
        .padding(.top, Ruimte.sectie).padding(.bottom, Ruimte.bij).accessibilityAddTraits(.isHeader)
      inhoud
      if let voet {
        Text(voet).font(.system(size: meeschalend(15))).foregroundStyle(Color(.secondaryLabel))
          .fixedSize(horizontal: false, vertical: true).padding(.top, Ruimte.bij)
      }
    }
  }
}

/// Een rij. Met een icoon (Instellingen sinds 9 nov): icoon, naam, rechts eventueel een korte waarde en een knop, geen lijn; de
/// uitleg gaat dan naar VoiceOver. Zonder icoon (Over jou): links de naam en wat het doet, rechts een knop, met een dunne lijn.
struct InstRij<Rechts: View>: View {
  var icoon: String? = nil
  var tint: Color = InstKleur.blauw
  let titel: String
  var uitleg: String? = nil
  var waarde: String? = nil
  @ViewBuilder var rechts: Rechts
  var body: some View {
    VStack(spacing: 0) {
      InstRijInhoud(icoon: icoon, tint: tint, titel: titel, uitleg: uitleg, waarde: waarde) { rechts }
      if icoon == nil { Divider() }
    }
  }
}

struct InstRijInhoud<Rechts: View>: View {
  var icoon: String? = nil
  var tint: Color = InstKleur.blauw
  let titel: String
  var uitleg: String? = nil
  var waarde: String? = nil
  var rood = false
  @ViewBuilder var rechts: Rechts
  var body: some View {
    if let icoon {
      HStack(alignment: .center, spacing: Ruimte.groep) {
        InstIcoon(naam: icoon, tint: tint)
        Text(titel).font(.system(size: meeschalend(16), weight: .medium)).foregroundStyle(rood ? Color.red : Color.primary)
          .fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: Ruimte.bij)
        if let waarde { Text(waarde).font(.system(size: meeschalend(15))).foregroundStyle(Color(.secondaryLabel)).lineLimit(1) }
        rechts
      }
      .padding(.vertical, Ruimte.bij)
      .frame(minHeight: 54)
      .contentShape(Rectangle())
      .accessibilityElement(children: .combine)
      .accessibilityHint(uitleg ?? "")
    } else {
      HStack(alignment: .center, spacing: Ruimte.groep) {
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          Text(titel).font(.system(size: meeschalend(16))).foregroundStyle(.primary)
          if let uitleg { Text(uitleg).font(.system(size: meeschalend(14))).foregroundStyle(Color(.secondaryLabel)).fixedSize(horizontal: false, vertical: true) }
        }
        Spacer(minLength: Ruimte.bij)
        rechts
      }
      .padding(.vertical, Ruimte.groep)
      .contentShape(Rectangle())
    }
  }
}

/// Een rij die iets opent: de hele rij is de knop, rechts een pijltje.
struct InstPijlRij: View {
  let icoon: String
  let tint: Color
  let titel: String
  var uitleg: String? = nil
  var waarde: String? = nil
  var rood = false
  let actie: () -> Void
  var body: some View {
    Button(action: actie) {
      InstRijInhoud(icoon: icoon, tint: tint, titel: titel, uitleg: uitleg, waarde: waarde, rood: rood) { InstPijl() }
    }
    .buttonStyle(.plain)
  }
}

/// Een rij met een schakelaar rechts.
struct InstSchakelRij: View {
  var icoon: String? = nil
  var tint: Color = InstKleur.blauw
  let titel: String
  var uitleg: String? = nil
  @Binding var aan: Bool
  var body: some View {
    InstRij(icoon: icoon, tint: tint, titel: titel, uitleg: uitleg) {
      Toggle(titel, isOn: $aan).labelsHidden().tint(Color(hex: 0x1A8CFF))
    }
  }
}

/// Een knop zoals bij ElevenLabs: wit, dunne rand, ronde hoeken.
struct RandKnop: ButtonStyle {
  @Environment(\.isEnabled) private var aan
  func makeBody(configuration c: Configuration) -> some View {
    c.label.font(.system(size: meeschalend(14), weight: .medium))
      .foregroundStyle(aan ? (c.role == .destructive ? Color.red : Color.primary) : Color.secondary.opacity(0.6))
      .padding(.horizontal, 14).frame(minHeight: 34)
      .background(Color(.systemBackground).opacity(c.isPressed ? 0.6 : 1), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
      .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.primary.opacity(c.isPressed ? 0.25 : 0.14)))
      .shadow(color: .black.opacity(0.04), radius: 1, y: 1)
      .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
  }
}

/// Nauwkeuriger spraak: Parakeet via Voz (VozOor.swift), 337 MB, pas na een tik. Tot dan luistert Apple.
private struct SpraakModelRij: View {
  @State private var bezig = VozOor.gedeeld.bezigMet
  @State private var klaar = VozOor.opgehaald
  var body: some View {
    InstRij(icoon: "waveform", tint: InstKleur.blauw, titel: L("Nauwkeuriger spraak", "More accurate speech", "Genauere Sprache"),
            uitleg: klaar ? L("Staat op dit toestel. Wat je zegt wordt hier op tekst gezet.", "On this device. What you say is turned into text here.", "Auf diesem Gerät. Was du sagst, wird hier zu Text.")
                          : L("Een spraakmodel dat beter verstaat wat je zegt, op dit toestel. Eén keer ophalen (\(VozOor.grootte)). Tot dan luistert Apple.",
                              "A speech model that better understands what you say, on this device. Download once (\(VozOor.grootte)). Until then Apple listens.",
                              "Ein Sprachmodell, das dich besser versteht, auf diesem Gerät. Einmal laden (\(VozOor.grootte)). Bis dahin hört Apple zu.")) {
      if klaar { EmptyView() }
      else if bezig { ProgressView() }
      else { Button(L("Haal op", "Download", "Laden")) { VozOor.gedeeld.haalOp(); bezig = true } }
    }
    .task(id: bezig) {
      while bezig { try? await Task.sleep(for: .seconds(2)); bezig = VozOor.gedeeld.bezigMet; klaar = VozOor.opgehaald }
    }
  }
}

/// Foto-echte plaatjes: het beeldmodel (EigenBeeld.swift, 3 GB), pas na een tik.
private struct BeeldModelRij: View {
  @ObservedObject var model: EigenBeeld
  var body: some View {
    InstRij(icoon: "photo", tint: InstKleur.blauw, titel: L("Foto-echte plaatjes", "Photorealistic pictures", "Fotorealistische Bilder"), uitleg: uitleg) {
      switch model.staat {
      case .nietOpgehaald, .fout:
        Button(L("Haal op", "Download", "Laden")) { model.haalOp() }
      case .ophalen(let d):
        Text("\(Int(d * 100))%").font(.system(size: meeschalend(14), weight: .medium)).monospacedDigit().foregroundStyle(.secondary)
      case .klaar:
        Button(L("Wis", "Remove", "Entfernen"), role: .destructive) { model.wis() }
      }
    }
  }
  private var uitleg: String {
    switch model.staat {
    case .nietOpgehaald: L("Een beeldmodel voor foto-echte plaatjes, op dit toestel. Eén keer ophalen (3 GB, het liefst via wifi).",
                           "A picture model for photorealistic pictures, on this device. Download once (3 GB, preferably on Wi-Fi).",
                           "Ein Bildmodell für fotorealistische Bilder, auf diesem Gerät. Einmal laden (3 GB, am besten im WLAN).")
    case .ophalen: L("Ophalen…", "Downloading…", "Wird geladen…")
    case .klaar: L("Staat op dit toestel. Werkt ook zonder internet.", "On this device. Works offline too.", "Auf diesem Gerät. Geht auch ohne Internet.")
    case .fout(let f): f
    }
  }
}

/// Slimmer bij moeilijke vragen: Gemma 4 E4B ophalen (één keer, 5,2 GB), de voortgang, en weer weghalen.
private struct SlimmerRij: View {
  @ObservedObject var model: GrootModel
  var body: some View {
    InstRij(icoon: "sparkles", tint: InstKleur.blauw, titel: L("Melo slimmer maken", "Make Melo smarter", "Melo klüger machen"), uitleg: uitleg) {
      switch model.staat {
      case .nietOpgehaald, .fout:
        Button(L("Haal op", "Download", "Laden")) { model.haalOp() }
      case .ophalen(let d):
        Text("\(Int(d * 100))%").font(.system(size: meeschalend(14), weight: .medium)).monospacedDigit().foregroundStyle(.secondary)
      case .laden, .klaar:
        Button(L("Wis", "Remove", "Entfernen"), role: .destructive) { model.wis() }
      }
    }
  }
  private var uitleg: String {
    switch model.staat {
    case .nietOpgehaald where GrootModel.zelf:
      L("Melo wordt slimmer bij brieven, contracten en lastige vragen. Dat gebeurt vanzelf via wifi.",
        "Melo gets smarter at letters, contracts and hard questions. It happens by itself on Wi-Fi.",
        "Melo wird klüger bei Briefen, Verträgen und schweren Fragen. Das passiert von selbst im WLAN.")
    case .nietOpgehaald: L("Melo wordt slimmer bij brieven, contracten en lastige vragen. Eén keer ophalen (\(GrootModel.grootte)), het liefst via wifi.",
                           "Melo gets smarter at letters, contracts and hard questions. One download (\(GrootModel.grootte)), preferably on Wi-Fi.",
                           "Melo wird klüger bei Briefen, Verträgen und schweren Fragen. Einmal laden (\(GrootModel.grootte)), am besten im WLAN.")
    case .ophalen: model.nogSeconden.map { L("Ophalen, nog ongeveer \(max(1, $0 / 60)) min.", "Downloading, about \($0 / 60 + 1) min left.", "Wird geladen, noch etwa \($0 / 60 + 1) Min.") } ?? L("Ophalen…", "Downloading…", "Wird geladen…")
    case .fout(let f): f
    case .laden, .klaar: L("Staat op dit toestel. Moeilijke vragen gaan naar \(GrootModel.naam); de rest blijft snel.", "On this device. Hard questions go to \(GrootModel.naam); everything else stays fast.", "Auf diesem Gerät. Schwere Fragen gehen an \(GrootModel.naam); der Rest bleibt schnell.")
    }
  }
}

/// Hoe je "Vraag Melo" op de Actieknop zet (iPhone 15 Pro en nieuwer, 31 okt) of op twee tikken op de achterkant (30 okt).
/// Een app mag dit niet zelf instellen.
struct AchterkantUitleg: View {
  @Environment(\.dismiss) private var dismiss
  /// Heeft deze iPhone een Actieknop? iPhone 15 Pro en Pro Max (iPhone16,1 en 16,2) en alles vanaf de iPhone 16 (iPhone17,x en
  /// hoger). Geen API voor; het toesteltype zegt het.
  static let actieknop: Bool = {
    var u = utsname(); uname(&u)
    let machine: String = withUnsafeBytes(of: &u.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    let id = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] ?? machine
    guard id.hasPrefix("iPhone"), let komma = id.firstIndex(of: ","),
          let groot = Int(id.dropFirst(6).prefix(upTo: komma)), let klein = Int(id[id.index(after: komma)...]) else { return false }
    return groot >= 17 || (groot == 16 && (klein == 1 || klein == 2))
  }()
  var body: some View {
    VStack(alignment: .leading, spacing: Ruimte.groep) {
      Text(L("Snel iets vragen", "Quick question", "Schnell fragen")).font(.system(size: meeschalend(24), weight: .semibold))
      SnelVragenStappen()
      Spacer(minLength: 0)
      Button(L("Open Instellingen", "Open Settings", "Einstellungen öffnen")) {
        if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) }
        dismiss()
      }
      .buttonStyle(RandKnop()).frame(maxWidth: .infinity)
    }
    .padding(.horizontal, Ruimte.groep).padding(.vertical, Ruimte.sectie)
  }

}

/// De stappen voor "Vraag Melo" op de Actieknop, of op twee tikken op de achterkant zonder Actieknop. In Instellingen
/// (AchterkantUitleg) en in de eerste start (Welkom.swift, 31 okt: "die actieknop moeten mensen in de onboarding al
/// set uppen"). Een app mag de Actieknop niet zelf instellen en geen Instellingen-pagina van iOS openen behalve die van Melo.
struct SnelVragenStappen: View {
  /// In de eerste start: kort, zonder de regel eronder.
  var kort = false
  var body: some View {
    VStack(alignment: .leading, spacing: Ruimte.groep) {
      if AchterkantUitleg.actieknop { actieknopStappen } else { achterkantStappen }
      praten
    }
  }
  /// Keuze 3 van de maker (8 nov) was "Praat met Melo" op de Actieknop. Sinds 3 dec alleen Vraag Melo ("zorg ervoor dat
  /// 'praat met melo' eruit gaat"); het doorlopende gesprek start je in Melo met de golf.
  @ViewBuilder private var praten: some View {
    if !kort { Text(L("Liever een heel gesprek? Tik in Melo op de golf: Melo luistert, antwoordt hardop en luistert weer, tot je stopt.",
                      "Rather have a whole conversation? Tap the wave in Melo: Melo listens, answers out loud and listens again until you stop.",
                      "Lieber ein ganzes Gespräch? Tippe in Melo auf die Welle: Melo hört zu, antwortet laut und hört wieder zu, bis du aufhörst."))
      .font(.system(size: meeschalend(15))).foregroundStyle(.secondary).accessibilityIdentifier("praatUitleg") }
  }
  @ViewBuilder private var actieknopStappen: some View {
    stap(1, L("Open Instellingen › Actieknop.", "Open Settings › Action Button.", "Öffne Einstellungen › Aktionstaste."))
    stap(2, L("Veeg naar Opdracht en kies Melo › Vraag Melo.", "Swipe to Shortcut and choose Melo › Ask Melo.", "Wische zu Kurzbefehl und wähle Melo › Frag Melo."))
    if !kort { Text(L("Houd daarna de Actieknop ingedrukt en zeg of typ je vraag. In het Dynamic Island zie je wat Melo doet, en het antwoord komt in het venster. De app opent niet.",
           "Then press and hold the Action button and say or type your question. The Dynamic Island shows what Melo is doing, and the answer appears in the window. The app doesn't open.",
           "Halte danach die Aktionstaste gedrückt und sprich oder tippe deine Frage. Die Dynamic Island zeigt, was Melo gerade tut, und die Antwort erscheint im Fenster. Die App öffnet sich nicht."))
      .font(.system(size: meeschalend(15))).foregroundStyle(.secondary) }
  }
  @ViewBuilder private var achterkantStappen: some View {
      stap(1, L("Open Instellingen › Toegankelijkheid › Aanraken › Tik op achterkant.", "Open Settings › Accessibility › Touch › Back Tap.", "Öffne Einstellungen › Bedienungshilfen › Tippen › Auf Rückseite tippen."))
      stap(2, L("Kies Dubbeltik en dan Vraag Melo.", "Choose Double Tap, then Ask Melo.", "Wähle Doppeltippen und dann Frag Melo."))
      if !kort { Text(L("Tik daarna twee keer op de achterkant en typ je vraag. Praten kan met de microfoon op het toetsenbord. Werkt ook met de meeste hoesjes.",
             "Then double-tap the back and type your question. To talk, use the microphone on the keyboard. Works with most cases.",
             "Danach zweimal auf die Rückseite tippen und deine Frage eingeben. Zum Sprechen das Mikrofon der Tastatur nutzen. Geht auch mit den meisten Hüllen."))
        .font(.system(size: meeschalend(15))).foregroundStyle(.secondary) }
  }
  private func stap(_ n: Int, _ tekst: String) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: Ruimte.groep) {
      Text("\(n)").font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(.white)
        .frame(width: 26, height: 26).background(Circle().fill(Color(hex: 0x1A8CFF)))
      Text(tekst).font(.system(size: meeschalend(16))).fixedSize(horizontal: false, vertical: true)
    }
  }
}

/// De licenties van wat Melo van anderen gebruikt (App/Licenties.txt), om te lezen.
struct Licenties: View {
  private let tekst = Bundle.main.url(forResource: "Licenties", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
  var body: some View {
    ScrollView {
      Text(tekst).font(.system(size: meeschalend(15), design: .monospaced)).textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading).padding(Ruimte.groep)
    }
    .navigationTitle(L("Licenties", "Licences", "Lizenzen"))
    .navigationBarTitleDisplayMode(.inline)
    .accessibilityIdentifier("licentiesScherm")
  }
}

/// Eén deel van Je ochtend aan of uit (18 nov, Gedeeld/Ochtend.swift). Standaard aan. Na een wijziging zet Melo de melding
/// van morgen opnieuw klaar.
struct OchtendDeelRij: View {
  let deel: Ochtend.Deel
  @AppStorage private var aan: Bool
  init(deel: Ochtend.Deel) { self.deel = deel; _aan = AppStorage(wrappedValue: true, deel.sleutel) }
  var body: some View {
    InstSchakelRij(icoon: nil, tint: InstKleur.teal, titel: deel.naam, uitleg: nil, aan: $aan)
      .accessibilityIdentifier("ochtendDeel." + deel.rawValue)
      .onChange(of: aan) { _, _ in Task { await DagstartMelding.kijk(nu: Date()) } }
  }
}
