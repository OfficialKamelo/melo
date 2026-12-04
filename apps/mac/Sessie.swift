// De AI achter een gesprek (27 okt 2026): die van Apple, of Gemma op deze Mac als je dat in Instellingen koos en het model
// geladen is (Gemma.swift). Dezelfde twee dingen die Chat gebruikt (streamResponse, respond), met de tekst tot nu toe in
// `content`, zodat alles eromheen gelijk blijft: vangnet, plankaart, nakijken, Over jou.
import Foundation
import FoundationModels

final class Sessie {
  struct Deel { let content: String }
  private let apple: LanguageModelSession?
#if canImport(MLXLLM)
  private let gemma: GemmaSessie?
#endif

  /// Zoals LanguageModelSession(tools:instructions:): Gemma als die actief is, anders Apple.
  @MainActor init(tools: [any Tool] = [], instructions: String) {
#if canImport(MLXLLM)
    if Specialisten.opGemma(voor: Specialisten.vraag), let c = Gemma.gedeeld.container {
      gemma = GemmaSessie(c, instructies: instructions, tools: tools); apple = nil; return
    }
    gemma = nil
#endif
#if canImport(MLXLLM)
    // Van Mijn mappen krijgt de AI van Apple alleen zoeken (te weinig ruimte voor hele pagina's).
    let tools = tools.filter { !MijnMappenTools.alleenGemma.contains($0.name) && !MeloMapTools.schrijf.contains($0.name) }
#endif
    apple = LanguageModelSession(tools: tools, instructions: instructions)
  }

  /// Het model alvast laden met de instructies en tools, zodra je begint te typen (inference 29 okt: eerste tekst na 1,6 s
  /// zonder, 0,5 s met). Eén keer per sessie; Gemma blijft geladen en heeft dit niet nodig.
  private var warm = false
  func prewarm() {
    guard !warm else { return }
    warm = true
    apple?.prewarm()
  }

  /// Zou een nieuwe sessie voor deze vraag op Gemma draaien? Bij Automatisch hangt dat af van de vraag (Specialisten.swift).
  @MainActor static func opGemma(voor vraag: String?) -> Bool {
#if canImport(MLXLLM)
    return Specialisten.opGemma(voor: vraag)
#else
    return false
#endif
  }

  /// Draait dit gesprek op Gemma?
  var opGemma: Bool {
#if canImport(MLXLLM)
    return gemma != nil
#else
    return false
#endif
  }

  /// - Parameter onvertrouwd: in de vraag zit tekst die niet van jou komt (mail, bijlage, tekst uit een andere app). Op Gemma
  ///   krijgt het model dan geen MCP-tools die iets veranderen (Gemma.swift). Apple heeft geen MCP-tools.
  func streamResponse(to prompt: String, options: GenerationOptions = GenerationOptions(), onvertrouwd: Bool = false) -> AsyncThrowingStream<Deel, Error> {
#if MELO_TOETS
    // toets-waakhond: een model dat nooit iets zegt (zoals Apple's model onder zware last, bug 10 nov).
    if Sessie.proefStil { return AsyncThrowingStream { _ in } }
#endif
#if canImport(MLXLLM)
    if let gemma {
      let s = gemma.stroom(prompt, maxTokens: options.maximumResponseTokens, temperatuur: options.temperature, onvertrouwd: onvertrouwd)
      return AsyncThrowingStream { c in
        let t = Task { do { for try await x in s { c.yield(Deel(content: x)) }; c.finish() } catch { c.finish(throwing: error) } }
        c.onTermination = { _ in t.cancel() }
      }
    }
#endif
    // Stappen (Stappen.swift): de tool-aanroepen van deze beurt uit het transcript van Apple, in het boek van de vraag.
    let boek = StappenBoek.huidig, apple = apple!, voor = apple.transcript.count
    let s = apple.streamResponse(to: prompt, options: options)
    return AsyncThrowingStream { c in
      let t = Task {
        defer { Sessie.noteer(apple, sinds: voor, in: boek) }
        do { for try await x in s { c.yield(Deel(content: x.content)) }; c.finish() } catch { c.finish(throwing: error) }
      }
      c.onTermination = { _ in t.cancel() }
    }
  }

  /// De tools die de AI van Apple sinds `voor` aanriep, met de argumenten voor het detail (zoekterm, bestandsnaam).
  static func noteer(_ apple: LanguageModelSession, sinds voor: Int, in boek: StappenBoek?) {
    guard let boek else { return }
    for e in apple.transcript.dropFirst(voor) {
      if case .toolCalls(let calls) = e { for c in calls { boek.noteer(c.toolName, json: c.arguments.jsonString) } }
    }
  }

#if MELO_TOETS
  nonisolated(unsafe) static var proefStil = false
#endif

