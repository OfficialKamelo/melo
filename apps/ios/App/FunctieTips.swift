// Elke functie een eigen tip (9 nov 2026: "ja alle features moeten gewoon worden uitgelegd, in de app met tipkit").
// Eén tabel (Functie): per functie de plek (TipPlek), een kop, één zin en een icoon. De tip staat op de knop of kaart waar de
// functie zit, komt de eerste keer dat je die plek ziet (Tips.Event per plek, gedoneerd als het anker verschijnt) en gaat weg
// zodra je de functie gebruikt (tik op het anker) of de tip sluit. Rustig: per plek hooguit één tip tegelijk, op de volgorde
// van de tabel (de volgende pas als de vorige weg is, MeloTips.klaar), en pas na de tips van de eerste start (App/Tips.swift).
// De teksten staan ook in TIPS.md, zodat de maker ze kan lezen en aanpassen. Alles blijft op het toestel, zoals alle TipKit.
import SwiftUI
import TipKit

/// Waar een functie zit. Op één plek staat hooguit één tip tegelijk.
enum TipPlek: String {
  case chat, antwoord, menu, instellingen
  /// Een kaart in een antwoord: de tip staat in de pagina onder de kaart, niet als zwevende popover (12 nov: "de
  /// dingen van de recepten ... gaat nog niet goed"). Een popover op een rij kaarten die buiten het scherm doorloopt
  /// (recepten, plekken) hing over het antwoord, de gloed liep van het scherm af en scrollde niet mee.
  var isKaart: Bool { ![.chat, .antwoord, .menu, .instellingen].contains(self) }
  // Elke kaart in een antwoord is een eigen plek: de tip komt de eerste keer dat zo'n kaart verschijnt.
  case trein, vlucht, reis, recept, plaatje, plekken, open, verdeel, afspraak, route, contact, bestand, oefenen, plan, mail,
       woning, klaar
}

enum Functie: String, CaseIterable {
  // De chat (na de eerste start)
  case praat, menu
  // Onder een antwoord (alleen het laatste)
  case voorlezen, kopieer, duim, delen, opnieuw
  // Het menu (☰)
  case zoekGesprekken, artefacten, mappen, connectors, taken, instellingen
  // Instellingen
  case bewaren, wissen, whatsapp, pro, papieren, stem, snelVragen, jeDag
  // Kaarten in een antwoord
  case trein, vlucht, reis, recept, plaatje, plekken, open, verdeel, afspraak, route, contact, bestand, oefenen, plan, mail,
       woning, klaar
  // Nieuw in Melo (17 nov, NieuwInMelo.swift): hun tip komt pas na Laat zien.
  case herinneren, taalRegio, toestemmingen

  var plek: TipPlek {
    switch self {
    case .praat, .menu: .chat
    case .voorlezen, .kopieer, .duim, .delen, .opnieuw: .antwoord
    case .zoekGesprekken, .artefacten, .mappen, .connectors, .taken, .instellingen: .menu
    case .bewaren, .wissen, .whatsapp, .pro, .papieren, .stem, .snelVragen, .jeDag, .taalRegio, .toestemmingen: .instellingen
    case .herinneren: .chat
    case .trein: .trein
    case .vlucht: .vlucht
    case .reis: .reis
    case .recept: .recept
    case .plaatje: .plaatje
    case .plekken: .plekken
    case .open: .open
    case .verdeel: .verdeel
    case .afspraak: .afspraak
    case .route: .route
    case .contact: .contact
    case .bestand: .bestand
    case .oefenen: .oefenen
    case .plan: .plan
    case .mail: .mail
    case .woning: .woning
    case .klaar: .klaar
    }
  }

  /// De functie vóór deze op dezelfde plek: deze tip pas als die weg is.
  var vorige: Functie? {
    let rij = Functie.allCases.filter { $0.plek == plek }
    guard let i = rij.firstIndex(of: self), i > 0 else { return nil }
    return rij[i - 1]
  }

