// EersteStart.swift — de eerste start van Melo voor Mac: binnen 30 seconden één echte taak (15 nov 2026; port van
// melo-ios `onboarding` op 17 nov). Welkom -> "Wat zal ik eerst doen?" (Plan morgen groot met een voorproef van de agenda,
// Lees een brief, Herinner me ergens aan, en "Geef Melo alles in één keer") -> de taak loopt in het echte gesprek -> "Gelukt."
// onder de eerste klaar-kaart -> Pro één keer (alleen met MELO_PLUS; de Mac verkoopt Pro nog niet).
// Anders dan op de iPhone: een paneel van 560 breed midden in het hoofdvenster (geen fullScreenCover), 48 tussen groepen
// (Ruimte.sectie op de Mac), geen trilling, "Lees een brief" opent de bestandskiezer (geen scanner op de Mac), geen camera.
// De vorige keer dat je stap wisselt groeit het gekozen ding uit tot het volgende scherm (matchedGeometryEffect, veer van
// 0,35 s); met Minder beweging een korte overvloeier.
// Proef: `-welkom` toont de eerste start altijd, zonder de echte vlag in UserDefaults aan te raken, en zet dan niets echt in
// Agenda of Herinneringen (Plannen.zetErin doet alsof). Alleen in een Debug-bouw.

import SwiftUI

enum EersteTaak: String, Sendable {
  case planMorgen, leesBrief, herinnering
  var titel: String {
    switch self {
    case .planMorgen: L("Plan morgen", "Plan tomorrow")
    case .leesBrief: L("Lees een brief", "Read a letter")
    case .herinnering: L("Herinner me ergens aan", "Remind me about something")
    }
  }
  var toegang: Toegang {
    switch self {
    case .planMorgen: .agenda
    case .leesBrief: .fotos   // de bestandskiezer vraagt niets; Foto's is de enige toegang die bij een brief past
    case .herinnering: .taken
    }
  }
  var symbool: String {
    switch self {
    case .planMorgen: "calendar"
    case .leesBrief: "doc.text"
    case .herinnering: "bell"
    }
  }
  var tint: Color {
    switch self {
    case .planMorgen: Color(red: 0.92, green: 0.95, blue: 1.0)
    case .leesBrief: Color(red: 1.0, green: 0.95, blue: 0.88)
    case .herinnering: Color(red: 0.89, green: 0.97, blue: 0.94)
    }
  }
  var kleur: Color {
    switch self {
    case .planMorgen: Color(red: 0.04, green: 0.37, blue: 0.84)
    case .leesBrief: Color(red: 0.72, green: 0.37, blue: 0.07)
    case .herinnering: Color(red: 0.05, green: 0.50, blue: 0.40)
    }
  }
  /// De regel onder "Gelukt." na de eerste bevestigde actie.
  var geluktRegel: String {
    switch self {
    case .planMorgen: L("Staat in je agenda.", "It’s in your calendar.")
    case .leesBrief: ""
    case .herinnering: L("Ik herinner je eraan.", "I’ll remind you.")
    }
  }
}

/// De vlaggen van de eerste start. In de proef (-welkom) alleen in het geheugen: de echte vlag blijft zoals hij was.
enum EersteStartOpslag {
  static let klaarSleutel = "eersteStart.klaar"
  static let proGetoondSleutel = "eersteStart.proGetoond"
  static let taakLooptSleutel = "eersteStart.taakLoopt"
  static let taakSleutel = "eersteStart.taak"

  /// -welkom (alleen Debug): de eerste start altijd tonen, niets echt wegschrijven (vlaggen, Agenda, Herinneringen).
  static var welkomProef: Bool { Plannen.welkomProef }
  nonisolated(unsafe) private static var proefWaarden: [String: Any] = [:]

  static func bool(_ k: String) -> Bool { welkomProef ? (proefWaarden[k] as? Bool ?? false) : UserDefaults.standard.bool(forKey: k) }
  static func zet(_ k: String, _ v: Any?) {
    if welkomProef { proefWaarden[k] = v; return }
    if let v { UserDefaults.standard.set(v, forKey: k) } else { UserDefaults.standard.removeObject(forKey: k) }
  }

