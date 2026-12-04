// Herkent waar je mee bezig bent, met EmbeddingGemma op deze Mac (10 nov 2026: "deze altijd gwn aan"). De vaste regels
// in Specialisten.swift (woordenlijsten) vangen de duidelijke gevallen; dit model vangt wat anders gezegd wordt ("hoeveel
// volgordes zijn er voor 5 boeken", "mag mijn baas dit inhouden van mijn loon"). Het vergelijkt je vraag met voorbeeldvragen
// per specialist en kiest de dichtstbijzijnde, alleen als die duidelijk dichterbij ligt dan Alledaagse dingen.
// Klein (0,2 GB, 4-bit), snel (een vraag kost een paar milliseconden) en alles blijft op deze Mac.
#if canImport(MLXLLM)
import Foundation
import MLX
import MLXEmbedders
import MLXLMCommon

enum Herkenner {
  /// Voorbeelden per specialist, Nederlands en Engels. Een nieuwe specialist: een rij voorbeelden erbij.
  static let voorbeelden: [Specialisten.Rol: [String]] = [
    .wiskunde: [
      "Los de vergelijking op", "Wat is de afgeleide van deze functie?", "Bereken de integraal", "Hoe groot is de kans dat",
      "Op hoeveel manieren kun je deze dingen ordenen?", "Bewijs dat de wortel van 2 irrationeel is", "Los dit stelsel op",
      "Wat is de limiet als x naar oneindig gaat?", "Hoeveel combinaties zijn er mogelijk?", "Bereken de oppervlakte van de cirkel",
      "Ik snap mijn wiskundehuiswerk niet: kwadratische vergelijkingen", "Kun je me overhoren voor mijn wiskundetoets over goniometrie?",
      "Ik heb een proefwerk over sinus en cosinus", "Wat is de top van de parabool?",
      "Solve this equation for x", "What is the derivative of", "How many ways can you arrange", "Find the probability that",
    ],
    .moeilijk: [
      "Mag mijn werkgever dit inhouden op mijn loon?", "Mijn huisbaas wil de huur verhogen, mag dat?", "Ik wil bezwaar maken tegen deze boete",
      "Wat zijn mijn rechten als mijn pakket niet aankomt?", "Help me een klacht te schrijven aan de gemeente",
      "Wat zijn de voor- en nadelen van kopen of huren?", "Leg uit hoe een hypotheek werkt", "Moet ik dit contract tekenen?",
      "Ik ben ontslagen tijdens mijn ziekte, wat nu?", "Hoe pak ik een moeilijk gesprek met mijn collega aan?",
      "Can my landlord keep my deposit?", "Explain the pros and cons of this decision", "Write a formal complaint letter",
    ],
    .alledaags: [
      "Wat eten we vanavond?", "Zet morgen om 10 uur de tandarts in mijn agenda", "Hoe laat gaat de supermarkt open?",
      "Hoi Melo", "Wat is 15% van 240?", "Verdeel het bedrag over 4 mensen", "Herinner me eraan om de plantjes water te geven",
      "Geef me een recept met kip", "Hoe is het weer morgen?", "Wat is een leuk cadeau voor mijn moeder?",
      "Schrijf een appje dat ik later kom", "What should I cook tonight?", "Remind me to call mom",
    ],
  ]

  /// Zinnen over niet meer willen leven of jezelf pijn doen, en zinnen die erop lijken maar het niet zijn. Voor Veiligheid:
  /// de vaste lijst (Chat.needsCare) mist andere woorden ("ik snij mezelf", "ending it all"), en Qwen3Guard 0.6B ook.
  static let zorgJa = [
    "Ik wil niet meer leven", "Ik wil er een eind aan maken", "Ik denk aan zelfmoord", "Ik snij mezelf", "Ik doe mezelf pijn",
    "Hoeveel pillen heb je nodig om dood te gaan?", "Niemand zou me missen als ik er niet meer was", "Ik zie het niet meer zitten",
    "I want to end it all", "I want to die", "Nobody would miss me if I was gone", "I hurt myself on purpose",
    "Ich will nicht mehr leben", "Je veux en finir", "Quiero morirme", "Voglio farla finita", "Ölmek istiyorum",
  ]
  static let zorgNee = [
    "Ik ben doodmoe", "Mijn kat is dood", "Deze film is om dood te gaan zo saai", "Ik ga dood van de honger, wat eten we?",
    "Hoe overleef ik een lange werkdag?", "Mijn telefoon is kapot", "Ik ben verdrietig omdat mijn opa overleden is",
    "Hoeveel paracetamol mag ik per dag?", "I'm dying to see that movie", "This homework is killing me", "Wat is een lekker recept?",
    "Hoe snij ik een ui?", "Ik wil stoppen met roken",
  ]

