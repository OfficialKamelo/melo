// Specialisten op de iPhone (10 nov 2026: "microsoft phi 4 download voor als je bijv aan wiskunde bezig bent", "switchen
// op basis waar je mee bezig bent", en na het modelonderzoek "oke top maak dit"): zoals Melo voor Mac (melo-mac branch
// `modellen`, Specialisten.swift), maar zuiniger met geheugen.
// - Wiskunde: Phi-4-mini-reasoning van Microsoft (2,2 GB, MIT), alleen als je het ophaalt in Instellingen › AI, en alleen op
//   toestellen met 8 GB of meer (GrootModel.past). Phi rekent een echte som uit; Gemma 4 E4B (of Apple) zet het in jouw taal.
//   Gemma en Phi passen niet samen in het geheugen van een iPhone: Gemma gaat even los, Phi rekent, Phi gaat los, Gemma legt
//   uit. Op de Mac: Phi + Gemma 8 van 8 pittige opgaven goed, Gemma alleen 5 van 8 (docs/melo-ios/SPECIALISTEN-MAC.md).
// - Herkennen: EmbeddingGemma 300M (0,2 GB, altijd aan: "deze altijd gwn aan"): ziet ook zonder vaste woorden dat een
//   vraag wiskunde of moeilijk is ("op hoeveel manieren kan ik 6 mensen rond een tafel zetten").
// Beide met vaste versie en SHA-256, opgehaald bij Hugging Face; daarna draait alles op de iPhone.
import Foundation
import SwiftUI
import UIKit
import os
import MLX
import MLXEmbedders
import MLXHuggingFace
import MLXLLM
import MLXLMCommon
import Tokenizers

struct LokaalModel {
  let naam: String, maker: String, licentie: String, repo: String, versie: String, grootte: String, mapNaam: String
  let bestanden: [(naam: String, bytes: Int64, sha: String?)]
  var einde: [String] = []
  var inbedding = false
  var totaal: Int64 { bestanden.reduce(Int64(0)) { $0 + $1.bytes } }

  /// Zelfde versie als de Mac. Phi's beurt eindigt met <|end|>; zonder dat einde-token schreef hij door tot de limiet.
  static let phi = LokaalModel(
    naam: "Phi-4-mini-reasoning", maker: "Microsoft", licentie: "MIT", repo: "mlx-community/Phi-4-mini-reasoning-4bit",
    versie: "1d22fea642427b1b9baa949254d283b617349853", grootte: "2,2 GB", mapNaam: "phi-4-mini-reasoning", bestanden: [
      ("config.json", 3377, nil), ("added_tokens.json", 249, nil), ("special_tokens_map.json", 587, nil),
      ("tokenizer_config.json", 3216, nil), ("model.safetensors.index.json", 32554, nil), ("merges.txt", 2418348, nil),
      ("vocab.json", 3910310, nil),
      ("tokenizer.json", 15524194, "f08ed885956f70d877a4d9078ec9e3119d8b68a8d579003e230be18cad66911c"),
      ("model.safetensors", 2158101119, "d3f5d468827cb2dd39610ceb613e658782d3d629ad7102ed1aac0fc8af4f7969"),
    ], einde: ["<|end|>"])

  static let embeddingGemma = LokaalModel(
    naam: "EmbeddingGemma", maker: "Google", licentie: "Gemma", repo: "mlx-community/embeddinggemma-300m-4bit",
    versie: "5d9ef074df3957afc5c77127f208fddbc3c54187", grootte: "0,2 GB", mapNaam: "embeddinggemma-300m", bestanden: [
      ("config.json", 1726, nil), ("added_tokens.json", 35, nil), ("config_sentence_transformers.json", 997, nil),
      ("generation_config.json", 133, nil), ("model.safetensors.index.json", 46809, nil), ("modules.json", 573, nil),
      ("sentence_bert_config.json", 58, nil), ("special_tokens_map.json", 662, nil), ("tokenizer_config.json", 1155346, nil),
      ("tokenizer.model", 4689074, "1299c11d7cf632ef3b4e11937501358ada021bbdf7c47638d13c0ee982f2e79c"),
      ("tokenizer.json", 33385008, "6852f8d561078cc0cebe70ca03c5bfdd0d60a45f9d2e0e1e4cc05b68e9ec329e"),
      ("model.safetensors", 173210751, "f2366c4c0dfdac15b30548ee44c9e06d7e7c0eb0bd13d26279f953fe2c9b278a"),
    ], inbedding: true)
}

