// Wat Melo doet (2 dec 2026): de stappen van MeloStappen bewaard bij het bericht, in het verslag dat er al was (Stappen.swift),
// en dat verslag weer in beeld als de dunne regel van MeloStappenVlak.swift. Zelfde bestand op de iPhone (App/) en de Mac.
import SwiftUI

extension StappenBoek {
  /// Wat MeloStappen voor deze vraag zag, in het boek van het antwoord: zo blijft het bewaard bij het bericht.
  func neem(_ v: MeloStappenVerslag?) {
    guard let v else { return }
    // Wat de tools al noteerden (zoeken, je agenda, mail, Mijn mappen) niet twee keer.
    let al = Set(stappen.map(\.tool))
    let zelfde: [MeloStap.Soort: [String]] = [.zoekt: ["zoek"], .agenda: ["agenda", "koppelingen"], .mail: ["mail_lezen", "connectors"],
                                             .mappen: ["mijn_mappen", "zoek_in_mijn_bestanden"]]
    let nieuw = v.stappen.filter { s in !(zelfde[s.soort] ?? []).contains(where: al.contains) }
    voegToe(nieuw.map { Stap(tool: "melo:" + $0.icoon, detail: $0.gedaan) }, nagedacht: v.nagedacht)
  }
}

extension MeloStappenKlaar {
  /// Uit een bewaard verslag: de stappen van de tools en die van MeloStappen samen, "4 stappen · 6 s".
  init(verslag: StappenVerslag, open: Bool = false, grootte: CGFloat = 15) {
    let n = verslag.stappen.count
    self.init(regels: verslag.stappen.map { (StappenRegels.icoon($0), StappenRegels.omschrijving($0)) },
              samenvatting: MeloStappenVerslag(stappen: Array(repeating: MeloStap(.denkt), count: n), duur: verslag.duur).samenvatting,
              nagedacht: verslag.nagedacht, open: open, grootte: grootte)
  }
}
