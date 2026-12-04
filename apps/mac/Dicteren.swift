// Dicteer overal (9 nov 2026: "Fn-sneltoets in Melo voor Mac ... belangrijk dat we dit ook doen"). Zoals Granola
// Voice Typing en Wispr Flow, maar alles op deze Mac: houd Fn vast, praat, laat los, en nette tekst staat in de app waarin je
// typt. Alleen in de kamelo.eu-versie (MELO_DIRECT): een toets in een andere app indrukken mag niet vanuit de App Store-zandbak.
// - Toets: DicteerToets.swift (Fn, rechter ⌥ of rechter ⌘; standaard Fn). We luisteren met een CGEventTap die alleen
//   meekijkt (listenOnly) naar modifiers en toetsen; we houden niets tegen en bewaren geen toetsen.
// - Rechten: Invoermonitoring (meekijken met de toets), Toegankelijkheid (⌘V sturen naar de app vooraan) en de microfoon.
//   Bij de eerste start (standaard Fn) zet een klein venster ze erbij (DicteerWelkom); kies je in Instellingen › Algemeen
//   een toets, dan vraagt macOS ze meteen. Zonder Toegankelijkheid zet Melo de tekst klaar op het klembord en zegt "plak met ⌘V".
// - Oor: Voz (VozOor.swift, Parakeet op de Neural Engine) als het model er staat, anders Apple (Opname.schrijfUit,
//   DictationTranscriber). Het geluid blijft in het geheugen; voor Apple even een tijdelijk bestand, dat meteen weg gaat.
// - Netjes: Opschonen.netjes (zelfde bestand als Gedeeld/Opschonen.swift op de iPhone): "eh" weg, dubbele woorden weg,
//   leestekens; Apple's model als dat binnen 2 s lukt, anders de vaste regels. De betekenis blijft.
// - Doel (DicteerDoel, standaard Melo): de nette tekst gaat als vraag naar Melo (vraagMelo), of wordt geplakt in de app
//   vooraan ("Typ waar je bent").
// - Plakken: het klembord even lenen (gemarkeerd als tijdelijk, zodat klembordbeheerders het overslaan), ⌘V, en daarna
//   je oude klembord terug. Niet in een wachtwoordveld (Secure Input): dan doet Melo niets.
// - Een klein balkje onderaan het scherm laat zien dat Melo luistert; het pakt nooit de focus.
import AppKit
import ApplicationServices
import AVFoundation
import Carbon.HIToolbox
import SwiftUI

@MainActor final class Dicteren: ObservableObject {
  static let gedeeld = Dicteren()

  enum Stand: Equatable { case rust, luistert, schrijft, klaar(String), fout(String) }

  @Published private(set) var stand: Stand = .rust
  /// Hoe hard je praat, 0…1, voor het balkje.
  @Published private(set) var niveau: Float = 0
  @Published private(set) var toets: DicteerToets = .uit
  /// De drie rechten, voor Instellingen. Vernieuwd door `kijkRechten()`.
  @Published private(set) var magMeekijken = false
  @Published private(set) var magPlakken = false
  @Published private(set) var magMicrofoon = false

  /// Langer dan dit: vanzelf stoppen en uitschrijven.
  static let maxDuur: TimeInterval = 120

  private var houder = DicteerHouder(toets: .uit)
  private var tap: CFMachPort?
  private var lus: CFRunLoopSource?
  private var opnemer: Opnemer?
  private var wekker: Task<Void, Never>?
  private var opnieuw: Timer?
  private var verberg: Task<Void, Never>?
  /// De app waarin je typte toen je begon: alleen daarin plakken.
  private var doelApp: pid_t?

  // MARK: aan en uit

  /// Bij het opstarten (App.swift): de gekozen toets weer aan, zonder iets te vragen. Nog niets gekozen (net gedownload):
  /// Fn staat meteen aan en na 1 s komt één keer het venster "Dicteer overal" (DicteerWelkom) met de rechten. macOS laat
  /// rechten niet vanzelf toe; de knoppen daar vragen ze één voor één, zodat er geen drie vensters van macOS tegelijk komen.
  func start() {
    guard let opgeslagen = UserDefaults.standard.string(forKey: DicteerToets.instelling) else {
      // Geen venster meer bij de eerste start (10 nov: "je moet teveel doen voordat de app begint"): de app begint
      // meteen, en onder de invoer staat één regel met de volgende stap (DicteerTip).
      zet(.fn, vraag: false)
      return
    }
    zet(DicteerToets(rawValue: opgeslagen) ?? DicteerToets.standaard, vraag: false)
  }

  /// Een toets gekozen in Instellingen. Met `vraag` toont macOS de vensters voor de rechten die nog ontbreken.
  func zet(_ nieuw: DicteerToets, vraag: Bool) {
    UserDefaults.standard.set(nieuw.rawValue, forKey: DicteerToets.instelling)
    breekAf()
    toets = nieuw
    houder = DicteerHouder(toets: nieuw)
    guard nieuw != .uit else { haalTapWeg(); VozOor.gedeeld.laatLos(); return }
    if vraag { vraagRechten() }
    kijkRechten()
    // 2 dec ("niet de heeltijd voor alles permissie vragen"): zonder Invoermonitoring geen tap bij het opstarten, want
    // CGEvent.tapCreate laat macOS dan om dat recht vragen. De tap komt pas als je het recht gaf of zelf een toets kiest (vraag).
    guard vraag || CGPreflightListenEventAccess() else { return }
    installeer()
    VozOor.gedeeld.bereid()   // het betere oor alvast ophalen (alleen zonder datalimiet)
  }

