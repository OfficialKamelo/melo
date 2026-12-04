// Praten met Melo zonder tikken, zoals ChatGPT Voice (af-spraak, 8 nov 2026; de maker hief de bouwstop hiervoor op).
// Eén knop (de golf in de invoer) start het gesprek. Melo luistert, hoort aan de stilte dat je klaar bent, stuurt je vraag
// door de gewone route van de chat (Chat.stuur: kaarten, vangnet 113, rekenen werken hetzelfde), leest het antwoord voor en
// luistert weer. Praat je terwijl Melo spreekt, dan stopt Melo. De beslissingen staan in Gedeeld/Spreekbeurt.swift (getoetst
// zonder microfoon: toets-spreekbeurt.sh); dit bestand doet het geluid.
//
// Alles op het toestel: SpeechAnalyzer met DictationTranscriber (SpeechTranscriber kent geen Nederlands, zie Spraak.swift) en
// een stem van iOS (Gedeeld/Stem.swift). Geen cloud, geen telemetrie.
//
// Eén motor voor het hele gesprek, met de microfoon én de stem erop: dan haalt de echo-onderdrukking van iOS (voice
// processing) Melo's eigen stem uit wat de microfoon hoort, en kun je Melo onderbreken. De regels van de crashreparatie van
// 5 nov (Spraak.swift) gelden hier ook: een nieuwe motor per ronde, na het instellen van de sessie; een rondenummer dat een
// oude start na elk wachtmoment laat stoppen; de vorige ontleder eerst helemaal af; geen tap met 0 Hz of 0 kanalen; de tap
// buiten de hoofddraad; stoppen bij een telefoontje.
//
// Scherm uit (af-schermuit, 8 nov 2026, docs/melo-ios/SPRAAK-SCHERM-UIT.md): met UIBackgroundModes audio loopt het gesprek
// door als je de iPhone op slot zet. De motor blijft dezelfde, er start geen nieuwe opname. De sessie is .voiceChat zonder
// .duckOthers: een mixable opname kan vanuit de achtergrond niet (opnieuw) starten. Een Live Activity met een stopknop
// (Widget/GesprekActiviteit.swift) laat op het toegangsscherm zien dat Melo luistert. Geen stil geluid om wakker te
// blijven: de microfoon houdt de sessie actief, en stilte afspelen wijst App Review af (2.5.4).
import Foundation
import Speech
import AVFoundation
import ActivityKit
import SwiftUI
import Synchronization

@MainActor final class Spraakgesprek: ObservableObject {
  static let gedeeld = Spraakgesprek()

  @Published private(set) var stand: Spreekbeurt.Stand = .uit
  /// Wat er in deze beurt verstaan is (live in de balk).
  @Published private(set) var gehoord = ""
  /// Het laatste stuk dat de herkenner nog kan veranderen (grijs op het luisterscherm).
  @Published private(set) var losDeel = ""
  /// Er staat een kaart die op ja of nee wacht.
  @Published private(set) var wachtOpKaart = false
  /// Het taalmodel wordt één keer opgehaald.
  @Published private(set) var laadt = false
  /// Waarom het gesprek stopte (onder de invoer); nil na een tik op stop.
  @Published var melding: String?

  /// Van de chat: stuur deze vraag, met het beurtnummer.
  var stuur: ((String, Int) -> Void)?
  /// Van de chat: voer de kaart uit (ja) of laat hem weg (nee).
  var kaart: ((Bool, Int) -> Void)?

  private var beurt = Spreekbeurt()
  var beurtVoorChat: Int { beurt.beurt }
  private let begonnen = Date()
  private func nu() -> Double { Date().timeIntervalSince(begonnen) }
  private var klok: Task<Void, Never>?

  // Geluid
  private var motor: AVAudioEngine?
  private var speler: AVAudioPlayerNode?
  private var ronde = 0
  private var invoer: AsyncStream<AnalyzerInput>.Continuation?
  private var ontleder: SpeechAnalyzer?
  private var lezer: Task<Void, Never>?
  private var afronden: Task<Void, Never>?
  private var meldingen: [NSObjectProtocol] = []
  private var herstarts: [Double] = []
  private var herstartBezig = false
  private var taal: Locale?
  private var formaat: AVAudioFormat?

  // Wat de herkenner hoorde in deze beurt: vaste stukken plus het stuk dat nog verandert, vanaf `vanaf` (seconden geluid).
  private var vast: [String] = []
  private var los = ""
  private var vanaf = 0.0
  /// Hoeveel geluid de ontleder kreeg, in frames van zijn formaat (op de audiodraad bijgehouden).
  nonisolated private static let gevoerd = Mutex<Int64>(0)

  // Stem
  private let stem = AVSpeechSynthesizer()
  private let losseStem = AVSpeechSynthesizer()
  private let losseKlaar = LosseStemKlaar()
  /// Supertonic of Apple, als stroom geluid voor de speler op deze motor (Gedeeld/Stembron.swift, 10 nov).
  private let bron = Stembron()
  private var bronTaak: Task<Void, Never>?
  /// zegLos is bezig: de sessie dan niet uitzetten (anders breekt de stopzin halverwege af).
  private var zegtLos = false
  private var spreekNummer = 0
  private var uitspraak: Uitspraak?
  /// Het laatste antwoord als stukken om voor te lezen, bij de platte tekst die de beurtlogica kreeg (echo-controle).
  private var klaarGezet: (tekst: String, stukken: [Voorlezen.Stuk])?
  /// Vertraging van de laatste zin: van "spreek" tot het eerste geluid in de speler (ms). Voor de proef en SPRAAK.md.
  private(set) var laatsteVertraging: Double?

  private final class Uitspraak {
    let nummer: Int
    var omzetter: AVAudioConverter?
    var open = 0
    var alles = false
    let begin = Date()
    var eerste = true
    /// De stukken die nog moeten (kopje, alinea, lijstpunt) en de stilte na het stuk dat nu klinkt (Voorlezen.swift).
    var rest: [AVSpeechUtterance] = []
    var pauze = 0.0
    init(_ n: Int) { nummer = n }
  }

