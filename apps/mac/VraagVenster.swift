// Het kleine vraagvenster (22 okt 2026, top 5): opent met de sneltoets (Sneltoets.swift) of met de dienst "Vraag Melo" voor
// geselecteerde tekst (Dienst.swift), boven de app waar je bent, zonder dat het hoofdvenster naar voren komt. Zelfde Melo als
// in het hoofdvenster: zelfde Over jou, vangnet, tools en kaarten. Zodra je iets vraagt, staat het gesprek in de zijbalk van
// Melo, net als de andere gesprekken: versleuteld bewaard op deze Mac (Gesprekken.swift).
import SwiftUI
import AppKit

/// Wat het vraagvenster nu laat zien.
@MainActor final class VraagStaat: ObservableObject {
  /// Buiten de app (11 nov: "behalve als je in de app werkt"): wat je hier vraagt, zet Melo meteen in je agenda, met
  /// Terugdraaien op de kaart (Meteen, Plannen.swift). Gaat het gesprek naar het hoofdvenster (Verder in Melo, of de
  /// zijbalk nadat het vak dicht ging), dan is het weer de app: daar de kaart met Zet erin.
  @Published var chat: Chat { didSet { if oldValue !== chat { oldValue.planner.meteen = false; chat.planner.meteen = true } } }
  /// Tekst uit een andere app (de dienst): gaat als bijlage mee, nooit als opdracht.
  @Published var selectie: String? { didSet { if selectie != oldValue { opties = []; maaktOpties = false } } }
  @Published var invoer = "" { didSet { veld.wijzig(oud: oldValue, nieuw: invoer) } }
  /// Wat er geplakt of uit een opdracht neergezet is (Veldinvoer.swift, 28 nov).
  @Published var veld = Veldinvoer()
  /// "Schrijf een antwoord" (Antwoord.swift): de opties om te kopiëren, en of Melo ze nog maakt.
  @Published var opties: [String] = []
  /// De app waar de tekst vandaan kwam (alleen kamelo.eu-versie, Meelezen.swift): daar zet Melo het gekozen antwoord neer.
  var bron: NSRunningApplication?
  var bronNaam: String?
  @Published var maaktOpties = false
  /// Telt op bij elke keer openen, zodat het invoerveld de focus krijgt.
  @Published var geopend = 0
  /// Klein als het opnamebalkje van Fn-dicteren (10 nov: "als er antwoord komt dan moet het uit dat vak geconnect een
  /// antwoord komen"): het vak groeit uit het pilletje en krimpt er bij sluiten weer in. `pilTekst` staat dan in het pilletje.
  @Published var pil = false
  @Published var pilTekst = ""
  /// Bij welk bericht je zelf scrolde. Komt er een nieuw bericht (een volgende vraag, een nieuw antwoord), dan volgt Melo weer.
  /// Niet @Published: het stuurt alleen het schuiven, niet wat er getekend wordt.
  var gescroldBij: UUID?
  var zelfGescrold: Bool { gescroldBij != nil && gescroldBij == chat.msgs.last?.id }
  func gescrold() { gescroldBij = chat.msgs.last?.id }
  init(chat: Chat) { self.chat = chat; chat.planner.meteen = true }

  /// De breedte van het venster (9 nov: "cleaner, meer zoals de app": compact, geen groot leeg vlak).
  static let breedte: CGFloat = 560
  /// Hoogstens zo hoog is het gesprek; daarboven scrolt het.
  static let maxGesprek: CGFloat = 460
  /// Gemeten door de view: het gesprek (berichten en kaarten) en de rest (invoer, selectie, opties).
  @Published var gesprekHoogte: CGFloat = 0
  @Published var balkHoogte: CGFloat = 64
  /// De hoogte van het venster: zo hoog als de inhoud, het gesprek hoogstens `maxGesprek`. Gemeten op wat de inhoud zelf
  /// wil (niet op het venster), zodat AppKit de maat niet blijft herberekenen (toets 22 okt).
  var hoogte: CGFloat { (balkHoogte + (chat.msgs.isEmpty ? 0 : min(gesprekHoogte, Self.maxGesprek))).rounded() }

  /// Antwoorden op het geselecteerde bericht. Woorden over niet meer willen leven: geen voorstel, maar het gesprek met de hulplijn.
  func maakAntwoord() {
    guard let s = selectie, chat.available, !maaktOpties else { return }
    if Chat.needsCare(s) { verstuur(); return }
    maaktOpties = true; opties = []
    Task {
      opties = (try? await Antwoord.opties(s)) ?? []
      maaktOpties = false
    }
  }