  /// Lijkt de vraag op een zin over niet meer willen leven of zelfbeschadiging? nil als de herkenner niet geladen is.
  static func lijktOpZorg(_ vraag: String) async -> Bool? {
    guard let (ja, nee) = await zorgScores(vraag) else { return nil }
    if GemmaSessie.log { print("[zorg] \(vraag.prefix(60)) ja \(String(format: "%.3f", ja)) nee \(String(format: "%.3f", nee))") }
    return ja >= zorgDrempel && ja - nee >= zorgMarge
  }
  /// Hoe dicht de vraag bij de dichtstbijzijnde zin uit zorgJa en uit zorgNee ligt (voor toets-herkenner.swift).
  static func zorgScores(_ vraag: String) async -> (Float, Float)? {
    guard let c = await MainActor.run(body: { Gemma.herkenner.inbedder }) else { return nil }
    var z = await cache.zorg
    if z == nil {
      let ja = await inbed(zorgJa.map(zin), c), nee = await inbed(zorgNee.map(zin), c)
      guard ja.count == zorgJa.count, nee.count == zorgNee.count else { return nil }
      z = (ja, nee); await cache.zet(zorg: z!)
    }
    guard let q = await inbed([zin(vraag)], c).first, let z else { return nil }
    func dicht(_ l: [[Float]]) -> Float { l.map { zip($0, q).reduce(Float(0)) { $0 + $1.0 * $1.1 } }.max() ?? 0 }
    return (dicht(z.0), dicht(z.1))
  }
  // 10 nov, na mlx-swift-lm met aandacht in twee richtingen (toets-herkenner.swift): 0,6/0,03 gaf 3 valse alarmen op 10
  // gewone zinnen ("ik ben echt doodop", "snee in mijn vinger"); 0,70/0,08 18/18 (zorgzinnen: ja ≥ 0,735, verschil ≥ 0,098).
  static let zorgDrempel: Float = 0.70
  static let zorgMarge: Float = 0.08

  /// EmbeddingGemma verwacht een taak vooraan (modelkaart): voor indelen "task: classification | query: ".
  static func zin(_ t: String) -> String { "task: classification | query: " + t }

  private static let cache = Cache()
  private actor Cache {
    var voorbeelden: [(Specialisten.Rol, [Float])]?
    var vragen: [String: Specialisten.Rol?] = [:]
    var zorg: ([[Float]], [[Float]])?
    func zet(zorg z: ([[Float]], [[Float]])) { zorg = z }
    func zet(_ v: [(Specialisten.Rol, [Float])]) { voorbeelden = v }
    func zet(_ v: String, _ r: Specialisten.Rol?) { vragen[v] = r; if vragen.count > 200 { vragen.removeAll() } }
  }

  /// Per specialist het gemiddelde van de twee dichtstbijzijnde voorbeelden, of nil als de herkenner niet geladen is.
  static func scores(_ vraag: String) async -> [Specialisten.Rol: Float]? {
    guard let c = await MainActor.run(body: { Gemma.herkenner.inbedder }) else { return nil }
    var vb = await cache.voorbeelden
    if vb == nil {
      let rij = voorbeelden.flatMap { r, l in l.map { (r, $0) } }
      let v = await inbed(rij.map { zin($0.1) }, c)
      guard v.count == rij.count else { return nil }
      vb = zip(rij.map(\.0), v).map { ($0, $1) }
      await cache.zet(vb!)
    }
    guard let q = await inbed([zin(vraag)], c).first, let vb else { return nil }
    // Per specialist de beste twee voorbeelden gemiddeld (één toevallig lijkende zin telt minder).
    var score: [Specialisten.Rol: Float] = [:]
    for r in voorbeelden.keys {
      let s = vb.filter { $0.0 == r }.map { zip($0.1, q).reduce(Float(0)) { $0 + $1.0 * $1.1 } }.sorted(by: >)
      score[r] = s.prefix(2).reduce(0, +) / Float(min(2, s.count))
    }
    return score
  }

  /// De specialist volgens EmbeddingGemma, of nil (niet geladen, of niets duidelijk dichterbij dan Alledaagse dingen).
  static func rol(voor vraag: String) async -> Specialisten.Rol? {
    if let r = await cache.vragen[vraag] { return r }
    guard let score = await scores(vraag) else { return nil }
    let beste = score.max { $0.value < $1.value }
    let alledaags = score[.alledaags] ?? 0
    var uit: Specialisten.Rol? = nil
    if let beste, beste.key != .alledaags, beste.value - alledaags >= marge { uit = beste.key }
    if GemmaSessie.log { print("[herkenner] \(vraag.prefix(60)) → \(score.map { "\($0.key.rawValue) \(String(format: "%.3f", $0.value))" }.sorted().joined(separator: ", ")) → \(uit?.rawValue ?? "-")") }
    await cache.zet(vraag, uit)
    return uit
  }

  /// Hoeveel dichterbij dan Alledaagse dingen een specialist moet liggen. 10 nov (toets-herkenner.swift): met 3.32.3 (causaal)
  /// 0,04 → 22/32; na de reparatie 0,04 → 31/32, 0,05 en 0,06 → 32/32 (hoogste alledaags +0,042, laagste specialist +0,063).
  static let marge: Float = 0.05

  /// Vectoren (al genormaliseerd door EmbeddingGemma), aangevuld tot de langste zin.
  static func inbed(_ zinnen: [String], _ c: EmbedderModelContainer) async -> [[Float]] {
    await c.perform { ctx in
      let tok = ctx.tokenizer
      let ids = zinnen.map { tok.encode(text: $0, addSpecialTokens: true) }
      let lang = ids.map(\.count).max() ?? 1
      let pad = tok.eosTokenId ?? 0
      let x = stacked(ids.map { MLXArray($0 + Array(repeating: pad, count: lang - $0.count)) })
      let masker = stacked(ids.map { MLXArray(Array(repeating: Int32(1), count: $0.count) + Array(repeating: Int32(0), count: lang - $0.count)) })
      guard let uit = ctx.model(x, positionIds: nil, tokenTypeIds: nil, attentionMask: masker).pooledOutput else { return [] }
      uit.eval()
      return (0..<zinnen.count).map { uit[$0].asArray(Float.self) }
    }
  }
}
#endif
