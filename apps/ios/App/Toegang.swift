// Toegang op het moment zelf (9 nov 2026, ontwerprapport punt 1). Tot 9 nov vroeg Melo alles in één keer bij de eerste
// start (29 okt, Toegang.alles()); nu vraagt elke klus zelf, via Voorvraag.mag(_:) (Gedeeld/Voorvraag.swift):
//   agenda en herinneringen  bij de eerste plan-, agenda- of herinneringsklus (Plannen, Vorm, Bestaand, Taken, …)
//   contacten                bij de eerste klus met contacten (Koppelingen.leesContacten)
//   locatie                  bij treinen, weer of in de buurt (Koppelingen.hier)
//   meldingen                bij de eerste taak (Meldingen.vraagToestemming) of als je Je dag aanzet
// Vóór de vraag van iOS een kort blad van Melo zelf (gekozen boven een kaart in de chat: werkt overal waar een klus
// toegang vraagt, ook buiten het gesprek, zonder de chatlijst aan te passen). App Review 5.1.1 (iOS 1.1 werd hierop
// afgekeurd): het blad heeft één knop, Doorgaan, geen Niet nu en niet wegvegen, en daarna komt altijd de vraag van iOS.
// Weigeren doe je in de vraag van iOS. De tekst zegt neutraal waar Melo het voor gebruikt.
// Proef (Debug): -voorvraag agenda|herinneringen|contacten|locatie|meldingen toont het blad meteen.
import SwiftUI

@MainActor @Observable final class ToegangVraag {
  static let gedeeld = ToegangVraag()
  /// Het blad dat nu open staat.
  var open: Voorvraag.Soort?
  @ObservationIgnored private var wacht: CheckedContinuation<Bool, Never>?
  /// Het blad staat echt op het scherm. Staat er al een ander blad open (Instellingen, Taken), dan kan SwiftUI dit blad niet
  /// tonen; dan na 1,2 s meteen door naar de vraag van iOS, zodat de klus nooit blijft hangen.
  @ObservationIgnored var getoond = false

  /// Bij de start van de app (App.swift): de poort van Voorvraag laat dit blad zien.
  static func zetAan() {
    Voorvraag.toon = { await ToegangVraag.gedeeld.vraag($0) }
#if MELO_GEZONDHEID
    Voorvraag.gezondheidNogNiet = { await Gezondheid.moetVragen() }
#endif
  }

  func vraag(_ s: Voorvraag.Soort) async -> Bool {
    // Eén blad tegelijk: wacht tot een eerder blad dicht is.
    while open != nil { try? await Task.sleep(for: .milliseconds(200)) }
    // Blad dicht, dan pas de vraag van iOS: anders komen ze over elkaar.
    getoond = false
    let ja = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
      wacht = c; open = s
      Task { try? await Task.sleep(for: .seconds(1.2)); if !self.getoond, self.wacht != nil { self.antwoord(true) } }
    }
    try? await Task.sleep(for: .milliseconds(450))
    return ja
  }

  /// Doorgaan (altijd true): daarna de vraag van iOS.
  func antwoord(_ ja: Bool) {
    wacht?.resume(returning: ja); wacht = nil
    open = nil
  }
}