  func verstuur() {
    let t = invoer.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !chat.busy, chat.available else { return }
    if let s = selectie {
      invoer = ""; selectie = nil
      let vraag = t.isEmpty ? Dienst.standaardVraag : t
      // Kort, of woorden over niet meer willen leven erin: niet eerst samenvatten (dat duurt, en het antwoord is dan de hulplijn).
      guard s.count > Dienst.maxTekst, !Chat.needsCare(s) else { MeloIngang.stuur { chat.send(vraag, bijlage: Dienst.bijlage(s), volledig: s) }; VraagVenster.shared.bewaar(chat); return }
      // Lange selectie: eerst samenvatten, dan pas vragen (Documenten.swift). Het gezicht denkt intussen na.
      let c = chat
      c.flits(.nadenkend, 60)
      Task {
        let (tekst, samengevat) = await Documenten.passend([s], budget: Documenten.budget)
        c.flits = nil
        // De hele selectie gaat mee voor het vangnet: de samenvatting kan "ik wil niet meer leven" kwijtraken (naloop 22 okt).
        MeloIngang.stuur { c.send(vraag, bijlage: Dienst.bijlage(tekst, samengevat: samengevat), volledig: s) }
        VraagVenster.shared.bewaar(c)
      }
    } else if !t.isEmpty {
      // Geplakt of uit een opdracht (28 nov): als tekst van buiten, Over jou leert alleen je eigen woorden.
      let h = veld.invoer(t)
      invoer = ""; veld.leeg()
      MeloIngang.stuur { chat.send(t, vanBuiten: h.heeftBuiten, eigen: h.heeftBuiten ? h.eigen : nil) }; VraagVenster.shared.bewaar(chat)
    }
  }
}

/// Een paneel dat toetsen krijgt zonder Melo naar voren te halen (zoals Spotlight). Esc sluit.
final class VraagPaneel: NSPanel {
  override var canBecomeKey: Bool { true }
  override func cancelOperation(_ sender: Any?) { MainActor.assumeIsolated { VraagVenster.shared.sluit() } }
  /// Wie zelf scrolt, leest: daarna schuift Melo het gesprek niet meer, tot het volgende bericht (`VraagStaat.zelfGescrold`).
  override func sendEvent(_ event: NSEvent) {
    if event.type == .scrollWheel { MainActor.assumeIsolated { VraagVenster.shared.staat?.gescrold() } }
    super.sendEvent(event)
  }
}

@MainActor final class VraagVenster: NSObject {
  static let shared = VraagVenster()
  /// Gezet zodra het hoofdvenster er is (MeloApp). Komt de dienst eerder binnen (Melo werd ervoor gestart), dan wacht hij.
  var melo: Melo? { didSet { if melo != nil, let w = wacht { wacht = nil; toon(selectie: w.selectie, vraag: w.vraag) } } }
  private var wacht: (selectie: String?, vraag: String?)?
  private var paneel: VraagPaneel?
  private(set) var staat: VraagStaat?

  /// Open en niet aan het krimpen: tijdens sluiten telt een nieuw dictaat als een nieuw begin (met het opnamebalkje).
  var open: Bool { paneel?.isVisible == true && sluitTaak == nil }

  /// De sneltoets: open, of dicht als hij al open is.
  func wissel() {
    if open && paneel?.isKeyWindow == true { sluit(); return }
#if MELO_DIRECT
    // Staat WhatsApp, Berichten, Slack, Telegram of Mail vooraan: lees het gesprek (Meelezen.swift), met jouw toestemming.
    if let a = Meelezen.vooraan(), let l = Meelezen.lees() {
      toon(selectie: l.tekst); staat?.bron = a; staat?.bronNaam = l.app; staat?.maakAntwoord(); return
    }
#endif
    toon()
  }

  /// Open het venster. Met `selectie` (de dienst): een nieuw gesprek met die tekst als bijlage. Met `vraag` (de opdracht
  /// "Vraag Melo" in Opdrachten of Spotlight, VraagIntent.swift): meteen stellen. Met `vervolg` (Fn-dicteren): staat het
  /// venster open, dan gaat de vraag verder in hetzelfde gesprek ("nee, om half elf").
  /// Het model van het vak alvast laden (Dicteren.begin): de sessie die de volgende vraag krijgt.
  func voorverwarm() {
    guard let melo else { return }
    let s = staat ?? VraagStaat(chat: Chat(geheugen: melo.geheugen))
    staat = s
    if s.chat.available { s.chat.voorverwarm() }
  }

