// De AI achter een gesprek (28 okt 2026): die van Apple, of een klein model op de iPhone zelf als Apple Intelligence er
// niet is (App/KleinModel.swift: "zet sws een klein lokaal ai model op mijn telefoon zodat ik het gwn kan testen").
// Dezelfde twee dingen die Gesprek gebruikt (streamResponse, respond), met de tekst tot nu toe in `content`, zodat alles
// eromheen gelijk blijft: vangnet, plankaart, nakijken, Over jou. Zoals Sessie.swift in melo-mac.
// Het toetsenbord en Deel met Melo hebben het kleine model niet (te weinig geheugen); daar is `KleinModelRoute.maak` nil.
import Foundation
import FoundationModels

/// Een klein model op dit toestel. Geeft het antwoord tot nu toe, steeds aangevuld (zoals de snapshots van Apple).
protocol KleineAI: AnyObject, Sendable {
  func stroom(_ prompt: String, maxTokens: Int?, temperatuur: Double?) -> AsyncThrowingStream<String, Error>
}

@MainActor enum KleinModelRoute {
  /// Gezet door de app als het kleine model klaar is en Apple Intelligence ontbreekt: maakt een sessie met deze
  /// instructies en tools. nil: de AI van Apple.
  static var maak: ((String, [any Tool]) -> (any KleineAI)?)?
  /// Gezet door de app (App.swift): welke tools de AI van Apple krijgt (Mijn mappen: alleen zoeken, met 3 stukken).
  static var toolsVoorApple: (([any Tool]) -> [any Tool])?
  /// Gezet als het grotere model (Gemma 4 E4B, App/GrootModel.swift) op dit toestel staat: een sessie voor één moeilijke
  /// vraag (Gedeeld/Router.swift). Laadt het model als dat nodig is; nil als het niet lukt (dan het snelle model).
  static var zwaar: ((String, [any Tool]) async -> (any KleineAI)?)?
  /// Na zo'n vraag: op een toestel waar maar één model in past, terug naar het kleine model.
  static var naZwaar: (() -> Void)?
  /// Past maar één model tegelijk: het gesprek op het kleine model moet los voordat het grotere laadt (de sessie houdt het
  /// kleine model anders in het geheugen).
  static var zwaarAlleen = false
  /// Staat het grotere model nog niet klaar: de eerlijke zin voor een moeilijke vraag ("ik zet het klaar"), anders nil.
  static var klaarzetten: (() -> String?)?
  /// Het kleine model is losgelaten (weinig geheugen): het gesprek laat zijn sessie los, zodat het geheugen echt vrijkomt.
  static var losgelaten: (() -> Void)?
  /// Gezet als Phi-4-mini-reasoning op dit toestel staat (App/Specialisten.swift, 10 nov): rekent een echte som uit en geeft
  /// de uitwerking (Engels, formules tussen $), of nil.
  static var reken: ((String) async -> String?)?
  /// EmbeddingGemma (App/Specialisten.swift): "wiskunde", "moeilijk" of nil, ook zonder de vaste woorden van Router.
  static var herken: ((String) async -> String?)?
}

final class Sessie: @unchecked Sendable {
  struct Deel { let content: String }
  private let apple: LanguageModelSession?
  private let klein: (any KleineAI)?
  private let tools: [any Tool]

  /// Zoals LanguageModelSession(tools:instructions:): het kleine model als dat klaar is, anders Apple.
  @MainActor init(tools: [any Tool] = [], instructions: String) {
    self.tools = tools
    if let k = KleinModelRoute.maak?(instructions, tools) { klein = k; apple = nil; return }
    klein = nil
    // Mijn mappen (11 nov): de AI van Apple krijgt alleen zoeken, met 3 stukken; de app zet die regel (App.swift). Eerst stond
    // hier #if canImport(MLXLLM), maar de widget zag MLXLLM soms ook (volgorde van bouwen) en kende de tools dan niet (12 nov).
    let tools = KleinModelRoute.toolsVoorApple?(tools) ?? tools
    apple = LanguageModelSession(tools: tools, instructions: instructions)
  }
  private init(apple a: LanguageModelSession, tools t: [any Tool]) { apple = a; klein = nil; tools = t }

