import SwiftUI
import AppKit

// Groeien op de Mac (15 nov: "als je ergens op klikt is het mooi om het in de page te laten groeien tot de nieuwe page
// ipv een hard cut"). macOS heeft niet de zoom van iOS; hier groeit een kaart uit de tegel die je aanklikt tot het venster
// erboven, in het Melo-venster zelf (geen blad dat van boven inschuift). Bij sluiten (Klaar, Esc of een klik ernaast) krimpt
// hij terug naar zijn tegel. Een andere pagina in de zijbalk groeit zacht op in plaats van te verspringen.
// Snel en verend (0,35 s). Met Beweging beperken aan (Toegankelijkheid): alleen vervagen.
//
// Gebruik: op de tegel `.groeiBron(id, open: item?.id == id, in: groei)`, op de pagina `.groeiBlad(item: $item, in: groei) { … }`,
// en open of sluit met `Groei.doe { item = … }` zodat tegel en kaart in dezelfde beweging meegaan.

enum Groei {
  static var rustig: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
  @MainActor static var veer: Animation { Beweging.groei }   // één bron: Beweging.swift
  /// Openen of sluiten met de veer.
  @MainActor static func doe(_ wijzig: () -> Void) { withAnimation(veer) { wijzig() } }
  /// Een andere pagina: vervaagt in en groeit van 98,5% naar vol.
  static var pagina: AnyTransition {
    rustig ? .opacity : .asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.985)), removal: .opacity)
  }
}

/// De vorm op de tegel waaruit de kaart groeit. Zolang de kaart open is, is hij daar weg (de tegel zelf blijft staan).
private struct GroeiBron<ID: Hashable>: ViewModifier {
  let id: ID
  let open: Bool
  let ns: Namespace.ID
  let hoek: CGFloat
  func body(content: Content) -> some View {
    content.background {
      if !open {
        RoundedRectangle(cornerRadius: hoek, style: .continuous).fill(Color.clear).matchedGeometryEffect(id: id, in: ns)
      }
    }
  }
}

/// De kaart boven de pagina: de achtergrond groeit uit de tegel, de inhoud vervaagt erin. Esc of een klik ernaast sluit.
private struct GroeiBlad<Item: Identifiable, Inhoud: View>: ViewModifier {
  @Binding var item: Item?
  let ns: Namespace.ID
  let hoek: CGFloat
  let dicht: () -> Void
  let inhoud: (Item) -> Inhoud

  func body(content: Content) -> some View {
    content.overlay {
      if let i = item {
        ZStack {
          Color.black.opacity(0.18).contentShape(Rectangle()).onTapGesture(perform: sluit)
          // In het midden van de pagina, 48 van de rand (de ruimte tussen groepen op de Mac).
          inhoud(i)
            .background {
              RoundedRectangle(cornerRadius: hoek, style: .continuous).fill(Color(nsColor: .windowBackgroundColor))
                .shadow(color: .black.opacity(0.18), radius: 24, y: 8)
                .matchedGeometryEffect(id: i.id, in: ns)
            }
            .padding(48)
        }
        .overlay(alignment: .topLeading) {
          // Esc sluit, zoals bij een blad.
          Button("", action: sluit).keyboardShortcut(.cancelAction).opacity(0).frame(width: 0, height: 0).accessibilityHidden(true)
        }
        .transition(.opacity)
      }
    }
  }

  private func sluit() { Groei.doe { item = nil }; dicht() }
}

extension View {
  /// De tegel waaruit een kaart groeit. `open`: de kaart van deze tegel staat open. `hoek`: de hoek van de tegel.
  func groeiBron<ID: Hashable>(_ id: ID, open: Bool, in ns: Namespace.ID, hoek: CGFloat = 10) -> some View {
    modifier(GroeiBron(id: id, open: open, ns: ns, hoek: hoek))
  }
  /// Een kaart die uit zijn tegel groeit, in plaats van `.sheet(item:)`. `dicht`: na sluiten (zoals onDismiss).
  func groeiBlad<Item: Identifiable, Inhoud: View>(item: Binding<Item?>, in ns: Namespace.ID, hoek: CGFloat = 16,
                                                    dicht: @escaping () -> Void = {},
                                                    @ViewBuilder inhoud: @escaping (Item) -> Inhoud) -> some View {
    modifier(GroeiBlad(item: item, ns: ns, hoek: hoek, dicht: dicht, inhoud: inhoud))
  }
}