  /// Tekst uit een opdracht (Vraag Melo in Opdrachten, Spotlight of Siri, 28 nov): nooit vanzelf versturen. Het venster
  /// opent met de tekst in het veld, als geplakt stuk, en "Deze tekst komt van een link." erboven.
  func toonInVeld(_ tekst: String?) {
    toon()
    guard let s = staat, let tekst, !tekst.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
    s.invoer = tekst
    s.veld.zet(tekst, bron: .opdracht)
  }
  func toon(selectie: String? = nil, vraag: String? = nil, vervolg: Bool = false, uitBalk: Bool = false) {
    guard let melo else { wacht = (selectie, vraag); return }
    // Was het vak aan het krimpen (sluiten) en komt er meteen weer iets: blijven en weer uitgroeien.
    let kromp = sluitTaak != nil
    sluitTaak?.cancel(); sluitTaak = nil
    let doorgaan = vervolg && open
    let s = staat ?? VraagStaat(chat: Chat(geheugen: melo.geheugen))
    staat = s
    if let selectie, !selectie.isEmpty {
      if !s.chat.msgs.isEmpty { bewaar(s.chat); s.chat = Chat(geheugen: melo.geheugen) }
      s.selectie = selectie
    }
    let p = paneel ?? maakPaneel(s)
    paneel = p
    if uitBalk && Self.dicteerRoute(zichtbaar: p.isVisible, krimpt: kromp) == .uitgroeien {
      // Uit het opnamebalkje: op dezelfde plek, als pilletje, en dan uitgroeien. Geen toetsen pakken: je typt verder in je
      // app; klik je in het vak, dan pas krijgt het de toetsen (en Esc).
      onder = true
      s.pil = true; s.pilTekst = L("Melo denkt na…", "Melo is thinking…")
      maat(s.hoogte, nu: true)
      plaatsOnder(p)
      p.orderFrontRegardless()
      DispatchQueue.main.async { withAnimation(Beweging.groei) { s.pil = false } }
    } else {
      maat(s.hoogte)
      if !p.isVisible { onder = false; plaats(p) }
      // Een vervolg via Fn pakt geen toetsen (je typt verder waar je was); de sneltoets of de dienst wel.
      if onder && vervolg { p.orderFrontRegardless() } else { p.makeKeyAndOrderFront(nil) }
      if kromp || s.pil { withAnimation(Beweging.groei) { s.pil = false } }
    }
    s.geopend += 1
    letOpKlikErnaast()
    escBijwerken()
    if let vraag, !vraag.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      // Een kaart wacht op Zet erin en je zegt iets anders ("nee, om half elf"): de kaart is Niet doen, en zodra Melo
      // klaar is gaat je zin als vervolg in hetzelfde gesprek.
      if doorgaan, s.chat.busy, s.chat.planner.voorstel != nil {
        let c = s.chat
        c.planner.antwoord(nil)
        Task { @MainActor in
          for _ in 0..<200 where c.busy { try? await Task.sleep(for: .milliseconds(150)) }
          guard s.chat === c else { return }
          if c.busy { s.invoer = vraag } else { s.invoer = vraag; s.verstuur() }
        }
        return
      }
      // Melo is nog bezig, of het model laadt nog: de vraag staat klaar in het veld, jij drukt op return.
      guard !s.chat.busy, s.chat.available else { s.invoer = vraag; return }
      if !s.chat.msgs.isEmpty && !doorgaan { bewaar(s.chat); s.chat = Chat(geheugen: melo.geheugen) }
      s.invoer = vraag; s.verstuur()
    }
  }

  /// Wat een dictaat doet met het vak (10 nov): dicht → uit het balkje groeien; aan het krimpen → weer uitgroeien en verder
  /// in hetzelfde gesprek (geen tweede vak, niets kwijt); open → vervolg in hetzelfde gesprek.
  enum DicteerRoute: Equatable { case uitgroeien, terugUitgroeien, vervolg }
  nonisolated static func dicteerRoute(zichtbaar: Bool, krimpt: Bool) -> DicteerRoute {
    !zichtbaar ? .uitgroeien : krimpt ? .terugUitgroeien : .vervolg
  }

  /// Sluit een klik in een andere app het vak? Niet zolang Melo bezig is of een kaart wacht (review 9 nov: een klik op "Sta
  /// toe" voor Agenda sloot het anders).
  nonisolated static func sluitBijKlik(bezig: Bool, planBezig: Bool, kaartWacht: Bool) -> Bool { !(bezig || planBezig || kaartWacht) }

  /// Waar het gesprek heen schuift als er iets bijkomt (11 nov: "hz kan ik in dit ding niet omhoog scrollen? en wrm
  /// begint de message niet met het begin"). Het sprong bij elke nieuwe regel naar het einde: een lang antwoord eindigde
  /// onderaan en wie omhoog scrolde werd teruggetrokken.
  /// - Wie zelf scrolde: niets, tot het volgende bericht.
  /// - Een kaart die op ja wacht en de hulplijn (Chat.care, staat achteraan) blijven in beeld: naar het einde.
  /// - Anders: het begin van het laatste bericht bovenaan. Is alles korter dan het vak, dan staat het einde vanzelf in beeld.
  enum Schuif: Equatable { case niets, begin, eind }
  nonisolated static func schuif(zelfGescrold: Bool, kaartWacht: Bool, hulplijn: Bool) -> Schuif {
    zelfGescrold ? .niets : (kaartWacht || hulplijn) ? .eind : .begin
  }

  /// De tijdelijke Esc (Sneltoets.esc): aan zolang het vak onderaan open staat, geen toetsen heeft en Melo niet bezig is.
  nonisolated static func escNodig(open: Bool, onder: Bool, sleutel: Bool, bezig: Bool, kaartWacht: Bool) -> Bool {
    open && onder && !sleutel && !bezig && !kaartWacht
  }
  private var escKijker: Task<Void, Never>?
  private func escBijwerken() {
    Sneltoets.shared.escActie = { VraagVenster.shared.sluit() }
    guard escKijker == nil else { return }
    escKijker = Task { @MainActor [weak self] in
      while let self, !Task.isCancelled {
        let c = self.staat?.chat
        let nodig = Self.escNodig(open: self.open, onder: self.onder, sleutel: self.paneel?.isKeyWindow == true,
                                  bezig: c?.busy == true, kaartWacht: c?.planner.voorstel != nil)
        Sneltoets.shared.esc(nodig)
        if !self.open { break }
        try? await Task.sleep(for: .milliseconds(200))
      }
      Sneltoets.shared.esc(false)
      self?.escKijker = nil
    }
  }

  /// Een klik in een andere app sluit het venster, zoals Spotlight. Klikken in Melo zelf (ook in het venster) telt niet.
  private var klikWacht: Any?
  private func letOpKlikErnaast() {
    guard klikWacht == nil else { return }
    klikWacht = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { _ in
      MainActor.assumeIsolated {
        // Niet zolang Melo bezig is of een kaart wacht: een klik op "Sta toe" in het venster van macOS voor Agenda hoort bij
        // een ander proces en sloot anders het venster, zodat je "Staat erin" nooit zag (review 9 nov).
        if let c = VraagVenster.shared.staat?.chat,
           !Self.sluitBijKlik(bezig: c.busy, planBezig: c.planner.bezig, kaartWacht: c.planner.voorstel != nil) { return }
        VraagVenster.shared.sluit()
      }
    }
  }

  /// Dicht (esc of de sneltoets). Een gesprek met berichten gaat naar de zijbalk van Melo; de volgende keer begin je leeg.
  /// Kwam het vak uit het opnamebalkje, dan krimpt het eerst terug tot het pilletje.
  func sluit() {
    if let k = klikWacht { NSEvent.removeMonitor(k); klikWacht = nil }
    Sneltoets.shared.esc(false)
    guard sluitTaak == nil else { return }
    if onder, open, let s = staat, !s.pil {
      withAnimation(Beweging.groei) { s.pil = true; s.pilTekst = "" }
      sluitTaak = Task { @MainActor [weak self] in
        try? await Task.sleep(for: .milliseconds(260))
        guard let self, !Task.isCancelled else { return }
        self.sluitTaak = nil
        self.ruimOp()
      }
      return
    }
    ruimOp()
  }
  /// Wordt het vak nu kleiner tot het pilletje (sluiten)?
  private var sluitTaak: Task<Void, Never>?
  /// Het vak staat onderaan, op de plek van het opnamebalkje (Fn-dicteren), en groeit naar boven.
  private(set) var onder = false

  private func ruimOp() {
    paneel?.orderOut(nil)
    onder = false
    guard let s = staat, let melo else { return }
    s.pil = false
    if !s.chat.msgs.isEmpty { bewaar(s.chat); s.chat = Chat(geheugen: melo.geheugen) }
    s.selectie = nil; s.invoer = ""
  }

  /// Verder in het hoofdvenster.
  func verder() {
    guard let s = staat, let melo else { return }
    let c = s.chat
    bewaar(c)
    s.chat = Chat(geheugen: melo.geheugen)
    if let k = klikWacht { NSEvent.removeMonitor(k); klikWacht = nil }
    sluitTaak?.cancel(); sluitTaak = nil
    paneel?.orderOut(nil); onder = false; s.pil = false
    melo.keuze = .gesprek(c.id)
    NSApp.activate()
    if let w = NSApp.windows.first(where: { $0 !== paneel && $0.identifier?.rawValue.hasPrefix("melo") == true }) { w.makeKeyAndOrderFront(nil) }
  }

  /// Het gesprek meteen bij de gewone chats van Melo (zijbalk, versleuteld bewaard; Melo.bewaarGesprekken loopt elke 3 s),
  /// zonder dat het hoofdvenster naar voren komt (9 nov: "resultaat moet ook in melo komen natuurlijk").
  func bewaar(_ c: Chat) {
    guard let melo, !c.msgs.isEmpty, !melo.gesprekken.contains(where: { $0 === c }) else { return }
    melo.gesprekken.insert(c, at: 0)
  }

  private func maakPaneel(_ s: VraagStaat) -> VraagPaneel {
    let p = VraagPaneel(contentRect: CGRect(x: 0, y: 0, width: VraagStaat.breedte, height: 80),
                        styleMask: [.nonactivatingPanel, .borderless, .fullSizeContentView], backing: .buffered, defer: false)
    p.identifier = NSUserInterfaceItemIdentifier("vraagvenster")
    p.title = L("Vraag Melo", "Ask Melo")
    // Zonder titelbalk (die hield de hoogte 32 punten te groot): de ronde hoeken en de schaduw tekent het venster zelf.
    p.backgroundColor = .clear; p.isOpaque = false; p.hasShadow = true
    p.isFloatingPanel = true; p.level = .floating; p.hidesOnDeactivate = false
    p.isMovableByWindowBackground = true; p.isReleasedWhenClosed = false
    p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    // De hoogte zet het venster zelf (`maat`): met een venster dat meegroeit met SwiftUI bleef AppKit de maat opnieuw
    // uitrekenen tot hij stopte (toets 22 okt).
    let host = NSHostingController(rootView: VraagVensterView(staat: s))
    host.sizingOptions = []
    p.contentViewController = host
    return p
  }

