// Mijn mappen op de iPhone (11 nov 2026, stap 3): Melo zoekt in de Melo-map (Bestanden › Op mijn iPhone › Melo), in mappen die
// jij kiest uit Bestanden, en in Mijn papieren. Alles op de iPhone. Zoekmotor: App/MijnMappen.swift; bij je vraag en de tools:
// App/MijnMappenChat.swift (beide gelijk aan melo-mac).
// - Mappen kiezen met de map-kiezer van Bestanden; de app onthoudt een bladwijzer en opent die met
//   startAccessingSecurityScopedResource.
// - Index in Application Support/MijnMappen, niet in de back-up. Bestandsbeveiliging "tot de eerste ontgrendeling", zodat
//   bijwerken aan de lader kan terwijl de iPhone op slot is. De tekst staat niet apart versleuteld (geen sleutel van Over jou
//   op de iPhone); de bescherming is die van iOS, zoals bij Mijn papieren.
// - Bijwerken als de app opent, en 's nachts aan de lader (BGProcessingTask eu.kamelo.melo.mijnmappen).
// - EmbeddingGemma alleen op toestellen met 8 GB of meer. Kleiner: alleen zoeken op woorden (en de AI van Apple).
import SwiftUI
import BackgroundTasks
import FoundationModels
import os
import PDFKit
import QuickLook
#if canImport(MLXLLM)
import MLXEmbedders
#endif

@MainActor final class MijnMappenStand: ObservableObject {
  static let gedeeld = MijnMappenStand()
  nonisolated static let logboek = Logger(subsystem: "eu.kamelo.melo", category: "mijnmappen")
  nonisolated static let taakID = "eu.kamelo.melo.mijnmappen"

  @Published private(set) var mappen: [URL] = []
  @Published private(set) var stand = MijnMappen.Stand()
  @Published private(set) var bezig: String?
  @Published private(set) var laatste: Date?
  private(set) var index: MijnMappen.Index?
  private var taak: Task<Void, Never>?
  private var opnieuw = false
  private var gestart = false
  private var iCloudRondes = 0

  static let bladwijzerSleutel = "mijnMappen.bladwijzers"
  static let laatsteSleutel = "mijnMappen.laatste"

  /// EmbeddingGemma alleen met 8 GB of meer (iPhone 15 Pro en nieuwer); anders alleen woorden.
  nonisolated static var metVectoren: Bool { ProcessInfo.processInfo.physicalMemory >= 7_500_000_000 }

  var aan: Bool { !mappen.isEmpty }
  var paden: [String] { mappen.map { $0.standardizedFileURL.path } }
  var eigenMappen: Bool { mappen.contains { !isMeloMap($0) } }
  var klaarOmTeZoeken: Bool { !Self.metVectoren || Hulpmodel.herkenner.inbedder != nil }
  func isMeloMap(_ u: URL) -> Bool { MeloMap.wortel.map { $0.standardizedFileURL.path == u.standardizedFileURL.path } ?? false }
  func mag(_ pad: String) -> Bool {
    if pad.hasPrefix("los://") { return true }
    let p = URL(fileURLWithPath: pad).standardizedFileURL.path
    return paden.contains { p == $0 || p.hasPrefix($0 + "/") }
  }

  /// Bij de start van de app: de Melo-map, bladwijzers openen en bijwerken.
  func start() {
    guard !gestart else { return }
    gestart = true
    MijnMappen.leesBeeld = { await Documenten.tekst(uit: $0, data: nil) }
    _ = try? MeloMap.maakKlaar()
    var lijst: [URL] = MeloMap.wortel.map { [$0] } ?? []
    var oud = false
    for d in (UserDefaults.standard.array(forKey: Self.bladwijzerSleutel) as? [Data]) ?? [] {
      var verouderd = false
      guard let u = try? URL(resolvingBookmarkData: d, options: [], relativeTo: nil, bookmarkDataIsStale: &verouderd) else { oud = true; continue }
      if verouderd { oud = true }
      _ = u.startAccessingSecurityScopedResource()
      lijst.append(u)
    }
    mappen = lijst
    if oud { bewaarBladwijzers() }
    laatste = UserDefaults.standard.object(forKey: Self.laatsteSleutel) as? Date
    werkBij()
  }