  var icoon: String {
    switch self {
    case .praat: "waveform"
    case .menu: "line.3.horizontal"
    case .voorlezen: "speaker.wave.2"
    case .kopieer: "doc.on.doc"
    case .duim: "hand.thumbsup"
    case .delen: "square.and.arrow.up"
    case .opnieuw: "arrow.clockwise"
    case .zoekGesprekken: "magnifyingglass"
    case .artefacten: "books.vertical"
    case .mappen: "folder"
    case .connectors: "point.3.connected.trianglepath.dotted"
    case .taken: "clock"
    case .instellingen: "gearshape"
    case .bewaren: "bubble.left.and.bubble.right"
    case .wissen: "trash"
    case .whatsapp: "message"
    case .pro: "star"
    case .papieren: "doc.text"
    case .stem: "person.wave.2"   // niet dezelfde golf als Praat met Melo (tipreview 12 nov)
    case .snelVragen: "bolt"
    case .jeDag: "sun.max"
    case .trein: "tram"
    case .vlucht: "airplane"
    case .reis: "suitcase"
    case .recept: "fork.knife"
    case .plaatje: "photo"
    case .plekken: "mappin.and.ellipse"
    case .open: "clock.badge.checkmark"
    case .verdeel: "slider.horizontal.3"
    case .afspraak: "calendar"
    case .route: "map"
    case .contact: "person.crop.circle"
    case .bestand: "doc"
    case .oefenen: "checkmark.circle"
    case .plan: "list.bullet.clipboard"
    case .mail: "envelope"
    case .woning: "house"
    case .klaar: "checkmark.seal"
    case .herinneren: "bell"
    case .taalRegio: "globe"
    case .toestemmingen: "checkmark.shield"
    }
  }