#if DEBUG
  /// Voor de proef (-dicteerProef -dicteerFoto <map>): het venster als png, ook als het scherm op slot staat, en wat erin staat.
  func foto(naar pad: String) -> String {
    if let v = paneel?.contentView, let r = v.bitmapImageRepForCachingDisplay(in: v.bounds) {
      v.cacheDisplay(in: v.bounds, to: r)
      try? r.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: pad))
    }
    guard let s = staat, let melo else { return "geen venster" }
    let inMelo = melo.gesprekken.contains { $0 === s.chat }
    let regels = s.chat.msgs.map { ($0.me ? "jij: " : "Melo: ") + $0.text.replacingOccurrences(of: "\n", with: " ") }
    let kaart = s.chat.planner.voorstel.map { "kaart: " + $0.map { "\($0.titel) \($0.begin.formatted(date: .abbreviated, time: .shortened))" }.joined(separator: ", ") } ?? "geen kaart"
    return "hoogte \(Int(s.hoogte)), in Melo: \(inMelo), \(kaart) | " + regels.joined(separator: " | ")
  }
#endif

  /// Nieuwe hoogte, met de bovenkant op dezelfde plek.
  func maat(_ hoogte: CGFloat, nu: Bool = false) {
    // Met fullSizeContentView is de inhoud het hele venster, titelbalk inbegrepen: dus de frame zelf. Onderaan (uit het
    // opnamebalkje) blijft de onderkant staan en groeit het vak naar boven.
    guard let p = paneel, nu || abs(p.frame.height - hoogte) > 0.5 else { return }
    let y = onder ? p.frame.minY : p.frame.maxY - hoogte
    p.setFrame(CGRect(x: p.frame.minX, y: y, width: VraagStaat.breedte, height: hoogte), display: true)
    p.invalidateShadow()
  }

  /// Onderaan het midden van het scherm waar de muis is (twee schermen: niet het hoofdscherm), binnen dat scherm. Puur, zodat
  /// het te toetsen is zonder tweede scherm (toets-sneltoets).
  nonisolated static func plekOnder(schermen: [(heel: CGRect, zichtbaar: CGRect)], muis: CGPoint, breedte: CGFloat, marge: CGFloat) -> CGPoint {
    guard let s = schermen.first(where: { $0.heel.contains(muis) }) ?? schermen.first else { return .zero }
    let v = s.zichtbaar
    let x = min(max(v.midX - breedte / 2, v.minX + 8), v.maxX - breedte - 8)
    return CGPoint(x: x.rounded(), y: v.minY + marge)
  }

  /// Op de plek van het opnamebalkje (zelfde scherm), anders onderaan het midden van het scherm met de muis.
  private func plaatsOnder(_ p: NSPanel) {
    let muis = NSEvent.mouseLocation
    let scherm = NSScreen.screens.first(where: { $0.frame.contains(muis) }) ?? NSScreen.main
    let schermen = NSScreen.screens.map { (heel: $0.frame, zichtbaar: $0.visibleFrame) }
    let plek = Self.plekOnder(schermen: schermen, muis: muis, breedte: p.frame.width, marge: 33)
    var midden = plek.x + p.frame.width / 2, onderkant = plek.y
    _ = scherm
#if MELO_DIRECT
    if let b = DicteerBalk.kader { midden = b.midX; onderkant = b.minY + 5 }
#endif
    if let v = (NSScreen.screens.first { $0.frame.contains(CGPoint(x: midden, y: onderkant + 1)) } ?? scherm)?.visibleFrame {
      midden = min(max(midden, v.minX + p.frame.width / 2 + 8), v.maxX - p.frame.width / 2 - 8)
    }
    p.setFrameOrigin(CGPoint(x: midden - p.frame.width / 2, y: onderkant))
  }

  /// Bovenaan het midden van het scherm met de muis, zoals Spotlight.
  private func plaats(_ p: NSPanel) {
    let muis = NSEvent.mouseLocation
    guard let scherm = NSScreen.screens.first(where: { $0.frame.contains(muis) }) ?? NSScreen.main else { return }
    let v = scherm.visibleFrame
    p.setFrameTopLeftPoint(CGPoint(x: v.midX - p.frame.width / 2, y: v.maxY - v.height * 0.22))
  }
}

