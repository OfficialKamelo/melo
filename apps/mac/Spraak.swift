// Praten met Melo (27 okt 2026: "voeg allemaal toe": praten tegen Melo en Melo hardop laten antwoorden, op het
// apparaat). Niet het dicteren overal à la Wispr Flow dat op 22 okt verviel: dit is alleen de microfoon in Melo's eigen invoer.
// - Luisteren: SpeechAnalyzer met DictationTranscriber (iOS en macOS 26), altijd op het apparaat. Niet de oude
//   SFSpeechRecognizer: daarvoor toont iOS zelf "Spraakgegevens worden naar Apple verstuurd", ook als alles lokaal blijft
//   (simulator 27 okt). De nieuwe vraagt alleen de microfoon. Eén keer haalt het apparaat het taalmodel van Apple op (geen
//   gegevens van jou); daarna werkt het zonder internet. SpeechTranscriber kent geen Nederlands (Mac 27 okt: "unsupported"),
//   DictationTranscriber wel: "Wanneer is mama jarig?" goed verstaan.
// - Voorlezen: Supertonic als je die stem ophaalde (Stembron.swift, 10 nov), anders een stem van het apparaat
//   (AVSpeechSynthesizer). Alleen het antwoord op wat je zei, niet op wat je typte.
// Hetzelfde bestand in Melo voor Mac (Spraak.swift) en Melo voor iPhone (Gedeeld/Spraak.swift): pas ze samen aan.
import Foundation
import Speech
import AVFoundation
#if os(iOS)
import UIKit
#else
import AppKit
#endif

@MainActor final class Spraak: NSObject, ObservableObject {
  static let gedeeld = Spraak()

  @Published private(set) var luistert = false
  /// Eén keer: het taalmodel wordt opgehaald.
  @Published private(set) var laadt = false
  /// Wat er tot nu toe verstaan is.
  @Published private(set) var tekst = ""
  @Published var fout: String?
  /// Je praatte: lees het volgende antwoord voor.
  private(set) var voorlezen = false

  private let motor = AVAudioEngine()
  private var invoer: AsyncStream<AnalyzerInput>.Continuation?
  private var ontleder: SpeechAnalyzer?
  private var lezer: Task<Void, Never>?
  private var stil: Task<Void, Never>?
  private let stem = AVSpeechSynthesizer()
  private var klaar: ((String) -> Void)?
  /// Gesprek (PraatGesprek.swift): niets gehoord.
  private var niets: (() -> Void)?

  static var taal: Locale { Locale(identifier: MeloTaal.nu.spraak) }

