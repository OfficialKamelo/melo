// De Live Activity van Vraag Melo (3 dec 2026; het verloop staat in VraagEiland.swift, het beeld in VraagLiveActivity.swift).
// Zelfde patroon als het spraakgesprek (GesprekActiviteit.swift): dit bestand zit in de app én in de widget (project.yml).
// De app start, werkt bij en beëindigt hem vanuit VraagMeloIntent; dat is een LiveActivityIntent, zodat iOS het starten ook
// toestaat als Melo op de achtergrond antwoordt (de Actieknop opent de app niet).
//
// Op het toegangsscherm: de vraag en de eerste regel van het antwoord zijn privacySensitive, dus verborgen zolang de iPhone op
// slot is. Vraag Melo vraagt toch al Face ID of je code (VraagMeloIntent.authenticationPolicy).
import ActivityKit
import Foundation

struct VraagAttributen: ActivityAttributes {
  typealias ContentState = VraagEilandStand
  /// De vraag, op één regel (VraagEiland.maxVraag).
  var vraag: String
  /// melo://verder?gesprek=…: een tik op het eiland opent dit gesprek in Melo (App.swift, onOpenURL).
  var adres: String?
}

/// De echte lijn naar ActivityKit. Een eerdere Vraag Melo die nog "Klaar" toont gaat meteen weg: er staat er één tegelijk.
struct VraagActiviteitLijn: VraagEilandLijn {
  final class Houder: @unchecked Sendable {
    let slot = NSLock()
    var activiteit: Activity<VraagAttributen>?
  }
  let houder = Houder()

  func start(vraag: String, adres: String?, stand: VraagEilandStand) async -> Bool {
    guard ActivityAuthorizationInfo().areActivitiesEnabled else { return false }
    for a in Activity<VraagAttributen>.activities { await a.end(nil, dismissalPolicy: .immediate) }
    do {
      let a = try Activity.request(attributes: VraagAttributen(vraag: vraag, adres: adres),
                                   content: .init(state: stand, staleDate: Date().addingTimeInterval(VraagActiviteitLijn.verloopt)),
                                   pushType: nil)
      houder.slot.withLock { houder.activiteit = a }
      return true
    } catch {
      return false
    }
  }

  func zet(_ stand: VraagEilandStand) async {
    guard let a = houder.slot.withLock({ houder.activiteit }) else { return }
    await a.update(.init(state: stand, staleDate: Date().addingTimeInterval(VraagActiviteitLijn.verloopt)))
  }

  func eind(_ stand: VraagEilandStand, naSeconden: Double) async {
    guard let a = houder.slot.withLock({ houder.activiteit }) else { return }
    let weg: ActivityUIDismissalPolicy = naSeconden <= 0 ? .immediate : .after(Date().addingTimeInterval(naSeconden))
    await a.end(.init(state: stand, staleDate: nil), dismissalPolicy: weg)
    houder.slot.withLock { houder.activiteit = nil }
  }

  /// Na zo lang zonder nieuws is de stand oud (de klus zelf wacht hooguit BuitenDeApp.klusWacht, 180 s).
  static let verloopt: TimeInterval = 200
}