  /// Kop (1-3 woorden) en hooguit één korte regel (NL, EN, DE); nil = alleen de kop (9 nov: "minder tekst in de vakken
  /// en heel duidelijk"). Zelfde teksten als TIPS.md.
  var tekst: (kop: String, zin: String?) {
    switch self {
    case .praat: (L("Praat met Melo", "Talk to Melo", "Sprich mit Melo"), L("Melo antwoordt hardop.", "Melo answers out loud.", "Melo antwortet laut."))
    case .menu: (L("Menu", "Menu", "Menü"), L("Gesprekken, taken en mappen.", "Chats, tasks and folders.", "Gespräche, Aufgaben und Ordner."))
    case .voorlezen: (L("Voorlezen", "Read aloud", "Vorlesen"), L("Melo leest het hardop voor.", "Melo reads it out loud.", "Melo liest es laut vor."))
    case .kopieer: (L("Kopieer", "Copy", "Kopieren"), nil)
    case .duim: (L("Goed of niet", "Good or not", "Gut oder nicht"), L("Melo leert ervan, op je iPhone.", "Melo learns from it, on your iPhone.", "Melo lernt daraus, auf deinem iPhone."))
    case .delen: (L("Deel", "Share", "Teilen"), nil)
    case .opnieuw: (L("Opnieuw", "Retry", "Nochmal"), L("Een nieuw antwoord.", "A new answer.", "Eine neue Antwort."))
    case .zoekGesprekken: (L("Zoek", "Search", "Suchen"), L("Vind een oud gesprek terug.", "Find an old chat.", "Finde ein altes Gespräch."))
    case .artefacten: (L("Artefacten", "Artifacts", "Artefakte"), L("Alles wat Melo voor je maakte.", "Everything Melo made for you.", "Alles, was Melo für dich machte."))
    case .mappen: (L("Mappen", "Folders", "Ordner"), L("Gesprekken bij elkaar.", "Chats together.", "Gespräche zusammen."))
    case .connectors: (L("Koppelingen", "Connections", "Verbindungen"), L("Koppel Agenda, Mail en meer.", "Connect Calendar, Mail and more.", "Verbinde Kalender, Mail und mehr."))
    case .taken: (L("Taken", "Tasks", "Aufgaben"), L("Melo doet iets op een vast moment.", "Melo does something at a set time.", "Melo erledigt etwas zur festen Zeit."))
    case .instellingen: (L("Instellingen", "Settings", "Einstellungen"), L("Stem, meldingen en je gegevens.", "Voice, notifications and your data.", "Stimme, Mitteilungen und deine Daten."))
    case .bewaren: (L("Gesprekken bewaren", "Keep chats", "Gespräche speichern"), L("Versleuteld, alleen op je iPhone.", "Encrypted, only on your iPhone.", "Verschlüsselt, nur auf deinem iPhone."))
    case .wissen: (L("Wissen", "Delete", "Löschen"), L("Gesprekken of alles weg.", "Remove chats or everything.", "Gespräche oder alles weg."))
    case .whatsapp: (L("WhatsApp", "WhatsApp", "WhatsApp"), L("Melo ook in WhatsApp.", "Melo in WhatsApp too.", "Melo auch in WhatsApp."))
    case .pro: (L("Melo Pro", "Melo Pro", "Melo Pro"), L("Wat Pro extra kan.", "What Pro adds.", "Was Pro zusätzlich kann."))
    case .papieren: (L("Mijn papieren", "My papers", "Meine Papiere"), L("Je brieven, achter Face ID.", "Your letters, behind Face ID.", "Deine Briefe, hinter Face ID."))
    case .stem: (L("Stem", "Voice", "Stimme"), L("Kies hoe Melo klinkt.", "Choose how Melo sounds.", "Wähle, wie Melo klingt."))
    case .snelVragen: (L("Snel vragen", "Quick ask", "Schnell fragen"), L("Melo op je Actieknop.", "Melo on your Action button.", "Melo auf deiner Aktionstaste."))
    case .jeDag: (L("Je dag", "Your day", "Dein Tag"), L("Elke ochtend je afspraken en het weer.", "Your events and weather every morning.", "Jeden Morgen Termine und Wetter."))
    case .trein: (L("Treinen", "Trains", "Züge"), L("Tik voor een herinnering.", "Tap for a reminder.", "Tippe für eine Erinnerung."))
    case .vlucht: (L("Je vlucht", "Your flight", "Dein Flug"), L("Tik Volg voor meldingen.", "Tap Follow for updates.", "Tippe Folgen für Updates."))
    case .reis: (L("Je reis", "Your trip", "Deine Reise"), L("Melo zet het klaar, jij boekt.", "Melo sets it up, you book.", "Melo bereitet vor, du buchst."))
    case .recept: (L("Recept", "Recipe", "Rezept"), L("Tik voor het hele recept.", "Tap for the full recipe.", "Tippe für das ganze Rezept."))
    case .plaatje: (L("Plaatje", "Image", "Bild"), L("Gemaakt op je iPhone.", "Made on your iPhone.", "Auf deinem iPhone gemacht."))
    case .plekken: (L("Plekken", "Places", "Orte"), L("Tik voor route of nummer.", "Tap for directions or number.", "Tippe für Route oder Nummer."))
    case .open: (L("Openingstijden", "Opening hours", "Öffnungszeiten"), L("Nu open, en tot hoe laat.", "Open now, and until when.", "Jetzt offen, und bis wann."))
    case .verdeel: (L("Verdelen", "Split", "Aufteilen"), L("Schuif om anders te verdelen.", "Slide to split differently.", "Schieb, um anders aufzuteilen."))
    case .afspraak: (L("Afspraken", "Appointments", "Termine"), L("Tik om in je agenda te zetten.", "Tap to add to your calendar.", "Tippe für deinen Kalender."))
    case .route: (L("Route", "Directions", "Route"), L("Opent in Kaarten.", "Opens in Maps.", "Öffnet in Karten."))
    case .contact: (L("Contact", "Contact", "Kontakt"), L("Bel of app met één tik.", "Call or message in one tap.", "Anrufen oder schreiben mit einem Tipp."))
    case .bestand: (L("Bestand", "File", "Datei"), L("Gemaakt op je iPhone.", "Made on your iPhone.", "Auf deinem iPhone gemacht."))
    case .oefenen: (L("Oefenen", "Practice", "Üben"), L("Tik een antwoord aan.", "Tap an answer.", "Tippe eine Antwort an."))
    case .plan: (L("Plan", "Plan", "Plan"), L("Er verandert pas iets na jouw ja.", "Nothing changes until you say yes.", "Erst nach deinem Ja ändert sich etwas."))
    case .mail: (L("Mail", "Mail", "Mail"), L("Een concept. Versturen doe jij.", "A draft. You send it.", "Ein Entwurf. Senden machst du."))
    case .woning: (L("Woning", "Home", "Zuhause"), L("Je lampen. Melo vraagt eerst.", "Your lights. Melo asks first.", "Deine Lampen. Melo fragt zuerst."))
    case .klaar: (L("Gedaan", "Done", "Erledigt"), L("Dit deed Melo voor je.", "What Melo did for you.", "Das hat Melo für dich erledigt."))
    case .herinneren: (L("Herinneringen", "Reminders", "Erinnerungen"), L("Melo vraagt wat ontbreekt. Pas de kaart aan met een tik.", "Melo asks what’s missing. Tap the card to change it.", "Melo fragt, was fehlt. Tippe auf die Karte zum Ändern."))
    case .taalRegio: (L("Taal en land", "Language and region", "Sprache und Land"), L("Melo praat jouw taal.", "Melo speaks your language.", "Melo spricht deine Sprache."))
    case .toestemmingen: (L("Toestemmingen", "Permissions", "Berechtigungen"), L("Alles op één plek.", "Everything in one place.", "Alles an einem Ort."))
    }
  }