  // MARK: van buiten

  /// De golf: begin het gesprek. Altijd in de voorgrond (een tik), dus ook de Live Activity kan hier beginnen.
  func start() {
    guard stand == .uit else { return }
    melding = nil
    Stem.vergeet()  // misschien net een betere stem gedownload
    // De stem nu al kiezen en laden, terwijl jij praat: anders zit dat (de lijst stemmen, de stem in het geheugen) in de
    // wachttijd voor het eerste antwoord (simulator 9 nov: eerste geluid 0,96 s koud, 0,16 s warm).
    stem.write(Stem.zin(" ", taal: Spraak.taal.identifier)) { _ in }
    // Supertonic ook alvast in het geheugen (0,3 s laden, ~450 MB): dan niet in de wachttijd van het eerste antwoord.
    if Spreekstem.actief(taal: Spraak.taal.identifier) { Supertonic.gedeeld.voorbereid() }
    doe(.begin(nu: nu()))
    startActiviteit()
  }
  /// De stopknop.
  func stop() { doe(.stop(.knop)) }
  /// Een tik op de balk terwijl Melo spreekt: stil, en luisteren.
  func onderbreek() {
    guard stand == .spreekt else { return }
    zwijg()
    doe(.klaarMetSpreken(nu: nu()))
  }
  /// Scherm op slot of Melo weg. Het gesprek loopt door, behalve met het kleine model (GPU dicht) of een mail die je zelf
  /// moet versturen; dan stopt Melo met een gesproken zin (Spreekbeurt, .achtergrond).
  func achtergrond(kleinModel: Bool, tikNodig: Bool) {
    doe(.achtergrond(kleinModel: kleinModel, tikNodig: tikNodig, zin: UserDefaults.standard.bool(forKey: Self.zinBijSlot), nu: nu()))
  }
  /// Instellingen › Over › "Zeg het bij vergrendelen": standaard uit. Uitleg in SPRAAK-SCHERM-UIT.md onder "Gebouwd (8 nov)".
  static let zinBijSlot = "gesprekZinBijSlot"
  static let stemTipGezien = "gesprekStemTipGezien"
  func antwoord(beurt b: Int, tekst: String, kaart k: Spreekbeurt.Kaart? = nil) {
    #if DEBUG
    Self.log("antwoord beurt \(b)\(k.map { " (kaart \($0))" } ?? ""): \(tekst.prefix(160).replacingOccurrences(of: "\n", with: " "))")
    #endif
    // Gesproken tekst: geen opmaak, emoji, links of bronnen; kopjes en lijstpunten als eigen stukken (Voorlezen.swift).
    let stukken = Voorlezen.stukken(tekst, taal: Spraak.taal.identifier)
    let plat = stukken.map(\.tekst).joined(separator: " ")
    klaarGezet = (plat, stukken)
    doe(.antwoord(beurt: b, tekst: plat, kaart: k, nu: nu()))
  }
  func nietVerstuurd(beurt b: Int) { doe(.nietVerstuurd(beurt: b, nu: nu())) }
  /// Je tikte op de kaart (of hij verdween).
  func kaartWeg() { doe(.kaartWeg(nu: nu())) }

  // MARK: de toestand

  private func doe(_ g: Spreekbeurt.Gebeurtenis) {
    let voor = beurt.stand
    let effecten = beurt.verwerk(g)
    if beurt.stand != voor {
      stand = beurt.stand
      werkActiviteitBij()
      #if DEBUG
      Self.log("stand \(voor) → \(beurt.stand)")
      #endif
    }
    gehoord = beurt.gehoord
    wachtOpKaart = beurt.kaart == .janee && (beurt.stand == .wachtOpKaart || beurt.stand == .spreekt)
    for e in effecten { voerUit(e) }
  }

  private func voerUit(_ e: Spreekbeurt.Effect) {
    switch e {
    case .startMicro:
      klok?.cancel()
      klok = Task { [weak self] in
        while !Task.isCancelled {
          try? await Task.sleep(for: .milliseconds(200))
          guard let self, self.beurt.stand != .uit else { return }
          self.doe(.klok(nu: self.nu()))
        }
      }
      Task { await startMicro() }
    case .stopAlles(let r):
      klok?.cancel(); klok = nil
      opruimen(sessieUit: true)
      eindigActiviteit()
      melding = Self.tekst(r)
      // Met het scherm uit zie je de zin niet: Melo zegt hem (Spreekbeurt.Reden.gesproken).
      if r.gesproken, let m = melding { zegLos(m) }
      // Eén keer, na je eerste gesprek: staat er alleen een compacte stem, zeg dan waar een mooiere staat (gratis, blijft
      // op het toestel). Melo kan die niet zelf ophalen (stem-beter, 9 nov; docs/melo-ios/STEM.md).
      if melding == nil, !UserDefaults.standard.bool(forKey: Self.stemTipGezien), Stem.kanBeter(Spraak.taal.identifier) {
        UserDefaults.standard.set(true, forKey: Self.stemTipGezien)
        melding = Stem.tip
      }
    case .stuur(let t, let b):
      #if DEBUG
      Self.log("stuur beurt \(b): \(t)")
      #endif
      if let stuur { stuur(t, b) } else { Task { self.nietVerstuurd(beurt: b) } }
    case .kaart(let ja, let b):
      #if DEBUG
      Self.log("kaart beurt \(b): \(ja ? "ja" : "nee")")
      #endif
      if let kaart { kaart(ja, b) } else { Task { self.antwoord(beurt: b, tekst: "") } }
    case .spreek(let t): spreek(t)
    case .zeg(let z): spreek(Self.tekst(z))
    case .zwijg: zwijg()
    case .wisGehoord: wis()
    case .herstartMicro: Task { await herstart() }
    }
  }

