// Meet welke Over jou-feiten bij een bericht meegaan (14 nov): de huidige manier (Geheugen.achtergrond: gedeelde woorden +
// woordgroepen) tegen de nieuwe (Ophalen.kies: BM25 + woordgroepen + EmbeddingGemma, samengevoegd met RRF). Een profiel van
// 30 feiten en 45 berichten met de feiten die erbij horen (ook berichten waar niets bij hoort). Telt treffers, valse
// treffers en berichten waar iets meeging terwijl er niets bij hoorde. Zoekt ook de beste vectorMin/marge.
//   sh gemma-toets.sh ophalen
import Foundation
import FoundationModels
import SwiftUI
import AppKit

@main struct ToetsOphalenMeting {
  static let feiten = [
    "Mijn dochter heet Noor.", "Noor is 6 jaar.", "Mijn zoon Daan zit op voetbal.", "Ik woon in Utrecht.",
    "Ik werk als verpleegkundige in het UMC.", "Ik werk in nachtdiensten.", "Ik heb diabetes type 1.", "Ik ben vegetarisch.",
    "Ik ben allergisch voor noten.", "Mijn man heet Sam.", "Sam werkt als timmerman.", "Ik loop hard op zondag.",
    "Ik heb een slechte knie.", "Mijn moeder woont in Zeeland.", "Ik speel gitaar in een band.", "Ik krijg liever geen lange lijstjes.",
    "Ik hou van Italiaans koken.", "Ik heb een hond, Bram.", "Ik ben bang voor vliegen.", "Ik leer Spaans.",
    "Mijn auto is een elektrische Kia.", "Ik drink geen alcohol.", "Mijn zus Lot woont in Gent.", "Ik ben gek op tuinieren.",
    "We gaan elk jaar kamperen in Frankrijk.", "Ik lees graag thrillers.", "Mijn moeder is jarig op 3 mei.", "Ik heb een hekel aan bellen.",
    "I prefer short answers.", "Ik zie slecht met mijn linkeroog.",
  ]
  static let berichten: [(String, Set<Int>)] = [
    ("Wat kan ik vanavond koken?", [7, 16, 6, 8]), ("Wat voor cadeau voor de verjaardag van Noor?", [0, 1]),
    ("Hoe kan ik beter slapen?", [5]), ("Tips voor een hardloopschema?", [11, 12]),
    ("Wat zal ik met de kinderen doen dit weekend?", [0, 1, 2]), ("Hoe laat gaat de trein naar Gent?", [22]),
    ("Wat is de hoofdstad van Australië?", []), ("Leg uit hoe fotosynthese werkt.", []),
    ("Welke wijn past bij pasta?", [21, 16]), ("Ik ben zo moe.", [5]), ("Hoe vaak moet ik mijn hond uitlaten?", [17]),
    ("Wat moet ik meenemen op vakantie?", [24]), ("Ik moet vliegen voor mijn werk, help.", [18, 4]),
    ("Welk boek raad je aan?", [25]), ("Hoe zeg je goedemorgen in het Spaans?", [19]), ("Waar kan ik mijn auto opladen?", [20]),
    ("Wat moet ik doen in de tuin in november?", [23]), ("Bedenk een verjaardagsfeest voor mijn moeder.", [13, 26]),
    ("Wat is 15 procent van 80?", []), ("Hoe werkt een warmtepomp?", []),
    ("Help me met een speech voor de bruiloft van mijn zus.", [22]), ("Welke gitaar moet ik kopen?", [14]),
    ("Kun je dit samenvatten?", [15]), ("Wat is een goed recept met linzen?", [7, 16, 6, 8]),
    ("Wat voor sport is goed voor mijn knie?", [12, 11]), ("Hoe combineer ik nachtdiensten met de kinderen?", [5, 0, 1, 2]),
    ("Wie won het WK van 2010?", []), ("Hoe krijg ik meer energie overdag?", [5]),
    ("Ik moet een vriend bellen, maar zie ertegen op.", [27]), ("What should I cook tonight?", [7, 16, 6, 8]),
    ("Any tips for my run tomorrow?", [11, 12]), ("Wat voor weer wordt het morgen in Utrecht?", [3]),
    ("Hoe hoog is de Mount Everest?", []), ("Mijn knie doet pijn na het hardlopen.", [12, 11]), ("Waarom is de lucht blauw?", []),
    ("Wat kan ik Sam geven voor kerst?", [9, 10]), ("Help me een snack te kiezen voor onderweg.", [6, 8, 7]),
    ("Wat zijn de regels van schaken?", []), ("Hoe plan ik een weekend in Zeeland?", [13]),
    ("Mag ik met diabetes een marathon lopen?", [6, 11]), ("Hoeveel uur slaap heeft een kind van 6 nodig?", [1, 0]),
    ("Vertaal dank je wel naar het Duits.", []), ("Wat is een leuke camping in Frankrijk?", [24]),
    ("Hoe lang moet een ei koken?", []), ("Wat is het verschil tussen een virus en een bacterie?", []),
  ]

