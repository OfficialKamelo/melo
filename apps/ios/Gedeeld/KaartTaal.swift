// De taal van een kaart (8 nov 2026: "echt alles finetunen"). Antwoorden volgen de taal van de vraag (MeloTaal.vraag,
// Chat.stuur), maar de kaarten eronder bleven in de taal van de telefoon: een Duitse vraag op een Nederlandse iPhone gaf
// "Vrijdag 13 nov" en "Zet erin" op de kaart. Oorzaak: SwiftUI tekent een kaart later, buiten `$vraag.withValue`, en dan is
// MeloTaal.nu weer de taal van het toestel.
// Zo werkt het nu: een bericht onthoudt de taal van zijn vraag (MeloBericht.taal, ook bewaard in BewaardGesprek.Regel). De
// chat zet die taal in de omgeving (`kaartTaal`), en elke kaart tekent zijn body binnen `InKaartTaal`: dan schrijven L() en
// de datumopmaak in de taal van de vraag. De knoppen onder het antwoord en de rest van de app staan niet in InKaartTaal en
// blijven in de taal van de telefoon.
// Toets: sh toets-kaarttaal.sh.
import SwiftUI

extension MeloTaal {
  /// Iets doen in een bepaalde taal: L() en de datumopmaak schrijven dan in die taal. nil: de taal van het toestel.
  static func inTaal<R>(_ taal: MeloTaal?, _ doe: () throws -> R) rethrows -> R {
    try $vraag.withValue(taal, operation: doe)
  }
}

extension EnvironmentValues {
  /// De taal van de vraag bij dit bericht (MeloBericht.taal); nil: de taal van het toestel.
  @Entry var kaartTaal: MeloTaal? = nil
}

/// Tekent de inhoud in de taal van de kaart. Elke kaart (en elk stuk met een eigen body) zet zijn body hierin, want SwiftUI
/// tekent een kind pas later, buiten de body van de ouder.
struct InKaartTaal<Inhoud: View>: View {
  @Environment(\.kaartTaal) private var taal
  @ViewBuilder let inhoud: () -> Inhoud
  var body: some View { MeloTaal.inTaal(taal) { inhoud() } }
}

/// Datums en tijden op kaarten, met een expliciete taal (de kaarten geven MeloTaal.nu mee, binnen InKaartTaal is dat de taal
/// van de vraag). Eén plek, zodat de toets ze zonder SwiftUI-weergave kan nakijken.
enum KaartOpmaak {
  /// "vr 13 nov", "Fr., 13. Nov.", "Fri, Nov 13".
  static func dag(_ d: Date, taal: MeloTaal = .nu) -> String { opmaak(d, "EEEdMMM", taal) }
  /// "vrijdag 13 november", "Freitag, 13. November", "Friday, November 13".
  static func dagLang(_ d: Date, taal: MeloTaal = .nu) -> String { opmaak(d, "EEEEdMMMM", taal) }
  /// "NOV", "DEZ", "MRT".
  static func maand(_ d: Date, taal: MeloTaal = .nu) -> String {
    opmaak(d, "MMM", taal).uppercased().replacingOccurrences(of: ".", with: "")
  }
  /// "14:30", "2:30 PM".
  static func uur(_ d: Date, taal: MeloTaal = .nu) -> String {
    d.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(taal.locale))
  }
  private static func opmaak(_ d: Date, _ sjabloon: String, _ taal: MeloTaal) -> String {
    let f = DateFormatter(); f.locale = taal.locale; f.setLocalizedDateFormatFromTemplate(sjabloon)
    return f.string(from: d)
  }
}