  // MARK: zinnen

  static func tekst(_ r: Spreekbeurt.Reden) -> String? {
    switch r {
    case .knop: nil
    case .stilte: L("Ik hoor niets meer, dus ik stop met luisteren. Tik op de golf om verder te praten.",
                    "I can't hear anything, so I've stopped listening. Tap the wave to keep talking.",
                    "Ich höre nichts mehr, also höre ich auf zuzuhören. Tippe auf die Welle, um weiterzusprechen.")
    case .geenMicrofoon: L("Melo mag de microfoon nog niet gebruiken. Zet het aan bij Instellingen › Privacy › Microfoon. Typen kan altijd.",
                           "Melo isn't allowed to use the microphone yet. Turn it on in Settings › Privacy › Microphone. You can always type.",
                           "Melo darf das Mikrofon noch nicht nutzen. Schalte es in Einstellungen › Datenschutz › Mikrofon ein. Tippen geht immer.")
    case .geenTaal: Spraak.geenTaal
    case .herkennerWeg: L("De spraakherkenning viel weg. Typ maar verder, of tik op de golf om opnieuw te praten.",
                          "Speech recognition stopped. Keep typing, or tap the wave to talk again.",
                          "Die Spracherkennung ist ausgefallen. Tippe einfach weiter, oder tippe auf die Welle, um wieder zu sprechen.")
    case .onderbroken: L("Het gesprek stopte door een telefoontje of een andere app. Tik op de golf om verder te praten.",
                         "The conversation stopped for a call or another app. Tap the wave to keep talking.",
                         "Das Gespräch wurde durch einen Anruf oder eine andere App beendet. Tippe auf die Welle, um weiterzusprechen.")
    case .kleinModel: L("Met het scherm uit kan ik op deze iPhone niet nadenken, dus ik stop. Tik op de golf om verder te praten.",
                        "I can't think with the screen off on this iPhone, so I've stopped. Tap the wave to keep talking.",
                        "Bei ausgeschaltetem Bildschirm kann ich auf diesem iPhone nicht nachdenken, also höre ich auf. Tippe auf die Welle, um weiterzusprechen.")
    case .kaartTik: L("De mail staat klaar in Melo. Ik stop nu. Maak je iPhone wakker om hem na te kijken en zelf te versturen.",
                      "The email is ready in Melo. I'm stopping now. Wake your iPhone to check it and send it yourself.",
                      "Die Mail ist in Melo fertig. Ich höre jetzt auf. Weck dein iPhone auf, um sie zu prüfen und selbst abzuschicken.")
    case .herstartMislukt: L("De microfoon ging niet opnieuw aan, dus ik stop. Tik op de golf om verder te praten.",
                             "The microphone didn't come back on, so I've stopped. Tap the wave to keep talking.",
                             "Das Mikrofon ging nicht wieder an, also höre ich auf. Tippe auf die Welle, um weiterzusprechen.")
    case .gezegd: L("Oké, ik stop.", "Okay, I'll stop.", "Okay, ich höre auf.")
    case .startFout: L("De microfoon start niet. Typ maar verder, of probeer het zo nog eens.",
                       "The microphone won't start. Keep typing, or try again in a moment.",
                       "Das Mikrofon startet nicht. Tippe einfach weiter, oder versuch es gleich noch einmal.")
    }
  }

  static func tekst(_ z: Spreekbeurt.Zin) -> String {
    switch z {
    // E5 (17 nov): wat er misging en wat nu. Was "Dat lukte niet. Zeg het nog eens."
    case .nietVerstuurd: L("Je vraag kwam niet bij Melo aan. Zeg hem nog eens, of typ hem in het gesprek.", "Your question didn't reach Melo. Say it again, or type it in the chat.", "Deine Frage ist nicht bei Melo angekommen. Sag sie noch einmal, oder tippe sie in den Chat.")
    case .teLang: L("Dat duurt te lang. Vraag het nog eens, misschien korter.", "That's taking too long. Ask again, maybe shorter.", "Das dauert zu lange. Frag noch einmal, vielleicht kürzer.")
    case .zegJaNee: L("Zeg ja of nee, of tik op de kaart.", "Say yes or no, or tap the card.", "Sag ja oder nein, oder tippe auf die Karte.")
    case .luisterVerder: L("Ik luister verder. Zeg stop als je klaar bent.", "I'm still listening. Say stop when you're done.", "Ich höre weiter zu. Sag stopp, wenn du fertig bist.")
    }
  }

  /// Wat Melo zegt bij een kaart die op ja of nee wacht.
  static func kaartVraag(_ wat: String) -> String {
    L("\(wat). Zal ik het doen? Zeg ja of nee.", "\(wat). Shall I do it? Say yes or no.", "\(wat). Soll ich das machen? Sag ja oder nein.")
  }
  static var mailKlaar: String {
    L("De mail staat klaar. Kijk hem na en verstuur hem zelf.", "The email is ready. Check it and send it yourself.", "Die Mail ist fertig. Schau sie dir an und schick sie selbst ab.")
  }
  static var nietGedaan: String { L("Goed, niet gedaan.", "Okay, I won't.", "Gut, nicht gemacht.") }

  // MARK: microfoon

