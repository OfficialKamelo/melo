// Waar een gesprek heen schuift als er iets bijkomt (16 nov 2026, hele markt; BUGS.md 11 nov: "hz kan ik in dit ding niet
// omhoog scrollen? en wrm begint de message niet met het begin"). Het vraagvenster op de Mac kreeg dit al (VraagVenster.schuif,
// branch vraag-scroll); nu ook de chat op de iPhone en het hoofdvenster op de Mac. Hetzelfde bestand in melo-ios Gedeeld/ en
// melo-mac. Toets: sh toets-schuiven.sh.
import Foundation

enum Schuiven {
  enum Doel: Equatable { case niets, begin, eind }
  /// - Wie zelf scrolde: niets, tot het volgende bericht.
  /// - Jouw eigen vraag, een kaart die op ja wacht en een antwoord met de hulplijn (staat achteraan): het einde in beeld.
  /// - Anders, een antwoord van Melo: het begin bovenaan. Een kort antwoord past dan vanzelf helemaal.
  static func doel(zelfGescrold: Bool, vanJou: Bool, kaartWacht: Bool, hulplijn: Bool) -> Doel {
    zelfGescrold ? .niets : (vanJou || kaartWacht || hulplijn) ? .eind : .begin
  }
}