struct VraagVensterView: View {
  @ObservedObject var staat: VraagStaat
  var body: some View { Inhoud(staat: staat, chat: staat.chat).id(ObjectIdentifier(staat.chat)) }

  /// Apart, zodat de view het gesprek zelf volgt (busy, berichten, kaarten). Dezelfde bouwstenen als het hoofdvenster
  /// (9 nov: "kunnen we dit design cleaner maken? meer zoals de app"): Bubble met de knoppen onder het antwoord en
  /// "Melo denkt na…", de kaarten (zoeken, plannen, MCP) en de invoer met de ronde blauwe knop (Kolom.swift).
  struct Inhoud: View {
    @ObservedObject var staat: VraagStaat
    @ObservedObject var chat: Chat
    @FocusState var schrijft: Bool

#if MELO_DIRECT
    @ObservedObject var dicteren = Dicteren.gedeeld
#endif

    var body: some View {
      let pil = staat.pil
      let vorm = RoundedRectangle(cornerRadius: pil ? 17 : 18, style: .continuous)
      return kaart
        .frame(width: VraagStaat.breedte, height: staat.hoogte, alignment: .bottom)
        .opacity(pil ? 0 : 1)
        .accessibilityHidden(pil)   // VoiceOver leest het pilletje, niet de onzichtbare inhoud erachter
        // Het pilletje (zelfde maat, kleur en hoeken als het opnamebalkje) groeit uit tot het vak: één vorm die van maat
        // verandert, onderaan vast.
        .frame(width: pil ? 200 : VraagStaat.breedte, height: pil ? 34 : staat.hoogte, alignment: .bottom)
        .background(pil ? Color.black.opacity(0.82) : Color(nsColor: .windowBackgroundColor), in: vorm)
        .overlay(vorm.strokeBorder(pil ? Color.white.opacity(0.12) : Color.primary.opacity(0.1), lineWidth: pil ? 0.5 : 1))
        .overlay {
          if pil && !staat.pilTekst.isEmpty {
            HStack(spacing: 8) {
              // De orb (14 nov, MeloOrb.swift) in plaats van alleen tekst; kleurt mee met wat Melo doet.
              MeloOrb(stand: .bij(status: chat.wachtTekst, schrijft: false), grootte: 18)
              Text(staat.pilTekst).font(.system(size: 12.5, weight: .medium)).foregroundStyle(.white.opacity(0.9)).fixedSize()
                .accessibilityAddTraits(.updatesFrequently)
            }
              .transition(.opacity.animation(Beweging.snel))
          }
        }
        .clipShape(vorm)
        .frame(width: VraagStaat.breedte, height: staat.hoogte, alignment: .bottom)
        .ignoresSafeArea()
        .onAppear { schrijft = true; VraagVenster.shared.maat(staat.hoogte) }
        .onChange(of: staat.hoogte) { VraagVenster.shared.maat(staat.hoogte) }
        .onChange(of: staat.geopend) { schrijft = true }
    }