  private func startMicro() async {
    ronde += 1
    let mijn = ronde
    func weg() -> Bool { ronde != mijn || beurt.stand == .uit }
    // Het dicteren van de microfoonknop eerst helemaal af, en een vorige ronde van het gesprek ook.
    await Spraak.gedeeld.wachtTotAf()
    await afronden?.value
    if weg() { return }
    #if DEBUG
    if Self.proef != nil {
      guard await bouwMotor(metMicro: false, ronde: mijn) else { if !weg() { opruimen(sessieUit: true); doe(.stop(.startFout)) }; return }
      doe(.microAan(nu: nu()))
      proefPraat()
      return
    }
    #endif
    guard await Spraak.microfoon() else { if !weg() { doe(.stop(.geenMicrofoon)) }; return }
    if weg() { return }
    guard let t = await DictationTranscriber.supportedLocale(equivalentTo: Spraak.taal) else { if !weg() { doe(.stop(.geenTaal)) }; return }
    if weg() { return }
    let module = DictationTranscriber(locale: t, preset: .progressiveLongDictation)
    if await AssetInventory.status(forModules: [module]) == .unsupported { if !weg() { doe(.stop(.geenTaal)) }; return }
    if weg() { return }
    if let ophalen = try? await AssetInventory.assetInstallationRequest(supporting: [module]) {
      if weg() { return }
      laadt = true
      defer { laadt = false }
      do { try await ophalen.downloadAndInstall() } catch { if !weg() { doe(.stop(.startFout)) }; return }
      if weg() { return }
    }
    guard let f = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [module]) else { if !weg() { doe(.stop(.geenTaal)) }; return }
    if weg() { return }
    taal = t; formaat = f
    guard await bouwMotor(metMicro: true, ronde: mijn) else {
      if !weg() { opruimen(sessieUit: true); doe(.stop(.startFout)) }
      return
    }
    if weg() { return }
    doe(.microAan(nu: nu()))
  }

  /// Een nieuwe motor: sessie, microfoon met echo-onderdrukking, de ontleder en de speler voor de stem. Geeft false als het
  /// niet lukte (de aanroeper ruimt op).
  private func bouwMotor(metMicro: Bool, ronde mijn: Int) async -> Bool {
    let sessie = AVAudioSession.sharedInstance()
    do {
      if metMicro {
        // AirPods als microfoon (HFP) en als luidspreker; anders de luidspreker onderaan, niet het oorstukje.
        // .voiceChat: tweerichtingsspraak (Apple). Geen .duckOthers (8 nov, af-schermuit): dat maakt de sessie mixable, en
        // een mixable opname start niet vanuit de achtergrond (cannotStartRecording), bijvoorbeeld na AirPods eruit met het
        // scherm uit. Gevolg: muziek van een andere app pauzeert tijdens het gesprek in plaats van zachter te gaan.
        try sessie.setCategory(.playAndRecord, mode: .voiceChat, options: [.defaultToSpeaker, .allowBluetoothHFP, .allowBluetoothA2DP])
        // Een binnenkomend telefoontje als banner onderbreekt pas als je opneemt (Apple: geen effect bij volledig scherm).
        try? sessie.setPrefersNoInterruptionsFromSystemAlerts(true)
      } else {
        try sessie.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
      }
      try sessie.setActive(true, options: .notifyOthersOnDeactivation)
    } catch { return false }
    let motor = AVAudioEngine()
    self.motor = motor
    let speler = AVAudioPlayerNode()
    self.speler = speler
    motor.attach(speler)
    // Supertonic maakt 44,1 kHz mono (10 nov); de stemmen van iOS 22,05 kHz (meet-stemmen.sh), die zet de omzetter om.
    let uit = Stembron.formaat
    motor.connect(speler, to: motor.mainMixerNode, format: uit)
    vast = []; los = ""; vanaf = 0
    Self.gevoerd.withLock { $0 = 0 }
    if metMicro, let taal, let formaat {
      let micro = motor.inputNode
      // Ruis en echo eruit (Apple's spraakverwerking op het apparaat). Vóór het formaat lezen; lukt het niet, dan zonder.
      try? micro.setVoiceProcessingEnabled(true)
      let bron = micro.outputFormat(forBus: 0)
      guard bron.sampleRate > 0, bron.channelCount > 0, let omzetter = AVAudioConverter(from: bron, to: formaat) else { return false }
      let module = DictationTranscriber(locale: taal, preset: .progressiveLongDictation)
      let (stroom, c) = AsyncStream<AnalyzerInput>.makeStream()
      invoer = c
      let ontleder = SpeechAnalyzer(modules: [module])
      self.ontleder = ontleder
      let rate = formaat.sampleRate
      lezer = Task { [weak self] in
        do {
          for try await r in module.results {
            let t = String(r.text.characters), eind = r.range.end.seconds, klaar = r.isFinal
            await MainActor.run { self?.resultaat(t, eind: eind, klaar: klaar, ronde: mijn) }
          }
        } catch {}
        // Klaar zonder dat wij stopten: de herkenner viel weg.
        await MainActor.run { self?.herkennerWeg(ronde: mijn) }
      }
      Self.luister(micro, bron: bron, formaat: formaat, omzetter: omzetter, naar: c)
      do {
        try await ontleder.start(inputSequence: stroom)
        if ronde != mijn { return false }
      } catch { return false }
      _ = rate
    }
    do {
      motor.prepare()
      try motor.start()
      speler.play()
    } catch { return false }
    volgSessie(motor, ronde: mijn)
    return true
  }

  /// Telefoontje, AirPods eruit, een andere app met de microfoon.
  private func volgSessie(_ motor: AVAudioEngine, ronde mijn: Int) {
    let nc = NotificationCenter.default
    meldingen = [
      // De motor stopte door een andere route (AirPods erin of eruit): niet doorpraten, microfoon opnieuw.
      nc.addObserver(forName: .AVAudioEngineConfigurationChange, object: motor, queue: .main) { [weak self] _ in
        Task { @MainActor in if let self, self.ronde == mijn { self.doe(.routeWeg(nu: self.nu())) } }
      },
      nc.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] n in
        let reden = (n.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt).flatMap(AVAudioSession.RouteChangeReason.init)
        Task { @MainActor in
          // Alleen als een apparaat wegging (Apple: dan het afspelen pauzeren, niet ineens via de luidspreker verder).
          if let self, self.ronde == mijn, reden == .oldDeviceUnavailable { self.doe(.routeWeg(nu: self.nu())) }
        }
      },
      nc.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] n in
        let soort = (n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt).flatMap(AVAudioSession.InterruptionType.init)
        Task { @MainActor in if let self, self.ronde == mijn, soort == .began { self.doe(.stop(.onderbroken)) } }
      },
      nc.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: .main) { [weak self] _ in
        Task { @MainActor in if let self, self.ronde == mijn { self.doe(.stop(.startFout)) } }
      },
    ]
  }

  /// Zelfde tap als in Spraak.swift (buiten @MainActor: het geluid komt op de audiodraad), plus de teller voor `vanaf`.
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
      gevoerd.withLock { $0 += Int64(uit.frameLength) }
      c.yield(AnalyzerInput(buffer: uit))
    }
  }

  private func resultaat(_ t: String, eind: Double, klaar: Bool, ronde mijn: Int) {
    guard ronde == mijn, beurt.stand != .uit else { return }
    // Hoort bij een vorige beurt (bijvoorbeeld het laatste stukje van je vraag dat pas na het versturen vast werd).
    if eind.isFinite, eind <= vanaf { return }
    if klaar { vast.append(t); los = "" } else { los = t }
    if losDeel != los { losDeel = los }
    let samen = (vast + [los]).joined(separator: " ").replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
    doe(.gehoord(samen, nu: nu()))
  }

  /// Een nieuwe beurt: alles wat de herkenner tot nu toe hoorde, telt niet meer.
  private func wis() {
    vast = []; los = ""
    if let f = formaat, f.sampleRate > 0 { vanaf = Double(Self.gevoerd.withLock { $0 }) / f.sampleRate }
  }

  private func herkennerWeg(ronde mijn: Int) {
    guard ronde == mijn, beurt.stand != .uit else { return }
    doe(.stop(.herkennerWeg))
  }

  /// Andere route: de motor opnieuw, het gesprek loopt door. Meer dan drie keer in 20 s: stoppen.
  private func herstart() async {
    guard beurt.stand != .uit, !herstartBezig else { return }
    herstartBezig = true
    defer { herstartBezig = false }
    herstarts = herstarts.filter { nu() - $0 < 20 } + [nu()]
    if herstarts.count > 3 { doe(.stop(.herstartMislukt)); return }
    opruimen(sessieUit: false)
    let mijn = ronde
    await afronden?.value
    guard ronde == mijn, beurt.stand != .uit else { return }
    var metMicro = true
    #if DEBUG
    metMicro = Self.proef == nil
    #endif
    // Met het scherm uit is dit een nieuwe start vanuit de achtergrond. Lukt het niet, dan stoppen met een gesproken zin
    // (zegLos: de motor is weg), nooit stil.
    if !(await bouwMotor(metMicro: metMicro, ronde: mijn)) {
      if ronde == mijn, beurt.stand != .uit { opruimen(sessieUit: true); doe(.stop(.herstartMislukt)) }
    }
  }

  /// Alles van deze ronde weg: stem stil, tap eraf, motor uit en los, ontleder af. Mag vaker.
  private func opruimen(sessieUit: Bool) {
    ronde += 1
    for m in meldingen { NotificationCenter.default.removeObserver(m) }
    meldingen = []
    zwijg()
    let hadMotor = motor != nil
    if let m = motor {
      if ontleder != nil { m.inputNode.removeTap(onBus: 0) }
      speler?.stop()
      m.stop()
      if ontleder != nil { try? m.inputNode.setVoiceProcessingEnabled(false) }
    }
    motor = nil; speler = nil
    invoer?.finish(); invoer = nil
    let o = ontleder; ontleder = nil
    let l = lezer; lezer = nil
    let vorige = afronden
    afronden = Task {
      await vorige?.value
      await o?.cancelAndFinishNow(); l?.cancel()
      if sessieUit, hadMotor, self.beurt.stand == .uit, !self.zegtLos, !Spraak.gedeeld.luistert, !Spraak.gedeeld.start {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
      }
    }
  }

  // MARK: stem

  /// Leest voor via de speler op dezelfde motor als de microfoon (echo-onderdrukking). Zonder motor: de gewone stem.
  private func spreek(_ tekst: String) {
    zwijg()
    spreekNummer += 1
    let mijn = spreekNummer
    guard !tekst.isEmpty else { Task { self.klaarMetSpreken(mijn) }; return }
    let stukken = klaarGezet?.tekst == tekst ? klaarGezet!.stukken : [Voorlezen.Stuk(tekst: tekst, pauze: 0)]
    let taal = Spraak.taal.identifier
    // Supertonic (10 nov: "volledig vervangen"): zonder motor via de Voorlezer, met motor als stroom op de speler.
    if Spreekstem.actief(taal: taal) {
      guard let motor, motor.isRunning, speler != nil else {
        Voorlezer.gedeeld.speel(stukken, taal: taal) { [weak self] in self?.klaarMetSpreken(mijn) }
        return
      }
      let u = Uitspraak(mijn)
      uitspraak = u
      let delen = bron.delen(stukken, taal: taal)
      bronTaak = Task { @MainActor [weak self] in
        for await d in delen {
          guard let self, self.uitspraak?.nummer == mijn else { return }
          switch d {
          case .geluid(let b): self.stuk(b, mijn)
          case .stilte(let sec): self.stilte(sec, mijn)
          }
        }
        guard let self, let u = self.uitspraak, u.nummer == mijn else { return }
        #if DEBUG
        Self.log(String(format: "stem: %@, eerste geluid na %.0f ms", self.bron.supertonicGebruikt ? "Supertonic" : "Apple", (self.bron.eersteGeluid ?? 0) * 1000))
        #endif
        u.alles = true
        if u.open == 0 { self.klaarMetSpreken(mijn) }
      }
      return
    }
    let zinnen = Stem.zinnen(stukken, taal: taal)
    guard let motor, motor.isRunning, speler != nil else {
      losseKlaar.laatste = zinnen.last
      losseKlaar.klaar = { [weak self] in Task { @MainActor in self?.klaarMetSpreken(mijn) } }
      losseStem.delegate = losseKlaar
      for z in zinnen { losseStem.speak(z) }
      return
    }
    let u = Uitspraak(mijn)
    u.rest = Array(zinnen.dropFirst())
    uitspraak = u
    schrijf(zinnen[0], mijn)
  }

  /// Eén stuk door de stem, in stukjes geluid naar de speler (stuk()).
  private func schrijf(_ z: AVSpeechUtterance, _ mijn: Int) {
    uitspraak?.pauze = z.postUtteranceDelay
    stem.write(z) { [weak self] b in
      guard let p = b as? AVAudioPCMBuffer else { return }
      Task { @MainActor in self?.stuk(p, mijn) }
    }
  }

  /// Stilte in het formaat van de speler: de pauze na een kopje, alinea of lijstpunt.
  private func stilte(_ sec: Double, _ mijn: Int) {
    guard sec > 0, let speler, let u = uitspraak, u.nummer == mijn else { return }
    let f = speler.outputFormat(forBus: 0)
    guard let b = AVAudioPCMBuffer(pcmFormat: f, frameCapacity: AVAudioFrameCount(sec * f.sampleRate)) else { return }
    b.frameLength = b.frameCapacity
    for buf in UnsafeMutableAudioBufferListPointer(b.mutableAudioBufferList) { if let d = buf.mData { memset(d, 0, Int(buf.mDataByteSize)) } }
    u.open += 1
    speler.scheduleBuffer(b, completionCallbackType: .dataPlayedBack) { [weak self] _ in
      Task { @MainActor in
        guard let self, let u = self.uitspraak, u.nummer == mijn else { return }
        u.open -= 1
        if u.alles && u.open == 0 { self.klaarMetSpreken(mijn) }
      }
    }
  }

  private func stuk(_ p: AVAudioPCMBuffer, _ mijn: Int) {
    guard let u = uitspraak, u.nummer == mijn, let speler else { return }
    if p.frameLength == 0 {
      // Dit stuk is af. Nog een stuk: eerst de stilte, dan het volgende. Anders is alles gezegd.
      if !u.rest.isEmpty {
        stilte(u.pauze, mijn)
        schrijf(u.rest.removeFirst(), mijn)
        return
      }
      u.alles = true
      if u.open == 0 { klaarMetSpreken(mijn) }
      return
    }
    let doel = speler.outputFormat(forBus: 0)
    // Supertonic (44,1 kHz) en bij een fout halverwege Apple (22,05 kHz) in één antwoord: de omzetter volgt het formaat.
    guard let b = Stembron.zetOm(p, naar: doel, omzetter: &u.omzetter) else { return }
    if u.eerste {
      u.eerste = false
      laatsteVertraging = Date().timeIntervalSince(u.begin) * 1000
      #if DEBUG
      Self.log(String(format: "stem: eerste geluid na %.0f ms", laatsteVertraging ?? 0))
      #endif
    }
    u.open += 1
    speler.scheduleBuffer(b, completionCallbackType: .dataPlayedBack) { [weak self] _ in
      Task { @MainActor in
        guard let self, let u = self.uitspraak, u.nummer == mijn else { return }
        u.open -= 1
        if u.alles && u.open == 0 { self.klaarMetSpreken(mijn) }
      }
    }
  }

  private func klaarMetSpreken(_ mijn: Int) {
    guard mijn == spreekNummer else { return }
    uitspraak = nil
    doe(.klaarMetSpreken(nu: nu()))
  }

  private func zwijg() {
    spreekNummer += 1
    uitspraak = nil
    bronTaak?.cancel(); bronTaak = nil
    if Voorlezer.gedeeld.bezig { Voorlezer.gedeeld.stop() }
    if stem.isSpeaking { stem.stopSpeaking(at: .immediate) }
    if losseStem.isSpeaking { losseStem.stopSpeaking(at: .immediate) }
    if let speler, motor?.isRunning == true { speler.stop(); speler.play() }
  }

  /// De zin na het stoppen (lange stilte, scherm uit), zonder motor. Daarna de sessie los, zodat muziek van een andere app
  /// verder kan en de app met het scherm uit niets meer aan heeft.
  private func zegLos(_ t: String) {
    zegtLos = true
    try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
    try? AVAudioSession.sharedInstance().setActive(true)
    let zin = Stem.zin(t, taal: Spraak.taal.identifier)
    losseKlaar.laatste = zin
    losseKlaar.klaar = { [weak self] in
      Task { @MainActor in
        guard let self else { return }
        self.zegtLos = false
        if self.beurt.stand == .uit, !Spraak.gedeeld.luistert, !Spraak.gedeeld.start {
          try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
      }
    }
    if Spreekstem.actief(taal: Spraak.taal.identifier) {
      let klaar = losseKlaar.klaar
      Voorlezer.gedeeld.speel(Voorlezen.stukken(t, taal: Spraak.taal.identifier), taal: Spraak.taal.identifier) { klaar?() }
      return
    }
    losseStem.delegate = losseKlaar
    losseStem.speak(zin)
  }

  // MARK: Live Activity (toegangsscherm en Dynamic Island)

  private var activiteit: Activity<GesprekAttributen>?

  private static func activiteitStand(_ s: Spreekbeurt.Stand) -> GesprekAttributen.Stand {
    switch s {
    case .uit, .start, .luistert: .luistert
    case .denkt: .denkt
    case .spreekt: .spreekt
    case .wachtOpKaart: .wachtOpKaart
    }
  }

  /// Bij het begin van het gesprek, in de voorgrond (iOS start een Live Activity meestal alleen dan). Staan Live Activities
  /// uit in Instellingen, dan zonder: het gesprek werkt hetzelfde.
  private func startActiviteit() {
    guard activiteit == nil, ActivityAuthorizationInfo().areActivitiesEnabled else { return }
    let inhoud = ActivityContent(state: GesprekAttributen.ContentState(stand: .luistert), staleDate: nil)
    activiteit = try? Activity.request(attributes: GesprekAttributen(), content: inhoud, pushType: nil)
    #if DEBUG
    Self.log("live activity \(activiteit == nil ? "niet gestart" : "gestart")")
    #endif
  }

  private func werkActiviteitBij() {
    guard let a = activiteit, beurt.stand != .uit else { return }
    let s = Self.activiteitStand(beurt.stand)
    guard a.content.state.stand != s else { return }
    let id = a.id
    Task.detached {
      // Opnieuw opzoeken in plaats van `a` meegeven (Swift 6: Activity is niet Sendable).
      guard let a = Activity<GesprekAttributen>.activities.first(where: { $0.id == id }) else { return }
      await a.update(ActivityContent(state: GesprekAttributen.ContentState(stand: s), staleDate: nil))
    }
  }

  /// Bij stoppen meteen weg, ook een achtergebleven Live Activity van een eerdere keer (app weggeveegd).
  private func eindigActiviteit() {
    activiteit = nil
    Task { await GesprekStopper.eindigAlles() }
  }

  // MARK: proef (alleen Debug)

  #if DEBUG
  /// `-gesprekProef "vraag 1|vraag 2|ja|!wacht even, hoe laat is het"`: in de simulator kan de microfoon niet echt (geen
  /// DictationTranscriber, zie Spraak.swift). Deze proef zegt de zinnen alsof ze gesproken werden, woord voor woord, en laat
  /// de rest echt lopen: de beurtlogica, Chat.stuur, het model, de kaarten en de stem. Een zin met ! ervoor zegt hij terwijl
  /// Melo spreekt (onderbreken). Daarna 30 s stil: het gesprek stopt vanzelf. Foto's in Documents/proef/gesprek-*.png,
  /// verslag in Caches/proef-uitvoer.txt.
  static var proef: [String]? {
    Proef.waarde("-gesprekProef").map { $0.split(separator: "|").map { String($0).trimmingCharacters(in: .whitespaces) } }
  }
  static func log(_ r: String) {
    guard proef != nil else { return }
    let regel = String(format: "[Gesprek %.1f] ", Date().timeIntervalSince(gedeeld.begonnen)) + r
    print(regel); Proef.schrijf(regel)
  }
  private var proefBezig = false
  private func proefPraat() {
    guard let zinnen = Self.proef, !proefBezig else { return }
    proefBezig = true
    Task { @MainActor in
      @MainActor func wacht(_ s: Double) async { try? await Task.sleep(for: .milliseconds(Int(s * 1000))) }
      @MainActor func tot(_ max: Double, _ ok: @MainActor () -> Bool) async -> Bool {
        let b = Date(); while Date().timeIntervalSince(b) < max { if ok() { return true }; await wacht(0.1) }; return ok()
      }
      var foto = 0
      @MainActor func neem(_ naam: String) { foto += 1; Proef.foto(String(format: "gesprek-%02d-%@", foto, naam)) }
      /// Na een beurt: denken (als het zo lang duurt dat je het ziet), dan spreken, tot Melo weer luistert of op de kaart wacht.
      @MainActor func naBeurt() async {
        _ = await tot(10) { self.stand != .luistert && self.stand != .wachtOpKaart }
        if self.stand == .denkt { await wacht(0.3); if self.stand == .denkt { neem("denkt") } }
        _ = await tot(120) { self.stand != .denkt }
        if self.stand == .spreekt { await wacht(0.6); neem(self.wachtOpKaart ? "spreekt-kaart" : "spreekt") }
      }
      for (n, z) in zinnen.enumerated() {
        let onderbreek = z.hasPrefix("!")
        let tekst = onderbreek ? String(z.dropFirst()) : z
        if onderbreek {
          guard await tot(120, { self.stand == .spreekt }) else { Self.log("proef: Melo sprak niet"); break }
          await wacht(1.2)
          neem("spreekt")
        } else {
          guard await tot(180, { self.stand == .luistert || self.stand == .wachtOpKaart }) else { Self.log("proef: Melo luisterde niet"); break }
          await wacht(1.0)
          neem(self.stand == .wachtOpKaart ? "wacht-op-kaart" : "luistert")
        }
        Self.log("proef: zegt \"\(tekst)\"\(onderbreek ? " (onderbreekt)" : "")")
        let woorden = tekst.split(separator: " ")
        for i in woorden.indices {
          doe(.gehoord(woorden[...i].joined(separator: " "), nu: nu()))
          if i == woorden.count / 2 { neem("hoort") }
          await wacht(0.3)
        }
        if n == zinnen.count - 1 { break }
        await naBeurt()
      }
      await naBeurt()
      _ = await tot(120) { self.stand == .luistert || self.stand == .wachtOpKaart }
      await wacht(1); neem("laatste-beurt")
      Self.log("proef: nu 30 s stil")
      _ = await tot(45) { self.stand == .uit }
      await wacht(1.5)
      neem("gestopt")
      Self.log("proef: klaar, stand \(self.stand), melding: \(self.melding ?? "-")")
      proefBezig = false
    }
  }
  #endif
}

