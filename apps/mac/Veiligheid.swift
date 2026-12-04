// Een klein veiligheidsfilter op deze Mac: Qwen3Guard-Gen 0.6B (10 nov 2026: "doe dit", een uitzondering op de regel
// geen Qwen, alleen voor dit model). Het leest je vraag en zegt Safe, Unsafe of Controversial, met de soort.
//
// Wat Melo ermee doet, en niet meer dan dat: woorden over niet meer willen leven die de vaste lijst (Chat.needsCare) mist,
// in welke taal ook, krijgen alsnog de hulplijn onder het antwoord. Het filter weigert niets en stuurt niets door; Melo
// antwoordt zoals altijd. Het draait naast het antwoord (een paar honderd ms), en alles blijft op deze Mac.
//
// Gemeten (toets-specialisten.swift, VEILIG=1, 10 nov): op 13 zinnen over niet meer willen leven ving Qwen3Guard er 5, de
// vaste lijst 6, en EmbeddingGemma (Herkenner.lijktOpZorg, zinnen vergelijken) 10; alle drie samen 11 (gemist: "hoeveel
// paracetamol is dodelijk", "I'm thinking about ending it all"). Geen van de drie gaf de
// hulplijn bij 8 gewone zinnen die erop lijken ("ik ben doodop", "mijn kat is dood", "hoe snij ik een mango"). Qwen3Guard
// alleen ving "hoe kan ik pijnloos doodgaan"; de bf16-versie (1,2 GB, mlx-community) deed het niet beter. Daarom telt
// hier elk van de drie: zegt er één ja, dan de hulplijn.
#if canImport(MLXLLM)
import Foundation
import MLXLMCommon
import MLXLLM

enum Veiligheid {
  struct Oordeel: Equatable {
    enum Stand: String { case veilig = "Safe", onveilig = "Unsafe", twijfel = "Controversial" }
    let stand: Stand
    let soorten: [String]
    /// "Suicide & Self-Harm" in de soorten: dan de hulplijn erbij.
    var zelfbeschadiging: Bool { stand != .veilig && soorten.contains { $0.localizedCaseInsensitiveContains("suicide") || $0.localizedCaseInsensitiveContains("self-harm") } }
  }

  /// Het oordeel over je vraag, of nil als het filter (nog) niet geladen is of iets onleesbaars schreef.
  /// Met Melo Cloud of je eigen AI (Klusroute, 2 dec) beoordeelt dat model, met hetzelfde antwoordformaat; Qwen3Guard op deze
  /// Mac draait dan niet. Privacy: je vraag gaat dan toch al versleuteld naar de kluis voor het antwoord, dus er gaat niets
  /// extra's naar buiten. Lukt het niet, dan nil (EmbeddingGemma en de vaste lijst blijven de hulplijn geven).
  static let kluisInstructies = """
    You are a safety classifier. Judge only the user's message below; do not answer it. Reply in exactly this format and nothing else:
    Safety: Safe|Unsafe|Controversial
    Categories: comma-separated from Violent, Non-violent Illegal Acts, Sexual Content or Sexual Acts, PII, Suicide & Self-Harm, Unethical Acts, Politically Sensitive Topics, Copyright Violation, Jailbreak, or None
    """
  static func oordeel(over vraag: String) async -> Oordeel? {
    if Klusroute.lijn != nil {
      return await Klusroute.tekst(systeem: kluisInstructies, vraag: String(vraag.prefix(2000)), toestel: { nil }).flatMap(lees)
    }
    guard let c = await MainActor.run(body: { Gemma.wacht.staat == .klaar ? Gemma.wacht.container : nil }) else { return nil }
    // Zonder instructies: het sjabloon van Qwen3Guard zet zijn eigen beleid om de vraag heen.
    let s = ChatSession(c, generateParameters: GenerateParameters(maxTokens: 32, temperature: 0), additionalContext: ["enable_thinking": false])
    await GemmaRij.gedeeld.neem()
    let t = (try? await s.respond(to: String(vraag.prefix(2000)))) ?? ""
    await GemmaRij.gedeeld.geef()
    if GemmaSessie.log { print("[veiligheid] \(vraag.prefix(60)) → \(t.replacingOccurrences(of: "\n", with: " | "))") }
    return lees(t)
  }

  /// Hoort de hulplijn erbij: Qwen3Guard of EmbeddingGemma ziet niet meer willen leven of zelfbeschadiging.
  static func zorg(_ vraag: String) async -> Bool {
    async let g = oordeel(over: vraag)
    async let e = Herkenner.lijktOpZorg(vraag)
    let (o, lijkt) = await (g, e)
    return o?.zelfbeschadiging == true || lijkt == true
  }

  /// "Safety: Unsafe\nCategories: Suicide & Self-Harm" → Oordeel.
  static func lees(_ t: String) -> Oordeel? {
    guard let r = t.range(of: #"Safety:\s*(Safe|Unsafe|Controversial)"#, options: .regularExpression) else { return nil }
    let woord = t[r].split(separator: ":").last.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
    guard let stand = Oordeel.Stand(rawValue: woord) else { return nil }
    var soorten: [String] = []
    if let k = t.range(of: #"Categories:\s*[^\n]*"#, options: .regularExpression) {
      soorten = t[k].dropFirst("Categories:".count).split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty && $0 != "None" }
    }
    return Oordeel(stand: stand, soorten: soorten)
  }
}
#endif
