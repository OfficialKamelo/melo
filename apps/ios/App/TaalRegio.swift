// TaalRegio.swift — taal en land kiezen (17 nov 2026: taalknop op het welkomscherm "ja"). Eén pil onder de ondertitel
// van het welkomscherm (wereldbol, "Nederlands · Nederland", pijltje), ingevuld vanuit het apparaat; een tik opent een compact
// blad met de talen die Melo spreekt en de landen. Hetzelfde blad staat in Instellingen › Taal en land.
// Geen eigen systeem ernaast: de taal is MeloTaal (Gedeeld/Talen.swift), het land MeloRegio (Gedeeld/MeloRegio.swift).
import SwiftUI

/// Wordt opnieuw getekend als je iets kiest (de teksten van het hele scherm veranderen mee).
@MainActor final class TaalRegioStand: ObservableObject {
  static let gedeeld = TaalRegioStand()
  @Published private(set) var versie = 0
  func kies(taal: MeloTaal) { MeloTaal.kies(taal); versie += 1 }
  func kies(regio: String) { MeloRegio.kies(regio); versie += 1 }
  var tekst: String { MeloTaal.toestel.eigenNaam + " · " + MeloRegio.naam(MeloRegio.code) }
}

struct TaalRegioKnop: View {
  @ObservedObject private var stand = TaalRegioStand.gedeeld
  @State private var open = false
  var body: some View {
    Button { open = true } label: {
      HStack(spacing: Ruimte.bij) {
        Image(systemName: "globe")
        Text(stand.tekst).lineLimit(1)
        Image(systemName: "chevron.down").font(.caption.weight(.semibold))
      }
      .font(.subheadline.weight(.medium))
      .foregroundStyle(.secondary)
      .padding(.horizontal, Ruimte.groep).frame(minHeight: 40)
      .background(Capsule().fill(Color(.secondarySystemBackground)))
    }
    .buttonStyle(.plain)
    .accessibilityLabel(L("Taal en land", "Language and region", "Sprache und Land"))
    .accessibilityValue(stand.tekst)
    .sheet(isPresented: $open) { TaalRegioBlad().presentationDetents([.medium, .large]) }
  }
}

struct TaalRegioBlad: View {
  @ObservedObject private var stand = TaalRegioStand.gedeeld
  @Environment(\.dismiss) private var dismiss
  var body: some View {
    NavigationStack {
      List {
        Section(L("Taal", "Language", "Sprache")) {
          ForEach(MeloTaal.allCases, id: \.self) { t in
            rij(t.eigenNaam, aan: MeloTaal.toestel == t) { stand.kies(taal: t) }
          }
        }
        Section(L("Land", "Region", "Land")) {
          ForEach(MeloRegio.lijst, id: \.self) { c in
            rij(MeloRegio.naam(c), aan: MeloRegio.code == c) { stand.kies(regio: c) }
          }
        }
      }
      .id(stand.versie)
      .navigationTitle(L("Taal en land", "Language and region", "Sprache und Land"))
      .navigationBarTitleDisplayMode(.inline)
      .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("Klaar", "Done", "Fertig")) { dismiss() }.fontWeight(.semibold) } }
    }
  }
  private func rij(_ titel: String, aan: Bool, kies: @escaping () -> Void) -> some View {
    Button(action: kies) {
      HStack {
        Text(titel).foregroundStyle(.primary)
        Spacer()
        if aan { Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(MeloGezicht.blauw) }
      }
      .contentShape(Rectangle())
    }
    .accessibilityAddTraits(aan ? .isSelected : [])
  }
}