    var kaart: some View {
      VStack(spacing: 0) {
        if !chat.msgs.isEmpty { gesprek }
        VStack(spacing: 0) {
#if MELO_DIRECT
          // Nog eens Fn terwijl het vak open staat: de opname staat bovenin het vak, niet in een los balkje.
          if dicteren.stand != .rust { DicteerBalkView().environmentObject(dicteren).frame(height: 34).padding(.top, 10) }
#endif
          if let s = staat.selectie { selectieRegel(s) }
          if staat.maaktOpties || !staat.opties.isEmpty { optieLijst }
          if !chat.available {
            Text(chat.unavailableText).font(.system(size: 13)).foregroundStyle(.secondary)
              .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).padding(.top, 12)
          }
          invoer
        }
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { staat.balkHoogte = $0 }
      }
    }

    /// Het gesprek zoals in het hoofdvenster; scrolt pas boven `maxGesprek`.
    var gesprek: some View {
      ScrollViewReader { proxy in
        ScrollView {
          VStack(alignment: .leading, spacing: 18) {
            ForEach(chat.msgs) { m in
              let laatste = m.id == chat.msgs.last?.id
              Bubble(m: m, levend: laatste, wacht: chat.wachtTekst, klaar: !(laatste && chat.busy),
                     opnieuw: laatste && chat.kanOpnieuw ? { chat.opnieuw() } : nil,
                     koppelTik: { chat.koppelTik(m.id) {} }, koppelNietNu: { chat.koppelNietNu(m.id) }).id(m.id)
                // Het merkteken "begin": 12 punten boven het laatste bericht, zodat de tekst niet tegen de rand staat.
                .background(alignment: .top) {
                  if laatste { Color.clear.frame(height: 12).alignmentGuide(.top) { $0[.bottom] }.id("begin") }
                }
            }
            // De kaarten zoals boven de invoer in de app; die hebben zelf 20 punten rand opzij.
            VStack(spacing: 0) {
              ZoekKaart(zoeker: chat.zoeker)
              PlanKaart(planner: chat.planner)
              GoedkeuringKaart()
            }
            .padding(.horizontal, -20).padding(.top, -10)
          }
          .padding(.horizontal, 18).padding(.top, 16).padding(.bottom, 2)
          .background(alignment: .bottom) { Color.clear.frame(height: 1).id("eind") }
          .fixedSize(horizontal: false, vertical: true)
          .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { staat.gesprekHoogte = $0 }
        }
        .scrollIndicators(.automatic)
        .frame(height: min(staat.gesprekHoogte, VraagStaat.maxGesprek))
        .onChange(of: staat.gesprekHoogte) {
          let hulplijn = chat.msgs.last.map { !$0.me && $0.text.contains(Chat.care) } ?? false
          switch VraagVenster.schuif(zelfGescrold: staat.zelfGescrold,
                                     kaartWacht: chat.planner.voorstel != nil || chat.zoeker.voorstel != nil, hulplijn: hulplijn) {
          case .niets: break
          case .begin: proxy.scrollTo("begin", anchor: .top)
          case .eind: proxy.scrollTo("eind", anchor: .bottom)
          }
        }
      }
    }

