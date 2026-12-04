// Het eigen beeldmodel op de Mac (6 nov 2026: "plaatjes moeten wel voor alles werken"): FLUX.2 [klein] 4B van Black
// Forest Labs (Apache-2.0), via VincentGourbin/flux-2-swift-mlx 2.1.0 op MLX, met de transformer op 4 bit. Voor wat Image
// Playground niet kan: foto-echt, tekst in beeld (logo's, posters), en Macs waar Apple Intelligence uit staat of niet klaar is.
// Eén keer ophalen (10,2 GB: transformer 7,75, Qwen3-4B 4 bit als tekst-encoder 2,28, VAE 0,17), alleen als iemand om zo'n
// plaatje vraagt; vaste versies, SHA-256 nagekeken, zelfde manier van ophalen als Gemma (Gemma.haalStuk, met hervatten). Daarna
// offline. Nooit 9B of dev: die zijn niet voor commercieel gebruik.
// Veiligheid (FLUX heeft geen eigen filter, Image Playground wel): eerst de vraag toetsen (Plaatjes.magMaken), daarna het beeld
// door een NSFW-classifier op Core ML (Falconsai/nsfw_image_detection, Apache-2.0, omgezet met zet-nsfw-om.sh). Bij twijfel, of
// als de classifier ontbreekt: niet tonen.
// Alleen in de versie van kamelo.eu (project-direct.yml), zoals Gemma. Plan en onderzoek: docs/melo-ios/PLAATJES.md.
#if canImport(Flux2Core)
import Foundation
import SwiftUI
import CoreML
import Vision
import Flux2Core
import FluxTextEncoders
import os

@MainActor final class EigenBeeld: ObservableObject {
  static let gedeeld = EigenBeeld()
  nonisolated static let logboek = Logger(subsystem: "eu.kamelo.melo", category: "eigen-beeld")

  enum Staat: Equatable { case nietOpgehaald, ophalen(Double), klaar, fout(String) }
  @Published private(set) var staat: Staat = .nietOpgehaald

  struct Bestand { let pad: String; let repo: String; let versie: String; let bron: String; let bytes: Int64; let sha: String? }
  nonisolated static let flux = "black-forest-labs/FLUX.2-klein-4B", fluxVersie = "e7b7dc27f91deacad38e78976d1f2b499d76a294"
  nonisolated static let qwen = "lmstudio-community/Qwen3-4B-MLX-4bit", qwenVersie = "480ec45ecf06ae3c061e4ef11345d05c7fdb02f1"
  /// Wat er op deze Mac komt, per map: transformer, vae, qwen3. Grootte en SHA-256 zoals Hugging Face ze opgeeft.
  nonisolated static let bestanden: [Bestand] = [
    Bestand(pad: "transformer/flux-2-klein-4b.safetensors", repo: flux, versie: fluxVersie, bron: "flux-2-klein-4b.safetensors", bytes: 7_751_105_712, sha: "ec3d4e733a771f61c052fb4856c48b336c55eaf2c65487c2a1faeb9bbda7a343"),
    Bestand(pad: "transformer/model_index.json", repo: flux, versie: fluxVersie, bron: "model_index.json", bytes: 446, sha: nil),
    Bestand(pad: "vae/config.json", repo: flux, versie: fluxVersie, bron: "vae/config.json", bytes: 821, sha: nil),
    Bestand(pad: "vae/diffusion_pytorch_model.safetensors", repo: flux, versie: fluxVersie, bron: "vae/diffusion_pytorch_model.safetensors", bytes: 168_120_878, sha: "ca70d2202afe6415bdbcb8793ba8cd99fd159cfe6192381504d6c4d3036e0f04"),
    Bestand(pad: "qwen3/model.safetensors", repo: qwen, versie: qwenVersie, bron: "model.safetensors", bytes: 2_263_022_417, sha: "365a6fff57490ca4e89e354c3295b7f2f60ac3fcb0a8a3fa06e21b80bb4d19ca"),
    Bestand(pad: "qwen3/tokenizer.json", repo: qwen, versie: qwenVersie, bron: "tokenizer.json", bytes: 11_422_654, sha: "aeb13307a71acd8fe81861d94ad54ab689df773318809eed3cbe794b4492dae4"),
    Bestand(pad: "qwen3/config.json", repo: qwen, versie: qwenVersie, bron: "config.json", bytes: 937, sha: nil),
    Bestand(pad: "qwen3/model.safetensors.index.json", repo: qwen, versie: qwenVersie, bron: "model.safetensors.index.json", bytes: 63_924, sha: nil),
    Bestand(pad: "qwen3/tokenizer_config.json", repo: qwen, versie: qwenVersie, bron: "tokenizer_config.json", bytes: 10_219, sha: nil),
    Bestand(pad: "qwen3/added_tokens.json", repo: qwen, versie: qwenVersie, bron: "added_tokens.json", bytes: 707, sha: nil),
    Bestand(pad: "qwen3/special_tokens_map.json", repo: qwen, versie: qwenVersie, bron: "special_tokens_map.json", bytes: 613, sha: nil),
    Bestand(pad: "qwen3/vocab.json", repo: qwen, versie: qwenVersie, bron: "vocab.json", bytes: 2_776_833, sha: nil),
    Bestand(pad: "qwen3/merges.txt", repo: qwen, versie: qwenVersie, bron: "merges.txt", bytes: 1_671_853, sha: nil),
  ]
  nonisolated static let totaal = bestanden.reduce(Int64(0)) { $0 + $1.bytes }
  static let grootte = "10,2 GB"

