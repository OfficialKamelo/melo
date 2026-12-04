// De grens van het model van Apple met het scherm uit (af-schermuit, 8 nov 2026, docs/melo-ios/SPRAAK-SCHERM-UIT.md).
// Foundation Models mag in de achtergrond nadenken, met een limiet van iOS. Daarboven komt `rateLimited`: "This error will
// only happen if your app is running in the background and exceeds the system defined rate limit." Hoe hoog die limiet is,
// zegt Apple niet. Melo zegt dan wat er aan de hand is (in het spraakgesprek hardop), probeert het niet opnieuw (dat raakt
// dezelfde grens) en zegt nooit "Sluit Melo".
// Getoetst zonder model: toets-spreekbeurt.sh.
import Foundation
import FoundationModels

enum Modelgrens {
  /// De fout is de limiet van iOS in de achtergrond.
  static func teVaak(_ e: Error) -> Bool {
    if let g = e as? LanguageModelSession.GenerationError, case .rateLimited = g { return true }
    // Een hulpmiddel dat zelf het model vroeg, geeft de fout ingepakt door.
    if let t = e as? LanguageModelSession.ToolCallError { return teVaak(t.underlyingError) }
    return false
  }

  /// Wat Melo zegt (en in het spraakgesprek voorleest).
  static var zin: String {
    L("Met het scherm uit laat iOS me even niet verder nadenken. Maak je iPhone wakker en vraag het opnieuw.",
      "With the screen off, iOS won't let me think any more for now. Wake your iPhone and ask again.",
      "Bei ausgeschaltetem Bildschirm lässt iOS mich gerade nicht weiterdenken. Weck dein iPhone auf und frag noch einmal.")
  }
}
