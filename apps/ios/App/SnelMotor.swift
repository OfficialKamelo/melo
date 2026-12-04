// SnelMotor.swift: de takenmotor met Gemma 4 E4B sneller (18 nov 2026, plan "gat 2: snelheid"; mediaan was 11,4 s op de
// iPhone 15 Pro, doel < 4 s). Alles achter schakelaars en standaard UIT, net als ZuinigGeheugen. Uitleg: SNEL-TAAKMOTOR.md.
//
// - -snelMotor / UserDefaults melo.snelMotor: de GrammarTokenizer (XGrammar over de woordenlijst van 262.000 tokens) één
//   keer per geladen model, en de gecompileerde regel één keer per schema-tekst. Elke vraag krijgt een clone() van een
//   regel die nooit zelf gebruikt is: XGrammar maakt dan een nieuwe matcher op de beginstand, dus hetzelfde gedrag.
// - -prefixCache / UserDefaults melo.prefixCache: het vaste begin van de instructies (Taakmotor.vasteKop) één keer inlezen in
//   een KV-cache; per vraag een kopie (KVCache.copy(), ook voor RotatingKVCache en QuantizedKVCache) en alleen de rest
//   inlezen. Kost geheugen zolang het model geladen is, daarom een eigen schakelaar.
// - Meting: met -droog of -kleinLog per vraag een regel "[snel] …" met grammatica, inlezen, schrijven, totaal en geheugen
//   (phys_footprint, os_proc_available_memory, MLX actief/cache) voor en na.
import Foundation
import os
#if canImport(MLXLLM)
import MLX
import MLXNN
import MLXLMCommon
#if canImport(MLXGuidedGeneration)
import MLXGuidedGeneration
#endif

enum SnelMotor {
  static var aan: Bool { ProcessInfo.processInfo.arguments.contains("-snelMotor") || UserDefaults.standard.bool(forKey: "melo.snelMotor") }
  static var prefixAan: Bool { Taakmotor.vasteKopEerst }
  /// Alleen loggen in een proef (-droog) of met -kleinLog; nooit in een gewone bouw voor de winkel.
  static var meten: Bool { Droog.aan || KleineSessie.log }

  private static let logboek = Logger(subsystem: "eu.kamelo.melo", category: "snel-motor")
  static func log(_ s: String) {
    guard meten else { return }
    print("[snel] \(s)")
    logboek.notice("\(s, privacy: .public)")
  }

  // MARK: geheugen

  /// "voet 3120 MB, vrij 1830 MB, mlx 2890/120 MB": phys_footprint (wat Jetsam telt), os_proc_available_memory (wat er nog
  /// bij mag), en wat MLX actief en in zijn cache heeft.
  static func geheugen() -> String {
    var info = task_vm_info_data_t()
    var n = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
    let kr = withUnsafeMutablePointer(to: &info) {
      $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &n) }
    }
    let mb = { (b: UInt64) in "\(b / 1_048_576) MB" }
    var s = "voet \(kr == KERN_SUCCESS ? mb(info.phys_footprint) : "?")"
#if os(iOS)
    s += ", vrij \(mb(UInt64(os_proc_available_memory())))"