  /// Begin met luisteren. `klaar` krijgt de tekst als je stopt (nog een tik, of na een stilte van 1,5 seconde).
  func begin(klaar: @escaping (String) -> Void, niets: (() -> Void)? = nil) async {
    self.niets = niets
    stem.stopSpeaking(at: .immediate)
    Voorlezer.gedeeld.stop()
    // Je praat: het antwoord gaat zo hardop. Supertonic alvast laden (0,3 s), niet pas als het antwoord er is.
    if Spreekstem.actief(taal: Self.taal.identifier) { Supertonic.gedeeld.voorbereid() }
    fout = nil; tekst = ""
    guard await Self.microfoon() else {
      fout = rekenTekst("Melo mag de microfoon nog niet gebruiken. Zet het aan bij Instellingen › Privacy › Microfoon.",
               "Melo isn't allowed to use the microphone yet. Turn it on in Settings › Privacy › Microphone.",
               "Melo darf das Mikrofon noch nicht nutzen. Schalte es in Einstellungen › Datenschutz › Mikrofon ein.")
      return
    }
    guard let taal = await DictationTranscriber.supportedLocale(equivalentTo: Self.taal) else { fout = Self.geenTaal; return }
    let module = DictationTranscriber(locale: taal, preset: .progressiveShortDictation)
    // Het taalmodel staat er nog niet: één keer ophalen bij Apple.
    if await AssetInventory.status(forModules: [module]) == .unsupported { fout = Self.geenTaal; return }
    if let ophalen = try? await AssetInventory.assetInstallationRequest(supporting: [module]) {
      laadt = true
      defer { laadt = false }
      do { try await ophalen.downloadAndInstall() } catch {
        fout = rekenTekst("Het spraakmodel kon niet worden opgehaald. Probeer het zo nog eens, met internet.", "The speech model couldn't be downloaded. Try again soon, with internet.", "Das Sprachmodell konnte nicht geladen werden. Versuch es gleich noch einmal, mit Internet.")
        return
      }
    }
    guard let formaat = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [module]) else { fout = Self.geenTaal; return }
    self.klaar = klaar
    #if os(iOS)
    try? AVAudioSession.sharedInstance().setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
    try? AVAudioSession.sharedInstance().setActive(true, options: .notifyOthersOnDeactivation)
    #endif
    let (stroom, c) = AsyncStream<AnalyzerInput>.makeStream()
    invoer = c
    let ontleder = SpeechAnalyzer(modules: [module])
    self.ontleder = ontleder
    // Wat verstaan is: de vaste stukken plus het stuk dat nog verandert.
    lezer = Task { [weak self] in
      var vast = ""
      do {
        for try await r in module.results {
          let deel = String(r.text.characters)
          if r.isFinal { vast += deel }
          let t = (vast + (r.isFinal ? "" : deel)).trimmingCharacters(in: .whitespaces)
          await MainActor.run { self?.gehoord(t) }
        }
      } catch {}
    }
    let micro = motor.inputNode
    // Ruis en echo eruit, zoals bij FaceTime (Apple's spraakverwerking, live, op het apparaat; 28 okt: "dit sws").
    // Vóór het formaat lezen: met spraakverwerking aan verandert het invoerformaat. Lukt het niet, dan gewoon zonder.
    if !micro.isVoiceProcessingEnabled { try? micro.setVoiceProcessingEnabled(true) }
    let bron = micro.outputFormat(forBus: 0)
    guard let omzetter = AVAudioConverter(from: bron, to: formaat) else { fout = Self.geenTaal; opruimen(); return }
    micro.removeTap(onBus: 0)
    Self.luister(micro, bron: bron, formaat: formaat, omzetter: omzetter, naar: c)
    do {
      try await ontleder.start(inputSequence: stroom)
      motor.prepare()
      try motor.start()
    } catch {
      fout = rekenTekst("De microfoon start niet.", "The microphone won't start.", "Das Mikrofon startet nicht."); opruimen(); return
    }
    luistert = true
    wachtOpStilte()
  }

  /// Het geluid komt binnen op de audiodraad, niet op de hoofddraad. Daarom buiten @MainActor: anders stopte iOS de app bij
  /// het eerste stukje geluid (crash 28 okt op de iPhone, "voice sluit de app": _dispatch_assert_queue_fail in de tap).
  nonisolated private static func luister(_ micro: AVAudioInputNode, bron: AVAudioFormat, formaat: AVAudioFormat, omzetter: AVAudioConverter,
                                          naar c: AsyncStream<AnalyzerInput>.Continuation) {
    micro.installTap(onBus: 0, bufferSize: 4096, format: bron) { b, _ in
      let n = AVAudioFrameCount(Double(b.frameLength) * formaat.sampleRate / bron.sampleRate) + 1
      guard let uit = AVAudioPCMBuffer(pcmFormat: formaat, frameCapacity: n) else { return }
      var gegeven = false
      omzetter.convert(to: uit, error: nil) { _, stand in
        if gegeven { stand.pointee = .noDataNow; return nil }
        gegeven = true; stand.pointee = .haveData; return b
      }
      c.yield(AnalyzerInput(buffer: uit))
    }
  }

  private func gehoord(_ t: String) {
    guard luistert else { return }
    tekst = MeloNaam.goed(t)   // "Mello" → Melo (DicteerToets.swift)
    wachtOpStilte()
  }
  /// Na 1,5 seconde zonder nieuwe woorden (en iets gehoord): klaar. Niets gehoord na 8 seconden: ook stoppen.
  private func wachtOpStilte() {
    stil?.cancel()
    stil = Task { [weak self] in
      let leeg = self?.tekst.isEmpty ?? true
      try? await Task.sleep(for: .seconds(leeg ? 8 : 1.5))
      guard !Task.isCancelled else { return }
      self?.stop()
    }
  }

  /// Stop met luisteren en geef de tekst door.
  func stop() {
    guard luistert else { return }
    let t = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
    opruimen()
    // Niet meer voorlezen nadat je praatte (28 okt: "hoezo staat text to speech aan als melo terug reageert? dat hoeft niet").
    let n = niets; niets = nil
    if !t.isEmpty { klaar?(t) } else { n?() }
    klaar = nil
  }

  /// Stoppen zonder door te geven (het gesprek stopt).
  func breekAf() {
    guard luistert else { return }
    klaar = nil; niets = nil
    opruimen()
  }

  private func opruimen() {
    luistert = false
    stil?.cancel(); stil = nil
    motor.stop(); motor.inputNode.removeTap(onBus: 0)
    invoer?.finish(); invoer = nil
    let o = ontleder; ontleder = nil
    let l = lezer; lezer = nil
    Task { await o?.cancelAndFinishNow(); l?.cancel() }
    #if os(iOS)
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    #endif
  }

  static var geenTaal: String {
    rekenTekst("Praten werkt op dit apparaat nog niet in het Nederlands. Melo stuurt je stem nergens heen, dus typ het even.",
      "Talking doesn't work in English on this device yet. Melo never sends your voice anywhere, so please type it.",
      "Sprechen funktioniert auf diesem Gerät auf Deutsch noch nicht. Melo schickt deine Stimme nirgendwohin, also tippe es bitte.")
  }

  /// Leest het antwoord voor als je net praatte. Daarna weer stil tot je opnieuw praat.
  func leesVoor(_ antwoord: String) {
    guard voorlezen else { return }
    voorlezen = false
    let zinnen = Self.zinnen(antwoord)
    guard !zinnen.isEmpty else { return }
    #if os(iOS)
    try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
    try? AVAudioSession.sharedInstance().setActive(true)
    #endif
    // Supertonic (Stembron.swift, 10 nov): de natuurlijke stem als die er is; anders Apple.
    if Spreekstem.actief(taal: Self.taal.identifier) {
      Voorlezer.gedeeld.speel(Voorlezen.stukken(antwoord, taal: Self.taal.identifier), taal: Self.taal.identifier) {}
      return
    }
    laatsteZin = zinnen.last
    for z in zinnen { stem.speak(z) }
  }
  /// Een antwoord als gesproken stukken met de beste stem (stem-beter, 9 nov): geen opmaak, emoji, links of bronnen;
  /// kopjes en lijstpunten met een korte pauze (Voorlezen.swift); de beste stem die er staat, nooit Eloquence (Stem.swift).
  private static func zinnen(_ antwoord: String) -> [AVSpeechUtterance] {
    Stem.vergeet()  // misschien net een betere stem gedownload; de lijst ophalen kost een paar ms
    return Stem.zinnen(Voorlezen.stukken(antwoord, taal: taal.identifier), taal: taal.identifier)
  }
  /// De laatste uiting van wat er nu voorgelezen wordt: pas daarna is Melo klaar.
  private var laatsteZin: AVSpeechUtterance?
  func zwijg() { stem.stopSpeaking(at: .immediate); Voorlezer.gedeeld.stop(); voorlezen = false; leest = nil }

  /// Welk antwoord er nu hardop gaat (de knop Lees voor onder een antwoord): de tekst, of nil.
  @Published private(set) var leest: String?
  /// De knop Lees voor: dit antwoord hardop, ook als je typte. Nog een tik op hetzelfde antwoord: stil.
  func leesHardop(_ antwoord: String) {
    if leest == antwoord { zwijg(); return }
    stem.stopSpeaking(at: .immediate)
    Voorlezer.gedeeld.stop()
    let zinnen = Self.zinnen(antwoord)
    guard !zinnen.isEmpty else { return }
    #if os(iOS)
    try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
    try? AVAudioSession.sharedInstance().setActive(true)
    #endif
    if Spreekstem.actief(taal: Self.taal.identifier) {
      leest = antwoord
      Voorlezer.gedeeld.speel(Voorlezen.stukken(antwoord, taal: Self.taal.identifier), taal: Self.taal.identifier) { [weak self] in
        if self?.leest == antwoord { self?.leest = nil }
      }
      return
    }
    stem.delegate = self
    leest = antwoord
    laatsteZin = zinnen.last
    for z in zinnen { stem.speak(z) }
  }

  /// Geen sterretjes, hekjes of formules voorlezen.
  nonisolated static func zonderOpmaak(_ s: String) -> String {
    s.replacingOccurrences(of: "\\$\\$?[^$]*\\$\\$?", with: " ", options: .regularExpression)
      .replacingOccurrences(of: "[*_#`>•]+", with: "", options: .regularExpression)
      .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
      .trimmingCharacters(in: .whitespacesAndNewlines)
  }

  /// Alleen de microfoon: de nieuwe spraakherkenning vraagt geen eigen toestemming.
  nonisolated static func microfoon() async -> Bool {
    #if os(iOS)
    return await AVAudioApplication.requestRecordPermission()
    #else
    return await AVCaptureDevice.requestAccess(for: .audio)
    #endif
  }
}

