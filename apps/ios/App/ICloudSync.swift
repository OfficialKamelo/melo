// iCloud-sync op de iPhone (12 nov 2026): je geheugen (Over jou) en de Melo-map gelijk met je Mac, via je eigen iCloud.
// Standaard uit; aanzetten in Instellingen › Privacy. Uit = Melo vraagt niet eens naar de iCloud-map (ICloudOpslag.map()
// wordt dan nooit aangeroepen). Gesprekken gaan nooit mee. Apple bewaart iCloud-gegevens versleuteld; end-to-end (ook Apple
// kan er niet bij) alleen met Geavanceerde gegevensbescherming. Dat staat zo in de uitleg bij de schakelaar.
// Wanneer: als Melo naar voren komt, als je de schakelaar aanzet, en een paar seconden nadat Over jou veranderde.
// De regels: Gedeeld/ICloudRegels.swift. Lezen en schrijven: Gedeeld/ICloudOpslag.swift.
import SwiftUI
import Combine

@MainActor final class ICloudSync: ObservableObject {
  static let gedeeld = ICloudSync()

  static var aan: Bool { UserDefaults.standard.bool(forKey: ICloudRegels.instelling) }

  @Published private(set) var bezig = false
  /// De regel onder de schakelaar ("Bijgewerkt om 14:02", of wat er misging).
  @Published private(set) var stand: String?
  private var luister: AnyCancellable?

  private init() {
    // Over jou veranderd: even wachten (er komen vaak meer feiten tegelijk), dan pas naar iCloud.
    luister = Geheugen.gedeeld.$bijgewerkt.dropFirst().debounce(for: .seconds(5), scheduler: RunLoop.main)
      .sink { _ in Task { await ICloudSync.gedeeld.synchroniseer() } }
  }

  /// Alleen als de schakelaar aan staat. Iets ging mis = alles blijft zoals het was; de volgende keer weer.
  func synchroniseer() async {
    if Droog.aan { return }   // proef (-droog, 14 nov): niets naar iCloud
    guard Self.aan, !bezig else { return }
    let geheugen = Geheugen.gedeeld
    guard geheugen.herlaadAlsNodig() else { return }   // op slot: niets lezen of schrijven
    bezig = true
    defer { bezig = false }
    let lokaal = Self.naarICloud(geheugen.profiel)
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
      } catch ICloudOpslag.Fout.nietKlaar {
        // Het geheugen in iCloud is er nog niet helemaal: deze keer niet samenvoegen.
      } catch {
        // Kapot bestand in iCloud: niet overschrijven met een lege stand, wel de Melo-map doen.
      }
      var wacht = 0
      if let hier {
        let r = ICloudOpslag.synchroniseerMap(hier: hier, wolkMap: map, basis: basis.bestanden) { try? FileManager.default.removeItem(at: $0) }
        basis.bestanden = r.basis; wacht = r.wacht
      }
      ICloudOpslag.schrijfBasis(basis)
      return .success((samen, wacht))
    }.value
    switch uit {
    case .success(let (s, wacht)):
      if let s, Self.aan { geheugen.neemUitICloud(naam: s.naam, overJou: s.overJou, feiten: s.levend.map(Self.vanICloud)) }
      let tijd = Date().formatted(date: .omitted, time: .shortened)
      stand = wacht > 0 ? L("Bezig met ophalen uit iCloud…", "Downloading from iCloud…", "Wird aus iCloud geladen …")
                        : L("Bijgewerkt om \(tijd)", "Updated at \(tijd)", "Aktualisiert um \(tijd)")
    case .failure:
      stand = L("Log in bij iCloud en zet iCloud Drive aan om te synchroniseren.", "Sign in to iCloud and turn on iCloud Drive to sync.", "Melde dich bei iCloud an und aktiviere iCloud Drive zum Synchronisieren.")
    }
  }

  /// Uitzetten: niets meer naar iCloud. Wat er al staat blijft, tot je op Wis uit iCloud tikt.
  func zetUit() { ICloudOpslag.vergeetBasis(); stand = nil }

  func wisUitICloud() async -> Bool {
    let gelukt = await Task.detached(priority: .utility) { (try? ICloudOpslag.wisAlles()) != nil }.value
    stand = gelukt ? L("Gewist uit iCloud.", "Removed from iCloud.", "Aus iCloud gelöscht.") : L("Wissen lukte niet: ben je ingelogd bij iCloud?", "Couldn’t remove: are you signed in to iCloud?", "Löschen fehlgeschlagen: Bist du bei iCloud angemeldet?")
    return gelukt
  }

  // MARK: Over jou ↔ iCloud

  nonisolated static func naarICloud(_ p: Profiel) -> ICloudRegels.Geheugen {
    ICloudRegels.Geheugen(naam: p.naam, overJou: p.overJou,
                          feiten: p.feiten.map { .init(tekst: $0.tekst, datum: $0.datum, bron: $0.bron?.rawValue, gevoelig: $0.gevoelig != nil, gewijzigd: $0.datum) })
  }

  nonisolated static func vanICloud(_ f: ICloudRegels.Feit) -> Feit {
    // Gevoelig op de Mac is ja/nee; hier een onderwerp. Kent de iPhone het onderwerp niet, dan toch gevoelig (gezondheid is
    // het voorzichtigst: gaat alleen mee als de vraag erover gaat).
    Feit(tekst: f.tekst, datum: f.datum, bron: f.bron.flatMap(Bron.init(rawValue:)), gevoelig: f.gevoelig ? (Gevoelig.van(f.tekst) ?? .gezondheid) : nil)
  }
}

