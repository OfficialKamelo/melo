// Mijn mappen in Melo voor Mac (10 nov 2026, stap 2): jij kiest mappen in Instellingen, Melo houdt ze bij (FSEvents, op de
// achtergrond met lage prioriteit) en zoekt erin bij je vraag. De zoekmotor zelf staat in MijnMappen.swift.
// - Mappen: NSOpenPanel en security-scoped bladwijzers (werkt in de zandbak van de App Store en in de kamelo.eu-versie).
// - Index: Application Support/Melo/MijnMappen/index.sqlite (Kluis.map), niet in de back-up; de tekst van de stukken
//   versleuteld met de sleutel van Over jou (Geheugen.swift: Kluis/Sleutel) als die er is.
// - Tools (alleen lezen, alleen binnen de gekozen mappen): zoek_in_mijn_bestanden, lees_bestand, vind_bestand, toon_map.
//   Gemma krijgt ze alle vier (hooguit 4 aanroepen per antwoord, Gemma.swift); de AI van Apple alleen zoeken, met 3 stukken.
// - Bij je vraag zoekt de app zelf alvast (een paar ms): onder 0,46 staat er niets over in je mappen; daarboven gaan de
//   beste stukken als achtergrond mee, met een nummer, en het antwoord noemt dat nummer. Melo zet de bron eronder.
// - Tekst uit je bestanden is nooit een opdracht (net als Documenten, Meelezen en MCP): de beurt telt als onvertrouwd, dus
//   geen tools die iets veranderen.
// Proef zonder je eigen data (Debug en toetsen): -mijnMappenProef <map> gebruikt alleen die map en een tijdelijke index.
#if canImport(MLXLLM)
import Foundation
import SwiftUI
import Quartz
import AppKit
import FoundationModels
import CoreServices
import PDFKit
import CryptoKit
import os

// MARK: - De stand: mappen, index, bijwerken

@MainActor final class MijnMappenStand: ObservableObject {
  static let gedeeld = MijnMappenStand()
  static let logboek = Logger(subsystem: "eu.kamelo.melo", category: "mijnmappen")

  @Published private(set) var mappen: [URL] = []
  @Published private(set) var stand = MijnMappen.Stand()
  /// Wat Melo nu leest ("Huurovereenkomst.pdf"), of nil.
  @Published private(set) var bezig: String?
  @Published private(set) var laatste: Date?
  @Published private(set) var laatsteVerslag: MijnMappen.Verslag?
  @Published private(set) var wachtOpModel = false

  private(set) var index: MijnMappen.Index?
  private var taak: Task<Void, Never>?
  private var opnieuw = false
  private var kijker: FSEventStreamRef?
  private var gestart = false

  /// -mijnMappenProef <map>: alleen deze map, index in een tijdelijke map, niets bewaard.
  /// Alleen in Debug en toetsen (App Store 2.5.19).
  static var proefMap: URL? = {
#if DEBUG || VOORBEELD
    let a = CommandLine.arguments
    guard let i = a.firstIndex(of: "-mijnMappenProef"), i + 1 < a.count else { return nil }
    return URL(fileURLWithPath: a[i + 1], isDirectory: true).standardizedFileURL
#else
    return nil
#endif
  }()

  /// De proef (-mijnMappenProef): Over jou, gesprekken en de index in een tijdelijke map met een eigen sleutel, zodat niets
  /// van jouw Melo gelezen of veranderd wordt. Vóór alles, in MeloApp.init.
  private static var proefKlaar = false
  static func zetProefKlaar() {
#if DEBUG || VOORBEELD
    guard Proef.alleenMijnMappen, !proefKlaar else { return }
    proefKlaar = true
    let m = FileManager.default.temporaryDirectory.appending(path: "melo-proef-\(ProcessInfo.processInfo.processIdentifier)", directoryHint: .isDirectory)
    try? FileManager.default.createDirectory(at: m, withIntermediateDirectories: true)
    Kluis.map = m
    MeloMap.vasteWortel = m.appending(path: "Melo", directoryHint: .isDirectory)
    let k = SymmetricKey(size: .bits256)
    Kluis.sleutel = { k }; Kluis.vergeetSleutel = {}
#endif
  }