  // MARK: rechten

  func kijkRechten() {
    // Alleen bij een verandering: dit draait elke 1,5 s en anders tekent alles wat naar Dicteren kijkt opnieuw.
    let m = CGPreflightListenEventAccess(), p = CGPreflightPostEventAccess(), mic = AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
    if m != magMeekijken { magMeekijken = m }
    if p != magPlakken { magPlakken = p }
    if mic != magMicrofoon { magMicrofoon = mic }
  }

  /// Vraagt wat ontbreekt. macOS toont per recht één keer een venster; daarna moet het in Systeeminstellingen.
  func vraagRechten() {
    if !CGPreflightListenEventAccess() { _ = CGRequestListenEventAccess() }
    if !CGPreflightPostEventAccess() { _ = CGRequestPostEventAccess() }
    if AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined {
      Task { _ = await Spraak.microfoon(); kijkRechten() }
    }
  }

  /// De volgende stap om te kunnen dicteren, één tegelijk (10 nov: "die invoermonitoring moet als laatst want daarbij
  /// moet je de app sluiten"). Eerst de microfoon (alleen een venster van macOS, Melo blijft open), Toegankelijkheid alleen
  /// voor "Typ waar je bent", Invoermonitoring als laatste (macOS vraagt daarna om Melo opnieuw te openen), en tot slot de
  /// tip over Fn en emoji. nil = klaar of dicteren staat uit.
  enum Stap { case microfoon, plakken, meekijken, fn }
  static let fnTipWeg = "dicteerFnTipWeg"
  var volgendeStap: Stap? {
    guard toets != .uit else { return nil }
    if !magMicrofoon { return .microfoon }
    if DicteerDoel.lees(UserDefaults.standard.string(forKey: DicteerDoel.instelling)) == .typ, !magPlakken { return .plakken }
    if !magMeekijken { return .meekijken }
    if toets == .fn, Self.fnDoetIets, !UserDefaults.standard.bool(forKey: Self.fnTipWeg) { return .fn }
    return nil
  }
  func doe(_ s: Stap) {
    switch s {
    case .microfoon:
      // Nog nooit gevraagd: alleen het venster van macOS. Eerder geweigerd: de pagina in Systeeminstellingen.
      if AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined { Task { _ = await Spraak.microfoon(); kijkRechten() } }
      else { openInstellingen(.microfoon) }
    case .plakken: openInstellingen(.plakken)
    case .meekijken: openInstellingen(.meekijken)
    case .fn: UserDefaults.standard.set(true, forKey: Self.fnTipWeg); openToetsenbord(); objectWillChange.send()
    }
  }

  enum Recht { case meekijken, plakken, microfoon
    var pagina: String {
      switch self {
      case .meekijken: "Privacy_ListenEvent"
      case .plakken: "Privacy_Accessibility"
      case .microfoon: "Privacy_Microphone"
      }
    }
  }
  func openInstellingen(_ r: Recht) {
    // Eerst het venster van macOS zelf (zet Melo ook in de lijst); dan de juiste pagina van Systeeminstellingen.
    switch r {
    case .meekijken: _ = CGRequestListenEventAccess()
    case .plakken: _ = CGRequestPostEventAccess()
    case .microfoon: Task { _ = await Spraak.microfoon(); kijkRechten() }
    }
    if let u = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(r.pagina)") { NSWorkspace.shared.open(u) }
  }

  /// Doet macOS zelf iets bij een tik op Fn (Toetsenbord › "Druk op 🌐 om")? 0 = niets. Geen waarde: de standaard van macOS,
  /// en die doet wel iets (emoji of invoerbron).
  static var fnDoetIets: Bool {
    guard let w = UserDefaults(suiteName: "com.apple.HIToolbox")?.object(forKey: "AppleFnUsageType") as? Int else { return true }
    return w != 0
  }
  func openToetsenbord() {
    if let u = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension") { NSWorkspace.shared.open(u) }
  }

  // MARK: meekijken met de toets