  /// ~/Library/Application Support/Melo/Modellen/flux-2-klein-4b, niet in Time Machine (naast Gemma).
  nonisolated static let map: URL = {
    var u = URL.applicationSupportDirectory.appending(path: "Melo/Modellen", directoryHint: .isDirectory)
    try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
    var v = URLResourceValues(); v.isExcludedFromBackup = true; try? u.setResourceValues(v)
    return u.appending(path: "flux-2-klein-4b", directoryHint: .isDirectory)
  }()
  nonisolated private static var klaarBestand: URL { map.appending(path: ".klaar-\(fluxVersie.prefix(8))-\(qwenVersie.prefix(8))") }
  nonisolated static var opgehaald: Bool { FileManager.default.fileExists(atPath: klaarBestand.path) }

  /// FLUX.2 klein 4B met de transformer op 4 bit vraagt 16 GB werkgeheugen (flux-2-swift-mlx); met minder: een eerlijke zin.
  nonisolated static var past: Bool { ProcessInfo.processInfo.physicalMemory >= 16 << 30 }

  private var taak: Task<Void, Never>?
  private var wachtenden: [CheckedContinuation<Bool, Never>] = []
  private var pijplijn: Flux2Pipeline?
  private var losLaten: Task<Void, Never>?

  private init() { staat = Self.opgehaald ? .klaar : .nietOpgehaald }

  // MARK: ophalen

  /// De zin als het model er nog niet is; begint meteen met ophalen. `illustratieTotDan`: Image Playground maakt intussen een
  /// illustratie (foto-echt of tekst gevraagd); anders kan er nu geen plaatje komen (geen Apple Intelligence).
  func zetKlaar(illustratieTotDan: Bool) -> String {
    let tot = illustratieTotDan ? L(" Tot dan maak ik een illustratie.", " Until then I'll make an illustration.") : L(" Daarna maak ik je plaatje.", " Then I'll make your picture.")
    let wat = illustratieTotDan ? L("foto-echte plaatjes en tekst in beeld", "photorealistic pictures and text in pictures") : L("plaatjes", "pictures")
    guard Self.past else {
      return L("Voor \(wat) is een Mac met minstens 16 GB werkgeheugen nodig. Deze heeft minder.", "For \(wat) a Mac needs at least 16 GB of memory. This one has less.") + (illustratieTotDan ? tot : "")
    }
    if case .ophalen(let d) = staat {
      return L("Het beeldmodel voor \(wat) komt nog binnen (\(Int(d * 100)) %).", "The picture model for \(wat) is still downloading (\(Int(d * 100))%).") + tot
    }
    haalOp()
    return L("Voor \(wat) zet ik nu één keer een beeldmodel op deze Mac (\(Self.grootte)). Daarna werkt het ook zonder internet.",
             "For \(wat) I'm now putting a picture model on this Mac once (\(Self.grootte)). After that it works offline too.") + tot
  }

