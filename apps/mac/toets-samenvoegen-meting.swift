// Meet Over jou samenvoegen met Gemma 4 E4B (14 nov, Samenvoegen.swift): welke groepen het profiel van toets-ophalen-meting
// geeft, en per groep de zin van Gemma, of de app hem goedkeurt (Samenvoegen.klopt) en hoe lang het duurt.
// Goedgekeurde zinnen kijkt een mens na: staat er echt niets anders in?
//   sh gemma-toets.sh samenvoegen
import Foundation
import FoundationModels
import SwiftUI
import AppKit
import MLXLMCommon

@main struct ToetsSamenvoegenMeting {
  static let profiel = [
    "Mijn dochter heet Noor.", "Noor is 6 jaar.", "Mijn zoon Daan zit op voetbal.", "Ik woon in Utrecht.",
    "Ik werk als verpleegkundige in het UMC.", "Ik werk in nachtdiensten.", "Ik heb diabetes type 1.", "Ik ben vegetarisch.",
    "Ik ben allergisch voor noten.", "Mijn man heet Sam.", "Sam werkt als timmerman.", "Ik loop hard op zondag.",
    "Ik heb een slechte knie.", "Mijn moeder woont in Zeeland.", "Ik speel gitaar in een band.", "Ik krijg liever geen lange lijstjes.",
    "Ik hou van Italiaans koken.", "Ik heb een hond, Bram.", "Ik ben bang voor vliegen.", "Ik leer Spaans.",
    "Mijn auto is een elektrische Kia.", "Ik drink geen alcohol.", "Mijn zus Lot woont in Gent.", "Ik ben gek op tuinieren.",
    "We gaan elk jaar kamperen in Frankrijk.", "Ik lees graag thrillers.", "Mijn moeder is jarig op 3 mei.", "Ik heb een hekel aan bellen.",
    "I prefer short answers.", "Ik zie slecht met mijn linkeroog.",
  ]
  /// Losse groepen, ook lastige: ontkenning, getallen, Engels, Duits, drie of vier feiten.
  static let groepen: [[String]] = [
    ["Mijn dochter heet Noor.", "Noor is 6 jaar."],
    ["Mijn man heet Sam.", "Sam werkt als timmerman."],
    ["Mijn moeder woont in Zeeland.", "Mijn moeder is jarig op 3 mei."],
    ["Mijn zus heet Lot.", "Lot drinkt geen koffie."],
    ["Mijn zoon heet Daan.", "Daan zit op voetbal.", "Daan is 9 jaar."],
    ["Mijn broer heet Tim.", "Tim woont in Amsterdam.", "Tim is getrouwd met Eva.", "Tim heeft twee katten."],
    ["Mijn vader heet Henk.", "Henk is niet meer zo mobiel."],
    ["My sister is called Anna.", "Anna lives in Berlin."],
    ["My son is 4.", "My son loves dinosaurs."],
    ["Meine Tochter heißt Mia.", "Mia geht in die erste Klasse."],
    ["Mijn oma heet Riet.", "Riet woont in een verzorgingshuis.", "Riet is 91 jaar."],
    ["Mijn vriendin heet Fleur.", "Fleur werkt als juf."],
    ["Mijn dochter zit op ballet.", "Mijn dochter is bang voor honden."],
    ["Mijn collega Jan is mijn leidinggevende.", "Jan houdt niet van vergaderen."],
  ]

  @MainActor static func main() async {
    let stukken = profiel.map { Samenvoegen.Stuk(tekst: $0, magMee: Geheugen.eenmalig($0) == nil, gevoelig: Geheugen.gevoelig($0)) }
    print("Groepen in het profiel van 30 feiten:")
    for g in Samenvoegen.groepen(stukken) { print("  -", g.map { profiel[$0] }.joined(separator: " + ")) }
    await Gemma.voorToets()
    var goed = 0, ms: [Double] = []
    for g in groepen {
      let t0 = Date()
      let a = await Geheugen.gemmaAntwoord(instructies: Samenvoegen.instructies, vraag: Samenvoegen.vraag(g), maxTokens: 60) ?? "(geen antwoord)"
      ms.append(Date().timeIntervalSince(t0) * 1000)
      let zin = a.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"“”")))
      let ok = Samenvoegen.klopt(zin, bronnen: g)
      if ok { goed += 1 }
      print(String(format: "%@ %4.0f ms | %@ → %@", ok ? "✓" : "✗", ms.last!, g.joined(separator: " + "), zin.debugDescription))
    }
    print(String(format: "\n%d/%d goedgekeurd, gemiddeld %.0f ms per groep", goed, groepen.count, ms.reduce(0, +) / Double(max(ms.count, 1))))
  }
}
