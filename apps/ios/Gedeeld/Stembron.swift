// Waar het geluid van Melo vandaan komt (stem-supertonic, 10 nov 2026). Staat het model van Supertonic er en heb je geen
// stem van Apple gekozen, dan Supertonic (Supertonic.swift), met de tekst eerst door Spreektekst (getallen en codes in
// woorden). Anders, en bij elke fout halverwege, de stem van Apple (Stem.swift): zonder melding, met hetzelfde geluid erna.
// - Stembron: de stukken van Voorlezen.swift als een stroom geluid en stiltes. Het spraakgesprek zet die op zijn eigen
//   motor (echo-onderdrukking); de Voorlezer op een eigen motor (Lees voor, de proefknop in Instellingen › Stem).
// - Per zin: de eerste zin klinkt zodra hij klaar is, de volgende wordt intussen gemaakt.
import Foundation
import AVFoundation
#if os(iOS)
import os
#endif

/// De keuze in Instellingen › Stem (11 nov): nil = Automatisch, "M5"/"F3" = Supertonic, "uit" = een stem van Apple.
/// Automatisch kiest eerst een stem van Apple in Premium of Verbeterd, dan Supertonic, dan de compacte stem (Stem.bron).
enum Spreekstem {
  static let sleutel = "stemSupertonic"
  static var keuze: String? { UserDefaults.standard.string(forKey: sleutel) }
  static func kies(_ s: String?) {
    if let s { UserDefaults.standard.set(s, forKey: sleutel) } else { UserDefaults.standard.removeObject(forKey: sleutel) }
  }
  /// Welke Supertonic-stem: jouw keuze, anders M5.
  static var stem: String { keuze == "F3" ? "F3" : "M5" }
  /// Leest Supertonic voor in deze taal? Volgens Stem.bron, met de beste stem van Apple die nu op het toestel staat.
  static func actief(taal: String) -> Bool {
    let kan = SupertonicModel.talen.contains(String(taal.prefix(2)))
    guard kan, keuze != "uit", SupertonicModel.aanwezig else { return false }
    // Een stem van Apple die je zelf koos (Stem.kies, ook van voor 11 nov) gaat voor op Automatisch.
    if keuze == nil, Stem.keuze(taal) != nil { return false }
    let apple = keuze == nil ? Stem.beste(taal)?.quality.rawValue : nil
    return Stem.bron(keuze: keuze, besteApple: apple, model: true, taalKan: kan) != .apple
  }
  static func naam(_ s: String) -> String {
    s == "F3" ? L("Natuurlijk, vrouw", "Natural, female", "Natürlich, weiblich") : L("Natuurlijk, man", "Natural, male", "Natürlich, männlich")
  }
}

@MainActor final class Stembron {
  /// Een buffer gaat van de maker naar één lezer en wordt daarna niet meer aangeraakt: veilig over draden heen.
  enum Deel: @unchecked Sendable { case geluid(AVAudioPCMBuffer), stilte(Double) }
  private struct Doos: @unchecked Sendable { let b: AVAudioPCMBuffer }

  private let apple = AVSpeechSynthesizer()
  /// Supertonic faalde in dit antwoord: de rest met Apple (niet elke zin opnieuw proberen).
  private var kapot = false
  /// Gemeten bij het laatste antwoord: van begin tot het eerste geluid (s), en of het Supertonic was.
  private(set) var eersteGeluid: Double?
  private(set) var supertonicGebruikt = false

  static let formaat = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!

