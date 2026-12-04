// De stem van Melo: Supertonic 3 van Supertone (stem-supertonic, 10 nov 2026; "deze gebruiken aub", daarna "volledig
// vervangen"). 99M parameters, ONNX, 44,1 kHz, 31 talen, op het apparaat. Code MIT, gewichten OpenRAIL-M (Licenties.txt).
// Het project is gearchiveerd (geen updates meer); de bestanden komen vast van revisie aafc6e3 van supertone-oss-archive.
// Proef en metingen: KAMELO/uitvoer/supertonic-proef/RAPPORT.md.
// - Het model (397 MB) zit niet in de app. Het komt pas binnen als jij in Instellingen › Stem op "Download" tikt; tot dan, en
//   bij elke fout, leest de stem van Apple voor (Stembron.swift), zonder melding.
// - Laden pas bij het eerste voorlezen (0,3 s op een M5 Pro), vrijgeven bij een geheugenwaarschuwing en na twee minuten
//   stil: naast Gemma 4 E4B is elke 450 MB er één.
// - Pijplijn (zelfde als werkmappen/supertonic-proef/st.py): tekens → duur → tekstembedding → ruis → 8 stappen
//   vector_estimator → vocoder.
import Foundation
import CryptoKit
#if os(iOS)
import UIKit
#endif
#if canImport(OnnxRuntimeBindings)
import OnnxRuntimeBindings
#endif

enum SupertonicModel {
  static let revisie = "aafc6e32416a594460b32413efc49d7fe4ce6d46"
  static let basis = "https://huggingface.co/supertone-oss-archive/supertonic-3/resolve/\(revisie)/"
  struct Bestand: Sendable { let pad: String; let grootte: Int64; let sha256: String }
  /// De stemmen die Melo gebruikt: M5 (standaard) en F3. De andere acht laten we weg.
  static let stemmen = ["M5", "F3"]
  static let bestanden: [Bestand] = [
    Bestand(pad: "onnx/duration_predictor.onnx", grootte: 3_700_147, sha256: "c3eb91414d5ff8a7a239b7fe9e34e7e2bf8a8140d8375ffb14718b1c639325db"),
    Bestand(pad: "onnx/text_encoder.onnx", grootte: 36_416_150, sha256: "c7befd5ea8c3119769e8a6c1486c4edc6a3bc8365c67621c881bbb774b9902ff"),
    Bestand(pad: "onnx/vector_estimator.onnx", grootte: 256_534_781, sha256: "883ac868ea0275ef0e991524dc64f16b3c0376efd7c320af6b53f5b780d7c61c"),
    Bestand(pad: "onnx/vocoder.onnx", grootte: 101_424_195, sha256: "085de76dd8e8d5836d6ca66826601f615939218f90e519f70ee8a36ed2a4c4ba"),
    Bestand(pad: "onnx/tts.json", grootte: 8_253, sha256: "42078d3aef1cd43ab43021f3c54f47d2d75ceb4e75f627f118890128b06a0d09"),
    Bestand(pad: "onnx/unicode_indexer.json", grootte: 277_676, sha256: "9bf7346e43883a81f8645c81224f786d43c5b57f3641f6e7671a7d6c493cb24f"),
    Bestand(pad: "voice_styles/M5.json", grootte: 291_469, sha256: "dd22b92740314321f8ae11c5e87f8dd60d060f15dd3a632b5adf77f471f77af2"),
    Bestand(pad: "voice_styles/F3.json", grootte: 290_794, sha256: "12f6ef2573baa2defa1128069cb59f203e3ab67c92af77b42df8a0e3a2f7c6ab"),
  ]
  static var totaal: Int64 { bestanden.reduce(0) { $0 + $1.grootte } }
  /// "397 MB" voor de vraag in Instellingen.
  static var grootteTekst: String { "\(Int((Double(totaal) / 1_000_000).rounded())) MB" }

