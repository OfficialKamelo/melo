// "Nieuwe vraag aan Melo" (22 okt 2026, top 5 onderdeel 1): opent Melo op een lege vraag, met het veld open. Voor Spotlight
// en Opdrachten (de bediening VraagControl start sinds 3 dec VraagMeloIntent, zonder de app te openen). Dit bestand zit in de
// app én in de widget (project.yml); iOS opent de app en voert de intent daar uit (supportedModes .foreground), en de app zet
// dan het veld open (App.swift).
import AppIntents
import SwiftUI

struct NieuweVraagIntent: AppIntent {
  static let title: LocalizedStringResource = "New question for Melo"
  static let description = IntentDescription("Opens Melo with an empty question.")
  static let supportedModes: IntentModes = .foreground(.immediate)

  @MainActor func perform() async throws -> some IntentResult {
    VraagOpener.gedeeld.teller += 1
    return .result()
  }
}

/// In de app: telt elke "Nieuwe vraag"; App.swift opent dan de chat met het veld open (zoals de widget met melo://vraag).
@MainActor final class VraagOpener: ObservableObject {
  static let gedeeld = VraagOpener()
  @Published var teller = 0
  /// Meteen luisteren (alleen nog de proefvlag -praat; PraatMeloIntent is weg sinds 3 dec); het invoerveld zet hem terug.
  @Published var praat = false
  /// "Verder in Melo" onder een antwoord van Vraag Melo (App/Intenties.swift): de chat opent dit bewaarde gesprek.
  @Published var gesprek: UUID?
  /// Met bewaren uit staat het gesprek niet in de lijst: dan de regels zelf (ik, tekst).
  var los: [(Bool, String)]?
  /// De volgende vraag uit het venster (Nog een vraag): de chat stelt hem meteen.
  var vervolg: String?
  /// Een vraag uit een melo://-link: alleen in het veld zetten, nooit vanzelf versturen (beveiligingsaudit 5 nov).
  var inVeld: String?
  /// "Hele recept in Melo" op de kaart van Vraag Melo: de chat toont dit recept meteen (ReceptBlad).
  var recept: Recept?
}
