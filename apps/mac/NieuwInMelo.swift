// NieuwInMelo.swift — "Nieuw in Melo" na een update met nieuwe functies, en TipKit op de Mac (17 nov 2026: "ja";
// port van melo-ios NieuwInMelo/FunctieTips). Een paneel van 480 breed midden in het venster: kleine orb, "Nieuw in Melo",
// hooguit drie rijen (icoon, korte titel, één regel waar het zit) en Laat zien. Eén keer per versie die hier een lijst heeft
// (een versie met alleen reparaties heeft geen lijst), nooit bij een nieuwe installatie (dan is er de eerste start) en nooit in
// de proef -welkom. Laat zien sluit het paneel en zet de tips van precies die functies aan: elke tip is een popover naast de
// knop, één tegelijk.
import SwiftUI
import TipKit

/// Een functie met een tip. Op de Mac nu alleen wat in "Nieuw in Melo" staat; de andere tips van de iPhone kunnen hier bij.
enum MacFunctie: String, CaseIterable {
  case taalRegio, regen, taakPlannen

  var icoon: String {
    switch self {
    case .taalRegio: "globe"
    case .regen: "cloud.rain"
    case .taakPlannen: "calendar.badge.clock"
    }
  }
  var kop: String {
    switch self {
    case .taalRegio: L("Taal en land", "Language and region", "Sprache und Land")
    case .regen: L("Regen: hoe lang nog", "Rain: how much longer", "Regen: wie lange noch")
    case .taakPlannen: L("Een taak plannen", "Plan a task", "Eine Aufgabe planen")
    }
  }
  var zin: String {
    switch self {
    case .taalRegio: L("Melo praat jouw taal.", "Melo speaks your language.", "Melo spricht deine Sprache.")
    case .regen: L("Begin, eind en duur van de regen.", "When the rain starts, stops and how long.", "Beginn, Ende und Dauer des Regens.")
    case .taakPlannen: L("Kies wat en wanneer, Melo doet het.", "Choose what and when, Melo does it.", "Wähle was und wann, Melo erledigt es.")
    }
  }
  /// Waar het zit, voor "Nieuw in Melo".
  var waar: String {
    switch self {
    case .taalRegio: L("Instellingen › Algemeen", "Settings › General", "Einstellungen › Allgemein")
    case .regen: L("Op het beginscherm, de weerkaart", "On the start screen, the weather card", "Auf dem Startbildschirm, die Wetterkarte")
    case .taakPlannen: L("Taken › Nieuwe taak", "Tasks › New task", "Aufgaben › Neue Aufgabe")
    }
  }
}

enum NieuwInMelo {
  /// Per versie (CFBundleShortVersionString) wat er nieuw is; een kleine reparatie krijgt geen regel.
  /// Alleen wat echt in deze bouw zit (App Store 2.5.19, geen beloftes): Regen en Een taak plannen staan er pas bij als hun
  /// branch is samengevoegd en de vlag aan staat (MELO_REGEN uit weer-regen, MELO_TAAKPLANNEN uit taak-plannen-mac, in
  /// project.yml bij SWIFT_ACTIVE_COMPILATION_CONDITIONS). Hooguit drie rijen.
  static let lijsten: [String: [MacFunctie]] = ["1.2": in12]
  private static var in12: [MacFunctie] {
    var l: [MacFunctie] = [.taalRegio]
#if MELO_REGEN
    l.append(.regen)
#endif
#if MELO_TAAKPLANNEN
    l.append(.taakPlannen)
#endif
    return l
  }
  static let gezienSleutel = "nieuwInMelo.gezien"
  static var versie: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }
  static var huidig: [MacFunctie] { Array((lijsten[versie] ?? []).prefix(3)) }
  static var gezien: Bool { UserDefaults.standard.string(forKey: gezienSleutel) == versie }

  /// Bij de start (Hoofd). Een nieuwe gebruiker ziet het niet: die versie telt als gezien. In de proef verandert er niets.
  @MainActor static func bijStart(nieuweGebruiker: Bool) {
    if EersteStartOpslag.welkomProef { return }
#if DEBUG
    if CommandLine.arguments.contains("-nieuw") { UserDefaults.standard.removeObject(forKey: gezienSleutel); return }
#endif
    if nieuweGebruiker { zetGezien() }
  }
  @MainActor static var tonen: Bool { !EersteStartOpslag.welkomProef && !huidig.isEmpty && !gezien }
  static func zetGezien() { UserDefaults.standard.set(versie, forKey: gezienSleutel) }

  @MainActor static func laatZien() {
    zetGezien()
    MacTips.nieuw = huidig.map(\.rawValue)
    MacTips.nieuwBezig = !huidig.isEmpty
  }
}