  /// Waar het zit, voor "Nieuw in Melo" (één regel).
  var waar: String {
    switch self {
    case .herinneren: L("In de chat: „herinner me…”", "In the chat: “remind me…”", "Im Chat: „erinnere mich…“")
    case .taalRegio: L("Instellingen › Taal en land", "Settings › Language and region", "Einstellungen › Sprache und Land")
    case .toestemmingen: L("Instellingen › Toestemmingen", "Settings › Permissions", "Einstellungen › Berechtigungen")
    default: tekst.zin ?? ""
    }
  }

  /// Alleen de hoofdfuncties krijgen een tip (29 nov: "die tipkit hoeft ook niet voor alles", "gwn de features").
  /// Kopieer, delen, duim en de kaartjes in een antwoord niet meer.
  var isHoofd: Bool {
    switch self {
    case .praat, .menu, .connectors, .taken, .artefacten, .herinneren, .taalRegio, .toestemmingen: true
    default: false
    }
  }

  /// De functie is gebruikt: de tip weg (en de volgende op die plek mag).
  func gebruikt() { FunctieTip(f: self).invalidate(reason: .actionPerformed) }
}

extension MeloTips {
  /// Functies waarvan de tip weg is (gesloten of gebruikt); de volgende tip op die plek kijkt hiernaar.
  @Parameter static var klaar: Set<String> = []
  /// Per plek één gebeurtenis: "deze plek is gezien".
  static func gezien(_ p: TipPlek) -> Tips.Event<Tips.EmptyDonation> { Tips.Event(id: "plek." + p.rawValue) }
  @MainActor private static var gedoneerd: Set<TipPlek> = []
  @MainActor static func zie(_ p: TipPlek) {
    if Droog.aan { return }   // proef (-droog, 14 nov): tips blijven zoals ze waren
    guard gedoneerd.insert(p).inserted else { return }
    Task { await gezien(p).donate() }
  }
  /// Bij de start (Tips.swift): bijhouden welke functietips weg zijn.
  static func volgFuncties() {
    for f in Functie.allCases {
      Task { @MainActor in
        for await stand in FunctieTip(f: f).statusUpdates {
          if case .invalidated = stand, !klaar.contains(f.rawValue) { klaar.insert(f.rawValue) }
        }
      }
    }
  }
}

