// De kaart onder een antwoord als Melo er een bestand van maakte (Bestanden.swift, 31 okt): zoals de klaar-kaart van Sana,
// wit met een dunne rand en één actie. Tik op de kaart: bekijken (Quick Look). Deel: het deelvenster (Bestanden, Mail, AirDrop).
import SwiftUI
import QuickLook

struct BestandKaart: View {
  let bestand: Bestanden.Gemaakt
  @State private var bekijk: URL?

  var body: some View { InKaartTaal { kaartInhoud } }
  @ViewBuilder private var kaartInhoud: some View {
    HStack(spacing: Ruimte.groep) {
      Button { bekijk = bestand.url } label: {
        HStack(spacing: Ruimte.groep) {
          Image(systemName: bestand.soort.icoon).font(.system(size: meeschalend(16), weight: .medium)).foregroundStyle(MeloGezicht.blauw)
            .frame(width: 40, height: 40).background(MeloGezicht.blauw.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
          VStack(alignment: .leading, spacing: Ruimte.tegen) {
            Text(bestand.url.lastPathComponent).font(.system(size: meeschalend(15), weight: .medium)).lineLimit(1).truncationMode(.middle)
            Text(Bestanden.onder(bestand)).font(.system(size: meeschalend(15))).foregroundStyle(Color(.secondaryLabel))
          }
          Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityHint(L("Bekijk het bestand", "View the file", "Datei ansehen"))
      ShareLink(item: bestand.url) {
        Text(L("Deel", "Share", "Teilen")).font(.system(size: meeschalend(14), weight: .semibold)).foregroundStyle(Color(uiColor: .systemBackground))
          .padding(.horizontal, 16).frame(height: 34).background(Capsule().fill(Color(uiColor: .label)))
      }
      .buttonStyle(.plain).accessibilityIdentifier("bestandDeel")
    }
    .padding(Ruimte.groep)
    .frame(maxWidth: 440, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.background))
    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.primary.opacity(0.1)))
    .frame(maxWidth: .infinity, alignment: .leading)
    .transition(Beweging.komt(.opacity.combined(with: .scale(scale: 0.97, anchor: .topLeading))))
    .quickLookPreview($bekijk)
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("bestandKaart")
  }
}