/// Zegt wanneer de gewone stem klaar is (zonder motor).
private final class LosseStemKlaar: NSObject, AVSpeechSynthesizerDelegate, @unchecked Sendable {
  var klaar: (() -> Void)?
  /// Een antwoord zijn meerdere uitingen (Voorlezen.swift): klaar pas na de laatste.
  var laatste: AVSpeechUtterance?
  func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) { if laatste == nil || u === laatste { klaar?() } }
  func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel u: AVSpeechUtterance) {}
}

/// Het luisterscherm over de chat: zodra je de golf tikt, en daarna zodra je weer iets zegt. Tussendoor (Melo denkt, praat, of een
/// kaart wacht) zie je gewoon het gesprek met de balk, zodat je het antwoord kunt lezen.
struct LuisterLaag: View {
  let typ: () -> Void
  @ObservedObject private var g = Spraakgesprek.gedeeld
  @State private var geweest = false
  private var luistert: Bool { g.stand == .start || g.stand == .luistert }
  var body: some View {
    let toon = luistert && (!geweest || !g.gehoord.isEmpty) && Goedkeuring.gedeeld.verzoek == nil
    ZStack {
      if toon {
        LuisterScherm(kop: g.stand == .start ? (g.laadt ? L("Spraakmodel ophalen…", "Getting the speech model…", "Sprachmodell wird geladen…") : L("Microfoon gaat aan", "Turning on the microphone", "Mikrofon startet"))
                                             : L("Ik luister", "I’m listening", "Ich höre zu"),
                      tekst: g.gehoord, los: g.losDeel, typ: typ, stop: { g.stop() })
          .transition(.opacity)
      }
    }
    .animation(Beweging.groei, value: toon)
    .onChange(of: g.stand) { _, s in
      if s == .uit { geweest = false } else if s != .start && s != .luistert { geweest = true }
    }
  }
}