  /// De tap aanzetten. Lukt dat niet (nog geen Invoermonitoring), dan elke 1,5 s opnieuw proberen tot het wel lukt: zo werkt
  /// het meteen nadat je het in Systeeminstellingen aanzet, zonder Melo te herstarten.
  private func installeer() {
    guard tap == nil, toets != .uit else { return }
    // Ook de muis: rechter ⌘ vasthouden voor ⌘-klik of ⌘-scrollen is een combinatie, geen dictaat (review 9 nov).
    let soorten: CGEventMask = [CGEventType.flagsChanged, .keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel]
      .reduce(0) { $0 | (1 << $1.rawValue) }
    let t = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .listenOnly,
                              eventsOfInterest: soorten, callback: { _, soort, gebeurtenis, _ in
      // Op de hoofddraad: de bron hangt aan de hoofdlus (CFRunLoopGetMain hieronder).
      MainActor.assumeIsolated { Dicteren.gedeeld.ontvang(soort, gebeurtenis) }
      return Unmanaged.passUnretained(gebeurtenis)
    }, userInfo: nil)
    guard let t else {
      if opnieuw == nil {
        opnieuw = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { _ in
          MainActor.assumeIsolated { Dicteren.gedeeld.kijkRechten(); Dicteren.gedeeld.installeer() }
        }
      }
      return
    }
    opnieuw?.invalidate(); opnieuw = nil
    let bron = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, t, 0)
    CFRunLoopAddSource(CFRunLoopGetMain(), bron, .commonModes)
    CGEvent.tapEnable(tap: t, enable: true)
    tap = t; lus = bron
    kijkRechten()
  }

  private func haalTapWeg() {
    opnieuw?.invalidate(); opnieuw = nil
    if let tap { CGEvent.tapEnable(tap: tap, enable: false); CFMachPortInvalidate(tap) }
    if let lus { CFRunLoopRemoveSource(CFRunLoopGetMain(), lus, .commonModes) }
    tap = nil; lus = nil
  }

  private func ontvang(_ soort: CGEventType, _ g: CGEvent) {
    // macOS zet een trage of door invoer onderbroken tap uit: weer aan.
    if soort == .tapDisabledByTimeout || soort == .tapDisabledByUserInput {
      if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
      // Intussen losgelaten zonder dat de tap het zag: niet blijven opnemen tot de wekker (review 9 nov).
      if houder.vast, !toets.ingedrukt(CGEventSource.flagsState(.combinedSessionState).rawValue) { houder.laatLos(); stop() }
      return
    }
    let tijd = ProcessInfo.processInfo.systemUptime
    let stap: DicteerHouder.Stap?
    switch soort {
    case .flagsChanged:
      stap = houder.modifier(keycode: g.getIntegerValueField(.keyboardEventKeycode), vlaggen: g.flags.rawValue, tijd: tijd)
    case .keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel:
      stap = houder.toetsNeer()
    default:
      stap = nil
    }
    switch stap {
    case .begin: begin()
    case .stop: stop()
    case .afbreken: breekAf()
    case nil: break
    }
  }

  // MARK: opnemen

  private func begin() {
    guard DicteerRegels.magBeginnen(opneemt: opnemer != nil) else { return }
    switch AVCaptureDevice.authorizationStatus(for: .audio) {
    case .authorized: break
    case .notDetermined:
      // Het venster van macOS komt nu; deze keer niet opnemen (je houdt de toets nog vast).
      houder.laatLos()
      Task { _ = await Spraak.microfoon(); kijkRechten() }
      return
    default:
      houder.laatLos()
      toon(.fout(L("Melo mag de microfoon nog niet gebruiken. Zet het aan in Instellingen › Algemeen.", "Melo can't use the microphone yet. Turn it on in Settings › General.")))
      return
    }
    // Niet in een wachtwoordveld. Alleen als Melo gaat plakken: een vraag aan Melo komt niet in dat veld, en een andere app
    // die Secure Input aan laat staan (Terminal, een wachtwoordbeheerder) zou dicteren anders stil uitzetten (review 9 nov).
    if DicteerDoel.lees(UserDefaults.standard.string(forKey: DicteerDoel.instelling)) == .typ, IsSecureEventInputEnabled() { houder.laatLos(); return }
    // Een vraag aan Melo: het model alvast laden terwijl je praat (11 nov: "hij blijft hier gwn vasthangen"). Koud
    // duurde de eerste tekst tot 9 s op een drukke Mac; zo is dat al gebeurd als je loslaat.
    if DicteerDoel.lees(UserDefaults.standard.string(forKey: DicteerDoel.instelling)) == .melo { VraagVenster.shared.voorverwarm() }
    doelApp = NSWorkspace.shared.frontmostApplication?.processIdentifier
    let o = Opnemer()
    o.niveau = { n in Task { @MainActor in Dicteren.gedeeld.niveau = n } }
    o.gewisseld = { Task { @MainActor in Dicteren.gedeeld.microfoonGewisseld() } }
    guard o.start() else {
      houder.laatLos()
      toon(.fout(L("De microfoon start niet.", "The microphone won't start.")))
      return
    }
    opnemer = o
    niveau = 0
    // Het balkje pas na de tik-grens: Fn + pijl of een korte tik laat het niet even flitsen (review 9 nov). Opnemen begint
    // wel meteen, anders mist het eerste woord.
    Task { [weak self] in
      try? await Task.sleep(for: .seconds(DicteerHouder.minimaal))
      if let self, self.opnemer === o { self.toon(.luistert) }
    }
    wekker?.cancel()
    wekker = Task { [weak self] in
      try? await Task.sleep(for: .seconds(Self.maxDuur))
      guard !Task.isCancelled else { return }
      self?.houder.laatLos(); self?.stop()
    }
  }

  /// De microfoon wisselde tijdens opnemen: stoppen met wat er al is (ook als je de toets nog vasthoudt).
  func microfoonGewisseld() {
    guard opnemer != nil else { return }
    houder.laatLos(); stop()
  }

  /// Stil afbreken: niets uitschrijven, niets plakken.
  func breekAf() {
    wekker?.cancel(); wekker = nil
    houder.laatLos()
    guard let o = opnemer else { return }
    _ = o.stop()
    opnemer = nil
    if stand == .luistert { verbergNu() }
  }

  private func stop() {
    wekker?.cancel(); wekker = nil
    guard let o = opnemer else { return }
    let geluid = o.stop()
    opnemer = nil
    // Te kort of stil: niets doen.
    guard geluid.count > Int(Opnemer.rate * 0.4), Opnemer.luid(geluid) else { verbergNu(); return }
    toon(.schrijft)
    verwerk(geluid, doel: doelApp)
  }

  /// Na loslaten: uitschrijven, de naam goed, netjes, en naar Melo of in de app vooraan.
  private func verwerk(_ geluid: [Float], doel: pid_t?) {
    Task {
      // Nooit eindeloos "Netjes maken…" (9 nov: het balkje bleef staan): na 45 s opgeven. Een taak die blijft hangen wordt
      // niet afgewacht (Self.hoogstens), anders hangt het balkje alsnog.
      guard let gehoord = await Self.hoogstens(.seconds(45), { await Self.schrijfUit(geluid) }) else {
        toon(.fout(L("Dat duurde te lang. Probeer het nog eens.", "That took too long. Please try again."))); return
      }
      let ruw = MeloNaam.goed(gehoord)
#if DEBUG
      FileHandle.standardError.write(Data("[dicteer] gehoord: \(gehoord)\n".utf8))
#endif
      guard !ruw.isEmpty else { toon(.fout(L("Ik verstond niets.", "I didn't catch anything."))); return }
      let taal = MeloTaal.nu.rawValue
      let tekst = await Self.hoogstens(.seconds(10), { await Opschonen.netjes(ruw, taal: taal) }) ?? Opschonen.regels(ruw)
      if DicteerDoel.lees(UserDefaults.standard.string(forKey: DicteerDoel.instelling)) == .melo { vraagMelo(tekst) } else { plak(tekst, in: doel) }
    }
  }

  // MARK: vraag aan Melo

  /// De nette tekst als vraag aan Melo, in het kleine vraagvenster (VraagVenster.swift) boven de app waar je bent: Melo komt
  /// niet naar voren (9 nov: "niet naar de app verwezen worden maar dan moet er gwn een kleine popup komen"). Melo
  /// antwoordt zoals bij typen, met dezelfde tools: "om 22:00 naar mijn vriendin" wordt de plankaart (Plannen.swift); in je
  /// agenda pas na "Zet erin". Staat het venster nog open, dan is wat je zegt een vervolg ("nee, om half elf"). Woorden over
  /// niet meer willen leven gaan door hetzelfde vangnet (Chat.send).