  /// Alle stukken als geluid en stiltes, in volgorde. Stoppen = de stroom niet verder lezen (de taak stopt dan ook).
  func delen(_ stukken: [Voorlezen.Stuk], taal: String, stem: String? = nil) -> AsyncStream<Deel> {
    let (stroom, c) = AsyncStream<Deel>.makeStream(bufferingPolicy: .unbounded)
    kapot = false; eersteGeluid = nil; supertonicGebruikt = false
    let begin = Date()
    let alles = stukken.map(\.tekst).joined(separator: " ")
    // Gezondheid met Apple (zie gezondheidMetApple) en weinig geheugen ook; de proefknop (stem gezet) altijd Supertonic.
    let natuurlijk = stem != nil || (Spreekstem.actief(taal: taal) && !(Self.gezondheidMetApple && Self.overGezondheid(alles)) && Self.genoegGeheugen())
    let welke = stem ?? Spreekstem.stem
    let taak = Task { @MainActor [weak self] in
      guard let self else { c.finish(); return }
      for (i, stuk) in stukken.enumerated() {
        if Task.isCancelled { break }
        var gezegd = false
        if natuurlijk, !self.kapot {
          let tekst = Spreektekst.maak(stuk.tekst, taal: taal)
          // Het eerste stuk begint met een kort stukje (tot de eerste komma): dat klinkt eerder (Self.eersteKort).
          let zinnen = i == 0 ? Self.eersteKort(Self.zinnen(tekst)) : Self.zinnen(tekst)
          var k = 0
          while k < zinnen.count, !Task.isCancelled {
            do {
              // Zinnen met een code iets langzamer: 0,95 in plaats van 1,05. Op de lastigste zinnen 151 van 156 goed tegen 139
              // (cijfers vielen weg), en 0,88 was weer slechter (145) (proef 10 nov avond).
              let tempo: Float = Spreektekst.heeftCode(zinnen[k]) ? 0.95 : 1.05
              let golf = try await Supertonic.gedeeld.zeg(zinnen[k], taal: taal, stem: welke, tempo: tempo)
              if Task.isCancelled { break }
              guard let b = Self.buffer(golf) else { throw SupertonicFout.uitvoer }
              if self.eersteGeluid == nil { self.eersteGeluid = Date().timeIntervalSince(begin) }
              self.supertonicGebruikt = true
              c.yield(.geluid(b))
              if k < zinnen.count - 1 { c.yield(.stilte(0.12)) }
              k += 1
            } catch {
              self.kapot = true
              break
            }
          }
          // Fout halverwege: de zinnen die nog niet gezegd zijn met Apple.
          if self.kapot, k < zinnen.count, !Task.isCancelled {
            await self.apple(Self.zinnen(stuk.tekst).dropFirst(k).joined(separator: " "), taal: taal, c, begin)
          }
          gezegd = true
        }
        if !gezegd { await self.apple(stuk.tekst, taal: taal, c, begin) }
        if i < stukken.count - 1, stuk.pauze > 0 { c.yield(.stilte(stuk.pauze)) }
      }
      c.finish()
    }
    c.onTermination = { _ in taak.cancel(); Task { @MainActor [weak self] in self?.apple.stopSpeaking(at: .immediate) } }
    return stroom
  }

  /// Eén stuk met de stem van Apple (Stem.zin: jouw keuze of de beste), in stukjes geluid zoals write ze geeft.
  private func apple(_ tekst: String, taal: String, _ c: AsyncStream<Deel>.Continuation, _ begin: Date) async {
    guard !tekst.trimmingCharacters(in: .whitespaces).isEmpty else { return }
    let (s, sc) = AsyncStream<Doos>.makeStream()
    apple.write(Stem.zin(tekst, taal: taal)) { b in
      guard let p = b as? AVAudioPCMBuffer else { return }
      if p.frameLength == 0 { sc.finish() } else { sc.yield(Doos(b: p)) }
    }
    for await d in s {
      if eersteGeluid == nil { eersteGeluid = Date().timeIntervalSince(begin) }
      c.yield(.geluid(d.b))
    }
  }

  // MARK: gezondheid en geheugen