  /// Moet de eerste start komen? Niet als hij al klaar is, en niet voor wie Melo al gebruikt (een update is geen nieuwe
  /// gebruiker): dan staan er al gesprekken. In de proef altijd.
  @MainActor static func nodig(heeftGesprekken: Bool) -> Bool {
    if welkomProef { return true }
    return !bool(klaarSleutel) && !heeftGesprekken
  }

  static var taak: EersteTaak? {
    let r = welkomProef ? proefWaarden[taakSleutel] as? String : UserDefaults.standard.string(forKey: taakSleutel)
    return r.flatMap(EersteTaak.init(rawValue:))
  }
}

/// Van het paneel naar het gesprek: welke taak, of nil = zelf iets vragen.
struct EersteStartVerzoek: Equatable {
  let taak: EersteTaak?
  let id = UUID()
}

extension Melo {
  /// De gekozen taak in een nieuw gesprek. Plan morgen en de herinnering gaan als vraag naar Melo (kan het model nog niet,
  /// dan staat de vraag klaar in het veld); de brief opent de bestandskiezer met de vraag al in het veld.
  func beginEersteTaak(_ taak: EersteTaak?) {
    nieuw()
    guard case .gesprek(let id)? = keuze, let c = chat(id), let taak else { return }
    switch taak {
    case .planMorgen, .herinnering:
      if c.available { c.send(taak.titel) } else { c.concept = taak.titel }
    case .leesBrief:
      c.concept = L("Wat moet ik met deze brief, en vóór wanneer?", "What do I need to do with this letter, and by when?")
      c.kiesBijlage = true
    }
  }
}

// MARK: - Het paneel




// MARK: - In het gesprek

/// Onder het antwoord van de eerste taak zodra Zet erin gelukt is. Verder: Pro één keer (alleen met MELO_PLUS).
struct EersteTaakGelukt: View {
  var regel: String = ""
  var verder: () -> Void
  var body: some View {
    VStack(spacing: Ruimte.groep) {
      VStack(spacing: Ruimte.tegen) {
        Text(L("Gelukt.", "Done.")).font(.system(size: 20, weight: .bold))
        if !regel.isEmpty { Text(regel).font(.system(size: 13)).foregroundStyle(.secondary) }
      }
      HoofdKnop(titel: L("Verder", "Continue"), actie: verder).frame(maxWidth: 280)
    }
    .frame(maxWidth: .infinity)
    .padding(.vertical, Ruimte.groep)
  }
}

struct HoofdKnop: View {
  var titel: String
  var actie: () -> Void
  var body: some View {
    Button(action: actie) {
      Text(titel)
        .font(.system(size: 14, weight: .semibold))
        .frame(maxWidth: .infinity, minHeight: 48)
        .foregroundStyle(Color(nsColor: .windowBackgroundColor))
        .background(Color.primary, in: .capsule)
        .contentShape(Capsule())
    }
    .buttonStyle(.plain)
  }
}


/// In ChatView: "Gelukt." bij de eerste klaar-kaart na de eerste start, en daarna Pro één keer.
/// Een eigen modifier, zodat de body van ChatView niet langer wordt.
struct EersteTaakHaak: ViewModifier {
  /// De berichten met een klaar-kaart: een nieuwe is de eerste bevestigde actie.
  let klaar: [UUID]
  @Binding var gelukt: UUID?
  @Binding var pro: Bool
  func body(content: Content) -> some View {
    content
      .onChange(of: klaar) { oud, nieuw in
        guard EersteStartOpslag.bool(EersteStartOpslag.taakLooptSleutel), gelukt == nil,
              let id = nieuw.first(where: { !oud.contains($0) }) else { return }
        withAnimation(Beweging.groei) { gelukt = id }
      }
#if MELO_PLUS
      .sheet(isPresented: $pro) { ProEenKeer { pro = false } }
#endif
  }

  /// Verder op "Gelukt.": de taak is klaar; Pro één keer, alleen als Pro te koop is (MELO_PLUS) en je het nog niet hebt.
  @MainActor static func verder(gelukt: inout UUID?, pro: inout Bool) {
    EersteStartOpslag.zet(EersteStartOpslag.taakLooptSleutel, false)
    gelukt = nil
#if MELO_PLUS
    if !Plus.gedeeld.actief, !EersteStartOpslag.bool(EersteStartOpslag.proGetoondSleutel) { pro = true }
#endif
  }
}