#endif
    s += ", mlx \(MLX.Memory.activeMemory / 1_048_576)/\(MLX.Memory.cacheMemory / 1_048_576) MB"
    return s
  }

  static func ms(_ t: Double) -> String { "\(Int((t * 1000).rounded())) ms" }

  // MARK: opslag (één model tegelijk)

  /// Wat per geladen model bewaard blijft. Alleen gebruikt binnen ModelContainer.perform (ModelRij: één vraag tegelijk);
  /// het slot beschermt tegen vergeet() vanaf de hoofdthread.
  private final class Opslag: @unchecked Sendable {
    let slot = NSLock()
    var model: ObjectIdentifier?
#if canImport(MLXGuidedGeneration)
    var tokenizer: GrammarTokenizer?
    /// Schema-tekst → regel die nooit zelf schrijft; elke vraag een clone().
    var regels: [String: GrammarConstraint] = [:]
#endif
    /// Sleutel (soort + cache-instellingen) → ingelezen vast begin.
    var voorvoegsels: [String: Voorvoegsel] = [:]
  }
  struct Voorvoegsel { let tokens: [Int32]; let cache: [KVCache] }
  private static let opslag = Opslag()

  /// Bij losLaten/wis van KleinModel: alles weg, zodat het geheugen vrijkomt.
  static func vergeet() {
    opslag.slot.lock(); defer { opslag.slot.unlock() }
    opslag.model = nil
#if canImport(MLXGuidedGeneration)
    opslag.tokenizer = nil; opslag.regels = [:]
#endif
    opslag.voorvoegsels = [:]
  }

  /// Hoort de opslag bij dit model? Anders eerst leeg (een ander of opnieuw geladen model).
  private static func bij(_ context: ModelContext) {
    let id = ObjectIdentifier(context.model)
    if opslag.model != id {
      opslag.model = id
#if canImport(MLXGuidedGeneration)
      opslag.tokenizer = nil; opslag.regels = [:]
#endif
      opslag.voorvoegsels = [:]
    }
  }

#if canImport(MLXGuidedGeneration)
  // MARK: grammatica

  /// De regel voor dit schema. Zonder -snelMotor precies als vroeger (elke vraag alles opnieuw); met -snelMotor de tokenizer
  /// en de gecompileerde regel uit de opslag en een clone() voor deze vraag.
  static func regel(_ context: ModelContext, schema: String) throws -> (GrammarConstraint, Int) {
    guard aan else {
      let v = TokenizerVocabExtractor.extractForGrammar(from: context.tokenizer)
      let gt = try GrammarTokenizer(vocab: v.vocab, vocabType: v.vocabType, eosTokenId: Int32(context.tokenizer.eosTokenId ?? 0))
      return (try GrammarConstraint(tokenizer: gt, jsonSchema: schema, fastForward: true, hostTokenizer: context.tokenizer), gt.vocabSize)
    }
    opslag.slot.lock(); defer { opslag.slot.unlock() }
    bij(context)
    let gt: GrammarTokenizer
    if let t = opslag.tokenizer { gt = t } else {
      let v = TokenizerVocabExtractor.extractForGrammar(from: context.tokenizer)
      gt = try GrammarTokenizer(vocab: v.vocab, vocabType: v.vocabType, eosTokenId: Int32(context.tokenizer.eosTokenId ?? 0))
      opslag.tokenizer = gt
    }
    let wortel: GrammarConstraint
    if let w = opslag.regels[schema] { wortel = w } else {
      wortel = try GrammarConstraint(tokenizer: gt, jsonSchema: schema, fastForward: true, hostTokenizer: context.tokenizer)
      // Het schema hangt af van de toegestane taken (top 5 van EmbeddingGemma): hooguit 24 bewaren.
      if opslag.regels.count >= 24 { opslag.regels = [:] }
      opslag.regels[schema] = wortel
    }
    return (try wortel.clone(), gt.vocabSize)
  }
