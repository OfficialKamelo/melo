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
import Synchronization
import Speech
import AVFoundation
#if canImport(Voz)
import Voz
#endif
#if os(iOS)
import UIKit
#else
import AppKit
#endif

@MainActor final class Spraak: NSObject, ObservableObject {
  static let gedeeld = Spraak()

  @Published private(set) var luistert = false
  /// De microfoon gaat aan (toestemming, taalmodel, motor). Tikken in die tijd breekt het starten af in plaats van een
  /// tweede start ernaast te zetten.
  @Published private(set) var start = false
  /// Eén keer: het taalmodel wordt opgehaald.
  @Published private(set) var laadt = false
  /// Wat er tot nu toe verstaan is.
  @Published private(set) var tekst = ""
  @Published var fout: String?
  /// Je praatte: lees het volgende antwoord voor.
  private(set) var voorlezen = false
  /// Instelling "Antwoorden voorlezen" (9 nov laat: "gesprekken voorlezen altijd uit, kan je in de onboarding kiezen"):
  /// standaard uit. Aan: elk antwoord gaat hardop (App/Chat.swift). Praten met Melo (de golf) antwoordt altijd hardop.
  static let antwoordenVoorlezen = "antwoordenVoorlezen"

  // Crash en dove microfoon (5 nov, TestFlight-tester seigrint: "after a few messages it stopped working … pressed it more
  // times, then it crashed"). Oorzaak: begin() wacht een paar keer (toestemming, taalmodel, formaat, ontleder) en zette pas
  // daarna luistert = true. Een tik in die tijd startte een tweede begin() naast de eerste, op dezelfde AVAudioEngine:
  // tweede tap, de invoer van de eerste ontleder werd overschreven en nooit afgesloten (die bleef draaien), motor dubbel
  // gestart. Daarbij bleef één motor met spraakverwerking (voice processing) de hele tijd bestaan, ook als de audiosessie uit
  // ging of Lees voor hem op afspelen zette; na een paar rondes kwam er dan geen geluid meer binnen.
  // Nu: elke ronde een nieuwe motor (na het instellen van de sessie), een rondenummer dat elke oude start na een wachtmoment
  // laat stoppen, de vorige ontleder eerst helemaal af, een geldig formaat vóór de tap, en stoppen bij een onderbreking.
  private var motor: AVAudioEngine?
  private var ronde = 0
  private var afronden: Task<Void, Never>?
  private var meldingen: [NSObjectProtocol] = []
  private var invoer: AsyncStream<AnalyzerInput>.Continuation?
  private var ontleder: SpeechAnalyzer?
  private var lezer: Task<Void, Never>?
  private var stil: Task<Void, Never>?
  private let stem = AVSpeechSynthesizer()
  private var klaar: ((String) -> Void)?
  #if canImport(Voz)
  /// Voz (App/VozOor.swift): het geluid gaat hierin, en `vozEinde` geeft de laatste tekst als de sessie af is.
  private var vozInvoer: AsyncStream<[Float]>.Continuation?
  private var vozEinde: Task<String, Never>?
  #endif

  static var taal: Locale { Locale(identifier: MeloTaal.nu.spraak) }

  /// De microfoonknop: luistert Melo, dan stoppen; gaat hij net aan, dan afbreken; anders beginnen.
  func tik(klaar: @escaping (String) -> Void) {
    if luistert { stop() } else if start { breekAf() } else { Task { await begin(klaar: klaar) } }
  }