struct FunctieTip: Tip {
  let f: Functie
  var id: String { "functie." + f.rawValue }
  var title: Text { Text(verbatim: f.tekst.kop) }
  var message: Text? { f.tekst.zin.map { Text(verbatim: $0) } }
  var image: Image? { Image(systemName: f.icoon) }
  var rules: [Rule] {
    let plek = MeloTips.gezien(f.plek)
    // Nieuw in Melo (NieuwInMelo.swift): alleen na Laat zien, dan meteen op zijn plek (niet pas in een volgende sessie).
    if NieuwInMelo.alle.contains(f) {
      let id = f.rawValue
      var r: [Rule] = [#Rule(MeloTips.$nieuw) { $0.contains(id) }, #Rule(plek) { $0.donations.count >= 1 }, #Rule(MeloTips.$antwoordBezig) { $0 == false }]
      if f.plek != .instellingen { r.append(#Rule(MeloTips.$bladOpen) { $0 == false }) }
      return r
    }
    var r: [Rule] = [
      #Rule(MeloTips.$antwoordBezig) { $0 == false },
      #Rule(MeloTips.$eersteStap) { $0 >= 3 },
      #Rule(plek) { $0.donations.count >= 1 },
      // Pas in een volgende sessie na de rondleiding (App/Tips.swift).
      #Rule(MeloTips.latereSessie) { $0.donations.count >= 1 },
    ]
    if let v = f.vorige?.rawValue { r.append(#Rule(MeloTips.$klaar) { $0.contains(v) }) }
    // Een tip van de chat of een antwoord niet over Instellingen heen (simulator 10 nov: "Praat met Melo" over Instellingen).
    if f.plek != .instellingen { r.append(#Rule(MeloTips.$bladOpen) { $0 == false }) }
    // Nooit een tip van de chat over het open menu heen (29 nov: "wat is deze bug").
    if f.plek == .chat { r.append(#Rule(MeloTips.$menuOpen) { $0 == false }) }
    return r
  }
  // Eén keer (12 nov): met 3 kwam dezelfde tip terug bij elk nieuw antwoord. Rust en volgorde regelt TipBeurt (Tips.swift).
  var options: [TipOption] { [Tips.IgnoresDisplayFrequency(true), Tips.MaxDisplayCount(1)] }
}

extension View {
  /// De tip van deze functie op deze knop of kaart. `aan`: alleen als het anker echt te zien is (het menu open, het laatste
  /// antwoord). Een tik op het anker telt als gebruiken.
  func functieTip(_ f: Functie, pijl: Edge = .top, aan: Bool = true) -> some View {
    modifier(FunctieTipAnker(f: f, pijl: pijl, aan: aan))
  }
}

private struct FunctieTipAnker: ViewModifier {
  let f: Functie, pijl: Edge, aan: Bool
  /// De tip staat nu op het scherm: de knop krijgt een gloed en de rest wordt even donker (9 nov: "alles highlighten
  /// en de rest donkerder maken als je ergens over praat"; TipFocus in App/Rondleiding.swift).
  @State private var toont = false
  @State private var plek: CGRect = .zero
  @ViewBuilder func body(content: Content) -> some View {
    if !f.isHoofd { content }
    else if f.plek.isKaart { kaart(content) } else { knop(content) }
  }

  /// Onder een kaart: de tip in de pagina, scrollt gewoon mee. Geen gloed en geen donker scherm.
  private func kaart(_ content: Content) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      content
        .simultaneousGesture(TapGesture().onEnded { if aan { f.gebruikt() } })
      if aan { BeurtTipView(tip: FunctieTip(f: f), boven: 8, klein: true) }
    }
    .onChange(of: aan, initial: true) { _, a in if a { MeloTips.zie(f.plek) } }
  }

  private func knop(_ content: Content) -> some View {
    content
      .overlay {
        if toont && aan {
          RoundedRectangle(cornerRadius: 16, style: .continuous)
            .strokeBorder(Color.white.opacity(0.9), lineWidth: 1.5)
            .shadow(color: MeloGezicht.blauw.opacity(0.85), radius: 8)
            .padding(-4)
            .allowsHitTesting(false)
            .transition(.opacity)
        }
      }
      .background { GeometryReader { g in Color.clear.onChange(of: g.frame(in: .global), initial: true) { _, r in plek = r } } }
      // Alleen als deze tip de beurt heeft (TipBeurt, App/Tips.swift): nooit twee popovers tegelijk.
      .meloTip(aan ? FunctieTip(f: f) : nil, pijl: pijl) { mag in
        withAnimation(Beweging.groei) { toont = mag }
        if mag { TipFocus.gedeeld.toon(plek) } else { TipFocus.gedeeld.weg(plek) }
      }
      .simultaneousGesture(TapGesture().onEnded { if aan { f.gebruikt() } })
      .onChange(of: aan, initial: true) { _, a in if a { MeloTips.zie(f.plek) } }
      .onDisappear { if toont { TipFocus.gedeeld.weg(plek) } }
  }
}
