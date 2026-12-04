// Welke meldingen door een Focus heen mogen (Time Sensitive, 12 nov 2026). Alleen wat op een tijdstip slaat en waarbij te
// laat zijn je iets kost: nu vertrekken naar je trein, je trein of vlucht verandert, of een rekening die binnen drie dagen
// betaald moet zijn. Al het andere (dagstart, regen, taken, voorstellen, Terugdraaien) blijft een gewone melding (.active).
// Alleen Foundation, zodat het op de Mac te toetsen is (toets-dringend.sh). Zelfde bestand als Gedeeld/Dringend.swift in melo-ios.
import Foundation

enum Dringend {
  enum Soort: Equatable { case vertrekken, reisWijziging, betaaltermijn, gewoon }

  /// Hoeveel dagen vooruit een betaaltermijn dringend is. Verder weg: een gewone melding.
  static let betaalDagen = 3

  /// De betaaldatum uit een tekst (mail of brief), als die er is: "uiterlijk 1 december 2026", of "binnen 30 dagen na de
  /// dagtekening" met een dagtekening. Bij twee datums ("1 december 2026 of 3 november 2026") de vroegste.
  static func betaaldatum(_ tekst: String) -> Date? {
    guard let g = Betalen.lees(tekst) else { return nil }
    if let u = g.uiterlijk { return u }
    let datums = (g.termijn ?? "").components(separatedBy: " of ").compactMap { Betalen.leesDatum($0.trimmingCharacters(in: .whitespaces)) }
    return datums.min()
  }

  /// Een rekening die vandaag tot en met over `betaalDagen` dagen betaald moet zijn. Een termijn die al voorbij is telt niet:
  /// dan helpt doorbreken van een Focus niet meer, en de gewone melding zegt het ook.
  static func betaaltermijn(_ tekst: String, nu: Date = Date()) -> Bool {
    guard let d = betaaldatum(tekst) else { return false }
    let k = Calendar.current
    guard let dagen = k.dateComponents([.day], from: k.startOfDay(for: nu), to: k.startOfDay(for: d)).day else { return false }
    return dagen >= 0 && dagen <= betaalDagen
  }

  /// Voor een melding van "Melo let voor je op" (mail of agenda): dringend als er een betaaltermijn binnenkort in staat.
  /// `rekeningOnbekend` (28 nov, Rekeningcheck): het rekeningnummer is nieuw of anders voor deze afzender, of de afzender is
  /// onbekend. Dan nooit Time Sensitive: haast is precies wat een oplichter wil.
  static func soort(letOp tekst: String, nu: Date = Date(), rekeningOnbekend: Bool = false) -> Soort {
    !rekeningOnbekend && betaaltermijn(tekst, nu: nu) ? .betaaltermijn : .gewoon
  }

  static func doorbreekt(_ s: Soort) -> Bool { s != .gewoon }

  /// Hoe hoog iOS de melding zet in de samenvatting (0...1). Nu vertrekken bovenaan.
  static func relevantie(_ s: Soort) -> Double {
    switch s { case .vertrekken: 1; case .reisWijziging: 0.9; case .betaaltermijn: 0.8; case .gewoon: 0.5 }
  }
}
