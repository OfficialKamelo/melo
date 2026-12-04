// TaalRegio.swift — taal en land kiezen op de Mac (17 nov 2026: taalknop op het welkomscherm "ja"; port van melo-ios).
// Een pil onder de ondertitel van het welkomscherm (wereldbol, "Nederlands · Nederland", pijltje), ingevuld vanuit de Mac; een
// klik opent een compacte kiezer ernaast. Dezelfde kiezer staat in Instellingen › Algemeen › Taal en land.
// Geen eigen systeem ernaast: de taal is MeloTaal (Talen.swift), het land MeloRegio (MeloRegio.swift).
import SwiftUI

@MainActor final class TaalRegioStand: ObservableObject {
  static let gedeeld = TaalRegioStand()
  @Published private(set) var versie = 0
  func kies(taal: MeloTaal) { MeloTaal.kies(taal); versie += 1 }
  func kies(regio: String) { MeloRegio.kies(regio); versie += 1 }
  var tekst: String { MeloTaal.toestel.eigenNaam + " · " + MeloRegio.naam(MeloRegio.code) }
}

/// De pil op het welkomscherm.
struct TaalRegioKnop: View {
  @ObservedObject private var stand = TaalRegioStand.gedeeld
  @State private var open = false
  var body: some View {
    Button { open = true } label: {
      HStack(spacing: Ruimte.bij) {
        Image(systemName: "globe")
        Text(stand.tekst).lineLimit(1)
        Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold))
      }
      .font(.system(size: 13, weight: .medium))
      .foregroundStyle(.secondary)
      .padding(.horizontal, Ruimte.groep).frame(minHeight: 32)
      .background(Capsule().fill(Color(nsColor: .quaternarySystemFill)))
      .contentShape(Capsule())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(L("Taal en land", "Language and region", "Sprache und Land"))
    .accessibilityValue(stand.tekst)
    .popover(isPresented: $open, arrowEdge: .bottom) { TaalRegioKiezer().padding(Ruimte.groep).frame(width: 300) }
  }
}

/// Twee keuzes onder elkaar: de taal van Melo en het land.
struct TaalRegioKiezer: View {
  @ObservedObject private var stand = TaalRegioStand.gedeeld
  var body: some View {
    VStack(alignment: .leading, spacing: Ruimte.groep) {
      VStack(alignment: .leading, spacing: Ruimte.bij) {
        Text(L("Taal", "Language", "Sprache")).font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
        Picker(L("Taal", "Language", "Sprache"), selection: Binding(get: { MeloTaal.toestel }, set: { stand.kies(taal: $0) })) {
          ForEach(MeloTaal.allCases, id: \.self) { Text($0.eigenNaam).tag($0) }
        }
        .labelsHidden()
      }
      VStack(alignment: .leading, spacing: Ruimte.bij) {
        Text(L("Land", "Region", "Land")).font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
        Picker(L("Land", "Region", "Land"), selection: Binding(get: { MeloRegio.code }, set: { stand.kies(regio: $0) })) {
          ForEach(MeloRegio.lijst, id: \.self) { Text(MeloRegio.naam($0)).tag($0) }
        }
        .labelsHidden()
      }
    }
    .id(stand.versie)
  }
}