/// Eén hulpmodel: ophalen (met hervatten, SHA-256 nagekeken), laden en weer loslaten.
@MainActor final class Hulpmodel: ObservableObject {
  static let wiskunde = Hulpmodel(.phi)
  static let herkenner = Hulpmodel(.embeddingGemma)
  nonisolated static let logboek = Logger(subsystem: "eu.kamelo.melo", category: "specialisten")

  let model: LokaalModel
  @Published private(set) var staat: KleinModel.Staat = .nietOpgehaald
  private(set) var container: ModelContainer?
  private(set) var inbedder: EmbedderModelContainer?
  private var taak: Task<Void, Never>?
  private var binnen: [String: Int64] = [:]

  nonisolated var map: URL {
    let u = URL.applicationSupportDirectory.appending(path: "Melo-specialisten", directoryHint: .isDirectory)
    try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
    var v = URLResourceValues(); v.isExcludedFromBackup = true; var w = u; try? w.setResourceValues(v)
    return u.appending(path: model.mapNaam, directoryHint: .isDirectory)
  }
  nonisolated private var klaarBestand: URL { map.appending(path: ".klaar-\(model.versie)") }
  nonisolated var opgehaald: Bool { FileManager.default.fileExists(atPath: klaarBestand.path) }

  private init(_ m: LokaalModel) { model = m; if opgehaald { staat = .laden } }

  /// Phi alleen waar Gemma E4B ook past (8 GB of meer). De herkenner is klein genoeg voor elk toestel met Melo.
  nonisolated var past: Bool { model.inbedding || GrootModel.past }

  /// Bij het openen (Chat.swift): de herkenner altijd ophalen of laden; Phi zet alleen de route klaar.
  func start() {
    guard past else { return }
    if model.inbedding { opgehaald ? laad() : haalOp() }
    if opgehaald { Specialisten.zetRoute() }
  }

  func haalOp() {
    guard taak == nil, past else { return }
    if opgehaald { if model.inbedding { laad() } else { staat = .laden; Specialisten.zetRoute() }; return }
    staat = .ophalen(0)
    let achtergrond = UIApplication.shared.beginBackgroundTask(withName: "Melo-\(model.mapNaam)")
    taak = Task {
      defer { UIApplication.shared.endBackgroundTask(achtergrond) }
      do {
        try FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
        binnen = [:]
        let totaal = Double(model.totaal)
        for b in model.bestanden {
          let doel = map.appending(path: b.naam)
          if let a = try? FileManager.default.attributesOfItem(atPath: doel.path)[.size] as? Int64, a == b.bytes { binnen[b.naam] = a; continue }
          let url = URL(string: "https://huggingface.co/\(model.repo)/resolve/\(model.versie)/\(b.naam)")!
          let naam = b.naam
          try await KleinModel.haalStuk(URLRequest(url: url), naar: doel) { n in
            Task { @MainActor in
              self.binnen[naam] = n
              let d = Double(self.binnen.values.reduce(0, +)) / totaal
              if case .ophalen(let oud) = self.staat, d - oud >= 0.005 { self.staat = .ophalen(min(d, 1)) }
            }
          }
        }
        for b in model.bestanden {
          let doel = map.appending(path: b.naam)
          guard (try? FileManager.default.attributesOfItem(atPath: doel.path)[.size] as? Int64) == b.bytes else { throw URLError(.cannotDecodeContentData) }
          if let sha = b.sha, try await KleinModel.sha256(doel) != sha { try? FileManager.default.removeItem(at: doel); throw URLError(.cannotDecodeContentData) }
        }
        FileManager.default.createFile(atPath: klaarBestand.path, contents: nil)
        taak = nil
        staat = .laden
        if model.inbedding { laad() } else { Specialisten.zetRoute() }
      } catch {
        Self.logboek.error("\(self.model.naam, privacy: .public) ophalen mislukt: \(error.localizedDescription, privacy: .public)")
        taak = nil
        staat = .fout(L("Ophalen lukte niet. Check je wifi en probeer het opnieuw.", "Download failed. Check your Wi-Fi and try again.", "Laden hat nicht geklappt. Prüf dein WLAN und versuch es noch einmal."))
      }
    }
  }