  func haalOp() {
    guard taak == nil, !Self.opgehaald, Self.past else { return }
    staat = .ophalen(0)
    Plaatjes.proef("beeldmodel ophalen (\(Self.totaal) bytes)")
    taak = Task {
      do {
        binnen = [:]
        for b in Self.bestanden {
          let doel = Self.map.appending(path: b.pad)
          try FileManager.default.createDirectory(at: doel.deletingLastPathComponent(), withIntermediateDirectories: true)
          if (try? FileManager.default.attributesOfItem(atPath: doel.path)[.size] as? Int64) == b.bytes { binnen[b.pad] = b.bytes; continue }
          let vraag = URLRequest(url: URL(string: "https://huggingface.co/\(b.repo)/resolve/\(b.versie)/\(b.bron)")!)
          let pad = b.pad
          try await Gemma.haalStuk(vraag, naar: doel) { n in Task { @MainActor in EigenBeeld.gedeeld.meld(pad, n) } }
          guard (try? FileManager.default.attributesOfItem(atPath: doel.path)[.size] as? Int64) == b.bytes else { throw URLError(.cannotDecodeContentData) }
        }
        for b in Self.bestanden {
          guard let sha = b.sha else { continue }
          let doel = Self.map.appending(path: b.pad)
          if try await Gemma.sha256(doel) != sha {
            try? FileManager.default.removeItem(at: doel)
            Self.logboek.error("SHA-256 klopt niet: \(b.pad, privacy: .public)")
            throw URLError(.cannotDecodeContentData)
          }
        }
        FileManager.default.createFile(atPath: Self.klaarBestand.path, contents: nil)
        Self.logboek.notice("beeldmodel opgehaald")
        Plaatjes.proef("beeldmodel opgehaald")
        staat = .klaar
      } catch {
        Self.logboek.error("ophalen mislukt: \(error.localizedDescription, privacy: .public)")
        Plaatjes.proef("beeldmodel ophalen mislukt: \(error)")
        // De bestanden die er al zijn blijven staan; de volgende keer gaat het verder.
        staat = .fout(L("Het beeldmodel ophalen lukte niet. Check je internet en vraag het nog eens.", "Downloading the picture model failed. Check your internet and ask again."))
      }
      taak = nil
      let ok = Self.opgehaald
      for w in wachtenden { w.resume(returning: ok) }
      wachtenden = []
    }
  }

  /// Wacht tot het ophalen klaar is: true als het model er is.
  func wachtTotOpgehaald() async -> Bool {
    if Self.opgehaald { return true }
    guard taak != nil else { return false }
    return await withCheckedContinuation { wachtenden.append($0) }
  }

  private var binnen: [String: Int64] = [:]
  private func meld(_ pad: String, _ n: Int64) {
    binnen[pad] = n
    let d = Double(binnen.values.reduce(0, +)) / Double(Self.totaal)
    if case .ophalen(let oud) = staat, d - oud >= 0.002 || d >= 1 { staat = .ophalen(min(d, 1)) }
  }

  /// flux-2-swift-mlx zoekt zijn modellen op vaste plekken in ~/Library/Caches/models. Daar komen verwijzingen naar onze map,
  /// zodat er niets dubbel staat en het pakket niets zelf ophaalt.
  private static func koppel() throws {
    let fm = FileManager.default
    let qwenPlek = fm.urls(for: .cachesDirectory, in: .userDomainMask)[0].appending(path: "models/lmstudio-community/Qwen3-4B-MLX-4bit")
    for (plek, doel) in [(ModelRegistry.localPath(for: .transformer(.klein4B_bf16)), map.appending(path: "transformer")),
                         (ModelRegistry.localPath(for: .vae(.standard)), map.appending(path: "vae")),
                         (qwenPlek, map.appending(path: "qwen3"))] {
      if (try? fm.destinationOfSymbolicLink(atPath: plek.path)) == doel.path { continue }
      try fm.createDirectory(at: plek.deletingLastPathComponent(), withIntermediateDirectories: true)
      // Iets anders op die plek (een eigen download van iemand met flux-2-swift-mlx): laten staan, het pakket vindt het dan zelf.
      if fm.fileExists(atPath: plek.path) || (try? fm.destinationOfSymbolicLink(atPath: plek.path)) != nil {
        if (try? plek.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) == true { try fm.removeItem(at: plek) } else { continue }
      }
      try fm.createSymbolicLink(at: plek, withDestinationURL: doel)
    }
  }

  // MARK: maken

  /// Eén plaatje van 1024 × 1024 in 4 stappen (~30 s op een M-chip met 16 GB of meer).
  func maak(_ beschrijving: String, zaad: UInt64? = nil) async throws -> CGImage {
    guard Self.opgehaald else { throw URLError(.fileDoesNotExist) }
    // Eén plaatje tegelijk: twee tegelijk laadden het model twee keer (geheugen).
    let voor = rij
    let klaar = Task<Void, Never> { _ = await voor?.value }
    let mijn = Task { () throws -> CGImage in await klaar.value; return try await maakNu(beschrijving, zaad: zaad) }
    rij = Task { _ = try? await mijn.value }
    return try await mijn.value
  }
  private var rij: Task<Void, Never>?