  struct Uitslag { var raak = 0, vals = 0, vergiftigd = 0, totaal = 0 }
  static func tel(_ kies: (Int) -> Set<Int>) -> Uitslag {
    var u = Uitslag()
    for (i, (_, goud)) in berichten.enumerated() {
      let k = kies(i)
      u.raak += k.intersection(goud).count; u.vals += k.subtracting(goud).count; u.totaal += k.count
      if goud.isEmpty && !k.isEmpty { u.vergiftigd += 1 }
    }
    return u
  }
  static func druk(_ naam: String, _ u: Uitslag) {
    let goud = berichten.map(\.1.count).reduce(0, +), leeg = berichten.filter { $0.1.isEmpty }.count
    print(String(format: "%@: %d/%d gevonden, %d vals, %d/%d lege berichten kregen toch iets, %.1f feiten per bericht",
                 naam, u.raak, goud, u.vals, u.vergiftigd, leeg, Double(u.totaal) / Double(berichten.count)))
  }

  @MainActor static func main() async {
    let p = Profiel(naam: "", overJou: "", feiten: feiten.map { Feit(tekst: $0, bron: .gesprek) })
    let gevoelig = feiten.map { Geheugen.gevoelig($0) }
    // Groepen zoals Geheugen.past ze gebruikt.
    let groep = { (stuk: String, bericht: String) in Geheugen.groepen.contains { !$0.isDisjoint(with: Geheugen.woorden(stuk)) && !$0.isDisjoint(with: Geheugen.woorden(bericht)) } }
    let magGevoelig = { (i: Int, b: String) in !gevoelig[i] || Geheugen.pastGevoelig(feiten[i], bij: b) }

    // 1. Huidig: wat Geheugen.achtergrond meegeeft.
    let oud = tel { i in
      let b = berichten[i].0
      guard let a = Geheugen.achtergrond(voor: b, p) else { return [] }
      return Set(feiten.indices.filter { a.contains(feiten[$0]) })
    }
    druk("huidig (woorden + groepen)", oud)

    // 2. Nieuw zonder vectoren.
    let bm = tel { i in
      let b = berichten[i].0
      return Set(Ophalen.kies(b, feiten, groep: { groep($0, b) }).filter { magGevoelig($0, b) })
    }
    druk("nieuw: BM25 + groepen", bm)

    // 3. Nieuw met EmbeddingGemma.
    Gemma.herkenner.start()
    while Gemma.herkenner.staat != .klaar {
      if case .fout(let f) = Gemma.herkenner.staat { print("EmbeddingGemma: \(f)"); exit(2) }
      try? await Task.sleep(for: .milliseconds(200))
    }
    guard let c = Gemma.herkenner.inbedder else { exit(2) }
    let fv = await Herkenner.inbed(feiten.map { "title: none | text: " + $0 }, c)
    let bv = await Herkenner.inbed(berichten.map { "task: search result | query: " + $0.0 }, c)
    let cos = bv.map { q in fv.map { Vervangen.cosinus(q, $0) } }
    for (i, (b, goud)) in berichten.enumerated() {
      let top = cos[i].indices.sorted { cos[i][$0] > cos[i][$1] }.prefix(3)
      print(String(format: "  %@ | top: %@", b, top.map { String(format: "%.2f%@ %@", cos[i][$0], goud.contains($0) ? "*" : "", String(feiten[$0].prefix(24))) }.joined(separator: "; ")))
    }
    var beste: (Float, Float, Uitslag)?
    for m in stride(from: Float(0.40), through: 0.80, by: 0.05) {
      for g in stride(from: Float(0.0), through: 0.25, by: 0.05) {
        Ophalen.vectorMin = m; Ophalen.marge = g
        let u = tel { i in
          let b = berichten[i].0
          return Set(Ophalen.kies(b, feiten, cos: cos[i], groep: { groep($0, b) }).filter { magGevoelig($0, b) })
        }
        print(String(format: "  vectorMin %.2f marge %.2f: %d gevonden, %d vals, %d vergiftigd", m, g, u.raak, u.vals, u.vergiftigd))
        // Beste: meeste treffers met niet meer valse treffers en vergiftigde berichten dan BM25 alleen.
        if u.vals <= bm.vals && u.vergiftigd <= bm.vergiftigd, u.raak > (beste?.2.raak ?? -1) { beste = (m, g, u) }
      }
    }
    if let beste { druk(String(format: "nieuw: BM25 + groepen + EmbeddingGemma (vectorMin %.2f, marge %.2f)", beste.0, beste.1), beste.2) }
    else { print("geen vectorinstelling zonder extra valse treffers") }
  }
}