#if DEBUG
  /// Voor de proef (-dicteerProef): het balkje zoals na loslaten, "Netjes maken…".
  func proefStand() { toon(.schrijft) }
  /// Voor de proef (-plakProef "<tekst>"): plakken in de app vooraan, zoals bij "Typ waar je bent".
  func proefPlak(_ tekst: String) {
    let a = NSWorkspace.shared.frontmostApplication
    FileHandle.standardError.write(Data("[plak] app=\(a?.bundleIdentifier ?? "?") toegang=\(CGPreflightPostEventAccess())\n".utf8))
    plak(tekst, in: a?.processIdentifier)
  }
  /// Voor de proef (-dicteerProef @<geluid>): een opname door dezelfde keten als na loslaten van de toets.
  func proefGeluid(_ geluid: [Float]) { toon(.schrijft); verwerk(geluid, doel: nil) }
  /// Een geluidsbestand als 16 kHz mono, zoals de opnemer het levert.
  static func laad(_ pad: String) -> [Float]? {
    guard let f = try? AVAudioFile(forReading: URL(fileURLWithPath: pad)),
          let doel = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: Opnemer.rate, channels: 1, interleaved: false),
          let omzetter = AVAudioConverter(from: f.processingFormat, to: doel),
          let bron = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: AVAudioFrameCount(f.length)),
          (try? f.read(into: bron)) != nil,
          let uit = AVAudioPCMBuffer(pcmFormat: doel, frameCapacity: AVAudioFrameCount(Double(f.length) * Opnemer.rate / f.processingFormat.sampleRate) + 1024)
    else { return nil }
    var gegeven = false
    omzetter.convert(to: uit, error: nil) { _, stand in
      if gegeven { stand.pointee = .endOfStream; return nil }
      gegeven = true; stand.pointee = .haveData; return bron
    }
    guard let k = uit.floatChannelData else { return nil }
    return Array(UnsafeBufferPointer(start: k[0], count: Int(uit.frameLength)))
  }