  /// Application Support/Supertonic3 (niet in iCloud-back-up: het is opnieuw op te halen).
  static var map: URL {
    let m = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Supertonic3", isDirectory: true)
    return m
  }
  /// Een proefmap voor de Mac-toets en de simulator (-supertonicMap <pad>): dan geen download nodig.
  nonisolated(unsafe) static var eigenMap: URL?
  static var plek: URL { eigenMap ?? map }

  /// Zit ONNX Runtime in deze bouw? (De Mac App Store-bouw, project.yml van melo-mac, heeft het niet: dan alleen Apple.)
  #if canImport(OnnxRuntimeBindings)
  static let beschikbaar = true
  #else
  static let beschikbaar = false
  #endif

  /// Staan alle bestanden er, met de juiste grootte? (De hash is bij het ophalen gecontroleerd.)
  static var aanwezig: Bool {
    beschikbaar && bestanden.allSatisfy { b in
      let a = try? FileManager.default.attributesOfItem(atPath: plek.appendingPathComponent(b.pad).path)
      return (a?[.size] as? NSNumber)?.int64Value == b.grootte
    }
  }

  static func wis() {
    try? FileManager.default.removeItem(at: map)
  }

  /// De talen van Supertonic 3. Een andere taal (Noors, Chinees) leest de stem van Apple.
  static let talen: Set<String> = ["en", "ko", "ja", "ar", "bg", "cs", "da", "de", "el", "es", "et", "fi", "fr", "hi", "hr", "hu", "id",
                                   "it", "lt", "lv", "nl", "pl", "pt", "ro", "ru", "sk", "sl", "sv", "tr", "uk", "vi"]
}

/// Het ophalen van het model, na jouw tik. Eén bestand tegelijk, in een tijdelijke map; pas als alles binnen is en klopt
/// (grootte en SHA-256) gaat het naar de echte plek. Er gaat niets van jou mee: alleen de bestanden komen binnen.
@MainActor final class SupertonicDownload: ObservableObject {
  static let gedeeld = SupertonicDownload()
  enum Stand: Equatable { case geen, bezig(Double), klaar, fout(String) }
  @Published private(set) var stand: Stand = SupertonicModel.aanwezig ? .klaar : .geen
  private var taak: Task<Void, Never>?

  func ververs() { if case .bezig = stand { return }; stand = SupertonicModel.aanwezig ? .klaar : .geen }

