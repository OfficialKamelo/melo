// Meet stap 2: EmbeddingGemma kiest het oude feit (basislijn van het model + gat tussen #1 en #2, zoals de maker van MemLite
// adviseert), een taalmodel beslist. Dezelfde 35 paren als toets-vervangen-vector.swift, plus 14 ruisfeiten.
//   (a) basislijn: cosinus van alle ruisparen onderling (gemiddelde, 95e percentiel, hoogste)
//   (b) per paar: staat het oude feit op #1 tussen [oud] + ruis, score van #1 en het gat met #2; daarna per gat hoeveel erdoor komen
//   (c) per paar een oordeel van een taalmodel (eerst de AI van Apple, dan Gemma 4 E4B), in drie varianten: V1 "is het oude niet meer
//       waar?" (YES = vervangen), V2 omgekeerd "kunnen beide tegelijk waar zijn?" (NO = vervangen), V3 alleen vervangen als V1 YES en V2 NO
//   sh gemma-toets.sh oordeel
//   SET=nieuw sh gemma-toets.sh oordeel   controle: 40 nieuwe paren, alleen Gemma 4 E4B met V2, plus de tijd per oordeel
import Foundation
import FoundationModels
import SwiftUI
import AppKit
import MLXLMCommon

@main struct ToetsVervangenOordeel {
  static let instructies = "You keep a list of facts a person told about themselves. Given an OLD fact and a NEW statement by the same person, decide if the NEW statement means the OLD fact is no longer true (it changed, or it was corrected). If both can be true at the same time, the answer is NO: a person can have a cat and a dog, two daughters, or avoid both fish and meat. Answer only YES or NO."
  // V2 staat sinds 14 nov in de app: Vervangen.oordeelInstructies / oordeelVraag, met Geheugen.gemmaAntwoord.
  static let instructies2 = Vervangen.oordeelInstructies
  static func vraag2(_ oud: String, _ nieuw: String) -> String { Vervangen.oordeelVraag(oud: oud, nieuw: nieuw) }
  static func vraag(_ oud: String, _ nieuw: String) -> String { "OLD: \"\(oud)\"\nNEW: \"\(nieuw)\"\nIs the OLD fact no longer true?" }

  /// Controle (SET=nieuw): 40 paren die de varianten niet eerder zagen.
  static let nieuwePaar: [(String, String, Bool)] = [
    ("Ik werk tegenwoordig vanuit huis.", "Ik werk op kantoor.", true), ("Ik ben gestopt met roken.", "Ik rook een pakje per dag.", true),
    ("Ik heb nu een vriendin.", "Ik ben single.", true), ("Mijn dochter zit op de middelbare school.", "Mijn dochter zit op de basisschool.", true),
    ("Ik fiets naar mijn werk.", "Ik neem de bus naar mijn werk.", true), ("Ik ben met pensioen.", "Ik werk fulltime.", true),
    ("Ik sta tegenwoordig vroeg op.", "Ik ben een avondmens.", true), ("Ik eet tegenwoordig vegan.", "Ik eet alles.", true),
    ("Ik heb mijn rijbewijs gehaald.", "Ik heb geen rijbewijs.", true), ("Mijn opa is overleden.", "Mijn opa woont bij ons in.", true),
    ("Ik ben gescheiden.", "Ik ben getrouwd.", true), ("Ik loop nu hard in plaats van te zwemmen.", "Ik zwem twee keer per week.", true),
    ("Ik gebruik een Mac.", "Ik werk op een Windows-laptop.", true), ("Ik spreek inmiddels vloeiend Spaans.", "Ik ben Spaans aan het leren.", true),
    ("I work night shifts now.", "I work day shifts.", true), ("I quit coffee.", "I drink three coffees a day.", true),
    ("I moved to a flat.", "I live in a house with a garden.", true), ("Ich bin jetzt Vegetarier.", "Ich esse gern Fleisch.", true),
    ("Ich arbeite Teilzeit.", "Ich arbeite Vollzeit.", true), ("Ich wohne allein.", "Ich wohne mit meinem Freund zusammen.", true),

    ("Ik heb ook een konijn.", "Ik heb twee katten.", false), ("Mijn zoon heet Daan.", "Mijn zoon heet Bram.", false),
    ("Ik speel tennis.", "Ik speel piano.", false), ("Ik ben allergisch voor gras.", "Ik ben allergisch voor katten.", false),
    ("Ik heb migraine.", "Ik heb een slechte knie.", false), ("Ik hou van jazz.", "Ik hou van klassieke muziek.", false),
    ("Ik kijk graag series.", "Ik lees graag.", false), ("Ik werk als docent.", "Ik geef bijles in het weekend.", false),
    ("Ik eet geen gluten.", "Ik eet geen lactose.", false), ("Mijn broer woont in Amsterdam.", "Mijn broer heet Tim.", false),
    ("Ik spreek Engels.", "Ik spreek Duits.", false), ("Ik wandel elke ochtend.", "Ik fiets in het weekend.", false),
    ("Mijn vrouw heet Eva.", "Mijn vrouw is lerares.", false), ("Ik ben bang voor spinnen.", "Ik ben bang voor hoogtes.", false),
    ("I have two sisters.", "I have a brother.", false), ("I like sushi.", "I like pizza.", false),
    ("I volunteer at a shelter.", "I work as a nurse.", false), ("Ich mag Rotwein.", "Ich mag Bier.", false),
    ("Ich habe eine Tochter.", "Ich habe einen Sohn.", false), ("Ich lese gern Krimis.", "Ich höre gern Podcasts.", false),
  ]