  /// Gezondheid voorlezen met de stem van Apple (10 nov). De licentie van Supertonic (OpenRAIL-M, bijlage A punt l) verbiedt
  /// "medical advice" met het model. Tot een jurist zegt dat voorlezen daar niet onder valt: hier op false zetten om het
  /// terug te draaien. Een antwoord over klachten, medicijnen, een arts, 113 of een uitslag gaat dan helemaal met Apple.
  static let gezondheidMetApple = true
  private static let gezondheidRe = try! NSRegularExpression(pattern: "(?<!\\p{L})(huisarts|dokter|doctor|arts(?!\\p{L})|arzt|ärztin|ziekenhuis|hospital|krankenhaus|spoedeisende|eerste hulp|apotheek|apotheker|pharmac|apotheke|medicij|medicatie|medicat|medikament|pijnstill|paracetamol|ibuprofen|antibiotic|antibiotica|dosis|dosering|bijsluiter|klacht(en)?(?!\\p{L})|symptom|symptoom|pijn(?!\\p{L})|pain(?!\\p{L})|schmerz|koorts|fever|fieber|ziek(?!\\p{L})|ziekte|sick(?!\\p{L})|illness|krank|diagnose|diagnosis|uitslag|bloedwaarde|bloedonderzoek|lab results?|befund|113(?!\\d)|zelfmoord|suïcid|suicid|depress|somber|angststoornis|paniekaanval|psycholo|psychiat|therap|zwanger|pregnan|schwanger|allergi|astma|asthma|diabetes|kanker|cancer|tumor|bloeddruk|blood pressure|blutdruck|hartaanval|heart attack|herzinfarkt|insuline|insulin|ggz|huisartsenpost|112(?!\\d))", options: [.caseInsensitive])
  static func overGezondheid(_ t: String) -> Bool {
    gezondheidRe.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil
  }

  /// Is er ruimte voor Supertonic (~500 MB)? Op de iPhone telt iOS hoeveel de app nog mag (os_proc_available_memory);
  /// naast Gemma 4 E4B op 8 GB kan dat krap zijn. Te weinig: deze keer Apple. Staat het model al in het geheugen, dan is
  /// er weinig extra nodig.
  static func genoegGeheugen() -> Bool {
    #if os(iOS)
    let vrij = os_proc_available_memory()
    if vrij == 0 { return true }   // simulator en Mac (Designed for iPad): geen grens bekend
    return vrij > (Supertonic.gedeeld.geladen ? 150 : 700) * 1_048_576
    #else
    return true
    #endif
  }

  /// Het eerste stukje kort: tot de eerste komma, puntkomma of dubbele punt na minstens drie woorden, als de zin langer dan
  /// tien woorden is. Supertonic maakt een zin in één keer; een korte eerste zin klinkt eerder.
  static func eersteKort(_ zinnen: [String]) -> [String] {
    guard let eerste = zinnen.first else { return zinnen }
    let woorden = eerste.split(separator: " ").map(String.init)
    guard woorden.count > 10 else { return zinnen }
    for i in 2..<min(woorden.count - 3, 14) {
      let w = woorden[i]
      guard let l = w.last, ",;:".contains(l) else { continue }
      // Niet midden in een code ("nul, vier, één" of "bee-ess-enn,"): alleen na een gewoon woord.
      let kaal = String(w.dropLast()).lowercased()
      if codeWoorden.contains(kaal) || kaal.contains("-") || kaal.contains(where: \.isNumber) { return zinnen }
      return [woorden[...i].joined(separator: " "), woorden[(i + 1)...].joined(separator: " ")] + zinnen.dropFirst()
    }
    return zinnen
  }
  private static let codeWoorden: Set<String> = ["nul", "één", "een", "twee", "drie", "vier", "vijf", "zes", "zeven", "acht", "negen", "plus",
                                                 "zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine",
                                                 "null", "eins", "zwei", "drei", "fünf", "sechs", "sieben", "neun"]

  /// Zinnen, zodat de eerste snel klinkt. Heel korte zinnen ("Ja.") samen met de volgende.
  static func zinnen(_ t: String) -> [String] {
    var uit: [String] = []
    t.enumerateSubstrings(in: t.startIndex..., options: .bySentences) { z, _, _, _ in
      guard let z = z?.trimmingCharacters(in: .whitespacesAndNewlines), !z.isEmpty else { return }
      if let l = uit.last, l.count < 12 { uit[uit.count - 1] = l + " " + z } else { uit.append(z) }
    }
    return uit.isEmpty && !t.isEmpty ? [t] : uit
  }

  static func buffer(_ golf: [Float]) -> AVAudioPCMBuffer? {
    guard !golf.isEmpty, let b = AVAudioPCMBuffer(pcmFormat: formaat, frameCapacity: AVAudioFrameCount(golf.count)) else { return nil }
    b.frameLength = b.frameCapacity
    golf.withUnsafeBufferPointer { p in b.floatChannelData![0].update(from: p.baseAddress!, count: golf.count) }
    return b
  }

