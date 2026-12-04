// NieuwInMelo.swift — "Nieuw in Melo" na een update met nieuwe functies (17 nov 2026: "ja"). Een klein blad: kleine
// orb, "Nieuw in Melo", hooguit drie rijen (icoon, korte titel, één regel waar het zit) en de knop Laat zien. Eén keer per
// versie die hier een lijst heeft; een versie met alleen reparaties heeft geen lijst en toont niets. Nooit bij een nieuwe
// installatie (dan is er de eerste start). Laat zien sluit het blad en zet de tips van precies die functies aan
// (FunctieTips.swift): elke tip komt op zijn plek, één tegelijk.
import SwiftUI
import TipKit

enum NieuwInMelo {
  /// Per versie (CFBundleShortVersionString) wat er nieuw is. Alleen voor een update met nieuwe functies; een kleine
  /// reparatie krijgt geen regel.
  static let lijsten: [String: [Functie]] = [
    "1.2": [.herinneren, .taalRegio, .toestemmingen],
  ]
  static let gezienSleutel = "nieuwInMelo.gezien"

  static var versie: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }
  static var huidig: [Functie] { Array((lijsten[versie] ?? []).prefix(3)) }
  /// Alle functies die ooit in een lijst stonden: hun tip komt pas na Laat zien.
  static var alle: Set<Functie> { Set(lijsten.values.flatMap { $0 }) }
  static var gezien: Bool { UserDefaults.standard.string(forKey: gezienSleutel) == versie }

  /// Bij de start (App.swift). Een nieuwe gebruiker (de eerste start komt) ziet "Nieuw in Melo" niet: die versie telt als
  /// gezien. In de proef van de eerste start (-welkom) verandert er niets.
  @MainActor static func bijStart(nieuweGebruiker: Bool) {
#if DEBUG
    if EersteStartOpslag.welkomProef { return }
    if CommandLine.arguments.contains("-nieuw") { UserDefaults.standard.removeObject(forKey: gezienSleutel); return }
#endif
    if nieuweGebruiker { zetGezien() }
  }
  @MainActor static var tonen: Bool {
#if DEBUG
    if EersteStartOpslag.welkomProef { return false }
#endif
    return !huidig.isEmpty && !gezien && !Droog.aan
  }
  static func zetGezien() { UserDefaults.standard.set(versie, forKey: gezienSleutel) }

  /// Laat zien: het blad dicht, de tips van deze functies aan.
  @MainActor static func laatZien() {
    zetGezien()
    MeloTips.nieuw = Set(huidig.map(\.rawValue))
  }
}

extension MeloTips {
  /// De functies uit "Nieuw in Melo" waarvoor je Laat zien tikte: hun tips mogen nu (FunctieTip.rules).
  @Parameter static var nieuw: Set<String> = []
}

struct NieuwInMeloBlad: View {
  var klaar: () -> Void
  var body: some View {
    VStack(alignment: .leading, spacing: Ruimte.sectie) {
      HStack(spacing: Ruimte.bij) {
        MeloOrb(stand: .rust, grootte: 28)
        Text(L("Nieuw in Melo", "New in Melo", "Neu in Melo")).font(.title2.bold())
      }
      VStack(alignment: .leading, spacing: Ruimte.groep) {
        ForEach(NieuwInMelo.huidig, id: \.self) { f in
          HStack(spacing: Ruimte.groep) {
            Image(systemName: f.icoon)
              .font(.system(size: meeschalend(18), weight: .medium))
              .foregroundStyle(MeloGezicht.blauw)
              .frame(width: 44, height: 44)
              .background(MeloGezicht.blauw.opacity(0.1), in: .rect(cornerRadius: 12))
            VStack(alignment: .leading, spacing: Ruimte.tegen) {
              Text(f.tekst.kop).font(.body.weight(.semibold))
              Text(f.waar).font(.subheadline).foregroundStyle(.secondary)
            }
          }
          .accessibilityElement(children: .combine)
        }
      }
      HoofdKnop(titel: L("Laat zien", "Show me", "Zeig mal")) {
        NieuwInMelo.laatZien()
        klaar()
      }
    }
    .padding(.horizontal, Ruimte.groep)
    .padding(.top, Ruimte.sectie)
    .padding(.bottom, Ruimte.groep)
    .presentationDetents([.medium])
    .presentationDragIndicator(.visible)
  }
}