  /// Begin met luisteren. `klaar` krijgt de tekst als je stopt (nog een tik, of na een stilte van 1,5 seconde).
  func begin(klaar: @escaping (String) -> Void) async {
    guard !luistert, !start else { return }
    ronde += 1
    let mijn = ronde
    start = true
    defer { if ronde == mijn { start = false } }
    stem.stopSpeaking(at: .immediate)
    Voorlezer.gedeeld.stop()
    // Je praat: het antwoord gaat zo hardop. Supertonic alvast laden (0,3 s), niet pas als het antwoord er is.
    if Spreekstem.actief(taal: Self.taal.identifier) { Supertonic.gedeeld.voorbereid() }
    fout = nil; tekst = ""
    // Na elk wachtmoment: is er intussen afgebroken of opnieuw begonnen, dan doet deze start niets meer.
    func weg() -> Bool { ronde != mijn }
    // De vorige ronde eerst helemaal af (ontleder klaar), anders liepen ze over elkaar heen.
    await afronden?.value
    if weg() { return }
    guard await Self.microfoon() else {
      if weg() { return }
      fout = rekenTekst("Melo mag de microfoon nog niet gebruiken. Zet het aan bij Instellingen › Privacy › Microfoon.",
               "Melo isn't allowed to use the microphone yet. Turn it on in Settings › Privacy › Microphone.",
               "Melo darf das Mikrofon noch nicht nutzen. Schalte es in Einstellungen › Datenschutz › Mikrofon ein.")
      return
    }
    if weg() { return }
    #if canImport(Voz)
    // Voz verstaat Nederlands beter dan Apple (docs/testen/spraak-9nov). Staat het model er nog niet, dan luistert Apple.
    if let live = await VozOor.gedeeld.live() {
      if weg() { return }
      beginVoz(live, mijn: mijn, klaar: klaar)
      return
    }
    if weg() { return }
    #endif
    guard let taal = await DictationTranscriber.supportedLocale(equivalentTo: Self.taal) else { if !weg() { fout = Self.geenTaal }; return }
    if weg() { return }
    let module = DictationTranscriber(locale: taal, preset: .progressiveShortDictation)
    // Het taalmodel staat er nog niet: één keer ophalen bij Apple.
    if await AssetInventory.status(forModules: [module]) == .unsupported { if !weg() { fout = Self.geenTaal }; return }
    if weg() { return }
    if let ophalen = try? await AssetInventory.assetInstallationRequest(supporting: [module]) {
      if weg() { return }
      laadt = true
      defer { laadt = false }
      do { try await ophalen.downloadAndInstall() } catch {
        if !weg() { fout = rekenTekst("Het spraakmodel kon niet worden opgehaald. Probeer het zo nog eens, met internet.", "The speech model couldn't be downloaded. Try again soon, with internet.", "Das Sprachmodell konnte nicht geladen werden. Versuch es gleich noch einmal, mit Internet.") }
        return
      }
      if weg() { return }
    }
    guard let formaat = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [module]) else { if !weg() { fout = Self.geenTaal }; return }
    if weg() { return }
    let startFout = rekenTekst("De microfoon start niet. Probeer het nog eens.", "The microphone won't start. Try again.", "Das Mikrofon startet nicht. Versuch es noch einmal.")
    #if os(iOS)
    // De sessie eerst, de motor daarna: een motor leest het invoerformaat bij het maken (na Lees voor stond de sessie op afspelen).
    do {
      try AVAudioSession.sharedInstance().setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
      try AVAudioSession.sharedInstance().setActive(true, options: .notifyOthersOnDeactivation)
    } catch { fout = startFout; opruimen(); return }
    #endif
    let motor = AVAudioEngine()
    self.motor = motor
    self.klaar = klaar
    let micro = motor.inputNode
    // Ruis en echo eruit, zoals bij FaceTime (Apple's spraakverwerking, live, op het apparaat; 28 okt: "dit sws").
    // Vóór het formaat lezen: met spraakverwerking aan verandert het invoerformaat. Lukt het niet, dan gewoon zonder.
    try? micro.setVoiceProcessingEnabled(true)
    let bron = micro.outputFormat(forBus: 0)
    // Geen microfoon beschikbaar (0 Hz of 0 kanalen, bijvoorbeeld tijdens een telefoongesprek): een tap met dat formaat laat
    // iOS de app stoppen. Dan netjes een melding.
    guard bron.sampleRate > 0, bron.channelCount > 0, let omzetter = AVAudioConverter(from: bron, to: formaat) else {
      fout = startFout; opruimen(); return
    }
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
          await MainActor.run { if self?.ronde == mijn { self?.gehoord(t) } }
        }
      } catch {}
    }
    Self.luister(micro, bron: bron, formaat: formaat, omzetter: omzetter, naar: c)
    do {
      try await ontleder.start(inputSequence: stroom)
      // Intussen afgebroken: opruimen() heeft deze motor, tap en ontleder al opgeruimd.
      if weg() { return }
      motor.prepare()
      try motor.start()
    } catch {
      if !weg() { fout = startFout; opruimen() }
      return
    }
    // Een telefoontje, een andere app die de microfoon pakt of een koptelefoon eruit: stoppen met wat er al verstaan is.
    let nc = NotificationCenter.default
    meldingen = [
      nc.addObserver(forName: .AVAudioEngineConfigurationChange, object: motor, queue: .main) { [weak self] _ in
        Task { @MainActor in if let self, self.ronde == mijn, self.motor?.isRunning != true { self.stop() } }
      },
    ]
    #if os(iOS)
    meldingen.append(nc.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] _ in
      Task { @MainActor in if self?.ronde == mijn { self?.stop() } }
    })
    #endif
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
      #if DEBUG
      Spraak.proefStukjes.withLock { $0 += 1 }
      #endif
    }
  }
  #if DEBUG
  /// Hoeveel stukjes geluid de tap doorgaf (-spraakProef: komt er echt geluid binnen, ook na veel rondes?).
  nonisolated static let proefStukjes = Mutex(0)
  #endif

  #if canImport(Voz)
  /// Luisteren met Voz: dezelfde sessie, motor en spraakverwerking als met Apple hierboven, maar het geluid gaat als 16 kHz
  /// mono naar Voz. Voz geeft ongeveer elke seconde de tekst tot nu toe; bij stoppen wacht stop() op de laatste versie.
  private func beginVoz(_ live: LiveTranscriber, mijn: Int, klaar: @escaping (String) -> Void) {
    let startFout = rekenTekst("De microfoon start niet. Probeer het nog eens.", "The microphone won't start. Try again.", "Das Mikrofon startet nicht. Versuch es noch einmal.")
    #if os(iOS)
    do {
      try AVAudioSession.sharedInstance().setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
      try AVAudioSession.sharedInstance().setActive(true, options: .notifyOthersOnDeactivation)
    } catch { fout = startFout; opruimen(); return }
    #endif
    let motor = AVAudioEngine()
    self.motor = motor
    self.klaar = klaar
    let micro = motor.inputNode
    try? micro.setVoiceProcessingEnabled(true)
    let bron = micro.outputFormat(forBus: 0)
    guard bron.sampleRate > 0, bron.channelCount > 0,
          let doel = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16_000, channels: 1, interleaved: false),
          let omzetter = AVAudioConverter(from: bron, to: doel) else { fout = startFout; opruimen(); return }
    let (stukken, c) = AsyncStream<[Float]>.makeStream()
    vozInvoer = c
    // Op volgorde naar Voz; als de stroom dicht gaat (stoppen of afbreken), de sessie afsluiten.
    Task.detached {
      for await s in stukken { await live.append(s, sampleRate: 16_000) }
      await live.finish()
    }
    vozEinde = Task { [weak self] in
      var laatste = ""
      for await u in live.updates {
        laatste = u.text.trimmingCharacters(in: .whitespacesAndNewlines)
        if self?.ronde == mijn { self?.gehoord(laatste) }
      }
      return laatste
    }
    Self.luisterVoz(micro, bron: bron, doel: doel, omzetter: omzetter, naar: c)
    do { motor.prepare(); try motor.start() } catch { fout = startFout; opruimen(); return }
    let nc = NotificationCenter.default
    meldingen = [
      nc.addObserver(forName: .AVAudioEngineConfigurationChange, object: motor, queue: .main) { [weak self] _ in
        Task { @MainActor in if let self, self.ronde == mijn, self.motor?.isRunning != true { self.stop() } }
      },
    ]
    #if os(iOS)
    meldingen.append(nc.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] _ in
      Task { @MainActor in if self?.ronde == mijn { self?.stop() } }
    })
    #endif
    luistert = true
    wachtOpStilte()
  }

  /// Zoals luister(), buiten @MainActor (de tap draait op de audiodraad): omzetten naar 16 kHz mono en als getallen doorgeven.
  nonisolated private static func luisterVoz(_ micro: AVAudioInputNode, bron: AVAudioFormat, doel: AVAudioFormat, omzetter: AVAudioConverter,
                                             naar c: AsyncStream<[Float]>.Continuation) {
    micro.installTap(onBus: 0, bufferSize: 4096, format: bron) { b, _ in
      let n = AVAudioFrameCount(Double(b.frameLength) * doel.sampleRate / bron.sampleRate) + 1
      guard let uit = AVAudioPCMBuffer(pcmFormat: doel, frameCapacity: n) else { return }
      var gegeven = false
      omzetter.convert(to: uit, error: nil) { _, stand in
        if gegeven { stand.pointee = .noDataNow; return nil }
        gegeven = true; stand.pointee = .haveData; return b
      }
      guard let kanaal = uit.floatChannelData, uit.frameLength > 0 else { return }
      c.yield(Array(UnsafeBufferPointer(start: kanaal[0], count: Int(uit.frameLength))))
    }
  }
  #endif

  private func gehoord(_ t: String) {
    guard luistert else { return }
    // Alleen bij nieuwe woorden opnieuw wachten op stilte: Voz stuurt ook tijdens een stilte elke seconde dezelfde tekst.
    guard t != tekst else { return }
    tekst = t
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
    let k = klaar
    #if canImport(Voz)
    // Voz: eerst de laatste versie van de tekst (de laatste seconde was nog niet verwerkt), dan pas doorgeven.
    if let einde = vozEinde {
      vozEinde = nil
      ronde += 1
      opruimen()
      Task { let v = await einde.value; let eind = v.isEmpty ? t : v; if !eind.isEmpty { k?(eind) } }
      return
    }
    #endif
    ronde += 1
    opruimen()
    // Niet meer voorlezen nadat je praatte (28 okt: "hoezo staat text to speech aan als melo terug reageert? dat hoeft niet").
    if !t.isEmpty { k?(t) }
  }

  /// Wacht tot de vorige ronde helemaal af is (ontleder klaar, sessie los). Het spraakgesprek (App/Spraakgesprek.swift)
  /// begint pas daarna met een eigen motor: twee motoren met spraakverwerking tegelijk liepen over elkaar heen (5 nov).
  func wachtTotAf() async {
    breekAf()
    zwijg()
    await afronden?.value
  }

  /// Tik terwijl de microfoon nog aangaat: afbreken, zonder iets door te geven.
  func breekAf() {
    guard start || luistert else { return }
    ronde += 1
    start = false; laadt = false
    opruimen()
  }

  /// Alles van deze ronde weg: tap eraf, motor uit en los, ontleder af. Mag vaker; doet dan niets meer.
  private func opruimen() {
    luistert = false
    klaar = nil
    stil?.cancel(); stil = nil
    for m in meldingen { NotificationCenter.default.removeObserver(m) }
    meldingen = []
    #if os(iOS)
    let sessieUit = motor != nil
    #endif
    if let m = motor {
      m.inputNode.removeTap(onBus: 0)
      m.stop()
      // Spraakverwerking uit vóór de motor weggaat; een volgende ronde maakt een nieuwe motor.
      try? m.inputNode.setVoiceProcessingEnabled(false)
    }
    motor = nil
    invoer?.finish(); invoer = nil
    #if canImport(Voz)
    vozInvoer?.finish(); vozInvoer = nil; vozEinde = nil
    #endif
    let o = ontleder; ontleder = nil
    let l = lezer; lezer = nil
    let vorige = afronden
    afronden = Task {
      await vorige?.value
      await o?.cancelAndFinishNow(); l?.cancel()
      #if os(iOS)
      // Pas als de ontleder af is, en alleen als er intussen niet opnieuw geluisterd wordt.
      if sessieUit, !self.luistert, !self.start {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
      }
      #endif
    }
  }

  static var geenTaal: String {
    rekenTekst("Praten werkt op dit apparaat nog niet in het Nederlands. Melo stuurt je stem nergens heen, dus typ het even.",
      "Talking doesn't work in English on this device yet. Melo never sends your voice anywhere, so please type it.",
      "Sprechen funktioniert auf diesem Gerät auf Deutsch noch nicht. Melo schickt deine Stimme nirgendwohin, also tippe es bitte.")
  }

  /// Leest het antwoord voor als je net praatte. Daarna weer stil tot je opnieuw praat.
  func leesVoor(_ antwoord: String) {
    if Droog.aan { return }   // proef (-droog, 14 nov): niets hardop
    guard voorlezen else { return }
    voorlezen = false
    let zinnen = Self.zinnen(antwoord)
    guard !zinnen.isEmpty else { return }
    #if os(iOS)
    try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
    try? AVAudioSession.sharedInstance().setActive(true)
    #endif
    // Supertonic (Gedeeld/Stembron.swift, 10 nov): de natuurlijke stem als die er is; anders Apple zoals hieronder.
    if Spreekstem.actief(taal: Self.taal.identifier) {
      Voorlezer.gedeeld.speel(Voorlezen.stukken(antwoord, taal: Self.taal.identifier), taal: Self.taal.identifier) {}
      return
    }
    laatsteZin = zinnen.last
    for z in zinnen { stem.speak(z) }
  }
  /// Een antwoord als gesproken stukken met de beste stem (Voorlezen.swift, Stem.swift; 9 nov).
  private static func zinnen(_ antwoord: String) -> [AVSpeechUtterance] {
    Stem.zinnen(Voorlezen.stukken(antwoord, taal: taal.identifier), taal: taal.identifier)
  }
  /// De laatste uiting van wat er nu voorgelezen wordt: pas daarna is Melo klaar.
  private var laatsteZin: AVSpeechUtterance?
  func zwijg() { stem.stopSpeaking(at: .immediate); Voorlezer.gedeeld.stop(); voorlezen = false; leest = nil }

  /// Welk antwoord er nu hardop gaat (de knop Lees voor onder een antwoord): de tekst, of nil.
  @Published private(set) var leest: String?
  /// De knop Lees voor: dit antwoord hardop, ook als je typte. Nog een tik op hetzelfde antwoord: stil.
  func leesHardop(_ antwoord: String) {
    if Droog.aan { return }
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

/// De microfoon in de invoer: tik om te praten, nog een tik (of even stil) om te stoppen. Wat je zegt, komt in het veld; je
/// verstuurt het zelf met de pijl (5 nov, TestFlight-tester: "maybe make it so it doesn't automatically send the message").
/// `klaar` krijgt het moment dat de tekst er staat (voor een kaart), niet om te versturen.
struct SpraakKnop: View {
  @Binding var tekst: String
  var kan = true
  let klaar: () -> Void
  @ObservedObject private var spraak = Spraak.gedeeld
  /// Snel achter elkaar tikken telt als één tik.
  @State private var laatsteTik = Date.distantPast
  var body: some View {
    Button {
      let nu = Date()
      guard nu.timeIntervalSince(laatsteTik) > 0.4 else { return }
      laatsteTik = nu
      // Netjes, zonder knop (9 nov: "automatisch zonder dat de user het ziet", Gedeeld/Opschonen.swift): meteen de
      // vaste regels ("eh" weg, hoofdletter, punt), daarna stil de versie van het model als die op tijd klaar is en je het
      // veld intussen niet zelf veranderde of verstuurde.
      spraak.tik { t in
        let basis = Opschonen.regels(t)
        tekst = basis; klaar()
        Task { @MainActor in
          let n = await Opschonen.netjes(t, taal: MeloTaal.nu.rawValue)
          if n != basis, tekst == basis { tekst = n; klaar() }
        }
      }
    } label: {
      // Luisteren = een stopteken, geen golfje: dat leek op de golf van het spraakgesprek ernaast (9 nov: "2x spraak?").
      Image(systemName: spraak.laadt ? "arrow.down.circle" : spraak.luistert ? "stop.fill" : "mic")
        .font(.system(size: meeschalend(14), weight: .semibold))
        .symbolEffect(.variableColor.iterative, isActive: spraak.luistert && !Beweging.rustig)
        .foregroundStyle(spraak.luistert ? Color.white : Color.secondary)
        .opacity(spraak.start && !spraak.laadt ? 0.4 : 1)
        .frame(width: 30, height: 30)
        .background(spraak.luistert ? AnyShapeStyle(Color(red: 0.05, green: 0.53, blue: 1)) : AnyShapeStyle(Color.clear), in: Circle())
        .contentShape(Circle())
    }
    .buttonStyle(.plain).disabled(!kan && !spraak.luistert && !spraak.start)
    .onChange(of: spraak.tekst) { _, t in if spraak.luistert { tekst = t } }
    // Op de iPhone toont .help niets: een fout komt in een melding.
    .alert(spraak.fout ?? "", isPresented: Binding(get: { spraak.fout != nil }, set: { if !$0 { spraak.fout = nil } })) { Button("OK") {} }
    .accessibilityLabel(spraak.luistert ? rekenTekst("Stop met praten", "Stop talking", "Sprechen beenden") : rekenTekst("Praat met Melo", "Talk to Melo", "Mit Melo sprechen"))
    .accessibilityIdentifier("microfoon")
    .help(spraak.fout ?? (spraak.luistert ? rekenTekst("Tik om te stoppen", "Tap to stop", "Tippen zum Beenden") : rekenTekst("Praat met Melo. Alles blijft op dit apparaat.", "Talk to Melo. Everything stays on this device.", "Sprich mit Melo. Alles bleibt auf diesem Gerät.")))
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
