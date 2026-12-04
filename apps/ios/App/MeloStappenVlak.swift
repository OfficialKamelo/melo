// Wat Melo doet, in beeld (2 dec 2026; de bron is MeloStappen.swift). Tijdens het werk één regel die meeloopt met de echte stap,
// met alleen een zachte overgang als de stap wisselt en een icoon dat rustig ademt (Beweging; bij Minder beweging stil).
// Na het antwoord één dunne regel boven het antwoord, "4 stappen · 6 s"; een tik klapt de stappen open, en daaronder, als het
// model het gaf, Nagedacht (zelf weer ingeklapt). Geen spinner, geen emoji, de letters en kleuren van de app (MeloKleur),
// VoiceOver leest de huidige stap. Zelfde bestand op de iPhone (App/) en de Mac. Toets: sh toets-melostappen-beeld.sh.
import SwiftUI

/// De stap van nu, voor het scherm. MeloStappen meldt vanaf elke thread; dit zet hem op de main actor.
@MainActor final class MeloStappenLive: ObservableObject {
  static let gedeeld = MeloStappenLive()
  @Published private(set) var nu: MeloStap?

  /// Bij het starten van de app: elke nieuwe stap komt hier binnen.
  static func start() {
    MeloStappen.live = { s in Task { @MainActor in withAnimation(Beweging.snel) { MeloStappenLive.gedeeld.nu = s } } }
  }
  func wis() { nu = nil }
}

/// De regel tijdens het werk. Zonder stap: niets (de app toont dan zijn eigen "Melo denkt na…").
struct MeloStappenRegel: View {
  let stap: MeloStap?
  var grootte: CGFloat = 15
  @State private var adem = false

  var body: some View {
    if let stap {
      HStack(spacing: Ruimte.bij) {
        Image(systemName: stap.icoon).font(.system(size: grootte * 0.9, weight: .medium)).foregroundStyle(MeloKleur.grijs)
          .frame(width: grootte * 1.3).opacity(adem ? 0.45 : 1)
          .accessibilityHidden(true)
        Text(verbatim: stap.tekst).font(.system(size: grootte)).foregroundStyle(MeloKleur.grijs).lineLimit(1).truncationMode(.tail)
          .id(stap).transition(Beweging.komt(.opacity.combined(with: .offset(y: 4))))
      }
      .frame(minHeight: 24, alignment: .leading)
      .onAppear { withAnimation(Beweging.adem(1.4)) { adem = !Beweging.rustig } }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(stap.tekst)
      .accessibilityAddTraits(.updatesFrequently)
      .accessibilityIdentifier("meloStap")
    }
  }
}

/// De ingeklapte regel na het antwoord, en de stappen als je erop tikt.
struct MeloStappenKlaar: View {
  let regels: [(icoon: String, tekst: String)]
  let samenvatting: String
  let nagedacht: String?
  var grootte: CGFloat = 15
  @State private var open: Bool
  @State private var gedachtOpen = false

  init(regels: [(icoon: String, tekst: String)], samenvatting: String, nagedacht: String?, open: Bool = false, grootte: CGFloat = 15) {
    self.regels = regels; self.samenvatting = samenvatting; self.nagedacht = nagedacht; self.grootte = grootte
    _open = State(initialValue: open)
  }
  init(verslag: MeloStappenVerslag, open: Bool = false, grootte: CGFloat = 15) {
    self.init(regels: verslag.stappen.map { ($0.icoon, $0.gedaan) }, samenvatting: verslag.samenvatting, nagedacht: verslag.nagedacht,
              open: open, grootte: grootte)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: Ruimte.bij) {
      Button { withAnimation(Beweging.groei) { open.toggle() } } label: {
        HStack(spacing: Ruimte.tegen) {
          Text(verbatim: samenvatting).font(.system(size: grootte * 0.87)).monospacedDigit().foregroundStyle(MeloKleur.grijs)
          Image(systemName: "chevron.right").font(.system(size: grootte * 0.6, weight: .semibold)).foregroundStyle(MeloKleur.grijs)
            .rotationEffect(.degrees(open ? 90 : 0))
        }
        .frame(minHeight: 32, alignment: .leading)
        .contentShape(Rectangle())
      }
      .buttonStyle(KaalKnop())
      .accessibilityLabel(samenvatting)
      .accessibilityHint(open ? L("Klapt de stappen in", "Collapses the steps") : L("Toont wat Melo deed", "Shows what Melo did"))
      .accessibilityIdentifier("meloStappen")
      if open {
        VStack(alignment: .leading, spacing: Ruimte.bij) {
          ForEach(Array(regels.enumerated()), id: \.offset) { _, r in
            HStack(spacing: Ruimte.bij) {
              Image(systemName: r.icoon).font(.system(size: grootte * 0.8)).frame(width: grootte * 1.2).accessibilityHidden(true)
              Text(verbatim: r.tekst).font(.system(size: grootte * 0.93)).lineLimit(2)
            }
            .foregroundStyle(MeloKleur.grijs)
          }
          if let n = nagedacht {
            Button { withAnimation(Beweging.groei) { gedachtOpen.toggle() } } label: {
              HStack(spacing: Ruimte.tegen) {
                Text(L("Nagedacht", "Thought process")).font(.system(size: grootte * 0.93, weight: .medium))
                Image(systemName: "chevron.right").font(.system(size: grootte * 0.55, weight: .semibold)).rotationEffect(.degrees(gedachtOpen ? 90 : 0))
              }
              .foregroundStyle(MeloKleur.grijs).frame(minHeight: 32, alignment: .leading).contentShape(Rectangle())
            }
            .buttonStyle(KaalKnop())
            .accessibilityIdentifier("meloNagedacht")
            if gedachtOpen {
              Text(verbatim: n).font(.system(size: grootte * 0.87)).foregroundStyle(MeloKleur.grijs).lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, Ruimte.bij + Ruimte.tegen)
                .overlay(alignment: .leading) { Rectangle().fill(MeloKleur.lijn).frame(width: 2) }
                .transition(Beweging.komt(.opacity))
            }
          }
        }
        .padding(.leading, Ruimte.tegen)
        .transition(Beweging.komt(.opacity.combined(with: .move(edge: .top))))
      }
    }
  }
}
