// Opstarten (29 okt: "als ik de app open voelt het als een glitch. het zou moeten laden en dan wanneer alles werkt
// moet de chat worden laten zien"). iOS toont eerst het opstartscherm uit project.yml (UILaunchScreen: de kameleon op
// Laadachtergrond); dit scherm neemt het naadloos over, met dezelfde kameleon op dezelfde plek, en een draaiend rondje eronder
// zolang het kleine model nog laadt. De chat staat er al onder en start het model; is alles klaar, dan vervaagt dit scherm.
import SwiftUI

struct Laadscherm: View {
  /// Het rondje pas na een halve seconde: start Melo snel, dan zie je alleen de kameleon en daarna de chat.
  @State private var rondje = false

  var body: some View {
    ZStack {
      Color("Laadachtergrond")
      // Dezelfde maat en plek als het opstartscherm van iOS (midden van het hele scherm, ook onder de statusbalk).
      Image("KameloLogo")
      ProgressView()
        .controlSize(.regular)
        .offset(y: 96)
        .opacity(rondje ? 1 : 0)
        .animation(Beweging.groei, value: rondje)
    }
    .ignoresSafeArea()
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(L("Melo laadt", "Melo is loading", "Melo lädt"))
    .task { try? await Task.sleep(for: .milliseconds(500)); rondje = true }
  }

  /// Is de chat klaar om te tonen? Met de AI van Apple meteen; met het kleine model (KleinModel.swift) pas als het geladen
  /// is. Staat het model niet op de iPhone of ging laden mis, dan toont de chat zelf wat er moet gebeuren.
  @MainActor static func klaar(welkom: Bool, klein: KleinModel.Staat) -> Bool {
    if welkom { return true }
    if !KleinModel.eigen(AIStand.nu) { return true }
    return klein != .laden
  }

  /// Nooit langer wachten dan dit: daarna de chat, en een vraag wacht tot het model er is (Chat.stuur).
  static let hoogstens: Duration = .seconds(12)
}

extension View {
  /// Het laadscherm over de app tot alles klaar is (App.swift). `welkom`: de eerste start, die heeft geen model nodig.
  func opstarten(welkom: Bool) -> some View { modifier(Opstarten(welkom: welkom)) }
}

private struct Opstarten: ViewModifier {
  let welkom: Bool
  @ObservedObject private var klein = KleinModel.gedeeld
  @State private var klaar = false

  func body(content: Content) -> some View {
    content
      .overlay { if !klaar { Laadscherm().transition(.opacity) } }
      .onChange(of: Laadscherm.klaar(welkom: welkom, klein: klein.staat), initial: true) { _, k in if k { toon() } }
      .task { try? await Task.sleep(for: Laadscherm.hoogstens); toon() }
  }

  /// Even wachten tot de chat zijn eerste beeld heeft opgebouwd (kop, veld), dan pas vervagen: zo zie je niets verspringen.
  private func toon() {
    guard !klaar else { return }
    Task {
      try? await Task.sleep(for: .milliseconds(150))
      withAnimation(Beweging.groei) { klaar = true }
    }
  }
}