/// TipKit op de Mac. In de proef (-welkom) in een eigen map, zodat de echte tips blijven zoals ze waren.
enum MacTips {
  /// De functies uit "Nieuw in Melo" na Laat zien, op volgorde: telkens alleen de eerste die nog niet weg is.
  @Parameter static var nieuw: [String] = []
  @Parameter static var klaar: Set<String> = []
  /// De tips van "Nieuw in Melo" lopen nog: de gewone functietips wachten (FunctieTips.swift).
  @Parameter static var nieuwBezig: Bool = false

  static func start() {
    var opties: [Tips.ConfigurationOption] = [.displayFrequency(.immediate)]
    if EersteStartOpslag.welkomProef {
      let m = FileManager.default.temporaryDirectory.appending(path: "melo-welkomproef-tips", directoryHint: .isDirectory)
      try? FileManager.default.createDirectory(at: m, withIntermediateDirectories: true)
      opties.append(.datastoreLocation(.url(m)))
    } else {
      opties.append(.datastoreLocation(.applicationDefault))
    }
    try? Tips.configure(opties)
    for f in MacFunctie.allCases {
      Task { @MainActor in
        for await stand in NieuwTip(f: f).statusUpdates {
          if case .invalidated = stand, !klaar.contains(f.rawValue) { klaar.insert(f.rawValue) }
          if nieuw.allSatisfy({ klaar.contains($0) }) { nieuwBezig = false }
        }
      }
    }
    volgFuncties()   // FunctieTips.swift
  }
}

struct NieuwTip: Tip {
  let f: MacFunctie
  var id: String { "nieuw." + f.rawValue }
  var title: Text { Text(verbatim: f.kop) }
  var message: Text? { Text(verbatim: f.zin) }
  var image: Image? { Image(systemName: f.icoon) }
  var rules: [Rule] {
    let id = f.rawValue
    // Alleen na Laat zien, en één tegelijk: de eerste uit de lijst die nog niet weg is.
    return [#Rule(MacTips.$nieuw) { $0.contains(id) },
            #Rule(MacTips.$klaar) { !$0.contains(id) }]
  }
  var options: [TipOption] { [Tips.IgnoresDisplayFrequency(true), Tips.MaxDisplayCount(1)] }
}

extension View {
  /// De tip van deze functie als popover naast dit onderdeel (na Laat zien). Een klik telt als gebruiken.
  func nieuwTip(_ f: MacFunctie, pijl: Edge = .top) -> some View {
    popoverTip(NieuwTip(f: f), arrowEdge: pijl)
      .simultaneousGesture(TapGesture().onEnded { NieuwTip(f: f).invalidate(reason: .actionPerformed) })
  }
}

/// Het paneel over het hoofdvenster.
struct NieuwInMeloLaag: View {
  var klaar: () -> Void
  var body: some View {
    ZStack {
      Color.black.opacity(0.25).ignoresSafeArea().onTapGesture { NieuwInMelo.zetGezien(); klaar() }
      VStack(alignment: .leading, spacing: Ruimte.sectie) {
        HStack(spacing: Ruimte.bij) {
          MeloOrb(stand: .rust, grootte: 28)
          Text(L("Nieuw in Melo", "New in Melo", "Neu in Melo")).font(.system(size: 22, weight: .bold))
        }
        VStack(alignment: .leading, spacing: Ruimte.groep) {
          ForEach(NieuwInMelo.huidig, id: \.self) { f in
            HStack(spacing: Ruimte.groep) {
              Image(systemName: f.icoon)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(Color.accentColor)
                .frame(width: 40, height: 40)
                .background(Color.accentColor.opacity(0.1), in: .rect(cornerRadius: 10))
              VStack(alignment: .leading, spacing: Ruimte.tegen) {
                Text(f.kop).font(.system(size: 14, weight: .semibold))
                Text(f.waar).font(.system(size: 12)).foregroundStyle(.secondary)
              }
            }
            .accessibilityElement(children: .combine)
          }
        }
        HoofdKnop(titel: L("Laat zien", "Show me", "Zeig mal")) {
          NieuwInMelo.laatZien()
          klaar()
        }
        .keyboardShortcut(.defaultAction)
      }
      .padding(Ruimte.sectie)
      .frame(width: 480)
      .background(Color(nsColor: .windowBackgroundColor), in: .rect(cornerRadius: 24))
      .shadow(color: .black.opacity(0.18), radius: 32, y: 12)
    }
    .transition(.opacity)
  }
}