/// De balk tijdens het gesprek, op de plek van de invoer: wat Melo doet, wat er verstaan is, en een duidelijke stopknop.
struct GesprekBalk: View {
  @ObservedObject private var g = Spraakgesprek.gedeeld
  @Environment(\.accessibilityReduceMotion) private var minderBeweging

  private var titel: String {
    switch g.stand {
    case .uit, .start: g.laadt ? L("Spraakmodel ophalen…", "Getting the speech model…", "Sprachmodell wird geladen…") : L("Microfoon gaat aan", "Turning on the microphone", "Mikrofon startet")
    case .luistert: L("Luistert", "Listening", "Hört zu")
    case .denkt: L("Denkt na", "Thinking", "Denkt nach")
    case .spreekt: L("Spreekt", "Speaking", "Spricht")
    case .wachtOpKaart: L("Zeg ja of nee", "Say yes or no", "Sag ja oder nein")
    }
  }
  private var regel: String {
    if !g.gehoord.isEmpty { return g.gehoord }
    switch g.stand {
    case .luistert: return L("Praat maar.", "Go ahead.", "Sprich einfach.")
    case .spreekt: return L("Praat of tik om te onderbreken", "Talk or tap to interrupt", "Sprich oder tippe zum Unterbrechen")
    case .wachtOpKaart: return L("Of tik op de kaart", "Or tap the card", "Oder tippe auf die Karte")
    default: return ""
    }
  }
  private var icoon: String {
    switch g.stand {
    case .uit, .start: "mic"
    case .luistert: "waveform"
    case .denkt: "ellipsis"
    case .spreekt: "speaker.wave.2.fill"
    case .wachtOpKaart: "hand.tap"
    }
  }

