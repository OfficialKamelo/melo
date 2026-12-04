// De bon na een geordende mail, taak of bestand (23 nov 2026, uit Melo.swift gehaald): wat er gebeurde, hoe het terug kan en hoe
// het ermee staat. Zonder scherm; de bon en de balk staan in Bon.swift. Getoetst in toets-kaart.sh.
import Foundation
import Combine

/// Wat er met je mail gebeurde en hoe het terug kan (MailOrdenenMac.swift). Hier, zodat de toetsen met Melo.swift de
/// mailcode niet nodig hebben.
struct MailTerug {
  var titel: String
  var regel: String
  var knop: String
  /// Wat terugzetten doet, voor de poort (Poort.swift): de knop maakt bij jouw klik een Toestemming voor precies dit.
  var handeling: Handeling? = nil
  var doe: @Sendable (Toestemming?) async -> String
  /// Bij jouw klik op de knop: de toestemming en dan terugzetten. Botst het terugzetten
  /// met een regel, dan de zin van de poort en niets gedaan.
  @MainActor func naTik() async -> String {
    guard let h = handeling else { return await doe(nil) }
    if case .nee(let z) = Poort.vooraf(h) { return z }
    return await doe(Poort.naTik(h))
  }
}
/// Hoe het met één bon staat: nog terug te zetten, bezig, of terug (met de zin). De bon boven het antwoord en de balk onderin
/// (Bon.swift) delen dit: één tik, één plek die terugzet.
@MainActor final class BonLoop: ObservableObject {
  @Published private(set) var bezig = false
  @Published private(set) var klaar: String?
  /// De balk van 8 seconden (Bon.swift, gezet in MailOrdenenMac.haakIn); in de toetsen niet.
  static var toonBalk: ((UUID, MailTerug, BonLoop) -> Void)?
  static var balkWeg: ((UUID) -> Void)?
  let id: UUID
  init(id: UUID) { self.id = id }
  func tik(_ t: MailTerug) {
    guard !bezig, klaar == nil, !t.knop.isEmpty else { return }
    bezig = true
    Self.balkWeg?(id)
    Task {
      klaar = await t.naTik(); bezig = false
      // Geschiedenis (28 nov): Zet terug telt als teruggezet.
      if let z = klaar { GoedkeuringLog.gedeeld.voeg(Beslissing(op: Date(), kop: t.titel, waar: t.regel, wat: z, uitkomst: .teruggezet)) }
    }
  }
}