  func respond(to prompt: String, options: GenerationOptions = GenerationOptions(), onvertrouwd: Bool = false) async throws -> Deel {
#if canImport(MLXLLM)
    if let gemma { return Deel(content: try await gemma.antwoord(prompt, maxTokens: options.maximumResponseTokens, temperatuur: options.temperature, onvertrouwd: onvertrouwd)) }
#endif
    let apple = apple!, voor = apple.transcript.count
    defer { Sessie.noteer(apple, sinds: voor, in: StappenBoek.huidig) }
    return Deel(content: try await apple.respond(to: prompt, options: options).content)
  }
}

// MARK: - Een gedachte die toch in het antwoord komt (12 nov 2026)
// Gemma 4 schrijft soms toch zijn gedachte op, ook met enable_thinking uit: "<|channel>thought\nHere's a thinking process…"
// of zonder de speciale tekens "Thinking Process:". Dat liep tot het tokenplafond door, en na het opschonen bleef er een leeg
// antwoord over (meting 11-12 nov). Denklek haalt de gedachte eruit, zegt of er één was, en of hij nog open staat. De sessie
// stopt een open gedachte vroeg en vraagt één keer opnieuw, zonder denken; nooit vaker.
enum Denklek {
  static let begin = "<|channel>", einde = "<channel|>"
  /// Het begin van een gedachte in gewone tekst (de speciale tekens zijn dan al weg).
  static let platBegin = try! NSRegularExpression(pattern: #"^\s*(?:\*\*|#{1,4}\s*)?(?:thought\s*\n|thinking process|here(?:'|’)?s a thinking process|here is a thinking process|denkproces|denkprozess)"#, options: [.caseInsensitive])
  /// Waar na een gedachte in gewone tekst het antwoord begint.
  static let platEinde = try! NSRegularExpression(pattern: #"(?im)^\s*(?:\*\*|#{1,4}\s*)?(?:final answer|final response|final output|antwoord|answer|endgültige antwort)\s*:?\s*(?:\*\*)?\s*:?[ \t]*\n"#)
  /// Zolang het begin van het antwoord nog het begin van zo'n teken kan zijn, toont Melo nog niets.
  static let beginTekens = ["<|channel>", "<think>", "thought\n", "thinking process", "here's a thinking process", "here’s a thinking process", "here is a thinking process"]

  struct Uitslag: Equatable { var antwoord: String; var lek: Bool; var open: Bool }

  static func scheid(_ ruw: String) -> Uitslag {
    var t = ruw, lek = false
    for (b, e) in [(begin, einde), ("<think>", "</think>")] {
      while let rb = t.range(of: b) {
        lek = true
        guard let re = t.range(of: e, range: rb.upperBound..<t.endIndex) else { return Uitslag(antwoord: rest(String(t[..<rb.lowerBound])), lek: true, open: true) }
        t.removeSubrange(rb.lowerBound..<re.upperBound)
      }
      // Alleen het eindteken (het begin viel weg bij het decoderen): alles ervoor was gedachte.
      if let re = t.range(of: e, options: .backwards) { lek = true; t = String(t[re.upperBound...]) }
    }
    let ns = t as NSString
    if platBegin.firstMatch(in: t, range: NSRange(location: 0, length: ns.length)) != nil {
      guard let m = platEinde.matches(in: t, range: NSRange(location: 0, length: ns.length)).last else { return Uitslag(antwoord: "", lek: true, open: true) }
      return Uitslag(antwoord: rest(ns.substring(from: m.range.location + m.range.length)), lek: true, open: false)
    }
    return Uitslag(antwoord: rest(t), lek: lek, open: false)
  }

  /// Wat de gebruiker tijdens het schrijven mag zien: nooit een stuk gedachte, ook niet de eerste letters ervan.
  static func zichtbaar(_ ruw: String) -> String {
    let s = ruw.drop(while: \.isWhitespace).lowercased()
    if !s.isEmpty, beginTekens.contains(where: { $0.count > s.count && $0.hasPrefix(s) }) { return "" }
    return scheid(ruw).antwoord
  }

  /// Een open gedachte die al zo lang is, wordt niets meer: stoppen en opnieuw (~375 tokens; het plafond is 600-900).
  static func afbreken(_ ruw: String) -> Bool { ruw.count > 1500 && scheid(ruw).open }

  /// Moet het antwoord één keer opnieuw? Er was een gedachte en er bleef geen antwoord over.
  static func opnieuw(_ ruw: String) -> Bool { let u = scheid(ruw); return u.lek && u.antwoord.isEmpty }

  /// De aanwijzing bij die ene nieuwe poging (begint met "Note for Melo", zodat zonderAanwijzing hem weghaalt als het model
  /// hem overneemt).
  static let aanwijzing = "\n\n(Note for Melo: answer now, directly, in the user's language. Don't write a thinking process, plan or analysis; write only the answer itself.)"

  static func rest(_ s: String) -> String {
    s.replacingOccurrences(of: #"<\|?(channel|turn|think|tool_call|tool_response|tool)\|?>|</think>|<end_of_turn>|<eos>"#, with: "", options: .regularExpression)
      .trimmingCharacters(in: .whitespacesAndNewlines)
  }
}