  func begin() {
    guard taak == nil, !SupertonicModel.aanwezig else { ververs(); return }
    stand = .bezig(0)
    taak = Task { [weak self] in
      let tijdelijk = FileManager.default.temporaryDirectory.appendingPathComponent("Supertonic3-\(UUID().uuidString)", isDirectory: true)
      defer { try? FileManager.default.removeItem(at: tijdelijk) }
      do {
        var binnen: Int64 = 0
        for b in SupertonicModel.bestanden {
          try Task.checkCancellation()
          guard let url = URL(string: SupertonicModel.basis + b.pad) else { throw URLError(.badURL) }
          let start = binnen
          let doel = tijdelijk.appendingPathComponent(b.pad)
          try FileManager.default.createDirectory(at: doel.deletingLastPathComponent(), withIntermediateDirectories: true)
          try await Self.haal(url, naar: doel) { n in
            Task { @MainActor in self?.stand = .bezig(Double(start + n) / Double(SupertonicModel.totaal)) }
          }
          guard try Self.klopt(doel, b) else { throw URLError(.cannotDecodeContentData) }
          binnen += b.grootte
        }
        let map = SupertonicModel.map
        try? FileManager.default.removeItem(at: map)
        try FileManager.default.createDirectory(at: map.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.moveItem(at: tijdelijk, to: map)
        var m = map; var w = URLResourceValues(); w.isExcludedFromBackup = true; try? m.setResourceValues(w)
        await MainActor.run { self?.stand = .klaar; self?.taak = nil }
      } catch is CancellationError {
        await MainActor.run { self?.stand = .geen; self?.taak = nil }
      } catch {
        await MainActor.run {
          self?.stand = .fout(L("Het ophalen lukte niet. Probeer het later nog eens, met wifi.", "The download didn't work. Try again later, on Wi-Fi.",
                                 "Der Download hat nicht geklappt. Versuch es später noch einmal, mit WLAN."))
          self?.taak = nil
        }
      }
    }
  }

  func stop() { taak?.cancel() }

  func verwijder() {
    stop()
    Supertonic.gedeeld.vrij()
    SupertonicModel.wis()
    stand = .geen
  }

  /// Eén bestand ophalen, met voortgang in bytes (de taak van URLSession meldt hoeveel er binnen is).
  nonisolated private static func haal(_ url: URL, naar doel: URL, voortgang: @escaping @Sendable (Int64) -> Void) async throws {
    let volger = Volger()
    let kijker = Task {
      while !Task.isCancelled {
        if let t = volger.taak { voortgang(t.countOfBytesReceived) }
        try? await Task.sleep(for: .milliseconds(300))
      }
    }
    defer { kijker.cancel() }
    let (tijdelijk, antwoord) = try await URLSession.shared.download(from: url, delegate: volger)
    guard (antwoord as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
    try? FileManager.default.removeItem(at: doel)
    try FileManager.default.moveItem(at: tijdelijk, to: doel)
  }
  private final class Volger: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    var taak: URLSessionTask?
    func urlSession(_ session: URLSession, didCreateTask task: URLSessionTask) { taak = task }
  }

  /// Grootte en SHA-256, in stukken gelezen (het grootste bestand is 257 MB).
  nonisolated static func klopt(_ pad: URL, _ b: SupertonicModel.Bestand) throws -> Bool {
    let a = try FileManager.default.attributesOfItem(atPath: pad.path)
    guard (a[.size] as? NSNumber)?.int64Value == b.grootte else { return false }
    let h = try FileHandle(forReadingFrom: pad)
    defer { try? h.close() }
    var sha = SHA256()
    while let d = try h.read(upToCount: 4 << 20), !d.isEmpty { sha.update(data: d) }
    return sha.finalize().map { String(format: "%02x", $0) }.joined() == b.sha256
  }
}

/// Fouten van de motor. Elke fout betekent: de stem van Apple neemt het over.
enum SupertonicFout: Error { case geenModel, geenRuntime, taal, tekst, uitvoer }

/// De motor. Alles draait op één eigen wachtrij (ONNX Runtime is zwaar rekenwerk; niet op de hoofddraad, niet in de
/// coöperatieve pool van Swift).
final class Supertonic: @unchecked Sendable {
  static let gedeeld = Supertonic()
  private let rij = DispatchQueue(label: "eu.kamelo.melo.supertonic", qos: .userInitiated)

  #if canImport(OnnxRuntimeBindings)
  private var env: ORTEnv?
  private var dp: ORTSession?, te: ORTSession?, ve: ORTSession?, voc: ORTSession?
  private var stijlen: [String: (ttl: ORTValue, dp: ORTValue)] = [:]
  #endif
  private var index: [Int32] = []
  private var sr = 44100, chunk = 3072, ldim = 144
  private var laatst = Date()
  private var opruimer: DispatchWorkItem?

  private init() {
    #if os(iOS)
    // Weinig geheugen (naast Gemma): meteen los. Het volgende voorlezen laadt opnieuw (0,3 s), of Apple neemt het over.
    NotificationCenter.default.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: nil) { [weak self] _ in
      self?.vrij()
    }
    #else
    // macOS: geheugendruk van het systeem (naast Gemma 4 en het beeldmodel).
    let bron = DispatchSource.makeMemoryPressureSource(eventMask: [.warning, .critical], queue: rij)
    bron.setEventHandler { [weak self] in self?.vrijNu() }
    bron.resume()
    drukBron = bron
    #endif
  }
  private var drukBron: DispatchSourceMemoryPressure?

