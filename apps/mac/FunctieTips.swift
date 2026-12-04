// FunctieTips.swift — de tips van de iPhone ook op de Mac (17 nov 2026: "die tipkit moet ook gwn op macos"). Dezelfde
// teksten als melo-ios App/FunctieTips.swift (waar "iPhone" stond staat "Mac"), als popover naast het onderdeel op de Mac.
// Rustig, zoals op de iPhone:
// - pas vanaf de start na de eerste start (niet tijdens of direct na de onboarding), en niet terwijl de tips van "Nieuw in
//   Melo" nog lopen;
// - één tegelijk: een vaste volgorde (chat, kolom, onder een antwoord, Instellingen, kaarten) en de volgende pas als de
//   vorige weg is; een tip komt pas als zijn plek in beeld is geweest;
// - weg zodra je het onderdeel gebruikt (klik) of de tip sluit; elke tip één keer.
// Niet op de Mac (de functie bestaat hier niet of zit elders): Zoek in gesprekken, Mappen, WhatsApp, Pro, Mijn papieren,
// Je dag, Bewaren, Wissen en de kaarten trein, vlucht, reis, recept, plaatje, plekken, openingstijden, verdelen, route,
// contact, bestand, oefenen, mail en woning.
import SwiftUI
import TipKit

/// Waar een onderdeel zit. Een tip komt pas als zijn plek in beeld is geweest.
enum MacPlek: String { case chat, kolom, antwoord, instellingen, kaart }

enum Functie: String, CaseIterable {
  // Op volgorde: zo komen de tips, één tegelijk.
  case praat, menu
  case taken, artefacten, connectors, instellingen
  case voorlezen, kopieer, duim, delen, opnieuw
  case snelVragen, stem
  case plan, klaar

  var plek: MacPlek {
    switch self {
    case .praat: .chat
    case .menu, .taken, .artefacten, .connectors, .instellingen: .kolom
    case .voorlezen, .kopieer, .duim, .delen, .opnieuw: .antwoord
    case .snelVragen, .stem: .instellingen
    case .plan, .klaar: .kaart
    }
  }

  var icoon: String {
    switch self {
    case .praat: "waveform"
    case .menu: "bubble.left"
    case .taken: "clock"
    case .artefacten: "books.vertical"
    case .connectors: "point.3.connected.trianglepath.dotted"
    case .instellingen: "gearshape"
    case .voorlezen: "speaker.wave.2"
    case .kopieer: "doc.on.doc"
    case .duim: "hand.thumbsup"
    case .delen: "square.and.arrow.up"
    case .opnieuw: "arrow.clockwise"
    case .snelVragen: "bolt"
    case .stem: "person.wave.2"
    case .plan: "list.bullet.clipboard"
    case .klaar: "checkmark.seal"
    }
  }