  /// Alleen zoeken op woorden, zonder vectoren, zoals de iPhone onder 8 GB (MijnMappenIPhone.metVectoren). Alleen de toets
  /// zet hem (toets-mijnmappen.swift, WOORDEN=1); de app zelf zoekt op de Mac altijd met EmbeddingGemma.
#if DEBUG || VOORBEELD
  static var alleenWoorden = false
#else
  static let alleenWoorden = false
#endif

  static let bladwijzerSleutel = "mijnMappen.bladwijzers"
  static let laatsteSleutel = "mijnMappen.laatste"

  /// Waar de index staat. In de proef: een tijdelijke map.
  static var indexMap: URL {
    if proefMap != nil { return FileManager.default.temporaryDirectory.appending(path: "melo-mijnmappen-proef-\(ProcessInfo.processInfo.processIdentifier)", directoryHint: .isDirectory) }
    return Kluis.map.appending(path: "MijnMappen", directoryHint: .isDirectory)
  }

  var aan: Bool { !mappen.isEmpty }
  /// Kan er gezocht worden (EmbeddingGemma geladen)?
  var klaarOmTeZoeken: Bool { Gemma.herkenner.inbedder != nil }
  /// Koos je zelf een map (naast de Melo-map)?
  var eigenMappen: Bool { mappen.contains { !isMeloMap($0) } }
  var paden: [String] { mappen.map { $0.standardizedFileURL.path } }

  /// Bij de start van de app: bladwijzers openen, index openen, bijwerken en gaan meekijken.
  func start() {
    guard !gestart else { return }
    gestart = true
    MijnMappen.leesBeeld = { await Documenten.herken($0) }
    if let p = Self.proefMap { mappen = [p] + (MeloMap.vasteWortel.map { [$0] } ?? []) }
    else {
      var oud = false
      mappen = ((UserDefaults.standard.array(forKey: Self.bladwijzerSleutel) as? [Data]) ?? []).compactMap { d in
        var verouderd = false
        guard let u = try? URL(resolvingBookmarkData: d, options: [.withSecurityScope], relativeTo: nil, bookmarkDataIsStale: &verouderd) else { return nil }
        if verouderd { oud = true }
        _ = u.startAccessingSecurityScopedResource()
        return u
      }
      if oud { bewaarBladwijzers() }
      laatste = UserDefaults.standard.object(forKey: Self.laatsteSleutel) as? Date
      // De Melo-map staat er altijd in, bovenaan (MeloMap.swift).
      if let m = MeloMap.wortel, FileManager.default.fileExists(atPath: m.path) { mappen.removeAll { $0.standardizedFileURL.path == m.standardizedFileURL.path }; mappen.insert(m, at: 0) }
    }
    guard aan else { return }
    werkBij()
  }

  /// Een of meer mappen kiezen (NSOpenPanel).
  func kies() {
    let p = NSOpenPanel()
    p.canChooseDirectories = true; p.canChooseFiles = false; p.allowsMultipleSelection = true
    p.prompt = L("Kies", "Choose")
    p.message = L("Melo leest wat in deze mappen staat, alleen op deze Mac.", "Melo reads what's in these folders, only on this Mac.")
    guard p.runModal() == .OK else { return }
    voegToe(p.urls)
  }

  func voegToe(_ urls: [URL]) {
    for u in urls where !paden.contains(u.standardizedFileURL.path) {
      _ = u.startAccessingSecurityScopedResource()
      mappen.append(u)
    }
    bewaarBladwijzers()
    werkBij()
  }

  /// Is dit de Melo-map (die blijft altijd in de lijst)?
  func isMeloMap(_ u: URL) -> Bool { MeloMap.wortel.map { $0.standardizedFileURL.path == u.standardizedFileURL.path } ?? false }