  /// Geladen in het geheugen (voor de proef en de meting).
  var geladen: Bool { rij.sync { isGeladen } }
  private var isGeladen: Bool {
    #if canImport(OnnxRuntimeBindings)
    voc != nil
    #else
    false
    #endif
  }
  var sampleRate: Int { sr }

  /// Laden zonder te spreken (bij het begin van een gesprek, terwijl jij praat).
  func voorbereid() { rij.async { try? self.laad() } }

  /// Geheugen terug (geheugenwaarschuwing, twee minuten stil, model verwijderd).
  func vrij() {
    rij.async {
      #if canImport(OnnxRuntimeBindings)
      self.dp = nil; self.te = nil; self.ve = nil; self.voc = nil; self.stijlen = [:]; self.env = nil
      #endif
      self.index = []
    }
  }

  /// Eén stuk tekst (al door Spreektekst) naar geluid: 44,1 kHz mono. `stem` is "M5" of "F3".
  func zeg(_ tekst: String, taal: String, stem: String, stappen: Int = 8, tempo: Float = 1.05) async throws -> [Float] {
    try await withCheckedThrowingContinuation { c in
      rij.async {
        do { c.resume(returning: try self.maak(tekst, taal: taal, stem: stem, stappen: stappen, tempo: tempo)) }
        catch { c.resume(throwing: error) }
      }
    }
  }

  // MARK: op de eigen wachtrij

  private func plan() {
    laatst = Date()
    opruimer?.cancel()
    let w = DispatchWorkItem { [weak self] in
      guard let self, Date().timeIntervalSince(self.laatst) >= 115 else { return }
      self.vrijNu()
    }
    opruimer = w
    rij.asyncAfter(deadline: .now() + 120, execute: w)
  }

  private func vrijNu() {
    #if canImport(OnnxRuntimeBindings)
    dp = nil; te = nil; ve = nil; voc = nil; stijlen = [:]; env = nil
    #endif
    index = []
  }

  private func laad() throws {
    #if canImport(OnnxRuntimeBindings)
    defer { plan() }
    if voc != nil { return }
    guard SupertonicModel.aanwezig else { throw SupertonicFout.geenModel }
    let m = SupertonicModel.plek.appendingPathComponent("onnx")
    let cfg = try JSONSerialization.jsonObject(with: Data(contentsOf: m.appendingPathComponent("tts.json"))) as? [String: Any]
    if let ae = cfg?["ae"] as? [String: Any], let ttl = cfg?["ttl"] as? [String: Any],
       let s = ae["sample_rate"] as? Int, let b = ae["base_chunk_size"] as? Int, let c = ttl["chunk_compress_factor"] as? Int, let l = ttl["latent_dim"] as? Int {
      sr = s; chunk = b * c; ldim = l * c
    }
    let idx = try JSONSerialization.jsonObject(with: Data(contentsOf: m.appendingPathComponent("unicode_indexer.json"))) as? [Int] ?? []
    index = idx.map { Int32($0) }
    let e = try ORTEnv(loggingLevel: .warning)
    let o = try ORTSessionOptions()
    try o.setGraphOptimizationLevel(.all)
    func s(_ n: String) throws -> ORTSession { try ORTSession(env: e, modelPath: m.appendingPathComponent(n).path, sessionOptions: o) }
    let dp = try s("duration_predictor.onnx"), te = try s("text_encoder.onnx"), ve = try s("vector_estimator.onnx"), voc = try s("vocoder.onnx")
    env = e; self.dp = dp; self.te = te; self.ve = ve; self.voc = voc
    #else
    throw SupertonicFout.geenRuntime
    #endif
  }