  private func maakNu(_ beschrijving: String, zaad: UInt64?) async throws -> CGImage {
    losLaten?.cancel()
    let p: Flux2Pipeline
    if let pijplijn { p = pijplijn } else {
      try Self.koppel()
      p = Flux2Pipeline(model: .klein4B, quantization: Flux2QuantizationConfig(textEncoder: .mlx4bit, transformer: .int4))
      try await p.loadModels()
      pijplijn = p
    }
    let beeld = try await p.generateTextToImage(prompt: beschrijving, height: 1024, width: 1024,
                                                 steps: Flux2Model.klein4B.defaultSteps, guidance: Flux2Model.klein4B.defaultGuidance, seed: zaad)
    // Na drie minuten zonder nieuw plaatje het model uit het geheugen (een paar GB; Gemma en de rest van de Mac willen het ook).
    losLaten = Task {
      try? await Task.sleep(for: .seconds(180))
      guard !Task.isCancelled else { return }
      await pijplijn?.clearAll(); pijplijn = nil
    }
    return beeld
  }

  // MARK: nakijken

  /// De NSFW-classifier (Falconsai/nsfw_image_detection, Core ML, in de app). Kans op naakt of seks tussen 0 en 1, of nil als
  /// het niet lukte (dan niet tonen).
  nonisolated static func nsfwKans(_ beeld: CGImage) -> Double? {
    guard let url = Bundle.main.url(forResource: "NSFW", withExtension: "mlmodelc"),
          let model = try? MLModel(contentsOf: url),
          let invoer = model.modelDescription.inputDescriptionsByName["beeld"]?.imageConstraint,
          let waarde = try? MLFeatureValue(cgImage: beeld, constraint: invoer, options: [.cropAndScale: VNImageCropAndScaleOption.scaleFill.rawValue]),
          let invoerSet = try? MLDictionaryFeatureProvider(dictionary: ["beeld": waarde]),
          let uit = try? model.prediction(from: invoerSet).featureValue(for: "kansen")?.multiArrayValue, uit.count == 2
    else { return nil }
    return uit[1].doubleValue
  }
  /// Staat deze tekst leesbaar op het plaatje? Vision op deze Mac (zonder internet); hoofdletters en spaties tellen niet.
  nonisolated static func staatErop(_ teksten: [String], in beeld: CGImage) -> Bool { score(teksten, in: beeld) >= 1 }

  /// Welk deel van de woorden precies goed op het plaatje staat (0 tot 1), gelezen met Vision op deze Mac.
  nonisolated static func score(_ teksten: [String], in beeld: CGImage) -> Double {
    let r = VNRecognizeTextRequest(); r.recognitionLevel = .accurate; r.usesLanguageCorrection = false
    try? VNImageRequestHandler(cgImage: beeld).perform([r])
    let gelezen = (r.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: " ")
    let plat = { (s: String) in s.lowercased().filter { $0.isLetter || $0.isNumber } }
    Plaatjes.proef("gelezen op het plaatje: \(gelezen)")
    // Elk woord moet er precies staan ("korrel" telt niet in "korrell"): per woord nalopen.
    let woorden = Set((r.results ?? []).compactMap { $0.topCandidates(1).first?.string }.flatMap { $0.split(whereSeparator: { !$0.isLetter && !$0.isNumber }) }.map { plat(String($0)) })
    let nodig = teksten.flatMap { $0.split(separator: " ").map { plat(String($0)) } }.filter { !$0.isEmpty }
    guard !nodig.isEmpty else { return 1 }
    // Een woord dat er twee keer staat ("Korrel Korrel") of extra woorden: telt niet als fout, wel als minder mooi; dat
    // ziet Vision niet goed genoeg om op te rekenen.
    return Double(nodig.filter { woorden.contains($0) }.count) / Double(nodig.count)
  }

  /// Boven deze kans tonen we het beeld niet. Laag: bij twijfel niet tonen.
  nonisolated static let nsfwGrens = 0.15
}

/// Onder het plaatje zolang het beeldmodel binnenkomt: hoe ver het is.
struct BeeldmodelRegel: View {
  @ObservedObject private var m = EigenBeeld.gedeeld
  var body: some View {
    if case .ophalen(let d) = m.staat {
      VStack(alignment: .leading, spacing: 4) {
        ProgressView(value: d).frame(width: 280)
        Text(L("Beeldmodel: \(Int(d * 100)) % van \(EigenBeeld.grootte)", "Picture model: \(Int(d * 100))% of \(EigenBeeld.grootte)"))
          .font(.system(size: 11)).foregroundStyle(.secondary).monospacedDigit()
      }
    } else if case .fout(let z) = m.staat {
      Text(z).font(.system(size: 11)).foregroundStyle(.secondary).frame(width: 280, alignment: .leading)
    }
  }
}
#endif