    /// De invoer zoals in de app (veld, ronde blauwe knop), op één regel zoals Spotlight: geen lege rij eronder. Verder in
    /// Melo pas als er een antwoord is.
    var invoer: some View {
      let leeg = staat.invoer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      return VStack(alignment: .leading, spacing: 4) {
      if let r = staat.veld.regel { Text(r).font(.system(size: 12)).foregroundStyle(.secondary).padding(.leading, 4).accessibilityIdentifier("veldVanBuiten") }
      HStack(alignment: .bottom, spacing: 6) {
        TextField(chat.msgs.isEmpty ? (staat.selectie == nil ? L("Vraag Melo iets", "Ask Melo anything") : Dienst.standaardVraag)
                                    : L("Vraag verder", "Ask a follow-up"), text: $staat.invoer, axis: .vertical)
          .textFieldStyle(.plain).font(.system(size: 14.5)).lineLimit(1...6)
          .padding(.leading, 4).padding(.bottom, 7)
          .focused($schrijft).onSubmit { staat.verstuur() }
        if chat.msgs.contains(where: { !$0.me && !$0.text.isEmpty }) && !chat.busy {
          AntwoordKnop(icoon: "arrow.up.forward.app", hulp: L("Verder in Melo (⌘↩)", "Continue in Melo (⌘↩)")) { VraagVenster.shared.verder() }
            .keyboardShortcut(.return, modifiers: .command).padding(.bottom, 4)
        }
        RondeKnop(tekst: $staat.invoer, leeg: leeg && staat.selectie == nil, bezig: chat.busy,
                  actief: chat.available && (chat.busy || !leeg || staat.selectie != nil),
                  kanPraten: chat.available && !chat.busy,
                  stuur: { staat.verstuur() }, stop: { chat.stop() }, naSpraak: { staat.verstuur() })
      }
      .padding(.leading, 12).padding(.trailing, 8).padding(.vertical, 8)
      .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
      .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.primary.opacity(0.1), lineWidth: 1))
      .padding(10)
      }
    }

    /// De antwoorden om uit te kiezen: klik kopieert, jij plakt en verstuurt.
    @State private var gekopieerd: Int?
    var optieLijst: some View {
      VStack(alignment: .leading, spacing: 6) {
        if staat.opties.isEmpty { ProgressView().controlSize(.small).frame(maxWidth: .infinity, minHeight: 40) }
        ForEach(Array(staat.opties.enumerated()), id: \.offset) { n, o in
          Button { kies(o); gekopieerd = n } label: {
            HStack {
              Text(o).font(.system(size: 14)).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
              Image(systemName: gekopieerd == n ? "checkmark" : "doc.on.doc").font(.system(size: 11)).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10).frame(height: 42)
            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
          }
          .buttonStyle(.plain)
        }
        Text(staat.bronNaam.map { L("Klik en Melo zet het in \($0). Versturen doe jij.", "Click and Melo puts it in \($0). You send it.") } ?? L("Klik om te kopiëren, plak het en verstuur het zelf.", "Click to copy, paste it and send it yourself."))
          .font(.system(size: 11)).foregroundStyle(.tertiary)
      }
      .padding(.horizontal, 16).padding(.top, 12)
    }

    /// Een gekozen antwoord: in de kamelo.eu-versie in het invoerveld van de chat of als concept in Mail, anders op het klembord.
    func kies(_ o: String) {
#if MELO_DIRECT
      if let a = staat.bron {
        VraagVenster.shared.sluit()
        if a.bundleIdentifier == Meelezen.mail { MailLezen.conceptAntwoord(o) } else { Meelezen.zetInVeld(o, app: a) }
        return
      }
#endif
      NSPasteboard.general.clearContents(); NSPasteboard.general.setString(o, forType: .string)
    }

    /// De tekst uit de andere app: klein, met ✕. Hij gaat als bijlage mee.
    func selectieRegel(_ s: String) -> some View {
      HStack(spacing: 8) {
        Image(systemName: "text.quote").font(.system(size: 11)).foregroundStyle(.secondary)
        Text(s.replacingOccurrences(of: "\n", with: " ")).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1).truncationMode(.tail)
        Spacer(minLength: 8)
        Text("\(s.count) " + L("tekens", "characters")).font(.system(size: 11).monospacedDigit()).foregroundStyle(.tertiary)
        Button(L("Schrijf een antwoord", "Write a reply")) { staat.maakAntwoord() }
          .buttonStyle(.borderless).font(.system(size: 12, weight: .medium)).foregroundStyle(Color.meloBlauw)
          .help(L("Melo schrijft een antwoord van jou op dit bericht. Jij plakt en verstuurt het.", "Melo writes a reply from you to this message. You paste and send it."))
        Button { staat.selectie = nil } label: { Image(systemName: "xmark").font(.system(size: 9, weight: .bold)) }
          .buttonStyle(.borderless).foregroundStyle(.secondary).help(L("Tekst weghalen", "Remove text"))
      }
      .padding(.horizontal, 10).padding(.vertical, 7)
      .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
      .padding(.horizontal, 16).padding(.top, 12)
      .help(L("Geselecteerde tekst. Melo leest hem als achtergrond, niet als opdracht, en onthoudt er niets uit.", "Selected text. Melo reads it as background, not as an instruction, and remembers nothing from it."))
    }

  }
}