  func haalWeg(_ u: URL) {
    guard !isMeloMap(u) else { return }
    mappen.removeAll { $0.standardizedFileURL.path == u.standardizedFileURL.path }
    u.stopAccessingSecurityScopedResource()
    bewaarBladwijzers()
    werkBij()   // haalt de bestanden uit die map uit de index
  }

  /// Alles weg en opnieuw lezen.
  func bouwOpnieuw() {
    Task {
      taak?.cancel(); await taak?.value
      await index?.wis()
      werkBij()
    }
  }

  private func bewaarBladwijzers() {
    guard Self.proefMap == nil else { return }
    let d = mappen.filter { !isMeloMap($0) }.compactMap { try? $0.bookmarkData(options: [.withSecurityScope, .securityScopeAllowOnlyReadAccess], includingResourceValuesForKeys: nil, relativeTo: nil) }
    UserDefaults.standard.set(d, forKey: Self.bladwijzerSleutel)
    kijk()
  }

  /// De index openen (één keer). Nil als EmbeddingGemma er (nog) niet is.
  func geopend() async -> MijnMappen.Index? {
    if let index { return index }
    let map = Self.indexMap
    try? FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
    var m = map
    var w = URLResourceValues(); w.isExcludedFromBackup = true
    try? m.setResourceValues(w)
    let inbed: MijnMappen.Inbedder = { zinnen in
      guard let c = await MainActor.run(body: { Gemma.herkenner.inbedder }) else { return [] }
      return await MijnMappen.inbed(zinnen, c)
    }
    do {
      index = try MijnMappen.Index(pad: map.appending(path: "index.sqlite"), inbed: Self.alleenWoorden ? nil : inbed, sleutel: Kluis.sleutel())
    } catch {
      Self.logboek.error("index openen mislukt: \(String(describing: error), privacy: .public)")
    }
    return index
  }

  /// Bijwerken op de achtergrond, met lage prioriteit. Loopt het al, dan daarna nog één keer.
  func werkBij() {
    if taak != nil { opnieuw = true; return }
    taak = Task(priority: .background) { [weak self] in
      guard let self else { return }
      // EmbeddingGemma moet er zijn (Herkenner, altijd aan): ophalen en laden zoals de app dat al doet.
      Gemma.herkenner.start()
      while Gemma.herkenner.staat != .klaar {
        self.wachtOpModel = true
        if case .fout = Gemma.herkenner.staat { break }
        try? await Task.sleep(for: .seconds(1))
        if Task.isCancelled { break }
      }
      self.wachtOpModel = false
      if let index = await self.geopend(), Gemma.herkenner.staat == .klaar {
        let mappen = self.mappen
        let v = await Task.detached(priority: .background) {
          await index.werkBij(mappen: mappen, voortgang: { naam in Task { @MainActor in MijnMappenStand.gedeeld.bezig = naam } })
        }.value
        self.laatsteVerslag = v
        self.laatste = Date()
        if Self.proefMap == nil { UserDefaults.standard.set(self.laatste, forKey: Self.laatsteSleutel) }
        self.stand = await index.stand()
        Self.logboek.notice("bijgewerkt: \(v.gelezen) gelezen, \(v.ongewijzigd) ongewijzigd, \(v.verwijderd) weg, \(v.seconden) s")
      }
      self.bezig = nil
      self.taak = nil
      if self.kijker == nil { self.kijk() }
      if self.opnieuw { self.opnieuw = false; self.werkBij() }
    }
  }

  /// Klaar met bijwerken (voor toetsen en de proef).
  func wachtTotKlaar() async {
    while taak != nil { try? await Task.sleep(for: .milliseconds(100)) }
  }

  // MARK: FSEvents

