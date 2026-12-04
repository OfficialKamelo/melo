// De takenmotor (Taakmotor.swift) op Gemma 4 E4B en EmbeddingGemma, op deze Mac (12 nov 2026).
// - kiezen: een losse ChatSession zonder tools en zonder denken, temperatuur 0, hooguit 220 tokens. Gemma schrijft JSON;
//   Taakmotor.lees leest strikt en vraagt bij een fout één keer opnieuw. mlx-swift-structured (afgedwongen JSON tijdens het
//   genereren) is niet gebruikt: dat is een nieuw pakket naast de vaste mlx-swift-lm-revisie (38d1493), niet uitgeprobeerd.
// - voorsorteren: EmbeddingGemma vergelijkt de vraag met de voorbeeldvragen per taak (Herkenner.inbed); de beste 8 gaan mee.
import Foundation   // ook zonder MLX: TaakModelKeuze hieronder gebruikt UserDefaults (Release-archief 90)
#if canImport(MLXLLM)
import Foundation
import MLX
import MLXLLM
import MLXLMCommon
#if canImport(MLXGuidedGeneration)
import MLXGuidedGeneration
#endif

enum TaakmotorGemma {
  /// Het model achter de motor, of nil als Gemma niet geladen is. `nul`: altijd temperatuur 0, ook in de toetsbouw met
  /// MELO_TAAK_TEMP (Taakmotor.nulModel: de herkansing na kapotte JSON, E9, 17 nov).
  @MainActor static func model(nul: Bool = false) -> TaakModel? {
    guard let c = Gemma.gedeeld.container else { return nil }
    let adapter = TaakAdapter.laad()
    return { instructies, bericht in
      // Hooguit 45 s per stap (13 nov, zoals App/TaakWereld.swift op de iPhone): wachtte de motor op een model dat niet
      // terugkwam (Gemma bezet, een vastgelopen antwoord), dan bleef de lege ballon staan. Leeg: de motor valt terug op de
      // gewone route; met de stopknop stopt hij meteen (Tijdslimiet geeft dan nil).
      await Tijdslimiet.binnen(45) {
        await GemmaRij.gedeeld.neem()
        defer { Task { await GemmaRij.gedeeld.geef() } }
        if Task.isCancelled { return "" }
        // De LoRA-adapter zit alleen in het model zolang de motor kiest: dezelfde container beantwoordt ook het gewone gesprek.
        // Binnen GemmaRij, dus er loopt niets anders op Gemma terwijl hij erin zit.
        let aan = await TaakAdapter.zetIn(adapter, c)
        // Temperatuur 0 in de app. Alleen in de toetsbouw (VOORBEELD, nooit in een app-bouw: App Store 2.5.19) mag
        // MELO_TAAK_TEMP hem zetten, voor eis E11: elke Gemma-toets 5x met temperatuur (harnas/basis/vijf-keer.sh).
        var temp: Float = 0
        #if VOORBEELD
        if !nul, let t = ProcessInfo.processInfo.environment["MELO_TAAK_TEMP"].flatMap(Float.init) { temp = t }
        #endif
        let s = ChatSession(c, instructions: instructies, generateParameters: GenerateParameters(maxTokens: 450, temperature: temp),
                            additionalContext: GemmaSessie.zonderDenken)
        let t = (try? await s.respond(to: bericht)) ?? ""
        if aan { await TaakAdapter.haalUit(adapter, c) }
        return GemmaSessie.schoon(Denklek.scheid(t).antwoord)
      } ?? ""
    }
  }

  /// Gemma met afgedwongen JSON (17 nov, gelijk met de iPhone): Taakmotor.schema maskeert bij elke stap de tokens die niet
  /// passen (MLXGuidedGeneration, XGrammar); de lus kiest argmax (temperatuur 0). Lukt het niet, dan de gewone weg (model()).
  /// Zonder de LoRA-adapter: die is getraind op vrije tekst, niet op deze weg. Uit met `defaults write eu.kamelo.melo takenmotorSchema -bool NO`.
  @MainActor static func schemaModel() -> TaakSchemaModel? {
#if canImport(MLXGuidedGeneration)
    // Met Melo Cloud of je eigen AI geen Gemma met schema: dan maakt de gekozen route elke stap (2 dec; de takenmotor
    // gebruikte het schemamodel vóór gekozenModel, zodat Gemma op deze Mac toch antwoordde).
    guard !AltijdKluis.aan, TaakModelKeuze.huidig == .gemma, UserDefaults.standard.object(forKey: "takenmotorSchema") as? Bool ?? true,
          TaakAdapter.map == nil, let c = Gemma.gedeeld.container, let gewoon = model() else { return nil }
    return { instructies, bericht, schema in
      let uit: String? = await Tijdslimiet.binnen(45) {
        await GemmaRij.gedeeld.neem()
        defer { Task { await GemmaRij.gedeeld.geef() } }
        if Task.isCancelled { return nil }
        return try? await c.perform { context in
          let v = TokenizerVocabExtractor.extractForGrammar(from: context.tokenizer)
          let gt = try GrammarTokenizer(vocab: v.vocab, vocabType: v.vocabType, eosTokenId: Int32(context.tokenizer.eosTokenId ?? 0))
          let regel = try GrammarConstraint(tokenizer: gt, jsonSchema: schema, fastForward: true, hostTokenizer: context.tokenizer)
          let invoer = try await context.processor.prepare(input: UserInput(chat: [.system(instructies), .user(bericht)], additionalContext: GemmaSessie.zonderDenken))
          var t = ""
          try GuidedGenerationLoop.run(input: invoer, context: context, constraint: regel, maxTokens: 450, vocabSize: gt.vocabSize) { t += $0; return true }
          return t
        }
      } ?? nil
      if let uit, !uit.isEmpty { return uit }
      return await gewoon(instructies, bericht)
    }
#else
    return nil
#endif
  }

