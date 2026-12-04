// Rekeningen en abonnementen uit nieuwe mail (18 nov 2026), voor Je ochtend. Haalt de mail sinds de vorige keer op
// (MailSinds.nieuw, App/NieuweMail.swift), kijkt eerst alleen naar onderwerp en stukje (MailVondsten.kandidaat), en leest
// dan van hooguit 10 kandidaten de hele mail met dezelfde functie als de rest van de app (MailBron.tekst, 8 s per mail; lukt
// dat niet, dan het stukje). Verdachte mail (MailRegels.verdacht, Herkomst.verdacht, label .verdacht) telt niet mee.
// De herkenning zelf: Gedeeld/MailVondsten.swift. Openstaande vondsten blijven bewaard (VondstenBewaar) tot jij ze
// afhandelt: MailSinds schuift zijn stempel op, dus anders kwam een rekening maar één ochtend langs.
// Dit zet niets in de agenda: dat doet de kaart (MailVondstenKaart) pas na jouw tik.
import Foundation

extension VondstenBewaar {
  /// Application Support/Melo/mailvondsten.json, niet in de backup. In een proef: geen bestand.
  @MainActor static let gedeeld = VondstenBewaar(bestand: standaardBestand)

  @MainActor static var standaardBestand: URL? {
    guard !JouwRegels.inProef else { return nil }
    var map = URL.applicationSupportDirectory.appending(path: "Melo", directoryHint: .isDirectory)
    try? FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
    var v = URLResourceValues(); v.isExcludedFromBackup = true; try? map.setResourceValues(v)
    return map.appending(path: "mailvondsten.json")
  }
}

extension MailVondsten {
  /// Nieuwe vondsten uit de mail erbij, en alles wat nog openstaat terug (nieuwste eerst).
  @MainActor static func uitInbox(nu: Date = Date(), bewaar: VondstenBewaar = .gedeeld) async -> [MailVondst] {
    let nieuw = await MailSinds.nieuw(nu: nu, ookAutomatisch: true)
    var invoer: [MailInvoer] = []
    for (bron, m) in nieuw where kandidaat(onderwerp: m.onderwerp, stukje: m.stukje) {
      // Van de eerste `max` kandidaten de hele mail; daarna het stukje (audit 18 nov). Eerst viel kandidaat 11 en verder weg,
      // en kwam hij nooit meer langs: de stempel was al verder.
      var tekst = m.stukje
      if invoer.count < max, let heel = await Tijdslimiet.binnen(8, { try? await bron.tekst(van: m) }) { tekst = heel }
      let afzender = m.adres.isEmpty ? m.van : "\(m.van) <\(m.adres)>"
      let verdacht = m.label == .verdacht
        || MailRegels.verdacht(afzender: afzender, onderwerp: m.onderwerp, stukje: m.stukje, tekst: tekst)
        || Herkomst.verdacht(m.onderwerp + "\n" + tekst)
      invoer.append(MailInvoer(id: bron.rawValue + ":" + m.id, vanNaam: m.van, vanAdres: m.adres, onderwerp: m.onderwerp,
                               tekst: tekst, verdacht: verdacht, datum: m.datum))
    }
    return bewaar.voegToe(vondsten(in: invoer, nu: nu), nu: nu)
  }
}
