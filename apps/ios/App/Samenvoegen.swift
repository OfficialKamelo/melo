// Over jou voegt verwante feiten samen (14 nov 2026, idee uit MemLite, MIT, opnieuw gebouwd). "Mijn dochter heet Noor." en
// "Mijn dochter is 6." worden "Mijn dochter Noor is 6." Zo past er meer in het budget per bericht en ziet de AI één heel feit.
// - Wie hoort bij wie: hetzelfde begin over een ander ("mijn dochter", "mijn zus") of dezelfde naam ("Noor", "Sam"),
//   alleen feiten uit een gesprek of overgenomen, nooit gevoelig met niet-gevoelig door elkaar, hooguit 4 per groep.
// - Gemma schrijft de zin. De app controleert hem: elk inhoudswoord van de oude feiten staat erin, er komt geen nieuw
//   inhoudswoord bij, en hij is niet langer dan een feit (120). Klopt dat niet, dan blijft alles zoals het was.
// - De oude feiten gaan naar Eerder met de reden "samengevoegd". Eens per week, alleen als Gemma al geladen is.
// - Feiten met een vaste soort (woonplaats, werk, naam, leeftijd) gaan nooit mee: die moeten los vervangen kunnen worden.
// Alleen Foundation: zelfde bestand in melo-ios (App/) en melo-mac. Getoetst met toets-samenvoegen.sh.
import Foundation

enum Samenvoegen {
  static let maxLengte = 120, maxPerGroep = 4
  /// Eens per zoveel dagen.
  static let elkeDagen: Double = 7

  struct Stuk { var tekst: String; var magMee: Bool; var gevoelig: Bool }

  /// Groepen van feiten (indexen) die over dezelfde persoon of hetzelfde gaan. Elk feit zit in hooguit één groep.
  static func groepen(_ stukken: [Stuk]) -> [[Int]] {
    // Een naam telt alleen als hij van een mens is: hij staat ergens bij "mijn dochter" of na "heet" ("Ik woon in Utrecht" en
    // "Ik werk in Utrecht" gaan dus niet samen; "Mijn dochter heet Noor" en "Noor is 6" wel).
    let alle = stukken.map { onderwerpen($0.tekst) }
    let mensen = Set(zip(stukken, alle).flatMap { s, o -> [String] in
      let w = Vervangen.tekens(s.tekst)
      guard o.contains(where: { $0.hasPrefix("mijn ") }) || !Set(w).isDisjoint(with: heetWoorden) else { return [] }
      return o.filter { $0.hasPrefix("naam ") }
    })
    var sleutels: [String: [Int]] = [:]
    for (i, s) in stukken.enumerated() where s.magMee {
      for k in alle[i] where k.hasPrefix("mijn ") || mensen.contains(k) { sleutels[k, default: []].append(i) }
    }
    var gebruikt = Set<Int>(), uit: [[Int]] = []
    // Grootste groepen eerst, zodat een feit bij zijn beste groep komt.
    for (_, l) in sleutels.sorted(by: { $0.value.count != $1.value.count ? $0.value.count > $1.value.count : $0.key < $1.key }) {
      var g = l.filter { !gebruikt.contains($0) }
      // Niet gevoelig en niet-gevoelig samen: een samengevoegd feit over gezondheid gaat alleen nog mee bij gezondheid.
      if let eerste = g.first { g = g.filter { stukken[$0].gevoelig == stukken[eerste].gevoelig } }
      g = Array(g.prefix(maxPerGroep))
      guard g.count >= 2, g.map({ stukken[$0].tekst.count }).reduce(0, +) <= maxLengte + 20 else { continue }
      gebruikt.formUnion(g); uit.append(g)
    }
    return uit
  }

  /// Waar een feit over gaat: "mijn dochter" (bezittelijk + zelfstandig naamwoord), of een naam midden in de zin.
  static func onderwerpen(_ t: String) -> Set<String> {
    var uit = Set<String>()
    let w = Vervangen.tekens(t)
    if w.count >= 2, Vervangen.bezittelijk.contains(w[0]), Vervangen.mensen.contains(w[1]) { uit.insert("mijn " + w[1]) }
    // Namen: woorden met een hoofdletter die niet vooraan staan ("Mijn dochter heet Noor", "Noor is 6").
    let ruw = t.split { !$0.isLetter }.map(String.init)
    for (i, n) in ruw.enumerated() where n.count >= 2 && n.first!.isUppercase && !(i == 0 && ikOfMijn.contains(n.lowercased())) {
      uit.insert("naam " + n.lowercased())
    }
    return uit
  }
  static let heetWoorden: Set<String> = ["heet", "named", "called", "heißt", "heisst"]
  static let ikOfMijn: Set<String> = ["ik", "i", "ich", "mijn", "my", "mein", "meine", "we", "wij", "wir", "onze", "our"]

  static let instructies = """
    Combine the facts below about the same person into ONE short, natural sentence in the same language as the facts. \
    Keep every detail exactly, add nothing, do not explain. Write only the sentence.
    """
  static func vraag(_ feiten: [String]) -> String { "Facts:\n" + feiten.map { "- " + $0 }.joined(separator: "\n") }

  /// Klopt de samengevoegde zin? Elk inhoudswoord van de oude feiten erin (op stam), geen nieuw inhoudswoord, niet te lang,
  /// één regel. Ontkenning moet ook mee: "geen" in een oud feit moet in de nieuwe zin staan.
  static func klopt(_ samen: String, bronnen: [String]) -> Bool {
    let s = samen.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !s.isEmpty, s.count <= maxLengte, !s.contains("\n") else { return false }
    let nieuw = Set(Ophalen.termen(s)), oud = Set(bronnen.flatMap(Ophalen.termen))
    // Lijmwoorden ("heet", "is") mogen wegvallen: "Mijn dochter heet Noor" + "Noor is 6" → "Mijn dochter Noor is 6".
    let alles = oud.subtracting(toegestaan).allSatisfy { o in nieuw.contains { Ophalen.lijkt($0, o) } }
    let niksErbij = nieuw.allSatisfy { n in oud.contains { Ophalen.lijkt($0, n) } || toegestaan.contains(n) }
    let ontkend = bronnen.contains { Vervangen.ontkend(Vervangen.tekens($0)) }
    return alles && niksErbij && (!ontkend || Vervangen.ontkend(Vervangen.tekens(s)))
  }
  /// Woorden die Gemma mag toevoegen om er één zin van te maken.
  static let toegestaan = Set(["heet", "is", "zijn", "die", "dat", "and", "who", "which", "named", "called", "heißt", "ist", "der", "die",
                               "jaar", "years", "jahre", "oud", "old", "alt"].map(Ophalen.stam))
}