  /// Draait dit gesprek op de AI van Apple?
  var opApple: Bool { apple != nil }

  /// Een nieuwe sessie met het verloop van deze, plus berichten die het model niet zag (wat de app zelf antwoordde, zie
  /// Gesprek.gezienTot) als echte beurten. Met een notitie in de vraag bleef het antwoord in de app soms leeg; als beurt
  /// antwoordde Apple op "En als we met 4 zijn?" 2 van 2 keer "€ 84,60 over 4 personen: €21,15 per persoon" (31 okt).
  func metEerder(_ berichten: [(ik: Bool, tekst: String)]) -> Sessie {
    guard let apple, !berichten.isEmpty else { return self }
    let erbij: [Transcript.Entry] = berichten.map {
      $0.ik ? .prompt(.init(segments: [.text(.init(content: $0.tekst))])) : .response(.init(assetIDs: [], segments: [.text(.init(content: $0.tekst))]))
    }
    return Sessie(apple: LanguageModelSession(tools: tools, transcript: Transcript(entries: Array(apple.transcript) + erbij)), tools: tools)
  }

  /// Eén vraag op het grotere model (Router), los van het gesprek op het snelle model.
  init(klein k: any KleineAI) { klein = k; apple = nil; tools = [] }

  /// Het model alvast laden met de instructies en tools, zodra je begint te typen (inference 29 okt, Mac: eerste tekst na
  /// 1,6 s zonder, 0,5 s met). Eén keer per sessie; het kleine model heeft dit niet.
  private var warm = false
  func prewarm() {
    guard !warm else { return }
    warm = true
    apple?.prewarm()
  }

  /// Draait dit gesprek op het kleine model?
  var opKlein: Bool { klein != nil }

  func streamResponse(to prompt: String, options: GenerationOptions = GenerationOptions()) -> AsyncThrowingStream<Deel, Error> {
    if let klein {
      nonisolated(unsafe) let s = klein.stroom(prompt, maxTokens: options.maximumResponseTokens, temperatuur: options.temperature)
      return AsyncThrowingStream { c in
        let t = Task { do { for try await x in s { c.yield(Deel(content: x)) }; c.finish() } catch { c.finish(throwing: error) } }
        c.onTermination = { _ in t.cancel() }
      }
    }
    // Stappen (Gedeeld/Stappen.swift): de tool-aanroepen van deze beurt uit het transcript van Apple, in het boek van de vraag.
    let boek = StappenBoek.huidig, a = Doos(apple!), voor = apple!.transcript.count
    let s = Doos(apple!.streamResponse(to: prompt, options: options))
    return AsyncThrowingStream { c in
      let t = Task {
        defer { Sessie.noteer(a.inhoud, sinds: voor, in: boek) }
        do { for try await x in s.inhoud { c.yield(Deel(content: x.content)) }; c.finish() } catch { c.finish(throwing: error) }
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

  func respond(to prompt: String, options: GenerationOptions = GenerationOptions()) async throws -> Deel {
    if klein != nil {
      var laatste = ""
      for try await d in streamResponse(to: prompt, options: options) { laatste = d.content }
      return Deel(content: laatste)
    }
    let apple = apple!, voor = apple.transcript.count
    defer { Sessie.noteer(apple, sinds: voor, in: StappenBoek.huidig) }
    return Deel(content: try await apple.respond(to: prompt, options: options).content)
  }
}

/// De stroom van Apple is niet Sendable; hij wordt maar door één taak gelezen.
private struct Doos<T>: @unchecked Sendable { let inhoud: T; init(_ t: T) { inhoud = t } }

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