/// De schakelaar in Instellingen › Privacy, met de uitleg en Wis uit iCloud.
struct ICloudSyncKaart: View {
  @AppStorage(ICloudRegels.instelling) private var aan = false
  @ObservedObject private var sync = ICloudSync.gedeeld
  @State private var vraagWissen = false

  var body: some View {
    InstKaart(voet: L("Je geheugen en de Melo-map gaan naar je eigen iCloud, zodat je iPhone en Mac hetzelfde weten. Gesprekken niet. Apple bewaart het versleuteld; alleen met Geavanceerde gegevensbescherming kan ook Apple er niet bij. Kamelo ziet niets.",
                      "Your memory and the Melo folder go to your own iCloud, so your iPhone and Mac know the same. Chats don’t. Apple stores it encrypted; only with Advanced Data Protection can Apple not read it either. Kamelo sees nothing.",
                      "Dein Gedächtnis und der Melo-Ordner gehen in deine eigene iCloud, damit iPhone und Mac dasselbe wissen. Gespräche nicht. Apple speichert es verschlüsselt; nur mit erweitertem Datenschutz kann auch Apple es nicht lesen. Kamelo sieht nichts.")) {
      InstSchakelRij(icoon: "icloud.fill", tint: InstKleur.blauw,
                     titel: L("Synchroniseer met iCloud", "Sync with iCloud", "Mit iCloud synchronisieren"),
                     uitleg: aan ? (sync.stand ?? L("Geheugen en Melo-map", "Memory and Melo folder", "Gedächtnis und Melo-Ordner")) : L("Uit: alles blijft op deze iPhone.", "Off: everything stays on this iPhone.", "Aus: alles bleibt auf diesem iPhone."),
                     aan: $aan)
      if !aan {
        InstPijlRij(icoon: "icloud.slash.fill", tint: InstKleur.blauw, titel: L("Wis uit iCloud", "Remove from iCloud", "Aus iCloud löschen"),
                    uitleg: L("Wat Melo eerder in je iCloud zette.", "What Melo put in your iCloud before.", "Was Melo früher in deine iCloud gelegt hat.")) { vraagWissen = true }
      }
    }
    .onChange(of: aan) { _, nu in if nu { Task { await sync.synchroniseer() } } else { sync.zetUit() } }
    .confirmationDialog(L("Je geheugen en de Melo-map uit iCloud wissen? Op deze iPhone blijft alles staan.", "Remove your memory and the Melo folder from iCloud? Everything stays on this iPhone.", "Gedächtnis und Melo-Ordner aus iCloud löschen? Auf diesem iPhone bleibt alles."),
                        isPresented: $vraagWissen, titleVisibility: .visible) {
      Button(L("Wis uit iCloud", "Remove from iCloud", "Aus iCloud löschen"), role: .destructive) { Task { _ = await sync.wisUitICloud() } }
    }
  }
}