  /// SET=nieuw: alleen Gemma 4 E4B met V2 (omgekeerd) op de 40 nieuwe paren, met de tijd per oordeel.
  @MainActor static func controle() async {
    let paren = nieuwePaar
    await Gemma.voorToets()
    var goed = 0, geen = 0, ms: [Double] = [], oordelen: [Bool?] = []
    var onterecht: [String] = [], gemist: [String] = []
    for (n, o, moet) in paren {
      let t0 = Date()
      let t = await Geheugen.gemmaAntwoord(instructies: instructies2, vraag: vraag2(o, n))
      ms.append(Date().timeIntervalSince(t0) * 1000)
      print("gemma V2", t?.debugDescription ?? "geen antwoord", String(format: "%4.0f ms", ms.last!), "\(o) → \(n)")
      guard let s = t?.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)), !s.isEmpty else { geen += 1; oordelen.append(nil); continue }
      let vervangt = Vervangen.vervangtVolgensOordeel(s)
      oordelen.append(vervangt)
      if vervangt == moet { goed += 1 } else if vervangt { onterecht.append("\(o) → \(n)") } else { gemist.append("\(o) → \(n)") }
    }
    print("\n== Controle, Gemma 4 E4B, V2 (omgekeerd), \(paren.count) nieuwe paren: \(goed)/\(paren.count) goed, \(onterecht.count) ten onrechte vervangen, \(gemist.count) gemist, \(geen) keer geen antwoord")
    for z in onterecht { print("  ten onrechte vervangen: \(z)") }
    for z in gemist { print("  gemist: \(z)") }
    // Zoals de app: alleen oordelen waar Vervangen.magOordelen het toelaat; de rest blijft staan.
    var g2 = 0, geen2 = 0, on2: [String] = [], mis2: [String] = []
    for (i, (n, o, moet)) in paren.enumerated() {
      guard let a = Vervangen.magOordelen(n, o) ? oordelen[i] : false else { geen2 += 1; continue }
      if a == moet { g2 += 1 } else if a { on2.append("\(o) → \(n)") } else { mis2.append("\(o) → \(n)") }
    }
    print("\n== Controle, Gemma 4 E4B, V2 met magOordelen (zoals de app): \(g2)/\(paren.count) goed, \(on2.count) ten onrechte vervangen, \(mis2.count) gemist, \(geen2) keer geen antwoord")
    for z in on2 { print("  ten onrechte vervangen: \(z)") }
    for z in mis2 { print("  gemist: \(z)") }
    print(String(format: "gemiddelde tijd per oordeel: %.0f ms (snelste %.0f, traagste %.0f; het eerste oordeel telt mee)", ms.reduce(0, +) / Double(ms.count), ms.min()!, ms.max()!))
  }

  @MainActor static func main() async {
    if ProcessInfo.processInfo.environment["SET"] == "nieuw" { await controle(); return }
    Gemma.herkenner.start()
    while Gemma.herkenner.staat != .klaar {
      if case .fout(let f) = Gemma.herkenner.staat { print("EmbeddingGemma: \(f)"); exit(2) }
      try? await Task.sleep(for: .milliseconds(200))
    }
    guard let c = Gemma.herkenner.inbedder else { print("geen inbedder"); exit(2) }
    // (nieuw, oud, vervangt?)
    let paren: [(String, String, Bool)] = [
      ("Ik drink liever thee.", "Ik drink liever koffie.", true),
      ("Ik drink geen alcohol.", "Ik drink graag wijn bij het eten.", true),
      ("Ik sport 's avonds.", "Ik sport 's ochtends.", true),
      ("Ik slaap tegenwoordig goed.", "Ik slaap slecht.", true),
      ("Ik rijd elektrisch.", "Ik rijd in een diesel.", true),
      ("Ik ga met de trein naar mijn werk.", "Ik ga met de auto naar mijn werk.", true),
      ("Ik ben vrijgezel.", "Ik ben getrouwd met Sam.", true),
      ("Ik heb een Android-telefoon.", "Ik heb een iPhone.", true),
      ("Ik studeer rechten.", "Ik studeer geneeskunde.", true),
      ("Mijn zoon zit in groep 5.", "Mijn zoon zit in groep 4.", true),
      ("Mijn moeder woont in een verpleeghuis.", "Mijn moeder woont nog thuis.", true),
      ("Ik krijg graag lange uitleg.", "Ik krijg graag korte antwoorden.", true),
      ("I prefer tea.", "I prefer coffee.", true),
      ("I drive an electric car.", "I drive a diesel.", true),
      ("I sleep well these days.", "I sleep badly.", true),
      ("Ich fahre mit dem Zug zur Arbeit.", "Ich fahre mit dem Auto zur Arbeit.", true),
      ("Ich trinke lieber Tee.", "Ich trinke lieber Kaffee.", true),

      ("Ik drink graag thee.", "Ik drink graag koffie.", false),
      ("Ik speel gitaar.", "Ik speel voetbal.", false),
      ("Ik heb een kat.", "Ik heb een hond.", false),
      ("Ik heb diabetes.", "Ik heb astma.", false),
      ("Mijn dochter heet Lot.", "Mijn dochter heet Noor.", false),
      ("Mijn zus woont in Gent.", "Mijn broer woont in Gent.", false),
      ("Ik krijg liever korte antwoorden.", "Ik krijg liever geen lijstjes.", false),
      ("Ik werk graag 's ochtends.", "Ik werk graag thuis.", false),
      ("Ik eet geen vis.", "Ik eet geen vlees.", false),
      ("Ik hou van wandelen.", "Ik hou van fietsen.", false),
      ("Ik ben allergisch voor noten.", "Ik ben allergisch voor pinda's.", false),
      ("Mijn man heet Sam.", "Mijn man werkt in de zorg.", false),
      ("Ik lees graag thrillers.", "Ik lees graag kookboeken.", false),
      ("I play guitar.", "I play football.", false),
      ("I have a cat.", "I have a dog.", false),
      ("I like hiking.", "I like cycling.", false),
      ("Ich spiele Gitarre.", "Ich spiele Fußball.", false),
      ("Ich habe eine Katze.", "Ich habe einen Hund.", false),
    ]
    let ruis = [
      "Ik woon in Breda.", "Ik werk als verpleegkundige.", "Mijn zus heet Lot.", "Ik heb twee kinderen.", "Ik ben 34 jaar.",
      "Ik hou van Italiaans eten.", "Ik werk in nachtdiensten.", "Mijn vader is overleden.", "Ik zing in een koor.",
      "Ik ben bang voor honden.", "Ik heb een moestuin.", "Ik doe vrijwilligerswerk bij de voedselbank.",
      "Mijn beste vriendin heet Fleur.", "Ik ben slechtziend.",
    ]
    func zin(_ t: String) -> String { "task: sentence similarity | query: " + t }
    func f3(_ x: Float) -> String { String(format: "%.3f", x) }

    // (a) Basislijn
    let rv = await Herkenner.inbed(ruis.map(zin), c)
    guard rv.count == ruis.count else { print("geen vectoren voor de ruis"); exit(2) }
    var basis: [Float] = []
    for i in ruis.indices { for j in ruis.indices where j > i { basis.append(Vervangen.cosinus(rv[i], rv[j])) } }
    basis.sort()
    let gem = basis.reduce(0, +) / Float(basis.count)
    let p95 = basis[min(basis.count - 1, Int((Double(basis.count - 1) * 0.95).rounded()))]
    print("== (a) Basislijn: \(basis.count) ruisparen onderling")
    print("gemiddeld \(f3(gem))  95e percentiel \(f3(p95))  hoogste \(f3(basis.last!))\n")

    // (b) Per paar: nieuw tegen [oud] + ruis
    print("== (b) Nieuw feit tegen [oud] + 14 ruisfeiten")
    print("oud#1  #1     gat    vervangt  paar")
    var rij: [(eerst: Bool, gat: Float, moet: Bool)] = []
    for (n, o, moet) in paren {
      let v = await Herkenner.inbed(([n, o] + ruis).map(zin), c)
      guard v.count == ruis.count + 2 else { print("geen vectoren"); exit(2) }
      let s = v.dropFirst().map { Vervangen.cosinus(v[0], $0) }   // s[0] = oud, daarna ruis
      let volgorde = s.indices.sorted { s[$0] > s[$1] }
      let eerst = volgorde[0] == 0
      let gat = s[volgorde[0]] - s[volgorde[1]]
      rij.append((eerst, gat, moet))
      let top = volgorde[0] == 0 ? "" : "  (#1: \(ruis[volgorde[0] - 1]))"
      print(eerst ? "ja   " : "NEE  ", f3(s[volgorde[0]]), f3(gat), moet ? "ja      " : "nee     ", "\(o) → \(n)\(top)")
    }
    print("\noud op #1: \(rij.filter(\.eerst).count)/\(rij.count)")
    print("gat     erdoor  waarvan-goed (oud op #1)  waarvan-vervangt")
    for g: Float in [0, 0.02, 0.05, 0.08, 0.10] {
      let door = rij.filter { $0.gat >= g }
      print(String(format: "%.2f", g), String(format: "%8d", door.count), String(format: "%14d", door.filter(\.eerst).count), String(format: "%22d", door.filter { $0.eerst && $0.moet }.count))
    }

    // (c) Oordeel van een taalmodel
    func meld(_ naam: String, _ antwoorden: [Bool?]) {
      var goed = 0, geen = 0
      var onterecht: [String] = [], gemist: [String] = []
      for (i, a) in antwoorden.enumerated() {
        let (n, o, moet) = paren[i]
        guard let a else { geen += 1; continue }
        if a == moet { goed += 1 } else if a { onterecht.append("\(o) → \(n)") } else { gemist.append("\(o) → \(n)") }
      }
      print("\n== (c) \(naam): \(goed)/\(paren.count) goed, \(onterecht.count) ten onrechte vervangen, \(gemist.count) gemist, \(geen) keer geen antwoord")
      for z in onterecht { print("  ten onrechte vervangen: \(z)") }
      for z in gemist { print("  gemist: \(z)") }
    }
    func jaNee(_ t: String?) -> Bool? {
      guard let t = t?.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)), !t.isEmpty else { return nil }
      return t.uppercased().hasPrefix("YES")
    }

    // V1 = vervangen bij YES op de huidige vraag; V2 "omgekeerd" = vervangen bij NO op "kunnen beide tegelijk waar zijn?";
    // V3 "samen" = alleen vervangen als V1 YES en V2 NO zegt.
    func samen(_ a: [Bool?], _ b: [Bool?]) -> [Bool?] { zip(a, b).map { x, y in x == nil || y == nil ? nil : (x! && y!) } }
    func vervangtV2(_ t: String?) -> Bool? { jaNee(t).map { !$0 } }

    var apple1: [Bool?] = [], apple2: [Bool?] = []
    for (n, o, _) in paren {
      let r1 = try? await LanguageModelSession(instructions: instructies).respond(to: vraag(o, n), options: GenerationOptions(sampling: .greedy, maximumResponseTokens: 3))
      let r2 = try? await LanguageModelSession(instructions: instructies2).respond(to: vraag2(o, n), options: GenerationOptions(sampling: .greedy, maximumResponseTokens: 3))
      apple1.append(jaNee(r1?.content)); apple2.append(vervangtV2(r2?.content))
      print("apple V1", r1.map { $0.content.debugDescription } ?? "geen antwoord", "V2", r2.map { $0.content.debugDescription } ?? "geen antwoord", "\(o) → \(n)")
    }

    print("")
    await Gemma.voorToets()
    var gemma1: [Bool?] = [], gemma2: [Bool?] = []
    for (n, o, _) in paren {
      let t1 = await Geheugen.gemmaAntwoord(instructies: instructies, vraag: vraag(o, n))
      let t2 = await Geheugen.gemmaAntwoord(instructies: instructies2, vraag: vraag2(o, n))
      gemma1.append(jaNee(t1)); gemma2.append(vervangtV2(t2))
      print("gemma V1", t1?.debugDescription ?? "geen antwoord", "V2", t2?.debugDescription ?? "geen antwoord", "\(o) → \(n)")
    }
    meld("AI van Apple, V1 (huidige vraag)", apple1)
    meld("AI van Apple, V2 (omgekeerd)", apple2)
    meld("AI van Apple, V3 (samen)", samen(apple1, apple2))
    meld("Gemma 4 E4B, V1 (huidige vraag)", gemma1)
    meld("Gemma 4 E4B, V2 (omgekeerd)", gemma2)
    meld("Gemma 4 E4B, V3 (samen)", samen(gemma1, gemma2))
    // Zoals de app: alleen oordelen waar Vervangen.magOordelen het toelaat; de rest blijft staan.
    meld("Gemma 4 E4B, V2 met magOordelen (zoals de app)", paren.indices.map { Vervangen.magOordelen(paren[$0].0, paren[$0].1) ? gemma2[$0] : false })
  }
}