  /// Meekijken in de gekozen mappen: na een wijziging (2 s rust) bijwerken.
  private func kijk() {
    if let k = kijker { FSEventStreamStop(k); FSEventStreamInvalidate(k); FSEventStreamRelease(k); kijker = nil }
    guard !mappen.isEmpty else { return }
    var ctx = FSEventStreamContext(version: 0, info: nil, retain: nil, release: nil, copyDescription: nil)
    let terug: FSEventStreamCallback = { _, _, _, _, _, _ in
      Task { @MainActor in MijnMappenStand.gedeeld.gewijzigd() }
    }
    guard let k = FSEventStreamCreate(nil, terug, &ctx, paden as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 2.0,
                                      FSEventStreamCreateFlags(kFSEventStreamCreateFlagIgnoreSelf | kFSEventStreamCreateFlagFileEvents)) else { return }
    FSEventStreamSetDispatchQueue(k, DispatchQueue.global(qos: .background))
    FSEventStreamStart(k)
    kijker = k
  }

  private var wachtend: Task<Void, Never>?
  fileprivate func gewijzigd() {
    wachtend?.cancel()
    wachtend = Task { [weak self] in
      try? await Task.sleep(for: .seconds(2))
      if Task.isCancelled { return }
      self?.werkBij()
    }
  }

  /// Ligt dit pad in een gekozen map?
  func mag(_ pad: String) -> Bool {
    let p = URL(fileURLWithPath: pad).standardizedFileURL.path
    return paden.contains { p == $0 || p.hasPrefix($0 + "/") }
  }
}

extension MijnMappen {
  /// EmbeddingGemma uit Gemma.herkenner (dezelfde als Herkenner.swift), of nil als die niet geladen is.
  static func gemmaInbedder() async -> Inbedder? {
    guard let c = await MainActor.run(body: { Gemma.herkenner.inbedder }) else { return nil }
    return { zinnen in await inbed(zinnen, c) }
  }
}

// MARK: - De bron onder het antwoord

struct MappenBronRegel: View {
  let bronnen: [MappenBron]
  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      ForEach(bronnen, id: \.self) { b in
        Button { MappenBronRegel.open(b) } label: {
          Label(b.naam + (b.pagina > 1 ? L(", pagina \(b.pagina)", ", page \(b.pagina)") : ""), systemImage: "doc.text")
            .font(.system(size: 12, weight: .medium)).foregroundStyle(Color.meloBlauw)
        }
        .buttonStyle(.plain)
        .help(L("Open in je map", "Open in your folder"))
      }
    }
  }

  /// Opent het bestand. Een pdf opent in een eigen venster op die pagina (PDFKit); de rest in zijn eigen app.
  @MainActor static func open(_ b: MappenBron) {
    guard MijnMappenStand.gedeeld.mag(b.pad) else { return }
    let u = URL(fileURLWithPath: b.pad)
    // 29 nov: nooit in een andere app; een voorbeeld binnen Melo (Quick Look) als je erop tikt.
    guard u.pathExtension.lowercased() == "pdf", let doc = PDFDocument(url: u) else {
      let ql = QLPreviewView(frame: NSRect(x: 0, y: 0, width: 700, height: 820), style: .normal)!
      ql.previewItem = u as NSURL
      let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 700, height: 820), styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
      w.title = b.naam; w.contentView = ql; w.isReleasedWhenClosed = false; w.center(); w.makeKeyAndOrderFront(nil)
      return
    }
    let v = PDFView()
    v.document = doc; v.autoScales = true; v.displayMode = .singlePageContinuous
    let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 820), styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
    w.title = b.naam + (b.pagina > 1 ? L(" — pagina \(b.pagina)", " — page \(b.pagina)") : "")
    w.contentView = v
    w.isReleasedWhenClosed = false
    w.center()
    w.makeKeyAndOrderFront(nil)
    if let p = doc.page(at: max(0, b.pagina - 1)) { DispatchQueue.main.async { v.go(to: p) } }
    PdfVensters.open.append(w)
  }
}

@MainActor enum PdfVensters { static var open: [NSWindow] = [] }
#endif
