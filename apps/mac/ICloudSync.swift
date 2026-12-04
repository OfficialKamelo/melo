// iCloud-sync op de Mac (12 nov 2026): je geheugen (Over jou) en de Melo-map gelijk met je iPhone, via je eigen iCloud.
// Standaard uit; aanzetten in Instellingen › Privacy. Uit = Melo vraagt niet eens naar de iCloud-map. Gesprekken gaan nooit
// mee. Over jou staat op deze Mac versleuteld met een sleutel die alleen deze Mac heeft; in iCloud staat het zoals Apple het
// bewaart (versleuteld, end-to-end alleen met Geavanceerde gegevensbescherming). Dat staat zo bij de schakelaar.
// Wanneer: als Melo naar voren komt, als je de schakelaar aanzet, en een paar seconden nadat Over jou veranderde.
// De regels: ICloudRegels.swift. Lezen en schrijven: ICloudOpslag.swift. Zelfde opzet als App/ICloudSync.swift in melo-ios.
import SwiftUI
import AppKit
import Combine

@MainActor final class ICloudSync: ObservableObject {
  static let gedeeld = ICloudSync()

  static var aan: Bool { UserDefaults.standard.bool(forKey: ICloudRegels.instelling) }

  @Published private(set) var bezig = false
  @Published private(set) var stand: String?
  private var luister: Set<AnyCancellable> = []
  private weak var geheugen: Geheugen?

  /// Eén keer bij het starten (MeloApp): naar voren komen en een gewijzigd Over jou zetten een ronde in gang, als hij aan staat.
  func start(_ g: Geheugen) {
    guard geheugen == nil else { return }
    geheugen = g
    NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
      .sink { _ in Task { await ICloudSync.gedeeld.synchroniseer() } }.store(in: &luister)
    g.$profiel.dropFirst().debounce(for: .seconds(5), scheduler: RunLoop.main)
      .sink { _ in Task { await ICloudSync.gedeeld.synchroniseer() } }.store(in: &luister)
    Task { await synchroniseer() }
  }

  func synchroniseer() async {
    guard Self.aan, !bezig, let geheugen, !geheugen.opSlot else { return }
    bezig = true
    defer { bezig = false }
    let lokaal = ICloudRegels.Geheugen(naam: geheugen.profiel.naam, overJou: geheugen.profiel.overJou,
                                       feiten: geheugen.profiel.feiten.map { .init(tekst: $0.tekst, datum: $0.datum, bron: $0.bron.rawValue, gevoelig: $0.gevoelig, gewijzigd: $0.datum) })
    // App Store-versie zonder gekozen Melo-map: alleen het geheugen.
    let hier = MeloMap.wortel
    let uit: Result<(ICloudRegels.Geheugen?, Int), Error> = await Task.detached(priority: .utility) {
      guard let map = ICloudOpslag.map() else { return .failure(ICloudOpslag.Fout.geenICloud) }
      var basis = ICloudOpslag.leesBasis()
      var samen: ICloudRegels.Geheugen?
      do {
        let wolk = try ICloudOpslag.leesGeheugen(in: map)
        let s = ICloudRegels.samen(lokaal: lokaal, wolk: wolk, basis: basis.geheugen)
        if s != wolk { ICloudOpslag.schrijfGeheugen(s, in: map) }
        basis.geheugen = s; samen = s
      } catch {
        // Nog niet gedownload, of kapot in iCloud: deze keer het geheugen niet samenvoegen (en niets overschrijven).
      }
      var wacht = 0
      if let hier {
        // Op de Mac gaat een bestand dat op de iPhone gewist is naar de Prullenmand, niet meteen weg.
        let r = ICloudOpslag.synchroniseerMap(hier: hier, wolkMap: map, basis: basis.bestanden) { try? FileManager.default.trashItem(at: $0, resultingItemURL: nil) }
        basis.bestanden = r.basis; wacht = r.wacht
      }
      ICloudOpslag.schrijfBasis(basis)
      return .success((samen, wacht))
    }.value
    switch uit {
    case .success(let (s, wacht)):
      if let s, Self.aan {
        geheugen.neemUitICloud(naam: s.naam, overJou: s.overJou,
                               feiten: s.levend.map { Feit(tekst: $0.tekst, datum: $0.datum, bron: $0.bron.flatMap(Bron.init(rawValue:)) ?? .gesprek, gevoelig: $0.gevoelig) })
      }
      let tijd = Date().formatted(date: .omitted, time: .shortened)
      stand = wacht > 0 ? L("Bezig met ophalen uit iCloud…", "Downloading from iCloud…") : L("Bijgewerkt om \(tijd)", "Updated at \(tijd)")
    case .failure:
      stand = L("Log in bij iCloud en zet iCloud Drive aan om te synchroniseren.", "Sign in to iCloud and turn on iCloud Drive to sync.")
    }
  }

  func zetUit() { ICloudOpslag.vergeetBasis(); stand = nil }

  func wisUitICloud() async {
    let gelukt = await Task.detached(priority: .utility) { (try? ICloudOpslag.wisAlles()) != nil }.value
    stand = gelukt ? L("Gewist uit iCloud.", "Removed from iCloud.") : L("Wissen lukte niet: ben je ingelogd bij iCloud?", "Couldn’t remove: are you signed in to iCloud?")
  }
}

/// In Instellingen › Privacy: de schakelaar, de uitleg en Wis uit iCloud.
struct ICloudSyncSectie: View {
  @AppStorage(ICloudRegels.instelling) private var aan = false
  @ObservedObject private var sync = ICloudSync.gedeeld
  @State private var vraagWissen = false

  var body: some View {
    Section {
      InstSchakel(icoon: "icloud", kleur: .blue, titel: L("Synchroniseer met iCloud", "Sync with iCloud"),
                  uitleg: aan ? (sync.stand ?? L("Over jou en de Melo-map, gelijk met je iPhone. Gesprekken niet.", "About you and the Melo folder, in step with your iPhone. Chats don’t."))
                              : L("Uit: alles blijft op deze Mac.", "Off: everything stays on this Mac."),
                  aan: $aan)
      if !aan {
        Button(L("Wis uit iCloud…", "Remove from iCloud…")) { vraagWissen = true }.buttonStyle(.borderless)
      }
    } header: {
      Text("iCloud")
    } footer: {
      Text(L("Gaat naar je eigen iCloud. Apple bewaart het versleuteld; alleen met Geavanceerde gegevensbescherming kan ook Apple er niet bij. Kamelo ziet niets.",
             "Goes to your own iCloud. Apple stores it encrypted; only with Advanced Data Protection can Apple not read it either. Kamelo sees nothing."))
        .font(.system(size: 12)).foregroundStyle(.secondary)
    }
    .onChange(of: aan) { _, nu in if nu { Task { await sync.synchroniseer() } } else { sync.zetUit() } }
    .confirmationDialog(L("Over jou en de Melo-map uit iCloud wissen? Op deze Mac blijft alles staan.", "Remove About you and the Melo folder from iCloud? Everything stays on this Mac."),
                        isPresented: $vraagWissen) {
      Button(L("Wis uit iCloud", "Remove from iCloud"), role: .destructive) { Task { await sync.wisUitICloud() } }
    }
  }
}
