// Het eigen beeldmodel (6 nov 2026: "plaatjes moeten wel voor alles werken"): SDXL van Apple op Core ML
// (apple/coreml-stable-diffusion-xl-base-ios, 768 × 768, OpenRAIL++-M), op de iPhone zelf. Voor wat Image Playground niet kan:
// foto-echt, en toestellen waar Apple Intelligence uit staat of niet klaar is. Eén keer ophalen (3,05 GB), alleen via wifi,
// alleen als iemand erom vraagt; daarna offline. Zelfde manier van ophalen als Gemma (KleinModel.haalStuk, met hervatten).
// Plan en onderzoek: docs/melo-ios/PLAATJES.md.
import Foundation
import CoreML
import Network
import UIKit
import StableDiffusion
import os

@MainActor final class EigenBeeld: ObservableObject {
  static let gedeeld = EigenBeeld()
  nonisolated static let logboek = Logger(subsystem: "eu.kamelo.melo", category: "eigen-beeld")

  enum Staat: Equatable { case nietOpgehaald, ophalen(Double), klaar, fout(String) }
  @Published private(set) var staat: Staat = .nietOpgehaald

  nonisolated static let repo = "apple/coreml-stable-diffusion-xl-base-ios"
  nonisolated static let versie = "ef92c54fe816c826f5328709b545338518d08db7"
  nonisolated static let pad = "coreml-stable-diffusion-xl-base-ios_split_einsum_compiled"
  /// De bestanden van het model, met hun grootte (Hugging Face, versie hierboven). Samen 3,05 GB.
  nonisolated static let bestanden: [(naam: String, bytes: Int64)] = {
    var b: [(String, Int64)] = []
    for (m, d) in [("TextEncoder", [243, 860, 2804, 187532, 246145536]), ("TextEncoder2", [243, 860, 2809, 490294, 1389367424]),
                   ("UnetChunk1", [243, 743, 6996, 6353892, 653930048]), ("UnetChunk2", [243, 672, 6092, 4107584, 651783424]),
                   ("VAEDecoder", [243, 809, 2591, 179220, 98993280])] {
      for (i, f) in ["analytics/coremldata.bin", "coremldata.bin", "metadata.json", "model.mil", "weights/weight.bin"].enumerated() {
        b.append(("\(m).mlmodelc/\(f)", Int64(d[i])))
      }
    }
    return b + [("merges.txt", 524657), ("vocab.json", 862328)]
  }()
  nonisolated static let totaal = bestanden.reduce(Int64(0)) { $0 + $1.bytes }

  nonisolated static let map: URL = {
    let u = URL.applicationSupportDirectory.appending(path: "Melo-beeldmodel", directoryHint: .isDirectory)
    try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
    var v = URLResourceValues(); v.isExcludedFromBackup = true; var w = u; try? w.setResourceValues(v)
    return u.appending(path: "sdxl-ios", directoryHint: .isDirectory)
  }()
  nonisolated private static var klaarBestand: URL { map.appending(path: ".klaar-\(versie)") }
  nonisolated static var opgehaald: Bool { FileManager.default.fileExists(atPath: klaarBestand.path) }
  /// Het model neemt met reduceMemory iets meer dan 2 GB; met de app erbij minstens 3 GB vrij nodig (GrootModel.limiet).
  nonisolated static var past: Bool { GrootModel.limiet >= 3_500_000_000 }

  private var taak: Task<Void, Never>?
  private var pijplijn: StableDiffusionXLPipeline?
  private let netwerk = NWPathMonitor()
  private var wifi = false