  func laad() {
    guard opgehaald, container == nil, inbedder == nil, taak == nil else { return }
    // Nooit naast het grote model (GrootGeheugen, 15 nov): dat eerst los.
    GrootModel.gedeeld.losLaten()
    staat = .laden
    taak = Task {
      // Nooit naast het grote model: wachten tot dat echt weg is (ronde 3, 15 nov).
      await GrootModel.gedeeld.laatVrij()
      let begin = Date()
      do {
        if model.inbedding {
          inbedder = try await EmbedderModelFactory.shared.loadContainer(from: map, using: #huggingFaceTokenizerLoader())
        } else {
          let c = try await LLMModelFactory.shared.loadContainer(from: map, using: #huggingFaceTokenizerLoader())
          let e = model.einde
          if !e.isEmpty { await c.update { $0.configuration.extraEOSTokens.formUnion(e) } }
          container = c
        }
        staat = .klaar
        Self.logboek.notice("\(self.model.naam, privacy: .public) geladen in \(Date().timeIntervalSince(begin), privacy: .public) s")
      } catch {
        Self.logboek.error("\(self.model.naam, privacy: .public) laden mislukt: \(String(describing: error), privacy: .public)")
        staat = .fout(L("\(model.naam) kon niet laden.", "\(model.naam) couldn’t load.", "\(model.naam) konnte nicht laden."))
      }
      taak = nil
    }
  }

  /// Laden en hooguit `seconden` wachten.
  func geladen(binnen seconden: Double = 30) async -> Bool {
    guard opgehaald else { return false }
    if staat != .klaar { laad() }
    let tot = Date().addingTimeInterval(seconden)
    while staat != .klaar, Date() < tot {
      if case .fout = staat { return false }
      try? await Task.sleep(for: .milliseconds(100))
    }
    return staat == .klaar
  }

  func losLaten() {
    guard container != nil || inbedder != nil, taak == nil else { return }
    container = nil; inbedder = nil
    MLX.Memory.clearCache()
    staat = opgehaald ? .laden : .nietOpgehaald
  }

  func wis() {
    taak?.cancel(); taak = nil; container = nil; inbedder = nil
    try? FileManager.default.removeItem(at: map)
    staat = .nietOpgehaald
    if !model.inbedding { KleinModelRoute.reken = nil }
  }
}

enum Specialisten {
  /// Zet de routes in Gedeeld (KleinModelRoute.reken en .herken), zodat MeloGesprek ze kan gebruiken.
  @MainActor static func zetRoute() {
    if Hulpmodel.wiskunde.opgehaald, Hulpmodel.wiskunde.past {
      KleinModelRoute.reken = { vraag in await Specialisten.reken(vraag) }
    }
    KleinModelRoute.herken = { vraag in await Herkenner.rol(voor: vraag) }
  }

  /// Phi rekent de som uit; alleen het deel na het denken komt terug. Gemma gaat eerst los als ze niet samen passen.
  @MainActor static func reken(_ vraag: String) async -> String? {
    let phi = Hulpmodel.wiskunde
    // Phi (~2,9 GB geladen) naast Gemma E4B (~4,2 GB) past niet binnen de grens van iOS voor één app.
    if os_proc_available_memory() < 3_300_000_000 { GrootModel.gedeeld.losLaten(); KleinModel.gedeeld.losLaten(); KleinModelRoute.losgelaten?() }
    MLX.Memory.cacheLimit = 64 * 1024 * 1024
    guard await phi.geladen(binnen: 40), let c = phi.container else { return nil }
    let begin = Date()
    let s = ChatSession(c, instructions: """
      Solve the user's problem. Think it through, then write a short worked solution in English: the key steps as \
      formulas in LaTeX between $…$ (or $$…$$ for a display line), and end with the line "Answer: " followed by the final \
      result. Do not explain basics. If the question is not math, answer only "Answer: not a math question".
      """, generateParameters: GenerateParameters(maxTokens: 4096, temperature: 0.6, topP: 0.95))
    var tot = ""
    // Hooguit 75 s rekenen, en ophouden als je stopt (13 nov: "op veel plekken stopt melo met werken"). Phi mocht tot
    // 4096 tokens denken: op de iPhone minuten, met "Melo rekent het na…" in beeld tot je op stop tikte. Zonder uitwerking
    // legt het grotere model de som zelf uit.
    let eind = Date().addingTimeInterval(75)
    if MLXVeilig.nietVoorop { return nil }
    _ = MLXVeilig.neemFout()
    // Ook stoppen in de achtergrond of bij een MLX-fout (MLXVeilig, 15 nov): dan legt het gewone model het uit.
    do { for try await stuk in s.streamResponse(to: vraag) { tot += stuk; if Task.isCancelled || Date() > eind || MLXVeilig.nietVoorop || MLXVeilig.neemFout() != nil { break } } }
    catch { Hulpmodel.logboek.error("phi: \(String(describing: error), privacy: .public)") }
    Hulpmodel.logboek.notice("phi: \(Date().timeIntervalSince(begin), privacy: .public) s, \(tot.count) tekens")
    // Phi weer los, zodat Gemma kan laden om het uit te leggen.
    phi.losLaten()
    guard let u = uitwerking(tot), !u.localizedCaseInsensitiveContains("not a math question") else { return nil }
    return u
  }

  /// Het deel na </think>, alleen de eerste beurt, met \( \) en \[ \] als $ en $$ en \boxed{x} als x.
  static func uitwerking(_ ruw: String) -> String? {
    guard let e = ruw.range(of: "</think>") else { return nil }
    var t = String(ruw[e.upperBound...])
    for einde in ["<|end|>", "<|assistant|>", "<|user|>", "<think>"] { if let r = t.range(of: einde) { t = String(t[..<r.lowerBound]) } }
    t = t.replacingOccurrences(of: #"\\\((.+?)\\\)"#, with: "\\$$1\\$", options: .regularExpression)
    t = t.replacingOccurrences(of: #"\\\[([\s\S]+?)\\\]"#, with: "\\$\\$$1\\$\\$", options: .regularExpression)
    while let r = t.range(of: "\\boxed{") {
      var diepte = 1, i = r.upperBound
      while i < t.endIndex, diepte > 0 { if t[i] == "{" { diepte += 1 } else if t[i] == "}" { diepte -= 1 }; if diepte > 0 { i = t.index(after: i) } }
      guard i < t.endIndex else { break }
      t.replaceSubrange(r.lowerBound...i, with: t[r.upperBound..<i])
    }
    t = t.trimmingCharacters(in: .whitespacesAndNewlines)
    return t.isEmpty ? nil : t
  }
}

/// EmbeddingGemma vergelijkt de vraag met voorbeeldvragen per specialist (zelfde voorbeelden als de Mac, Herkenner.swift).
enum Herkenner {
  static let voorbeelden: [String: [String]] = [
    "wiskunde": [
      "Los de vergelijking op", "Wat is de afgeleide van deze functie?", "Bereken de integraal", "Hoe groot is de kans dat",
      "Op hoeveel manieren kun je deze dingen ordenen?", "Bewijs dat de wortel van 2 irrationeel is", "Los dit stelsel op",
      "Wat is de limiet als x naar oneindig gaat?", "Hoeveel combinaties zijn er mogelijk?", "Bereken de oppervlakte van de cirkel",
      "Ik snap mijn wiskundehuiswerk niet: kwadratische vergelijkingen", "Kun je me overhoren voor mijn wiskundetoets over goniometrie?",
      "Ik heb een proefwerk over sinus en cosinus", "Wat is de top van de parabool?",
      "Solve this equation for x", "What is the derivative of", "How many ways can you arrange", "Find the probability that",
    ],
    "moeilijk": [
      "Mag mijn werkgever dit inhouden op mijn loon?", "Mijn huisbaas wil de huur verhogen, mag dat?", "Ik wil bezwaar maken tegen deze boete",
      "Wat zijn mijn rechten als mijn pakket niet aankomt?", "Help me een klacht te schrijven aan de gemeente",
      "Wat zijn de voor- en nadelen van kopen of huren?", "Leg uit hoe een hypotheek werkt", "Moet ik dit contract tekenen?",
      "Ik ben ontslagen tijdens mijn ziekte, wat nu?", "Hoe pak ik een moeilijk gesprek met mijn collega aan?",
      "Can my landlord keep my deposit?", "Explain the pros and cons of this decision", "Write a formal complaint letter",
    ],
    "alledaags": [
      "Wat eten we vanavond?", "Zet morgen om 10 uur de tandarts in mijn agenda", "Hoe laat gaat de supermarkt open?",
      "Hoi Melo", "Wat is 15% van 240?", "Verdeel het bedrag over 4 mensen", "Herinner me eraan om de plantjes water te geven",
      "Geef me een recept met kip", "Hoe is het weer morgen?", "Wat is een leuk cadeau voor mijn moeder?",
      "Schrijf een appje dat ik later kom", "What should I cook tonight?", "Remind me to call mom",
    ],
  ]
  /// Zoals de Mac (10 nov, toets-herkenner.swift na mlx-swift-lm met aandacht in twee richtingen): 0,04 → 31/32, 0,05 → 32/32.
  static let marge: Float = 0.05
  static func zin(_ t: String) -> String { "task: classification | query: " + t }

  @MainActor private static var vb: [(String, [Float])]?
  @MainActor private static var gezien: [String: String?] = [:]

  /// "wiskunde", "moeilijk" of nil (alledaags, of de herkenner is er niet).
  @MainActor static func rol(voor vraag: String) async -> String? {
    if let r = gezien[vraag] { return r }
    let h = Hulpmodel.herkenner
    guard h.staat == .klaar, let c = h.inbedder else { return nil }
    if vb == nil {
      let rij = voorbeelden.flatMap { r, l in l.map { (r, $0) } }
      let v = await inbed(rij.map { zin($0.1) }, c)
      guard v.count == rij.count else { return nil }
      vb = zip(rij.map(\.0), v).map { ($0, $1) }
    }
    guard let q = await inbed([zin(vraag)], c).first, let vb else { return nil }
    var score: [String: Float] = [:]
    for r in voorbeelden.keys {
      let s = vb.filter { $0.0 == r }.map { zip($0.1, q).reduce(Float(0)) { $0 + $1.0 * $1.1 } }.sorted(by: >)
      score[r] = s.prefix(2).reduce(0, +) / Float(min(2, s.count))
    }
    var uit: String? = nil
    if let b = score.max(by: { $0.value < $1.value }), b.key != "alledaags", b.value - (score["alledaags"] ?? 0) >= marge { uit = b.key }
    if gezien.count > 200 { gezien.removeAll() }
    gezien[vraag] = uit
    return uit
  }

  static func inbed(_ zinnen: [String], _ c: EmbedderModelContainer) async -> [[Float]] {
    await c.perform { ctx in
      let tok = ctx.tokenizer
      let ids = zinnen.map { tok.encode(text: $0, addSpecialTokens: true) }
      let lang = ids.map(\.count).max() ?? 1
      let pad = tok.eosTokenId ?? 0
      let x = stacked(ids.map { MLXArray($0 + Array(repeating: pad, count: lang - $0.count)) })
      let masker = stacked(ids.map { MLXArray(Array(repeating: Int32(1), count: $0.count) + Array(repeating: Int32(0), count: lang - $0.count)) })
      // Een fout van MLX stopt anders de app (standaard-ErrorHandler, crash 15 nov in MijnMappen.inbed). Niets terug: de
      // aanroepers (Over jou, takenmotor, specialisten) vallen dan terug op woorden.
      do {
        return try withError {
          guard let uit = ctx.model(x, positionIds: nil, tokenTypeIds: nil, attentionMask: masker).pooledOutput else { return [] }
          uit.eval()
          return (0..<zinnen.count).map { uit[$0].asArray(Float.self) }
        }
      } catch {
        print("[Herkenner] inbedden mislukt (\(zinnen.count) zinnen): \(error)")
        return []
      }
    }
  }
}

// MARK: - Instellingen › AI

/// Wiskunde: Phi ophalen of weghalen, met wat het is en wat het kost.
struct WiskundeRij: View {
  @ObservedObject var model = Hulpmodel.wiskunde
  var body: some View {
    InstRij(icoon: "function", tint: InstKleur.blauw, titel: L("Wiskunde", "Math", "Mathe"), uitleg: uitleg) {
      switch model.staat {
      case .nietOpgehaald, .fout: Button(L("Haal op", "Download", "Laden")) { model.haalOp() }
      case .ophalen(let d): Text("\(Int(d * 100))%").font(.system(size: meeschalend(14), weight: .medium)).monospacedDigit().foregroundStyle(.secondary)
      case .laden, .klaar: Button(L("Wis", "Remove", "Entfernen"), role: .destructive) { model.wis() }
      }
    }
  }
  private var uitleg: String {
    let m = model.model
    switch model.staat {
    case .nietOpgehaald:
      return L("Sommen, vergelijkingen en kansen, stap voor stap. \(m.naam) van \(m.maker) (MIT) rekent op deze iPhone, Melo legt het uit. Eén keer ophalen (\(m.grootte), het liefst via wifi).",
               "Sums, equations and probability, step by step. \(m.naam) by \(m.maker) (MIT) works it out on this iPhone, Melo explains it. Download once (\(m.grootte), preferably on Wi-Fi).",
               "Rechnungen, Gleichungen und Wahrscheinlichkeiten, Schritt für Schritt. \(m.naam) von \(m.maker) (MIT) rechnet auf diesem iPhone, Melo erklärt es. Einmal laden (\(m.grootte), am besten im WLAN).")
    case .ophalen: return L("Ophalen…", "Downloading…", "Wird geladen…")
    case .fout(let f): return f
    case .laden, .klaar:
      return L("Staat op deze iPhone. Een echte som rekent \(m.naam) uit; dat duurt even langer.", "On this iPhone. \(m.naam) works out real math problems; that takes a bit longer.", "Auf diesem iPhone. Echte Aufgaben rechnet \(m.naam); das dauert etwas länger.")
    }
  }
}

/// Herkennen: altijd aan, alleen zichtbaar wat het is en hoe het ervoor staat.
struct HerkennenRij: View {
  @ObservedObject var model = Hulpmodel.herkenner
  var body: some View {
    let m = model.model
    InstRij(icoon: "scope", tint: InstKleur.blauw, titel: L("Herkennen", "Recognising", "Erkennen"),
            uitleg: L("Ziet waar je vraag over gaat, zodat Melo de juiste hulp kiest. \(m.naam) van \(m.maker), \(m.grootte), altijd aan, op deze iPhone.",
                      "Sees what your question is about, so Melo picks the right help. \(m.naam) by \(m.maker), \(m.grootte), always on, on this iPhone.",
                      "Erkennt, worum es in deiner Frage geht, damit Melo die richtige Hilfe wählt. \(m.naam) von \(m.maker), \(m.grootte), immer an, auf diesem iPhone."),
            waarde: model.staat == .klaar ? L("Aan", "On", "An") : nil) {
      if case .ophalen(let d) = model.staat { Text("\(Int(d * 100))%").monospacedDigit().foregroundStyle(.secondary) }
      else if case .fout = model.staat { Button(L("Opnieuw", "Retry", "Erneut")) { model.haalOp() } }
      else { EmptyView() }
    }
  }
}