  /// Uit de map-kiezer van Bestanden (.fileImporter met .folder).
  func voegToe(_ urls: [URL]) {
    for u in urls where !paden.contains(u.standardizedFileURL.path) {
      _ = u.startAccessingSecurityScopedResource()
      mappen.append(u)
    }
    bewaarBladwijzers()
    werkBij()
  }

  func haalWeg(_ u: URL) {
    guard !isMeloMap(u) else { return }
    mappen.removeAll { $0.standardizedFileURL.path == u.standardizedFileURL.path }
    u.stopAccessingSecurityScopedResource()
    bewaarBladwijzers()
    werkBij()
  }

  func bouwOpnieuw() {
    Task {
      taak?.cancel(); await taak?.value
      await index?.wis()
      werkBij()
    }
  }

  private func bewaarBladwijzers() {
    let d = mappen.filter { !isMeloMap($0) }.compactMap { try? $0.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) }
    UserDefaults.standard.set(d, forKey: Self.bladwijzerSleutel)
  }

  /// De index openen (één keer).
  func geopend() async -> MijnMappen.Index? {
    if let index { return index }
    var map = URL.applicationSupportDirectory.appending(path: "MijnMappen", directoryHint: .isDirectory)
    try? FileManager.default.createDirectory(at: map, withIntermediateDirectories: true,
                                             attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication])
    var w = URLResourceValues(); w.isExcludedFromBackup = true
    try? map.setResourceValues(w)
    var inbed: MijnMappen.Inbedder? = nil
#if canImport(MLXLLM)
    if Self.metVectoren {
      inbed = { zinnen in
        guard let c = await MainActor.run(body: { Hulpmodel.herkenner.inbedder }) else { return [] }
        return await MijnMappen.inbed(zinnen, c)
      }
    }
#endif
    do { index = try MijnMappen.Index(pad: map.appending(path: "index.sqlite"), inbed: inbed) }
    catch { Self.logboek.error("index openen mislukt: \(String(describing: error), privacy: .public)") }
    return index
  }

  /// Bijwerken: de mappen, en Mijn papieren als losse stukken. Loopt het al, dan daarna nog één keer.
  func werkBij(klaar: (@Sendable () -> Void)? = nil) {
    if taak != nil { opnieuw = true; klaar?(); return }
    taak = Task(priority: .background) { [weak self] in
      guard let self else { return }
      // Met vectoren: eerst EmbeddingGemma (altijd aan; op een toestel met 8 GB+). Lukt laden niet, dan later opnieuw.
      if Self.metVectoren, !(await Hulpmodel.herkenner.geladen(binnen: 30)) {
        self.taak = nil; klaar?(); return
      }
      if let index = await self.geopend() {
        let mappen = self.mappen
        let v = await Task.detached(priority: .background) {
          await index.werkBij(mappen: mappen, voortgang: { naam in Task { @MainActor in MijnMappenStand.gedeeld.bezig = naam } })
        }.value
        // Mijn papieren (App/Papieren.swift) in dezelfde index: zoeken is gratis, bewaren blijft zoals het is.
        let papieren = Papieren.gedeeld.lijst.map { p in
          (sleutel: "los://papieren/\(p.id)/\(p.naam)", gewijzigd: p.datum.timeIntervalSince1970,
           paginas: [MijnMappen.Pagina(nummer: 1, regels: Papieren.gedeeld.tekst(van: p.id).components(separatedBy: .newlines).map { (p.naam, $0) })])
        }
        _ = await index.werkBijLos(voorvoegsel: "los://papieren/", papieren)
        self.laatste = Date()
        UserDefaults.standard.set(self.laatste, forKey: Self.laatsteSleutel)
        self.stand = await index.stand()
        Self.logboek.notice("bijgewerkt: \(v.gelezen) gelezen, \(v.ongewijzigd) ongewijzigd, \(v.verwijderd) weg, \(v.uitICloud) uit iCloud")
        // Bestanden die iCloud nu ophaalt: over een minuut nog een ronde, zolang de app open is (anders 's nachts aan de lader).
        // Hooguit vijf keer achter elkaar (geen netwerk: dan niet blijven proberen).
        self.iCloudRondes = v.uitICloud > 0 ? self.iCloudRondes + 1 : 0
        if v.uitICloud > 0, self.iCloudRondes <= 5 {
          Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(60))
            self?.werkBij()
          }
        }
      }
      self.bezig = nil
      self.taak = nil
      klaar?()
      if self.opnieuw { self.opnieuw = false; self.werkBij() }
    }
  }

  // MARK: aan de lader

  /// Bij de start van de app (vóór het einde van didFinishLaunching): de taak aanmelden.
  nonisolated static func meldTaakAan() {
    BGTaskScheduler.shared.register(forTaskWithIdentifier: taakID, using: nil) { t in
      guard let taak = t as? BGProcessingTask else { t.setTaskCompleted(success: false); return }
      // BGTask is niet Sendable; iOS roept dit op de hoofdthread aan (using: nil), dus doorgeven naar de MainActor kan veilig.
      nonisolated(unsafe) let t = taak
      Task { @MainActor in
        t.expirationHandler = { Task { @MainActor in MijnMappenStand.gedeeld.taak?.cancel() } }
        MijnMappenStand.gedeeld.start()
        MijnMappenStand.gedeeld.werkBij { t.setTaskCompleted(success: true) }
        plan()
      }
    }
  }

  /// Volgende keer bijwerken: aan de lader, zonder netwerk.
  nonisolated static func plan() {
    let r = BGProcessingTaskRequest(identifier: taakID)
    r.requiresExternalPower = true
    r.requiresNetworkConnectivity = false
    r.earliestBeginDate = Date(timeIntervalSinceNow: 6 * 3600)
    try? BGTaskScheduler.shared.submit(r)
  }
}