#endif

  // MARK: prefixcache

  /// De volle invoer, gesplitst in een ingelezen vast begin (kopie) en de rest. nil: geen prefixcache (uit, geen vast begin,
  /// beelden, of de tokens kloppen niet); dan de gewone weg. `soort` scheidt de schema-route van de gewone route, `parameters`
  /// moeten dezelfde zijn als die van de generatie (ZuinigGeheugen: kv8/grens geven een andere cache).
  static func splits(_ context: ModelContext, volledig: LMInput, instructies: String, parameters: GenerateParameters,
                     soort: String) async throws -> (rest: LMInput, cache: [KVCache], vast: Int)? {
    guard prefixAan, volledig.image == nil, volledig.video == nil, volledig.audio == nil, volledig.text.tokens.ndim == 1 else { return nil }
    let kop = Taakmotor.vasteKop
    guard instructies.hasPrefix(kop) else { return nil }
    let alles = volledig.text.tokens.asArray(Int32.self)
    let sleutel = "\(soort)|bits:\(parameters.kvBits.map(String.init) ?? "-")|max:\(parameters.maxKVSize.map(String.init) ?? "-")"

    let bestaand = opslag.slot.withLock { () -> Voorvoegsel? in
      bij(context)
      return opslag.voorvoegsels[sleutel]
    }

    let voor: Voorvoegsel
    if let b = bestaand, b.tokens.count < alles.count, Array(alles.prefix(b.tokens.count)) == b.tokens {
      voor = b
    } else {
      // Waar houdt het vaste deel op in tokens? De instructies met alleen de kop delen hun begin met de volle prompt; het
      // gezamenlijke begin (zonder het laatste token, dat bij de grens anders kan vallen) is het vaste deel.
      let t0 = Date()
      let alleenKop = try await context.processor.prepare(input: UserInput(chat: [.system(kop), .user("")], additionalContext: KleineSessie.zonderDenken))
      let kopTokens = alleenKop.text.tokens.asArray(Int32.self)
      var p = 0
      while p < min(kopTokens.count, alles.count), kopTokens[p] == alles[p] { p += 1 }
      p -= 1
      guard p > 64, p < alles.count else { log("prefixcache: geen bruikbaar vast begin (\(p) tokens)"); return nil }
      let tokens = Array(alles.prefix(p))
      let cache = try context.model.newCache(parameters: parameters)
      let invoer = LMInput(tokens: MLXArray(tokens))
      switch try context.model.prepare(invoer, cache: cache, state: nil, prefill: parameters.prefill) {
      case .tokens(let rest):
        let uit = context.model(rest[text: .newAxis], cache: cache, state: nil)
        eval(uit.logits)
      case .logits(let uit):
        eval(uit.logits)
      }
      eval(cache.flatMap(\.state))
      voor = Voorvoegsel(tokens: tokens, cache: cache)
      opslag.slot.withLock { opslag.voorvoegsels[sleutel] = voor }
      log("prefixcache \(soort): vast begin \(p) tokens ingelezen in \(ms(Date().timeIntervalSince(t0))); \(geheugen())")
    }
    let rest = LMInput(tokens: MLXArray(Array(alles[voor.tokens.count...])))
    return (rest, voor.cache.map { $0.copy() }, voor.tokens.count)
  }
}

/// Het model met een al ingelezen begin: newCache geeft de kopie van het vaste begin, de rest gaat door naar Gemma. Zo
/// kan GuidedGenerationLoop.run (die zelf zijn cache maakt) toch vanaf de prefixcache verder, zonder de bibliotheek te
/// veranderen. Eén vraag, één keer newCache.
final class VoorgevuldModel: Module, LanguageModel {
  private let binnen: any LanguageModel
  private var voorraad: [KVCache]?

  init(_ binnen: any LanguageModel, cache: [KVCache]) {
    self.binnen = binnen
    self.voorraad = cache
    super.init()
  }

  func newCache(parameters: GenerateParameters?) throws -> [KVCache] {
    if let v = voorraad { voorraad = nil; return v }
    return try binnen.newCache(parameters: parameters)
  }

  func prepare(_ input: LMInput, cache: [KVCache], state: LMOutput.State?, prefill: PrefillParameters) throws -> PrepareResult {
    try binnen.prepare(input, cache: cache, state: state, prefill: prefill)
  }

  func callAsFunction(_ input: LMInput.Text, cache: [KVCache]?, state: LMOutput.State?) -> LMOutput {
    binnen(input, cache: cache, state: state)
  }

  func sanitize(weights: [String: MLXArray]) throws -> [String: MLXArray] { weights }

  var toolCallFormat: ToolCallFormat? { binnen.toolCallFormat }
  var reasoningConfig: ReasoningConfig? { binnen.reasoningConfig }
}
#endif