import SwiftUI

/// De microfoon in de invoer: tik om te praten, nog een tik (of even stil) om te versturen. Wat je zegt, verschijnt al in het veld.
struct SpraakKnop: View {
  @Binding var tekst: String
  var kan = true
  let stuur: () -> Void
  @ObservedObject private var spraak = Spraak.gedeeld
  var body: some View {
    Button {
      if spraak.luistert { spraak.stop() } else { Task { await spraak.begin { t in tekst = t; stuur() } } }
    } label: {
      Image(systemName: spraak.laadt ? "arrow.down.circle" : spraak.luistert ? "waveform" : "mic")
        .font(.system(size: 14, weight: .semibold))
        .symbolEffect(.variableColor.iterative, isActive: spraak.luistert && !Beweging.rustig)
        .foregroundStyle(spraak.luistert ? Color.white : Color.secondary)
        .frame(width: 30, height: 30)
        .background(spraak.luistert ? AnyShapeStyle(Color(red: 0.05, green: 0.53, blue: 1)) : AnyShapeStyle(Color.clear), in: Circle())
        .contentShape(Circle())
    }
    .buttonStyle(.plain).disabled(!kan && !spraak.luistert)
    .onChange(of: spraak.tekst) { _, t in if spraak.luistert { tekst = t } }
    // Op de iPhone toont .help niets: een fout komt in een melding.
    .alert(spraak.fout ?? "", isPresented: Binding(get: { spraak.fout != nil }, set: { if !$0 { spraak.fout = nil } })) { Button("OK") {} }
    .accessibilityLabel(spraak.luistert ? rekenTekst("Stop met praten", "Stop talking", "Sprechen beenden") : rekenTekst("Praat met Melo", "Talk to Melo", "Mit Melo sprechen"))
    .help(spraak.fout ?? (spraak.luistert ? rekenTekst("Tik om te versturen", "Tap to send", "Tippen zum Senden") : rekenTekst("Praat met Melo. Alles blijft op dit apparaat.", "Talk to Melo. Everything stays on this device.", "Sprich mit Melo. Alles bleibt auf diesem Gerät.")))
  }
}

/// Foto's die Melo vond (FotoZoek), onder het antwoord.
struct GevondenFotos: View {
  let beelden: [Data]
  var body: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      HStack(spacing: 8) {
        ForEach(Array(beelden.enumerated()), id: \.offset) { _, d in
          #if os(iOS)
          if let b = UIImage(data: d) { plaatje(Image(uiImage: b)) }
          #else
          if let b = NSImage(data: d) { plaatje(Image(nsImage: b)) }
          #endif
        }
      }
    }
  }
  func plaatje(_ i: Image) -> some View {
    i.resizable().scaledToFill().frame(width: 140, height: 140)
      .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
      .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))
  }
}

extension Spraak: AVSpeechSynthesizerDelegate {
  nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
    let id = ObjectIdentifier(u)
    Task { @MainActor in if self.laatsteZin.map(ObjectIdentifier.init) == id || self.laatsteZin == nil { self.leest = nil } }
  }
  nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel u: AVSpeechUtterance) { Task { @MainActor in if !self.stem.isSpeaking { self.leest = nil } } }
}