// MARK: - Wat Melo maakt komt in de Melo-map

enum MeloMapBewaar {
  @discardableResult static func bestand(_ url: URL, titel: String? = nil) -> URL? { try? MeloMap.kopieer(url, titel: titel) }
  @discardableResult static func plaatje(_ url: URL, onderwerp: String) -> URL? { try? MeloMap.kopieer(url, titel: onderwerp, vak: .plaatjes) }
}

/// Tools die in de Melo-map schrijven (maken, zonder vraag). Niet in een beurt met tekst uit een bestand of je mappen
/// (`MijnMappenBeurt.onvertrouwd`), en alleen op Gemma: de AI van Apple krijgt alleen zoeken.
enum MeloMapTools {
  static let schrijf: Set<String> = ["maak_bestand", "maak_map"]
  static func tools() -> [any Tool] { MeloMap.wortel == nil ? [] : [MaakBestandTool(), MaakMapTool()] }
  static func relatief(_ u: URL) -> String {
    guard let w = MeloMap.wortel?.standardizedFileURL.path else { return u.lastPathComponent }
    let p = u.standardizedFileURL.path
    return p.hasPrefix(w + "/") ? String(p.dropFirst(w.count + 1)) : u.lastPathComponent
  }
}

/// Zat er in deze beurt tekst uit een bestand (Mijn mappen, een bijlage)? Chat zet het per vraag; de schrijftools weigeren dan.
@MainActor enum MijnMappenBeurt {
  /// Gezet door Chat.verder per vraag. Las het model in deze beurt zelf een bestand (MijnMappenToolLog), dan ook onvertrouwd.
  static var vlag = false
  static var onvertrouwd: Bool {
    get { vlag || !MijnMappenToolLog.treffers.isEmpty }
    set { vlag = newValue }
  }
  nonisolated static let weiger = "Not in this answer: it contains text from a file, so Melo doesn't write files now. Answer without it; the user can ask again in their own words."
}

struct MaakBestandTool: Tool {
  let name = "maak_bestand"
  let description = "Makes a new file in the user's Melo folder (Files › On My iPhone › Melo): a document (Word), pdf, presentation (PowerPoint), spreadsheet (Excel) or note. Never overwrites."
  @Generable struct Arguments {
    @Guide(description: "A short, readable title, like 'Brief aan de verhuurder'")
    var titel: String
    @Guide(description: "document, pdf, presentatie, spreadsheet or notitie")
    var soort: String
    @Guide(description: "The full content: for a presentation one heading per slide with points under it; for a spreadsheet rows with | between the columns")
    var inhoud: String
  }
  func call(arguments: Arguments) async throws -> String {
    if await MijnMappenBeurt.onvertrouwd { return MijnMappenBeurt.weiger }
    let s: Bestanden.Soort
    switch arguments.soort.lowercased() {
    case "pdf": s = .pdf
    case "presentatie", "presentation", "slides": s = .presentatie
    case "spreadsheet", "excel", "tabel": s = .excel
    case "notitie", "note", "markdown", "md": s = .markdown
    default: s = .word
    }
    do {
      let f = try Bestanden.maak(s, tekst: arguments.inhoud, titel: arguments.titel)
      let u = try MeloMap.kopieer(f.url, titel: arguments.titel)
      return "Saved in the user's Melo folder as \(MeloMapTools.relatief(u)). Tell the user in one sentence where it is."
    } catch { return "Melo couldn't save this file. Tell the user it didn't work." }
  }
}