  /// Het model volgens TaakModelKeuze (de enige plek waar dat gekozen wordt).
  /// Daaromheen de denkplek (28 nov, DenkplekApp.swift): Melo Kluis, je eigen Tinfoil-sleutel of je eigen server, met het
  /// model op deze Mac als terugval. Op dit toestel = precies wat hier gekozen is.
  @MainActor static func gekozenModel() -> TaakModel? {
    let toestel: TaakModel?
    switch TaakModelKeuze.huidig {
    case .apple: toestel = TaakmodelApple.klaar ? TaakmodelApple.model : nil
    case .gemma: toestel = model()
    }
    guard let toestel else { return nil }
    return DenkplekLijnen.model(toestel: toestel)
  }

  /// Taken op volgorde van gelijkenis met de vraag. Zonder herkenner: de vaste volgorde.
  static let rangschik: TaakRangschikker = { vraag, taken in
    guard let c = await MainActor.run(body: { Gemma.herkenner.inbedder }) else { return taken }
    var vb = await cache.voorbeelden
    if vb == nil {
      let rij = taken.flatMap { t in t.voorbeelden.map { (t.soort, $0) } }
      let v = await Herkenner.inbed(rij.map { Herkenner.zin($0.1) }, c)
      guard v.count == rij.count else { return taken }
      vb = zip(rij.map(\.0), v).map { ($0, $1) }
      await cache.zet(vb!)
    }
    guard let vb, let q = await Herkenner.inbed([Herkenner.zin(vraag)], c).first else { return taken }
    var score: [MotorTaak: Float] = [:]
    for t in taken {
      let s = vb.filter { $0.0 == t.soort }.map { zip($0.1, q).reduce(Float(0)) { $0 + $1.0 * $1.1 } }.sorted(by: >)
      score[t.soort] = s.prefix(2).reduce(0, +) / Float(max(1, min(2, s.count)))
    }
    return taken.sorted { (score[$0.soort] ?? 0) > (score[$1.soort] ?? 0) }
  }

  private static let cache = Cache()
  private actor Cache {
    var voorbeelden: [(MotorTaak, [Float])]?
    func zet(_ v: [(MotorTaak, [Float])]) { voorbeelden = v }
  }
}
/// LoRA-adapter voor de kiezer (stap c, 12 nov 2026): getraind met mlx_lm.lora op ~1800 oefentaken
/// (afmaak-toets/training, TRAINEN.md). Standaard uit. Aan in de app met `defaults write eu.kamelo.melo takenmotorAdapter -bool YES`
/// (map ~/Library/Application Support/Melo/Modellen/takenmotor-lora met adapters.safetensors en adapter_config.json), in de
/// toets met TAAK_ADAPTER=<map>. Laden mislukt (geen map, namen die niet passen): de motor werkt gewoon zonder, met een regel in het log.
enum TaakAdapter {
  static let standaardMap = Gemma.modellen.appending(path: "takenmotor-lora", directoryHint: .isDirectory)

  static var map: URL? {
    if let p = ProcessInfo.processInfo.environment["TAAK_ADAPTER"], !p.isEmpty { return URL(fileURLWithPath: p, isDirectory: true) }
    return UserDefaults.standard.bool(forKey: "takenmotorAdapter") ? standaardMap : nil
  }

  static func laad() -> LoRAContainer? {
    guard let m = map else { return nil }
    do { return try LoRAContainer.from(directory: m) } catch {
      print("[taak] adapter niet geladen (\(m.path)): \(error)"); return nil
    }
  }

  /// Zet de adapter in het model; false als er geen is of het mislukt (dan blijft het model zoals het was).
  static func zetIn(_ a: LoRAContainer?, _ c: ModelContainer) async -> Bool {
    guard let a else { return false }
    do { try await c.perform { ctx in try ctx.model.load(adapter: a) }; return true } catch {
      print("[taak] adapter past niet op het model: \(error)")
      await c.perform { ctx in ctx.model.unload(adapter: a) }
      return false
    }
  }

  static func haalUit(_ a: LoRAContainer?, _ c: ModelContainer) async {
    guard let a else { return }
    await c.perform { ctx in ctx.model.unload(adapter: a) }
  }
}
#endif

/// Welk model achter de takenmotor zit (17 nov 2026), gelijk met de iPhone (App/TaakWereld.swift). Eén plek. Standaard Gemma.
/// `defaults write eu.kamelo.melo takenmotorModel apple` voor Apple Intelligence; in Debug ook -taakModel apple.
enum TaakModelKeuze: String, CaseIterable, Sendable {
  case gemma, apple
  static let sleutel = "takenmotorModel"
  static var huidig: TaakModelKeuze {
#if DEBUG || TOETS
    let a = ProcessInfo.processInfo.arguments
    if let i = a.firstIndex(of: "-taakModel"), i + 1 < a.count, let k = TaakModelKeuze(rawValue: a[i + 1]) { return k }
#endif
    return UserDefaults.standard.string(forKey: sleutel).flatMap(TaakModelKeuze.init) ?? .gemma
  }
}