extension Voorvraag.Soort {
  var icoon: String {
    switch self {
    case .agenda: "calendar"
    case .herinneringen: "checklist"
    case .contacten: "person.crop.circle"
    case .locatie: "location"
    case .meldingen: "bell"
#if MELO_GEZONDHEID
    case .gezondheid: "heart"
#endif
    }
  }
  var kop: String {
    switch self {
    case .agenda: L("Je agenda", "Your calendar", "Dein Kalender")
    case .herinneringen: L("Je herinneringen", "Your reminders", "Deine Erinnerungen")
    case .contacten: L("Je contacten", "Your contacts", "Deine Kontakte")
    case .locatie: L("Je locatie", "Your location", "Dein Standort")
    case .meldingen: L("Meldingen", "Notifications", "Mitteilungen")
#if MELO_GEZONDHEID
    case .gezondheid: L("Je slaap en stappen", "Your sleep and steps", "Dein Schlaf und deine Schritte")
#endif
    }
  }
  /// De enige knop op het blad (App Review 5.1.1): daarna altijd de vraag van iOS.
  static var doorgaan: String { L("Doorgaan", "Continue", "Weiter") }
  var regel: String {
    let t = UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone"
    return switch self {
    case .agenda: L("Melo gebruikt je agenda om je week te plannen. Het blijft op je \(t).", "Melo uses your calendar to plan your week. It stays on your \(t).", "Melo nutzt deinen Kalender, um deine Woche zu planen. Er bleibt auf deinem \(t).")
    case .herinneringen: L("Melo gebruikt je herinneringen voor je taken. Ze blijven op je \(t).", "Melo uses your reminders for your tasks. They stay on your \(t).", "Melo nutzt deine Erinnerungen für deine Aufgaben. Sie bleiben auf deinem \(t).")
    case .contacten: L("Melo gebruikt je contacten om te vinden wie je noemt. Ze blijven op je \(t).", "Melo uses your contacts to find who you mention. They stay on your \(t).", "Melo nutzt deine Kontakte, um zu finden, wen du nennst. Sie bleiben auf deinem \(t).")
    // 12-13 nov (weer op het startscherm): erbij wie de plek krijgt. Alleen Apple (Weer, en Kaarten voor reistijd en wat in
    // de buurt is); NS en zoeken krijgen geen plek.
    case .locatie: L("Melo gebruikt je locatie bij gebruik, voor treinen, het weer en wat in de buurt is. Je plek gaat alleen naar Apple Weer en Kaarten, niet naar Kamelo.", "Melo uses your location while you use it, for trains, weather and what’s nearby. Your location only goes to Apple Weather and Maps, not to Kamelo.", "Melo nutzt deinen Standort bei Verwendung, für Züge, Wetter und was in der Nähe ist. Dein Standort geht nur an Apple Wetter und Karten, nicht an Kamelo.")
    case .meldingen: L("Melo gebruikt meldingen voor je taken en Je dag.", "Melo uses notifications for your tasks and Your day.", "Melo nutzt Mitteilungen für deine Aufgaben und Dein Tag.")
#if MELO_GEZONDHEID
    // 12 nov: alleen lezen, op het toestel, geen diagnose. Niet "niets bewaard": een antwoord in een gesprek wordt bewaard
    // zoals elk gesprek (sinds 24 okt).
    // 13 nov: ook sporten, want het blad van iOS vraagt ook om workouts (Gezondheid.lezen, voor de tool in een gesprek).
    case .gezondheid: L("Melo leest alleen je slaap, stappen en sporten uit Gezondheid. Melo stelt geen diagnose.", "Melo only reads your sleep, steps and workouts from Health. Melo doesn’t diagnose.", "Melo liest nur Schlaf, Schritte und Training aus Health. Melo stellt keine Diagnose.")
#endif
    }
  }
}

/// Het blad vóór de vraag van iOS: logo, kop, één regel en één knop, Doorgaan (App Review 5.1.1).
struct VoorvraagBlad: View {
  let soort: Voorvraag.Soort
  let antwoord: (Bool) -> Void
  var body: some View {
    VStack(spacing: 14) {
      MeloLogo(grootte: 56).overlay(alignment: .bottomTrailing) {
        Image(systemName: soort.icoon).font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(.primary)
          .frame(width: 26, height: 26).background(Circle().fill(Color(.systemBackground)))
          .overlay(Circle().stroke(Color.primary.opacity(0.08)))
          .offset(x: 8, y: 6)
      }
      .padding(.top, 26)
      Text(verbatim: soort.kop).font(.system(size: meeschalend(22), weight: .semibold)).tracking(-0.3)
      Text(verbatim: soort.regel).font(.system(size: meeschalend(16))).foregroundStyle(.secondary)
      Spacer(minLength: 4)
      Button { antwoord(true) } label: {
        Text(verbatim: Voorvraag.Soort.doorgaan).font(.system(size: meeschalend(17), weight: .semibold))
          .frame(maxWidth: .infinity, minHeight: 52)
          .foregroundStyle(Color(.systemBackground)).background(Capsule().fill(Color.primary)).contentShape(Capsule())
      }
      .buttonStyle(.plain)
      .accessibilityIdentifier("voorvraagDoorgaan")
    }
    .multilineTextAlignment(.center)
    .fixedSize(horizontal: false, vertical: true)
    .padding(.horizontal, 28).padding(.bottom, 8)
    // Locatie en Gezondheid hebben een regel meer (12 nov).
    .presentationDetents([.height(soort == .agenda || soort == .herinneringen || soort == .contacten || soort == .meldingen ? 330 : 370)])
    .presentationBackground(Color(.systemBackground))
    .presentationDragIndicator(.hidden)
    .interactiveDismissDisabled()   // niet wegvegen: na dit blad komt altijd de vraag van iOS
  }
}

extension View {
  /// Het blad van Voorvraag, één keer op de wortel van de app (App.swift).
  func voorvraagBlad() -> some View { modifier(VoorvraagModifier()) }
}

private struct VoorvraagModifier: ViewModifier {
  @State private var v = ToegangVraag.gedeeld
  func body(content: Content) -> some View {
    content
      // Dicht zonder Doorgaan kan niet (interactiveDismissDisabled); gebeurt het toch, dan alsnog de vraag van iOS.
      .sheet(item: Binding(get: { v.open }, set: { if $0 == nil, v.open != nil { v.antwoord(true) } })) { s in
        VoorvraagBlad(soort: s) { v.antwoord($0) }.onAppear { v.getoond = true }
      }
#if DEBUG
      .task {
        guard let w = Proef.waarde("-voorvraag"), let s = Voorvraag.Soort(rawValue: w) else { return }
        try? await Task.sleep(for: .seconds(1.5))
        _ = await v.vraag(s)
      }
#endif
  }
}
