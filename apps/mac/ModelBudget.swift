// Hoeveel taalmodellen tegelijk op deze Mac (15 nov 2026, na ronde 3 op de iPhone). Eerst laadde Melo bij het opstarten
// Gemma 4 E4B (5,0 GB) én Phi-4 mini (2,9 GB) = 7,9 GB, zonder grens. Nu: een budget voor de modellen samen, de helft van het
// geheugen van deze Mac. Phi laadt pas bij een som. Past een model er niet naast, dan eerst het andere los; past het ook alleen
// niet, dan niet laden en antwoordt de AI van Apple met één eerlijke zin. Alleen de beslissing; laden en loslaten doet Gemma.swift.
// Toets: toets-modelbudget.sh.
import Foundation

enum ModelBudget {
  /// Het deel van het geheugen van deze Mac dat de taalmodellen samen mogen gebruiken.
  static func budget(fysiek: UInt64) -> UInt64 { fysiek / 2 }

  enum Besluit: Equatable {
    case laad
    /// Eerst deze los (op naam), dan laden.
    case eerstLos([String])
    /// Past ook alleen niet.
    case nietLaden
  }

  /// `nieuw`: het model dat erbij moet (naam, bytes). `geladen`: wat er nu staat (naam, bytes), het oudste eerst.
  static func besluit(nieuw: (String, UInt64), geladen: [(String, UInt64)], fysiek: UInt64) -> Besluit {
    let b = budget(fysiek: fysiek)
    if nieuw.1 > b { return .nietLaden }
    var som = geladen.reduce(UInt64(0)) { $0 + $1.1 } + nieuw.1
    if som <= b { return .laad }
    var los: [String] = []
    for g in geladen where som > b { los.append(g.0); som -= g.1 }
    return .eerstLos(los)
  }

  static var nietGeladenZin: String {
    L("Het slimmere model past nu niet op deze Mac, dus ik antwoord met de AI van Apple.",
      "The smarter model doesn't fit on this Mac right now, so I'm answering with Apple's AI.")
  }
}