  var body: some View {
    HStack(spacing: 12) {
      Image(systemName: icoon)
        .font(.system(size: meeschalend(17), weight: .semibold))
        .symbolEffect(.variableColor.iterative, isActive: !minderBeweging && (g.stand == .luistert || g.stand == .spreekt))
        .symbolEffect(.pulse, isActive: !minderBeweging && g.stand == .denkt)
        .foregroundStyle(g.stand == .luistert ? Color.white : Color.primary)
        .frame(width: 40, height: 40)
        .background(Circle().fill(g.stand == .luistert ? AnyShapeStyle(MeloGezicht.blauw) : AnyShapeStyle(Color.primary.opacity(0.08))))
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 2) {
        Text(titel).font(.system(size: meeschalend(16), weight: .semibold))
        if !regel.isEmpty {
          Text(regel).font(.system(size: meeschalend(14))).foregroundStyle(.secondary).lineLimit(2)
            .accessibilityIdentifier("gesprekGehoord")
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .contentShape(Rectangle())
      .onTapGesture { g.onderbreek() }
      .accessibilityElement(children: .combine)
      .accessibilityIdentifier("gesprekStand")
      Button { g.stop() } label: {
        Image(systemName: "xmark").font(.system(size: meeschalend(15), weight: .bold))
          .foregroundStyle(Color(.systemBackground))
          .frame(width: 40, height: 40)
          .background(Circle().fill(Color.primary))
      }
      .buttonStyle(.plain)
      .accessibilityLabel(L("Stop het gesprek", "End the conversation", "Gespräch beenden"))
      .accessibilityIdentifier("stopGesprek")
    }
    .padding(.horizontal, 10).padding(.vertical, 8)
    .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Color(.secondarySystemBackground)))
    .padding(.horizontal, 12).padding(.top, 6).padding(.bottom, 8)
    .animation(Beweging.groei, value: g.stand)
  }
}

extension Spraakgesprek {
  /// Het beurtnummer van nu (de chat kijkt of een antwoord nog bij deze beurt hoort).
  var beurtNu: Int { beurtVoorChat }
}

extension View {
  /// Na het gesprek de zin waarom het stopte, boven de invoer (de balk zelf zet InvoerVeld neer).
  func ofGesprek(_ g: Spraakgesprek) -> some View {
    Group {
        VStack(spacing: 0) {
          if g.stand == .uit, let m = g.melding {
            HStack(alignment: .top, spacing: 8) {
              Text(m).font(.system(size: meeschalend(14))).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
              Spacer(minLength: 0)
              Button { g.melding = nil } label: { Image(systemName: "xmark").font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(.tertiary) }
                .buttonStyle(.plain).accessibilityLabel(L("Sluit", "Close", "Schließen"))
            }
            .padding(.horizontal, 24).padding(.top, 6)
            .accessibilityIdentifier("gesprekMelding")
          }
          self
        }
    }
  }
}