  /// Een buffer naar het formaat van de speler (Apple maakt 22,05 kHz, Supertonic 44,1 kHz). De omzetter wordt hergebruikt
  /// zolang het formaat gelijk blijft.
  static func zetOm(_ p: AVAudioPCMBuffer, naar doel: AVAudioFormat, omzetter: inout AVAudioConverter?) -> AVAudioPCMBuffer? {
    if p.format == doel { return p }
    if omzetter == nil || omzetter!.inputFormat != p.format || omzetter!.outputFormat != doel { omzetter = AVAudioConverter(from: p.format, to: doel) }
    guard let o = omzetter,
          let uit = AVAudioPCMBuffer(pcmFormat: doel, frameCapacity: AVAudioFrameCount(Double(p.frameLength) * doel.sampleRate / p.format.sampleRate) + 64) else { return nil }
    var gegeven = false
    o.convert(to: uit, error: nil) { _, stand in
      if gegeven { stand.pointee = .noDataNow; return nil }
      gegeven = true; stand.pointee = .haveData; return p
    }
    return uit
  }

  static func stilte(_ sec: Double, _ f: AVAudioFormat) -> AVAudioPCMBuffer? {
    guard sec > 0, let b = AVAudioPCMBuffer(pcmFormat: f, frameCapacity: AVAudioFrameCount(sec * f.sampleRate)) else { return nil }
    b.frameLength = b.frameCapacity
    for buf in UnsafeMutableAudioBufferListPointer(b.mutableAudioBufferList) { if let d = buf.mData { memset(d, 0, Int(buf.mDataByteSize)) } }
    return b
  }
}

/// Voorlezen zonder microfoon: de knop Lees voor, voorlezen na praten, de proefknop in Instellingen › Stem en de zin na het
/// stoppen van een gesprek. Eigen motor met één speler op 44,1 kHz.
@MainActor final class Voorlezer {
  static let gedeeld = Voorlezer()
  private var motor: AVAudioEngine?
  private var speler: AVAudioPlayerNode?
  private var taak: Task<Void, Never>?
  private var nummer = 0
  private var open = 0
  private var alles = false
  private var klaar: (() -> Void)?
  private var omzetter: AVAudioConverter?
  let bron = Stembron()
  private(set) var bezig = false

  /// Speelt de stukken. `stem` dwingt een stem van Supertonic af (de proefknop); anders Spreekstem. `klaar` alleen als
  /// alles gespeeld is, niet na stop().
  func speel(_ stukken: [Voorlezen.Stuk], taal: String, stem: String? = nil, klaar: @escaping () -> Void) {
    stop()
    nummer += 1
    let mijn = nummer
    self.klaar = klaar
    let m = AVAudioEngine(), s = AVAudioPlayerNode()
    m.attach(s)
    m.connect(s, to: m.mainMixerNode, format: Stembron.formaat)
    do { try m.start() } catch { self.klaar = nil; klaar(); return }
    s.play()
    motor = m; speler = s; open = 0; alles = false; omzetter = nil; bezig = true
    let delen = bron.delen(stukken, taal: taal, stem: stem)
    taak = Task { @MainActor [weak self] in
      for await d in delen {
        guard let self, self.nummer == mijn, let s = self.speler else { return }
        let b: AVAudioPCMBuffer?
        switch d {
        case .geluid(let p): b = Stembron.zetOm(p, naar: Stembron.formaat, omzetter: &self.omzetter)
        case .stilte(let sec): b = Stembron.stilte(sec, Stembron.formaat)
        }
        guard let b else { continue }
        self.open += 1
        s.scheduleBuffer(b, completionCallbackType: .dataPlayedBack) { [weak self] _ in
          Task { @MainActor in
            guard let self, self.nummer == mijn else { return }
            self.open -= 1
            if self.alles, self.open == 0 { self.af(mijn) }
          }
        }
      }
      guard let self, self.nummer == mijn else { return }
      self.alles = true
      if self.open == 0 { self.af(mijn) }
    }
  }

  func stop() {
    nummer += 1
    taak?.cancel(); taak = nil
    speler?.stop(); motor?.stop()
    speler = nil; motor = nil; klaar = nil; bezig = false
  }

  private func af(_ mijn: Int) {
    guard mijn == nummer else { return }
    let k = klaar
    stop()
    k?()
  }
}