#endif
  func vraagMelo(_ tekst: String) {
    // Eerst het vak op de plek van het balkje (het groeit eruit), dan pas het balkje weg: geen gat ertussen.
    VraagVenster.shared.toon(vraag: tekst, vervolg: true, uitBalk: !VraagVenster.shared.open)
    verbergNu()
  }

  /// Het werk, of nil na `tijd`. Anders dan een TaskGroup wacht dit niet op een kind dat niet stopt.
  private static func hoogstens(_ tijd: Duration, _ werk: @escaping @Sendable () async -> String) async -> String? {
    final class Een: @unchecked Sendable { let slot = NSLock(); var c: CheckedContinuation<String?, Never>?
      func geef(_ s: String?) { slot.lock(); let k = c; c = nil; slot.unlock(); k?.resume(returning: s) } }
    let een = Een()
    return await withCheckedContinuation { c in
      een.c = c
      let klus = Task { een.geef(await werk()) }
      Task { try? await Task.sleep(for: tijd); klus.cancel(); een.geef(nil) }
    }
  }

  /// Voz als het kan, anders Apple via een tijdelijk bestand. Leeg als het niet lukte.
  private static func schrijfUit(_ geluid: [Float]) async -> String {
    if let t = await VozOor.gedeeld.schrijfUit(geluid, sampleRate: Opnemer.rate), !t.isEmpty { return t }
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("melo-dicteer-\(UUID().uuidString).caf")
    defer { try? FileManager.default.removeItem(at: url) }
    guard Opnemer.schrijf(geluid, naar: url) else { return "" }
    return (try? await Opname.schrijfUit(url, taal: Spraak.taal).tekst) ?? ""
  }

  // MARK: plakken

  private func plak(_ tekst: String, in doel: pid_t?) {
    if IsSecureEventInputEnabled() { verbergNu(); return }
    let bord = NSPasteboard.general
    // Zit je nog in dezelfde app en mag Melo ⌘V sturen: plakken en het oude klembord terugzetten.
    let zelfdeApp = doel == nil || NSWorkspace.shared.frontmostApplication?.processIdentifier == doel
    guard CGPreflightPostEventAccess(), zelfdeApp else {
      bord.clearContents(); bord.setString(tekst, forType: .string)
      toon(.klaar(L("Klaar: plak met ⌘V", "Ready: paste with ⌘V")))
      return
    }
    let oud = Self.kopie(bord)
    bord.clearContents()
    let item = NSPasteboardItem()
    item.setString(tekst, forType: .string)
    // nspasteboard.org: klembordbeheerders (Raycast, Paste, Maccy) bewaren dit niet.
    item.setData(Data(), forType: NSPasteboard.PasteboardType("org.nspasteboard.TransientType"))
    item.setData(Data(), forType: NSPasteboard.PasteboardType("org.nspasteboard.AutoGeneratedType"))
    bord.writeObjects([item])
    let mijn = bord.changeCount
    Self.stuurPlak()
    toon(.klaar(L("Geplakt", "Pasted")))
    // Na het plakken je eigen klembord terug, als niemand er intussen iets anders op zette.
    Task {
      // 1 s: Electron-apps (Slack, Discord, VS Code) lezen het klembord soms pas na een halve seconde; daarna terug.
      try? await Task.sleep(for: .milliseconds(1000))
      guard bord.changeCount == mijn else { return }
      bord.clearContents()
      if !oud.isEmpty { bord.writeObjects(oud) }
    }
  }

  /// Alles wat er op het klembord staat, als nieuwe items (de oude horen bij het bord en kunnen niet opnieuw).
  private static func kopie(_ bord: NSPasteboard) -> [NSPasteboardItem] {
    (bord.pasteboardItems ?? []).map { oud in
      let nieuw = NSPasteboardItem()
      for soort in oud.types { if let d = oud.data(forType: soort) { nieuw.setData(d, forType: soort) } }
      return nieuw
    }
  }

  /// ⌘V naar de app vooraan, met een eigen bron: de toets die je net losliet telt niet mee.
  private static func stuurPlak() {
    let bron = CGEventSource(stateID: .privateState)
    let neer = CGEvent(keyboardEventSource: bron, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true)
    let op = CGEvent(keyboardEventSource: bron, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: false)
    neer?.flags = .maskCommand; op?.flags = .maskCommand
    neer?.post(tap: .cghidEventTap); op?.post(tap: .cghidEventTap)
  }

  // MARK: balkje

  private func toon(_ s: Stand) {
    guard DicteerRegels.magBijwerken(opneemt: opnemer != nil, nieuweOpname: s == .luistert) else { return }
    verberg?.cancel()
    stand = s
    // Staat het Vraag Melo-vak open en gaat dit naar Melo, dan toont het vak de opname bovenin (VraagVensterView); geen
    // tweede balkje.
    if !(VraagVenster.shared.open && DicteerDoel.lees(UserDefaults.standard.string(forKey: DicteerDoel.instelling)) == .melo) { DicteerBalk.toon() }
    switch s {
    case .klaar, .fout:
      verberg = Task { [weak self] in
        try? await Task.sleep(for: .seconds(1.4))
        guard !Task.isCancelled else { return }
        self?.verbergNu()
      }
    default: break
    }
  }
  private func verbergNu() {
    guard DicteerRegels.magBijwerken(opneemt: opnemer != nil, nieuweOpname: false) else { return }
    verberg?.cancel(); stand = .rust; niveau = 0; DicteerBalk.verberg()
  }
}

// MARK: - De microfoon

/// Neemt op als 16 kHz mono (wat Voz wil) en houdt het in het geheugen. Het geluid komt binnen op de audiodraad.
final class Opnemer: @unchecked Sendable {
  static let rate: Double = 16_000
  private let motor = AVAudioEngine()
  private let slot = NSLock()
  private var geluid: [Float] = []
  /// Hoe hard, ongeveer 20 keer per seconde.
  var niveau: (@Sendable (Float) -> Void)?

