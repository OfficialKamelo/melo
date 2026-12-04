// Siri, Opdrachten en automatiseringen (29 nov 2026: "Siri vraagt eerst om je ja"). Tekst die via een App Intent
// binnenkomt, is tekst van buiten: een automatisering kan de tekst van een mail doorgeven ("plan X", "stuur Y naar Z"), en
// Siri kan iets verkeerd verstaan. Dus:
//   - de beurt van een intent is tekst van buiten (Startpoort: doorgestuurd); een vraag beantwoorden mag gewoon;
//   - wil de intent iets doen (plannen, een bericht aan jezelf, een taak, een notitie, iets in een uitvoerder), dan eerst
//     requestConfirmation met een korte zin die zegt wat er gebeurt; alleen na jouw ja loopt precies die ene handeling, als
//     een tik (Startpoort .kaartTik), en nog steeds langs de poort en de uitgang;
//   - tekst uit een intent keurt nooit een kaart goed (Startpoort.magGoedkeuren).
// Alleen Foundation: hetzelfde bestand in melo-ios (Gedeeld/) en melo-mac. Toets: toets-startpoort en toets-aanval.
import Foundation

enum Intentpoort {
  /// De beurt van een intent: alles is tekst van buiten.
  static func invoer(_ tekst: String) -> Invoer { Invoer([.init(bron: .doorgestuurd, tekst: tekst)]) }

  /// Wat de uitgang van deze beurt weet: niets van jou, de tekst van buiten, en besmet.
  static func uitgangBeurt(_ tekst: String) -> Uitgang.Beurt { Uitgang.Beurt(eigen: "", buiten: [tekst], besmet: true) }

  /// Loopt er nu een beurt uit een intent (of andere tekst van buiten)? Dan eerst om je ja vragen.
  static var moetVragen: Bool { Startpoort.beurt?.heeftBuiten == true }

  /// De zin voor requestConfirmation: wat er gaat gebeuren, kort.
  static func vraag(_ wat: String) -> String {
    let w = wat.trimmingCharacters(in: .whitespacesAndNewlines)
    let kort = w.count > 140 ? String(w.prefix(137)) + "…" : w
    return L("Melo gaat dit doen: \(kort). Doorgaan?", "Melo will do this: \(kort). Continue?", "Melo macht jetzt: \(kort). Weiter?")
  }

  /// Na jouw ja: precies deze ene handeling, als een tik. De uitgang blijft weten dat de tekst van buiten kwam.
  /// Draait op de actor van wie hem aanroept (#isolation): een intent op de main actor geeft zijn werk niet weg (Swift 6).
  static func naJa<T>(_ tekst: String, isolation: isolated (any Actor)? = #isolation, _ doe: () async throws -> T) async rethrows -> T {
    try await Uitgang.$beurt.withValue(uitgangBeurt(tekst), operation: {
      try await Startpoort.$beurt.withValue(.kaartTik("Ja in Siri"), operation: { try await doe() }, isolation: isolation)
    }, isolation: isolation)
  }

  /// Hetzelfde zonder await (een handeling die meteen klaar is, en de toetsen).
  static func naJaNu<T>(_ tekst: String, _ doe: () throws -> T) rethrows -> T {
    try Uitgang.$beurt.withValue(uitgangBeurt(tekst)) {
      try Startpoort.$beurt.withValue(.kaartTik("Ja in Siri")) { try doe() }
    }
  }

  /// Niet gedaan, omdat je geen ja gaf.
  static var nietGedaan: String {
    L("Niet gedaan: je gaf geen ja.", "Not done: you didn't say yes.", "Nicht gemacht: Du hast nicht Ja gesagt.")
  }
}