struct MaakMapTool: Tool {
  let name = "maak_map"
  let description = "Makes a folder inside one of the fixed parts of the user's Melo folder (documenten, presentaties, spreadsheets, notities, plaatjes, bewaard). One level deep."
  @Generable struct Arguments {
    @Guide(description: "The name of the new folder")
    var naam: String
    @Guide(description: "documenten, presentaties, spreadsheets, notities, plaatjes or bewaard")
    var in_vak: String
  }
  func call(arguments: Arguments) async throws -> String {
    if await MijnMappenBeurt.onvertrouwd { return MijnMappenBeurt.weiger }
    let vak = MeloMap.Vak.allCases.first { $0.rawValue == arguments.in_vak.lowercased() || $0.naam(MeloMap.taal).lowercased() == arguments.in_vak.lowercased() } ?? .documenten
    guard let u = try? MeloMap.maakMap(arguments.naam, in: vak) else { return "That folder name isn't allowed. Melo only makes folders inside the Melo folder." }
    return "Made the folder \(MeloMapTools.relatief(u))."
  }
}

// MARK: - De bron onder het antwoord

/// Bestand en pagina onder het antwoord; tik opent het (pdf op die pagina).
struct MappenBronRegel: View {
  let bronnen: [MappenBron]
  @State private var open: MappenBron?
  /// Groeien (15 nov, App/Groei.swift): wat je aantikt groeit uit tot het scherm dat opengaat.
  @Namespace private var groei
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      ForEach(bronnen, id: \.self) { b in
        Button { if !b.pad.hasPrefix("los://") { open = b } } label: {
          Label(b.naam + (b.pagina > 1 ? L(", pagina \(b.pagina)", ", page \(b.pagina)") : ""), systemImage: b.pad.hasPrefix("los://") ? "tray.full" : "doc.text")
            .font(.footnote.weight(.medium)).foregroundStyle(.blue).lineLimit(1)
        }
        .buttonStyle(.plain)
        .groeiBron(b, in: groei, hoek: 8)
      }
    }
    .sheet(item: Binding(get: { open.map { BronBlad(bron: $0) } }, set: { if $0 == nil { open = nil } })) { b in
      NavigationStack {
        BronBekijken(bron: b.bron)
          .navigationTitle(b.bron.naam).navigationBarTitleDisplayMode(.inline)
          .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("Klaar", "Done")) { open = nil } } }
      }
      .groeitUit(b.bron, in: groei)
    }
  }
  struct BronBlad: Identifiable { let bron: MappenBron; var id: String { bron.pad + "#\(bron.pagina)" } }
}

/// Een pdf op de pagina (PDFKit), ander bestand met Snelle weergave.
struct BronBekijken: UIViewControllerRepresentable {
  let bron: MappenBron
  func makeUIViewController(context: Context) -> UIViewController {
    let u = URL(fileURLWithPath: bron.pad)
    if u.pathExtension.lowercased() == "pdf", let doc = PDFDocument(url: u) {
      let v = PDFView(); v.document = doc; v.autoScales = true
      if let p = doc.page(at: max(0, bron.pagina - 1)) { DispatchQueue.main.async { v.go(to: p) } }
      let c = UIViewController(); c.view = v; return c
    }
    let q = QLPreviewController(); let d = Bron(url: u); q.dataSource = d
    objc_setAssociatedObject(q, "bron", d, .OBJC_ASSOCIATION_RETAIN)
    return q
  }
  func updateUIViewController(_ c: UIViewController, context: Context) {}
  final class Bron: NSObject, QLPreviewControllerDataSource {
    let url: URL
    init(url: URL) { self.url = url }
    func numberOfPreviewItems(in c: QLPreviewController) -> Int { 1 }
    func previewController(_ c: QLPreviewController, previewItemAt i: Int) -> QLPreviewItem { url as NSURL }
  }
}