  func start() -> Bool {
    let micro = motor.inputNode
    // Geen spraakverwerking (anders dan Spraak.swift): die zet op de Mac het geluid van andere apps zachter, en dat wil je
    // niet als je even dicteert tijdens muziek of een gesprek. Parakeet kan goed tegen wat ruis.
    let bron = micro.outputFormat(forBus: 0)
    guard bron.sampleRate > 0, bron.channelCount > 0,
          let doel = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: Self.rate, channels: 1, interleaved: false),
          let omzetter = AVAudioConverter(from: bron, to: doel) else { return false }
    micro.removeTap(onBus: 0)
    micro.installTap(onBus: 0, bufferSize: 1024, format: bron) { [weak self] b, _ in
      guard let self else { return }
      let n = AVAudioFrameCount(Double(b.frameLength) * doel.sampleRate / bron.sampleRate) + 1
      guard let uit = AVAudioPCMBuffer(pcmFormat: doel, frameCapacity: n) else { return }
      var gegeven = false
      omzetter.convert(to: uit, error: nil) { _, stand in
        if gegeven { stand.pointee = .noDataNow; return nil }
        gegeven = true; stand.pointee = .haveData; return b
      }
      guard let k = uit.floatChannelData, uit.frameLength > 0 else { return }
      let stuk = UnsafeBufferPointer(start: k[0], count: Int(uit.frameLength))
      self.slot.lock(); self.geluid.append(contentsOf: stuk); self.slot.unlock()
      var som: Float = 0
      for x in stuk { som += x * x }
      let rms = (som / Float(stuk.count)).squareRoot()
      self.niveau?(min(1, rms * 12))
    }
    motor.prepare()
    do { try motor.start() } catch { micro.removeTap(onBus: 0); return false }
    // Andere microfoon tijdens opnemen (AirPods in of uit): de motor stopt dan vanzelf en de tap levert niets meer. Netjes
    // stoppen met wat er al is, in plaats van stil te blijven hangen (Dicteren.begin zet `gewisseld`).
    wissel = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: motor, queue: .main) { [weak self] _ in
      self?.gewisseld?()
    }
    return true
  }
  /// Wordt aangeroepen als de microfoon wisselt tijdens opnemen.
  var gewisseld: (@Sendable () -> Void)?
  private var wissel: NSObjectProtocol?

  /// Stoppen en het geluid teruggeven.
  func stop() -> [Float] {
    if let w = wissel { NotificationCenter.default.removeObserver(w); wissel = nil }
    motor.stop()
    motor.inputNode.removeTap(onBus: 0)
    slot.lock(); defer { slot.unlock() }
    let g = geluid; geluid = []
    return g
  }

  /// Is er iets gezegd, of alleen stilte?
  static func luid(_ g: [Float]) -> Bool {
    var hoogste: Float = 0
    for x in g { hoogste = max(hoogste, abs(x)) }
    return hoogste > 0.01
  }

  /// Als .caf-bestand, voor Apple's uitschrijver.
  static func schrijf(_ g: [Float], naar url: URL) -> Bool {
    guard let f = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: rate, channels: 1, interleaved: false),
          let b = AVAudioPCMBuffer(pcmFormat: f, frameCapacity: AVAudioFrameCount(g.count)),
          let bestand = try? AVAudioFile(forWriting: url, settings: f.settings, commonFormat: .pcmFormatFloat32, interleaved: false)
    else { return false }
    b.frameLength = AVAudioFrameCount(g.count)
    g.withUnsafeBufferPointer { p in b.floatChannelData?[0].update(from: p.baseAddress!, count: g.count) }
    return (try? bestand.write(from: b)) != nil
  }
}

// MARK: - Het balkje onderaan

/// Een klein zwevend balkje onderaan het scherm waar je muis is. Neemt nooit de focus en laat klikken door.
@MainActor enum DicteerBalk {
  private static var paneel: NSPanel?

  static func toon() {
    let p = paneel ?? maak()
    paneel = p
    // Alleen bij verschijnen op het scherm met de muis; zolang het staat springt het niet mee (twee schermen: het vak groeit
    // later uit op déze plek, VraagVenster.plaatsOnder).
    if !p.isVisible {
      let schermen = NSScreen.screens.map { (heel: $0.frame, zichtbaar: $0.visibleFrame) }
      p.setFrameOrigin(VraagVenster.plekOnder(schermen: schermen, muis: NSEvent.mouseLocation, breedte: p.frame.width, marge: 28))
    }
    p.orderFrontRegardless()
  }

  static func verberg() { paneel?.orderOut(nil) }
#if DEBUG
  static func foto(naar pad: String) {
    guard let v = paneel?.contentView, let r = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { return }
    v.cacheDisplay(in: v.bounds, to: r)
    try? r.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: pad))
  }
#endif
  /// Waar het balkje nu staat (zichtbaar): het Vraag Melo-vak groeit hier uit (VraagVenster.plaatsOnder).
  static var kader: NSRect? { paneel?.isVisible == true ? paneel?.frame : nil }

  private static func maak() -> NSPanel {
    let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 240, height: 44),
                    styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
    p.isFloatingPanel = true
    p.level = .statusBar
    p.backgroundColor = .clear
    p.isOpaque = false
    p.hasShadow = false
    p.ignoresMouseEvents = true
    p.hidesOnDeactivate = false
    p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    let v = NSHostingView(rootView: DicteerBalkView().environmentObject(Dicteren.gedeeld))
    v.frame = p.contentRect(forFrameRect: p.frame)
    p.contentView = v
    return p
  }
}

struct DicteerBalkView: View {
  @EnvironmentObject var d: Dicteren
  var body: some View {
    HStack(spacing: 8) {
      switch d.stand {
      case .luistert:
        Circle().fill(Color.red).frame(width: 7, height: 7)
        HStack(spacing: 3) {
          ForEach(0..<5, id: \.self) { i in
            let golf: [CGFloat] = [0.5, 0.8, 1, 0.8, 0.5]
            Capsule().fill(Color.white)
              .frame(width: 3, height: max(4, 18 * CGFloat(d.niveau) * golf[i]))
          }
        }
        .frame(height: 18)
        .animation(Beweging.snel, value: d.niveau)
        Text(L("Luistert", "Listening")).foregroundStyle(.white.opacity(0.9))
      case .schrijft:
        ProgressView().controlSize(.small).tint(.white)
        Text(L("Netjes maken…", "Tidying up…")).foregroundStyle(.white.opacity(0.9))
      case .klaar(let t):
        Image(systemName: "checkmark").foregroundStyle(.white)
        Text(t).foregroundStyle(.white.opacity(0.9))
      case .fout(let t):
        Image(systemName: "exclamationmark.circle").foregroundStyle(.white)
        Text(t).foregroundStyle(.white.opacity(0.9)).lineLimit(2)
      case .rust:
        EmptyView()
      }
    }
    .font(.system(size: 12.5, weight: .medium))
    .padding(.horizontal, 14).frame(height: 34)
    .background(Capsule().fill(Color.black.opacity(0.82)))
    .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.5))
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .accessibilityElement(children: .combine)
  }
}

