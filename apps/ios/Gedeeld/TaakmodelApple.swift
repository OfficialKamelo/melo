// Apple Intelligence als model achter de takenmotor (17 nov 2026: "maak de agent onafhankelijk van het model").
// Dezelfde instructies en hetzelfde antwoord-formaat als Gemma 4 E4B; de takenmotor (Swift) controleert alles daarna even
// streng. Temperatuur 0. Alleen als het systeemmodel er is en de taal ondersteunt; anders nil (dan Gemma of de vraag terug).
// De keuze tussen Gemma en Apple staat op één plek: TaakModelKeuze (App/TaakWereld.swift, Mac: TaakmotorGemma.swift).
import Foundation
#if canImport(FoundationModels)
import FoundationModels

@available(iOS 26.0, macOS 26.0, *)
enum TaakmodelApple {
  /// Beschikbaar en in deze taal, nu (Apple kan het model tijdens gebruik uitzetten of nog downloaden).
  static var klaar: Bool {
    let m = SystemLanguageModel.default
    guard case .available = m.availability else { return false }
    return m.supportsLocale(Locale.current)
  }

  static let model: TaakModel = { instructies, bericht in
    guard klaar else { return "" }
    let s = LanguageModelSession(instructions: instructies)
    let o = GenerationOptions(sampling: .greedy, temperature: 0, maximumResponseTokens: 450)
    return (try? await s.respond(to: bericht, options: o).content) ?? ""
  }
}
#endif