  #if canImport(OnnxRuntimeBindings)
  private func stijl(_ naam: String) throws -> (ttl: ORTValue, dp: ORTValue) {
    if let s = stijlen[naam] { return s }
    let pad = SupertonicModel.plek.appendingPathComponent("voice_styles/\(naam).json")
    guard let d = try JSONSerialization.jsonObject(with: Data(contentsOf: pad)) as? [String: Any] else { throw SupertonicFout.geenModel }
    func waarde(_ k: String) throws -> ORTValue {
      guard let o = d[k] as? [String: Any], let dims = o["dims"] as? [Int] else { throw SupertonicFout.geenModel }
      var plat: [Float] = []
      func vlak(_ x: Any) { if let a = x as? [Any] { a.forEach(vlak) } else if let n = x as? NSNumber { plat.append(n.floatValue) } }
      vlak(o["data"] as Any)
      return try ORTValue(tensorData: NSMutableData(bytes: plat, length: plat.count * 4), elementType: .float,
                          shape: [1, NSNumber(value: dims[1]), NSNumber(value: dims[2])])
    }
    let s = (ttl: try waarde("style_ttl"), dp: try waarde("style_dp"))
    stijlen[naam] = s
    return s
  }
  #endif

  /// Zoals helper.py het doet: NFKD, een paar tekens vervangen, spaties, een punt aan het eind, de taal eromheen.
  static func schoon(_ t: String, taal: String) -> String {
    var s = t.decomposedStringWithCompatibilityMapping
    for (a, b) in [("–", "-"), ("‑", "-"), ("—", "-"), ("_", " "), ("\u{201C}", "\""), ("\u{201D}", "\""), ("\u{2018}", "'"),
                   ("\u{2019}", "'"), ("´", "'"), ("`", "'"), ("[", " "), ("]", " "), ("|", " "), ("/", " "), ("#", " "),
                   ("→", " "), ("←", " ")] { s = s.replacingOccurrences(of: a, with: b) }
    s = s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
    s = s.replacingOccurrences(of: " ([,.!?;:])", with: "$1", options: .regularExpression)
    if let l = s.last, !".!?;:,'\")]}…".contains(l) { s += "." }
    return "<\(taal)>\(s)</\(taal)>"
  }

  /// Een lange alinea in stukken van hoogstens 300 tekens, op zinsgrenzen (zoals chunk_text).
  static func stukken(_ t: String, max: Int = 300) -> [String] {
    var zinnen: [String] = []
    t.enumerateSubstrings(in: t.startIndex..., options: .bySentences) { z, _, _, _ in
      if let z = z?.trimmingCharacters(in: .whitespacesAndNewlines), !z.isEmpty { zinnen.append(z) }
    }
    if zinnen.isEmpty { zinnen = [t] }
    var uit: [String] = [], nu = ""
    for z in zinnen {
      if nu.isEmpty { nu = z } else if nu.count + z.count + 1 <= max { nu += " " + z } else { uit.append(nu); nu = z }
    }
    if !nu.isEmpty { uit.append(nu) }
    // Een zin langer dan max: op komma's verder knippen.
    return uit.flatMap { s -> [String] in
      guard s.count > max else { return [s] }
      var delen: [String] = [], d = ""
      for w in s.split(separator: " ") {
        if d.count + w.count + 1 > max, !d.isEmpty { delen.append(d); d = "" }
        d += (d.isEmpty ? "" : " ") + w
      }
      if !d.isEmpty { delen.append(d) }
      return delen
    }
  }