// MARK: - Eerste start

/// Eén keer, bij de eerste start van de kamelo.eu-versie (9 nov: "automatisch ingesteld als je melo download op de
/// mac"): Fn staat al aan, dit venster zet de rechten erbij. Melo verandert zelf geen systeeminstellingen, ook Fn niet; de
/// knoppen leiden er alleen heen. Daarna staat alles ook in Instellingen › Algemeen (DicteerKeuze).
@MainActor enum DicteerWelkom {
  static let gezien = "dicteerWelkomGezien"
  private static var venster: NSWindow?

  static func toon() {
    UserDefaults.standard.set(true, forKey: gezien)
    if let v = venster { v.makeKeyAndOrderFront(nil); return }
    let v = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 440, height: 300),
                     styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
    v.titlebarAppearsTransparent = true
    v.titleVisibility = .hidden
    v.isMovableByWindowBackground = true
    v.isReleasedWhenClosed = false
    v.title = L("Dicteer overal", "Dictate anywhere")
    let host = NSHostingController(rootView: DicteerWelkomView { sluit() })
    host.sizingOptions = [.preferredContentSize]
    v.contentViewController = host
    v.center()
    venster = v
    // Ook bij de rode knop weg (review 9 nov): anders bleef de view met zijn timer voor de rechten leven.
    NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: v, queue: .main) { _ in
      MainActor.assumeIsolated { venster?.contentViewController = nil; venster = nil }
    }
    NSApp.activate(ignoringOtherApps: true)
    v.makeKeyAndOrderFront(nil)
  }

  static func sluit() { venster?.close(); venster = nil }
}

struct DicteerWelkomView: View {
  @ObservedObject var d = Dicteren.gedeeld
  let klaar: () -> Void
  /// Vernieuwt de vinkjes terwijl je in Systeeminstellingen iets aanzet.
  private let tik = Timer.publish(every: 1.5, on: .main, in: .common).autoconnect()
  @State private var fnDoetIets = Dicteren.fnDoetIets

  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      VStack(alignment: .leading, spacing: 6) {
        Text(L("Dicteer overal", "Dictate anywhere")).font(.system(size: 20, weight: .semibold))
        Text(L("Houd Fn vast en zeg wat Melo moet doen. Je stem blijft op deze Mac.",
               "Hold Fn and say what Melo should do. Your voice stays on this Mac."))
          .font(.system(size: 13)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      }
      VStack(spacing: 0) {
        rij(L("Microfoon", "Microphone"), L("Om te horen wat je zegt.", "To hear what you say."), aan: d.magMicrofoon) {
          d.openInstellingen(.microfoon)
        }
        Divider()
        rij(L("Invoermonitoring", "Input Monitoring"), L("Om te merken dat je Fn vasthoudt.", "To notice you're holding Fn."),
            aan: d.magMeekijken) { d.openInstellingen(.meekijken) }
        Divider()
        rij(L("Toegankelijkheid", "Accessibility"), L("Om de tekst te plakken.", "To paste the text."), aan: d.magPlakken) {
          d.openInstellingen(.plakken)
        }
        if fnDoetIets {
          Divider()
          rij(L("Fn op ‘Doe niets’", "Fn to ‘Do Nothing’"),
              L("Toetsenbord › ‘Druk op 🌐 om’, anders opent Fn ook emoji.", "Keyboard › ‘Press 🌐 key to’, otherwise Fn also opens emoji."),
              aan: false, knop: L("Open", "Open")) { d.openToetsenbord() }
        }
      }
      .padding(.horizontal, 14)
      .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.04)))
      HStack {
        Button(L("Later", "Later")) { klaar() }
          .buttonStyle(.plain).font(.system(size: 12.5)).foregroundStyle(.secondary)
        Spacer()
        Button(L("Klaar", "Done")) { klaar() }
          .keyboardShortcut(.defaultAction).controlSize(.large)
      }
    }
    .padding(.horizontal, 26).padding(.top, 30).padding(.bottom, 22)
    .frame(width: 440)
    .onAppear { d.kijkRechten() }
    .onReceive(tik) { _ in d.kijkRechten(); fnDoetIets = Dicteren.fnDoetIets }
  }

  private func rij(_ naam: String, _ uitleg: String, aan: Bool, knop: String = L("Zet aan", "Turn on"),
                   doe: @escaping () -> Void) -> some View {
    InstRij(titel: naam, regel: uitleg) {
      if aan {
        Image(systemName: "checkmark.circle.fill").font(.system(size: 17)).foregroundStyle(.green)
          .accessibilityLabel(L("Aan", "On"))
      } else {
        Button(knop, action: doe)
      }
    }
    .padding(.vertical, 10)
  }
}

// MARK: - Eén regel onder de invoer

/// Onder de invoer van een leeg gesprek: alleen de volgende stap om te dicteren, één regel met één knop (10 nov).
/// Niets meer als alles aan staat.
struct DicteerTip: View {
  @ObservedObject var d = Dicteren.gedeeld
  private let tik = Timer.publish(every: 1.5, on: .main, in: .common).autoconnect()

