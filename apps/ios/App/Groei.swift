import SwiftUI

// Groeien (15 nov: "als je ergens op klikt is het mooi om het in de page te laten groeien tot de nieuwe page ipv een
// hard cut"). Wat je aantikt (een kaart, rij, tegel of knop) groeit uit tot het scherm dat opengaat, en krimpt bij sluiten
// terug naar dezelfde plek. Dat is de zoom van iOS (navigationTransition + matchedTransitionSource): snel en verend, voor een
// push, een blad en een volledig scherm. Met Beweging beperken aan (Toegankelijkheid) gewoon de overgang van iOS.
//
// Gebruik: op de bron `.groeiBron(id, in: groei)`, op het scherm dat opengaat `.groeitUit(id, in: groei)`, met dezelfde
// `@Namespace private var groei`. Eén scherm met meer bronnen (Melo Pro): bewaar welke bron je tikte en geef die mee.

/// De ruimte van de chat (App/Chat.swift), voor bronnen die in een ander onderdeel staan dan het blad: het menu, de zijbalk.
private struct GroeiRuimteSleutel: EnvironmentKey { static let defaultValue: Namespace.ID? = nil }
extension EnvironmentValues {
  var groeiRuimte: Namespace.ID? {
    get { self[GroeiRuimteSleutel.self] }
    set { self[GroeiRuimteSleutel.self] = newValue }
  }
}

/// De bron: krijgt bij het groeien dezelfde ronde hoeken als de kaart of rij zelf.
private struct GroeiBron<ID: Hashable>: ViewModifier {
  let id: ID
  let ns: Namespace.ID?
  let hoek: CGFloat
  @Environment(\.groeiRuimte) private var chat
  func body(content: Content) -> some View {
    if let r = ns ?? chat {
      content.matchedTransitionSource(id: id, in: r) { $0.clipShape(.rect(cornerRadius: hoek, style: .continuous)) }
    } else {
      content
    }
  }
}

/// Het scherm dat opengaat: groeit uit de bron, of met Beweging beperken de gewone overgang.
private struct GroeitUit<ID: Hashable>: ViewModifier {
  let id: ID?
  let ns: Namespace.ID
  @Environment(\.accessibilityReduceMotion) private var rustig
  func body(content: Content) -> some View {
    if let id, !rustig { content.navigationTransition(.zoom(sourceID: id, in: ns)) } else { content }
  }
}

extension View {
  /// Wat je aantikt. `hoek`: de hoek van de kaart of rij (16 voor kaarten, 12 voor rijen en tegels).
  /// Zonder `in`: de ruimte van de chat (het menu en de zijbalk).
  func groeiBron<ID: Hashable>(_ id: ID, in ns: Namespace.ID? = nil, hoek: CGFloat = 16) -> some View {
    modifier(GroeiBron(id: id, ns: ns, hoek: hoek))
  }
  /// Het scherm (push, blad of volledig scherm) dat uit de bron met dezelfde id groeit. Id nil (geopend door een melding,
  /// een link of Melo zelf, zonder tik): de gewone overgang.
  func groeitUit<ID: Hashable>(_ id: ID?, in ns: Namespace.ID) -> some View {
    modifier(GroeitUit(id: id, ns: ns))
  }
}