  private func maak(_ tekst: String, taal: String, stem: String, stappen: Int, tempo: Float) throws -> [Float] {
    #if canImport(OnnxRuntimeBindings)
    let t = String(taal.prefix(2))
    guard SupertonicModel.talen.contains(t) else { throw SupertonicFout.taal }
    try laad()
    guard let dp, let te, let ve, let voc else { throw SupertonicFout.geenModel }
    let st = try stijl(SupertonicModel.stemmen.contains(stem) ? stem : "M5")
    var wav: [Float] = []
    for (i, stuk) in Self.stukken(tekst).enumerated() {
      if i > 0 { wav += [Float](repeating: 0, count: sr * 3 / 10) }
      let ids: [Int64] = Self.schoon(stuk, taal: t).unicodeScalars.compactMap { u in
        let v = Int(u.value)
        guard v < index.count, index[v] >= 0 else { return nil }
        return Int64(index[v])
      }
      guard !ids.isEmpty else { throw SupertonicFout.tekst }
      let n = ids.count
      let idsV = try ORTValue(tensorData: NSMutableData(bytes: ids, length: n * 8), elementType: .int64, shape: [1, NSNumber(value: n)])
      let tm = [Float](repeating: 1, count: n)
      let tmV = try ORTValue(tensorData: NSMutableData(bytes: tm, length: n * 4), elementType: .float, shape: [1, 1, NSNumber(value: n)])
      let duurUit = try dp.run(withInputs: ["text_ids": idsV, "style_dp": st.dp, "text_mask": tmV], outputNames: ["duration"], runOptions: nil)
      guard let duurD = try duurUit["duration"]?.tensorData() as Data?, duurD.count >= 4 else { throw SupertonicFout.uitvoer }
      let duur = duurD.withUnsafeBytes { $0.load(as: Float.self) } / tempo
      let emb = try te.run(withInputs: ["text_ids": idsV, "style_ttl": st.ttl, "text_mask": tmV], outputNames: ["text_emb"], runOptions: nil)
      guard let embV = emb["text_emb"] else { throw SupertonicFout.uitvoer }
      let wavLen = Int(duur * Float(sr))
      let latLen = max(1, (wavLen + chunk - 1) / chunk)
      var x = (0..<(ldim * latLen)).map { _ in Self.normaal() }
      let lm = [Float](repeating: 1, count: latLen)
      let lmV = try ORTValue(tensorData: NSMutableData(bytes: lm, length: latLen * 4), elementType: .float, shape: [1, 1, NSNumber(value: latLen)])
      let totaal: [Float] = [Float(stappen)]
      let totV = try ORTValue(tensorData: NSMutableData(bytes: totaal, length: 4), elementType: .float, shape: [1])
      for stap in 0..<stappen {
        let nu: [Float] = [Float(stap)]
        let nuV = try ORTValue(tensorData: NSMutableData(bytes: nu, length: 4), elementType: .float, shape: [1])
        let xV = try ORTValue(tensorData: NSMutableData(bytes: x, length: x.count * 4), elementType: .float,
                              shape: [1, NSNumber(value: ldim), NSNumber(value: latLen)])
        let r = try ve.run(withInputs: ["noisy_latent": xV, "text_emb": embV, "style_ttl": st.ttl, "text_mask": tmV, "latent_mask": lmV,
                                        "current_step": nuV, "total_step": totV], outputNames: ["denoised_latent"], runOptions: nil)
        guard let d = try r["denoised_latent"]?.tensorData() as Data?, d.count == x.count * 4 else { throw SupertonicFout.uitvoer }
        x = d.withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
      }
      let xV = try ORTValue(tensorData: NSMutableData(bytes: x, length: x.count * 4), elementType: .float,
                            shape: [1, NSNumber(value: ldim), NSNumber(value: latLen)])
      let w = try voc.run(withInputs: ["latent": xV], outputNames: ["wav_tts"], runOptions: nil)
      guard let wd = try w["wav_tts"]?.tensorData() as Data? else { throw SupertonicFout.uitvoer }
      let golf = wd.withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
      wav += golf.prefix(min(wavLen, golf.count))
    }
    plan()
    return wav
    #else
    throw SupertonicFout.geenRuntime
    #endif
  }

  /// Standaardnormale ruis (Box-Muller).
  private static func normaal() -> Float {
    let u1 = Float.random(in: Float.leastNonzeroMagnitude..<1), u2 = Float.random(in: 0..<1)
    return (-2 * log(u1)).squareRoot() * cos(2 * .pi * u2)
  }
}