  private var toetsNaam: String {
    switch d.toets { case .rechterOption: L("rechter ⌥", "right ⌥"); case .rechterCommand: L("rechter ⌘", "right ⌘"); default: "Fn" }
  }
  private func zin(_ s: Dicteren.Stap) -> String {
    switch s {
    case .microfoon: L("Houd \(toetsNaam) vast en praat tegen Melo.", "Hold \(toetsNaam) and talk to Melo.")
    case .plakken: L("Nog één stap om de tekst in je app te plakken.", "One more step to paste the text into your app.")
    case .meekijken: L("Laatste stap: laat Melo merken dat je \(toetsNaam) vasthoudt. macOS opent Melo daarna opnieuw.",
                       "Last step: let Melo notice you're holding \(toetsNaam). macOS reopens Melo afterwards.")
    case .fn: L("Fn opent ook emoji.", "Fn also opens emoji.")
    }
  }
  private func knop(_ s: Dicteren.Stap) -> String {
    s == .fn ? L("Zet uit", "Turn off") : L("Zet aan", "Turn on")
  }

  var body: some View {
    Group {
      if let s = d.volgendeStap {
        HStack(spacing: 6) {
          Image(systemName: "mic").font(.system(size: 11, weight: .medium))
          Text(zin(s))
          Button(knop(s)) { d.doe(s) }.buttonStyle(.link)
        }
        .font(.system(size: 12.5)).foregroundStyle(.secondary)
        .frame(maxWidth: .infinity)
      }
    }
    .onAppear { d.kijkRechten() }
    .onReceive(tik) { _ in d.kijkRechten() }
  }
}

// MARK: - Instellingen › Algemeen

/// De keuze van de toets, en wat er nog aan moet.
struct DicteerKeuze: View {
  @ObservedObject var d = Dicteren.gedeeld
  @AppStorage(DicteerDoel.instelling) private var doel: DicteerDoel = DicteerDoel.standaard
  /// Vernieuwt de rechten zolang Instellingen open staat (je zet ze aan in Systeeminstellingen).
  private let tik = Timer.publish(every: 1.5, on: .main, in: .common).autoconnect()

  var body: some View {
    InstRij(titel: L("Dicteer overal", "Dictate anywhere"),
            regel: L("Houd de toets vast, praat, laat los. Je stem blijft op deze Mac.",
                     "Hold the key, speak, let go. Your voice stays on this Mac.")) {
      Picker(L("Dicteer overal", "Dictate anywhere"), selection: Binding(get: { d.toets }, set: { d.zet($0, vraag: true) })) {
        Text("Fn (🌐)").tag(DicteerToets.fn)
        Text(L("Rechter ⌥", "Right ⌥")).tag(DicteerToets.rechterOption)
        Text(L("Rechter ⌘", "Right ⌘")).tag(DicteerToets.rechterCommand)
        Text(L("Uit", "Off")).tag(DicteerToets.uit)
      }
      .labelsHidden().fixedSize()
    }
    .onReceive(tik) { _ in if d.toets != .uit { d.kijkRechten() } }
    if d.toets != .uit {
      InstRij(titel: L("Wat je zegt", "What you say"),
              regel: doel == .melo ? L("Wordt een vraag aan Melo, en Melo gaat er meteen mee aan de slag.", "Becomes a question for Melo, who gets to work right away.")
                                   : L("Staat als nette tekst in de app waarin je typt.", "Appears as clean text in the app you're typing in.")) {
        Picker(L("Wat je zegt", "What you say"), selection: $doel) {
          Text(L("Vraag Melo", "Ask Melo")).tag(DicteerDoel.melo)
          Text(L("Typ waar je bent", "Type where you are")).tag(DicteerDoel.typ)
        }
        .labelsHidden().fixedSize()
      }
      if !d.magMicrofoon { recht(L("Microfoon", "Microphone"), L("Om te horen wat je zegt.", "To hear what you say."), .microfoon) }
      if !d.magMeekijken { recht(L("Invoermonitoring", "Input Monitoring"), L("Om te merken dat je de toets vasthoudt. Melo kijkt alleen naar die toets en bewaart niets.", "To notice you're holding the key. Melo only looks at that key and stores nothing."), .meekijken) }
      if !d.magPlakken { recht(L("Toegankelijkheid", "Accessibility"), L("Om de tekst te plakken met ⌘V. Zonder staat hij klaar op het klembord.", "To paste the text with ⌘V. Without it, the text waits on the clipboard."), .plakken) }
      if d.toets == .fn, Dicteren.fnDoetIets {
        InstRij(titel: L("Fn doet ook iets anders", "Fn also does something else"),
                regel: L("Zet bij Toetsenbord ‘Druk op 🌐 om’ op ‘Doe niets’, anders opent macOS bij Fn ook emoji of een andere invoerbron.",
                         "In Keyboard, set ‘Press 🌐 key to’ to ‘Do Nothing’, otherwise macOS also opens emoji or switches input source on Fn.")) {
          Button(L("Open Toetsenbord", "Open Keyboard")) { d.openToetsenbord() }
        }
      }
    }
  }

  private func recht(_ naam: String, _ uitleg: String, _ r: Dicteren.Recht) -> some View {
    InstRij(titel: naam, regel: uitleg) {
      Button(L("Zet aan", "Turn on")) { d.openInstellingen(r) }
    }
  }
}