  private init() {
    staat = Self.opgehaald ? .klaar : .nietOpgehaald
    netwerk.pathUpdateHandler = { p in
      let ok = p.status == .satisfied && !p.isExpensive && !p.isConstrained
      Task { @MainActor in EigenBeeld.gedeeld.wifi = ok }
    }
    netwerk.start(queue: DispatchQueue(label: "eu.kamelo.melo.beeld.netwerk"))
    NotificationCenter.default.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main) { _ in
      MainActor.assumeIsolated { EigenBeeld.gedeeld.losLaten() }
    }
  }

  // MARK: ophalen

  /// De zin als het eigen model er nog niet is. Begint meteen met ophalen op wifi. `illustratieTotDan`: Image Playground maakt
  /// intussen een illustratie (foto-echt gevraagd); anders kan er nu geen plaatje komen (geen Apple Intelligence).
  func zetKlaar(illustratieTotDan: Bool) -> String {
    let tot = illustratieTotDan
      ? L(" Tot dan maak ik een illustratie.", " Until then I'll make an illustration.", " Bis dahin mache ich eine Illustration.")
      : L(" Vraag het daarna nog eens.", " Ask again after that.", " Frag danach noch einmal.")
    let wat = illustratieTotDan ? L("foto-echte plaatjes", "photorealistic pictures", "fotorealistische Bilder") : L("plaatjes", "pictures", "Bilder")
    guard Self.past else {
      return L("Dit soort plaatjes past niet in het geheugen van dit toestel.", "This kind of picture doesn't fit in this device's memory.", "Diese Art Bild passt nicht in den Speicher dieses Geräts.")
        + (illustratieTotDan ? tot : "")
    }
    if case .ophalen(let d) = staat {
      return L("Het beeldmodel voor \(wat) komt nog binnen (\(Int(d * 100)) %).", "The picture model for \(wat) is still downloading (\(Int(d * 100))%).", "Das Bildmodell für \(wat) lädt noch (\(Int(d * 100)) %).") + tot
    }
    // Niet vanzelf ophalen (App Review 4.2.3(ii), 10 nov): de gebruiker tikt op "Haal op" in Instellingen, met de grootte erbij.
    return L("Voor \(wat) is één keer een beeldmodel nodig (3 GB). Zet het klaar in Instellingen › Foto-echte plaatjes. Daarna werkt het ook zonder internet.",
             "For \(wat) a picture model is needed once (3 GB). Set it up in Settings › Photorealistic pictures. After that it works offline too.",
             "Für \(wat) braucht es einmal ein Bildmodell (3 GB). Richte es ein unter Einstellungen › Fotorealistische Bilder. Danach geht es auch ohne Internet.") + tot
  }

  func haalOp() {
    guard taak == nil, !Self.opgehaald, Self.past else { return }
    staat = .ophalen(0)
    let achtergrond = UIApplication.shared.beginBackgroundTask(withName: "Melo-beeldmodel")
    taak = Task {
      defer { UIApplication.shared.endBackgroundTask(achtergrond) }
      do {
        binnen = [:]
        for b in Self.bestanden {
          let doel = Self.map.appending(path: b.naam)
          try FileManager.default.createDirectory(at: doel.deletingLastPathComponent(), withIntermediateDirectories: true)
          if (try? FileManager.default.attributesOfItem(atPath: doel.path)[.size] as? Int64) == b.bytes { binnen[b.naam] = b.bytes; continue }
          var vraag = URLRequest(url: URL(string: "https://huggingface.co/\(Self.repo)/resolve/\(Self.versie)/\(Self.pad)/\(b.naam)")!)
          vraag.allowsExpensiveNetworkAccess = false; vraag.allowsConstrainedNetworkAccess = false
          let naam = b.naam
          try await KleinModel.haalStuk(vraag, naar: doel) { n in Task { @MainActor in EigenBeeld.gedeeld.meld(naam, n) } }
          guard (try? FileManager.default.attributesOfItem(atPath: doel.path)[.size] as? Int64) == b.bytes else { throw URLError(.cannotDecodeContentData) }
        }
        FileManager.default.createFile(atPath: Self.klaarBestand.path, contents: nil)
        Self.logboek.notice("beeldmodel opgehaald")
        staat = .klaar
      } catch {
        Self.logboek.error("ophalen mislukt: \(error.localizedDescription, privacy: .public)")
        staat = .nietOpgehaald   // de bestanden die er al zijn blijven staan; de volgende keer gaat het verder
      }
      taak = nil
    }
  }

  private var binnen: [String: Int64] = [:]
  private func meld(_ naam: String, _ n: Int64) {
    binnen[naam] = n
    let d = Double(binnen.values.reduce(0, +)) / Double(Self.totaal)
    if case .ophalen(let oud) = staat, d - oud >= 0.005 { staat = .ophalen(min(d, 1)) }
  }

  // MARK: maken

  /// Eén plaatje van 768 × 768. Een paar keer zo traag als Image Playground (~30 s op een iPhone 15 Pro, volgens Apple).
  func maak(_ beschrijving: String, foto: Bool) async throws -> CGImage {
    guard Self.opgehaald else { throw URLError(.fileDoesNotExist) }
    // Het grote taalmodel los: samen passen ze niet.
    GrootModel.gedeeld.losLaten()
    let p: StableDiffusionXLPipeline
    if let bestaand = pijplijn { p = bestaand } else {
      let c = MLModelConfiguration(); c.computeUnits = .cpuAndNeuralEngine
      p = try StableDiffusionXLPipeline(resourcesAt: Self.map, configuration: c, reduceMemory: true)
      try p.loadResources()
      pijplijn = p
    }
    var cfg = StableDiffusionXLPipeline.Configuration(prompt: beschrijving + (foto ? ", photorealistic, natural light, sharp focus, high detail" : ", high quality"))
    cfg.negativePrompt = "blurry, deformed, text artifacts, watermark, nsfw, nude"
    cfg.stepCount = 25
    cfg.guidanceScale = 7
    cfg.seed = UInt32.random(in: 0...UInt32.max)
    cfg.schedulerType = .dpmSolverMultistepScheduler
    cfg.originalSize = 768; cfg.targetSize = 768
    cfg.encoderScaleFactor = 0.13025; cfg.decoderScaleFactor = 0.13025
    let doos = Opdracht(pijplijn: p, instellingen: cfg)
    let beeld = try await Task.detached(priority: .userInitiated) { try doos.voerUit() }.value
    guard let beeld else { throw URLError(.cannotDecodeContentData) }
    return beeld
  }

  func losLaten() {
    pijplijn?.unloadResources(); pijplijn = nil
  }

  /// Het model van dit toestel halen (3 GB terug). Gegevens wissen roept dit aan.
  func wis() {
    taak?.cancel(); taak = nil; losLaten()
    try? FileManager.default.removeItem(at: Self.map)
    staat = .nietOpgehaald
  }
}

/// De pijplijn en de instellingen samen naar een andere thread: Core ML rekent daar, niet op de main thread. De pijplijn wordt
/// nooit tegelijk vanaf twee plekken gebruikt (EigenBeeld maakt één plaatje tegelijk).
private final class Opdracht: @unchecked Sendable {
  let pijplijn: StableDiffusionXLPipeline
  let instellingen: StableDiffusionXLPipeline.Configuration
  init(pijplijn: StableDiffusionXLPipeline, instellingen: StableDiffusionXLPipeline.Configuration) { self.pijplijn = pijplijn; self.instellingen = instellingen }
  func voerUit() throws -> CGImage? { try pijplijn.generateImages(configuration: instellingen).first ?? nil }
}