  /// Kop en hooguit één korte regel; dezelfde teksten als op de iPhone.
  var tekst: (kop: String, zin: String?) {
    switch self {
    case .praat: (L("Praat met Melo", "Talk to Melo", "Sprich mit Melo"), L("Melo antwoordt hardop.", "Melo answers out loud.", "Melo antwortet laut."))
    case .menu: (L("Gesprekken", "Chats", "Gespräche"), L("Gesprekken, taken en mappen.", "Chats, tasks and folders.", "Gespräche, Aufgaben und Ordner."))
    case .taken: (L("Taken", "Tasks", "Aufgaben"), L("Melo doet iets op een vast moment.", "Melo does something at a set time.", "Melo erledigt etwas zur festen Zeit."))
    case .artefacten: (L("Artefacten", "Artifacts", "Artefakte"), L("Alles wat Melo voor je maakte.", "Everything Melo made for you.", "Alles, was Melo für dich machte."))
    case .connectors: (L("Koppelingen", "Connections", "Verbindungen"), L("Koppel Agenda, Mail en meer.", "Connect Calendar, Mail and more.", "Verbinde Kalender, Mail und mehr."))
    case .instellingen: (L("Instellingen", "Settings", "Einstellungen"), L("Stem, meldingen en je gegevens.", "Voice, notifications and your data.", "Stimme, Mitteilungen und deine Daten."))
    case .voorlezen: (L("Voorlezen", "Read aloud", "Vorlesen"), L("Melo leest het hardop voor.", "Melo reads it out loud.", "Melo liest es laut vor."))
    case .kopieer: (L("Kopieer", "Copy", "Kopieren"), nil)
    case .duim: (L("Goed of niet", "Good or not", "Gut oder nicht"), L("Melo leert ervan, op je Mac.", "Melo learns from it, on your Mac.", "Melo lernt daraus, auf deinem Mac."))
    case .delen: (L("Deel", "Share", "Teilen"), nil)
    case .opnieuw: (L("Opnieuw", "Retry", "Nochmal"), L("Een nieuw antwoord.", "A new answer.", "Eine neue Antwort."))
    case .snelVragen: (L("Snel vragen", "Quick ask", "Schnell fragen"), L("Melo met één sneltoets, overal.", "Melo with one shortcut, anywhere.", "Melo mit einem Kurzbefehl, überall."))
    case .stem: (L("Stem", "Voice", "Stimme"), L("Kies hoe Melo klinkt.", "Choose how Melo sounds.", "Wähle, wie Melo klingt."))
    case .plan: (L("Plan", "Plan", "Plan"), L("Er verandert pas iets na jouw ja.", "Nothing changes until you say yes.", "Erst nach deinem Ja ändert sich etwas."))
    case .klaar: (L("Gedaan", "Done", "Erledigt"), L("Dit deed Melo voor je.", "What Melo did for you.", "Das hat Melo für dich erledigt."))
    }
  }

  var vorige: Functie? {
    guard let i = Self.allCases.firstIndex(of: self), i > 0 else { return nil }
    return Self.allCases[i - 1]
  }

  func gebruikt() { FunctieTip(f: self).invalidate(reason: .actionPerformed) }
}

extension MacTips {
  /// Een start na de eerste start (Hoofd): pas dan mogen de functietips.
  static let latereSessie = Tips.Event(id: "latereSessie")
  /// Per plek: "deze plek is in beeld geweest".
  static func gezien(_ p: MacPlek) -> Tips.Event<Tips.EmptyDonation> { Tips.Event(id: "plek." + p.rawValue) }
  @MainActor private static var gedoneerd: Set<MacPlek> = []
  @MainActor static func zie(_ p: MacPlek) {
    guard gedoneerd.insert(p).inserted else { return }
    Task { await gezien(p).donate() }
  }
  /// Functietips die weg zijn (gesloten of gebruikt): de volgende in de rij kijkt hiernaar.
  @Parameter static var functiesKlaar: Set<String> = []

  static func volgFuncties() {
    for f in Functie.allCases {
      Task { @MainActor in
        for await stand in FunctieTip(f: f).statusUpdates {
          if case .invalidated = stand, !functiesKlaar.contains(f.rawValue) { functiesKlaar.insert(f.rawValue) }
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
    let plek = MacTips.gezien(f.plek)
    var r: [Rule] = [
      #Rule(MacTips.latereSessie) { $0.donations.count >= 1 },
      #Rule(plek) { $0.donations.count >= 1 },
      // Niet tegelijk met de tips van "Nieuw in Melo".
      #Rule(MacTips.$nieuwBezig) { $0 == false },
    ]
    if let v = f.vorige?.rawValue { r.append(#Rule(MacTips.$functiesKlaar) { $0.contains(v) }) }
    return r
  }
  var options: [TipOption] { [Tips.IgnoresDisplayFrequency(true), Tips.MaxDisplayCount(1)] }
}

extension View {
  /// De tip van deze functie als popover naast dit onderdeel. Zodra het onderdeel in beeld is telt de plek als gezien; een klik
  /// telt als gebruiken.
  /// `aan`: alleen waar het anker echt het bedoelde is (de knoppen onder het laatste antwoord, niet onder elk antwoord).
  @ViewBuilder func functieTip(_ f: Functie, pijl: Edge = .top, aan: Bool = true) -> some View {
    if aan {
      popoverTip(FunctieTip(f: f), arrowEdge: pijl)
        .onAppear { MacTips.zie(f.plek) }
        .simultaneousGesture(TapGesture().onEnded { f.gebruikt() })
    } else {
      self
    }
  }
}
