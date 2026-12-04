// Gemma 4 E4B op iPhone en iPad, voor moeilijke vragen (29 okt 2026: "op deze allemaal de E4B zetten" voor de
// toestellen met 8 GB of meer). Apple (of zonder Apple Intelligence hetzelfde model via
// KleinModel.swift) doet het snelle werk; Router.swift stuurt een vraag over recht, contracten, een brief of een lange
// afweging hierheen. Op de Mac 5 van 8 moeilijke vragen goed, Apple 1 van 8 (docs/onderzoek/MOEILIJKE-VRAGEN-2026-10-28.md).
// Dezelfde vaste versie en SHA-256 als Melo voor Mac (Gemma.swift). Eigen map, los van het kleine model: dat ruimt bij het
// ophalen alles in Melo-model op.
// Geheugen: alleen aangeboden als het model binnen de grens van iOS voor deze app past (limiet). Met 8 GB of meer blijft het
// geladen tot iOS om geheugen vraagt. Op een toestel zonder Apple Intelligence gaat het kleine model eruit, E4B erin voor
// die ene vraag, en daarna weer terug. Past het op dat moment niet, dan antwoordt het snelle model.
// Vanzelf (29 okt: "als iemand melo opent ... gebruikt de user eerst apple intelligence. daarna wordt in de achtergrond
// e4b ... gedownload ... de gebruiker hoeft dit niet eens door te hebben"): na het openen, alleen via wifi en met genoeg
// ruimte, zonder scherm. Een moeilijke vraag voordat het klaar is krijgt eerlijk te horen dat het model klaargezet wordt
// (klaarzetten). Wie het in Instellingen wist, krijgt het niet vanzelf terug.
// Proef (Debug): `-haalGrootOp` haalt het meteen op; `-vergeetGrootModel` gooit het weg; `-grootNietZelf` haalt niets vanzelf.
import Foundation
import SwiftUI
import UIKit
import os
import Network
import MLX
import MLXHuggingFace
import MLXLLM
import MLXLMCommon
import Tokenizers

@MainActor final class GrootModel: ObservableObject {
  static let gedeeld = GrootModel()
  nonisolated static let logboek = Logger(subsystem: "eu.kamelo.melo", category: "groot-model")

  nonisolated static let naam = "Gemma 4 E4B"
  // Vaste versie, dezelfde als Melo voor Mac (Gemma.swift, 32 van 32 in Melo's harnas).
  nonisolated static let repo = "mlx-community/gemma-4-e4b-it-4bit"
  nonisolated static let versie = "475b9088d29754a3379866cf5aeb6b41acd313c2"
  nonisolated static let grootte = "5,2 GB"
  nonisolated static let bestanden: [(naam: String, bytes: Int64, sha: String?)] = [
    ("config.json", 6628, nil), ("generation_config.json", 208, nil), ("chat_template.jinja", 17336, nil),
    ("processor_config.json", 1316, nil), ("tokenizer_config.json", 2740, nil), ("model.safetensors.index.json", 240961, nil),
    ("tokenizer.json", 32169626, "cc8d3a0ce36466ccc1278bf987df5f71db1719b9ca6b4118264f45cb627bfe0f"),
    ("model.safetensors", 5146800534, "932b8271fc3fe65adcc78b96c10c6268bbfb13e8f67d1358727c0d6ee97e1eff"),
  ]
  nonisolated static let totaal = bestanden.reduce(Int64(0)) { $0 + $1.bytes }

  /// Wat de app van iOS mag gebruiken (vrij + wat hij al gebruikt): de grens waarop iOS hem sluit. Hangt af van het toestel
  /// en van het extra geheugenrecht; RAM zegt het niet (een iPhone met 8 GB geeft een app zonder dat recht ~3,5 GB).
  nonisolated static let limiet: UInt64 = {
    var info = task_vm_info_data_t()
    var n = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
    let r = withUnsafeMutablePointer(to: &info) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &n) } }
    return UInt64(os_proc_available_memory()) + (r == KERN_SUCCESS ? info.phys_footprint : 0)
  }()
  /// Geladen 4,2 GB (iPad Pro M4, 29 okt; het bestand is 5,15 GB) plus werkgeheugen voor het antwoord en de app zelf.
  /// 30 okt ("sws voor iphone met 8GB memory om te werken het E4B model erop zetten"): eerst 5,8 GB, op het bestand
  /// gerekend; een iPhone met 8 GB geeft Melo met het extra geheugenrecht ~5,5–6 GB en kreeg E4B dan nooit. Past het op het
  /// moment zelf niet (laad, hieronder), dan antwoordt het snelle model.
  nonisolated static let nodig: UInt64 = 5_000_000_000
  /// Alleen waar het model in de grens past; anders niet aanbieden (5 GB ophalen voor niets) en blijft het snelle model.
  /// Alleen toestellen met 8 GB of meer (ruim), ook als de grens van iOS het net zou toelaten. iPhone 14 en ouder, en de
  /// iPhone 15 en 15 Plus (6 GB), krijgen geen eigen model: daar alleen Apple Intelligence, en zonder dat geen chat (1 nov,
  /// De maker: "E2B totaal verwijderen. werkt te slecht", "alle telefoons onder iphone pro geen melo").
  nonisolated static var past: Bool {
#if DEBUG
    // Proef: een toestel met 6 GB op een toestel met 8 GB (31 okt, nalopen): dan geen eigen model en geen chat.
    if CommandLine.arguments.contains("-geenGroot") { return false }
#endif
    return ruim && limiet >= nodig
  }
  /// Met 8 GB of meer blijft het model geladen naast Apple. Minder: om de beurt met het kleine model.
  nonisolated static let ruim = ProcessInfo.processInfo.physicalMemory >= 7_000_000_000

  /// Ophalen mag pas na een tik op "Haal op" in Instellingen, waar de grootte bij staat (App Review 4.2.3(ii), 10 nov 2026;
  /// was standaard aan: vanzelf op wifi). Uit na Wis, weer aan na "Haal op".
  nonisolated static var zelf: Bool {
    get { UserDefaults.standard.object(forKey: "grootModelZelf") as? Bool ?? false }
    set { UserDefaults.standard.set(newValue, forKey: "grootModelZelf") }
  }
  /// Ruimte voor het model plus 2 GB, zodat Melo de iPhone niet volzet.
  nonisolated static var genoegRuimte: Bool {
    let v = try? URL.applicationSupportDirectory.resourceValues(forKeys: [.volumeAvailableCapacityForOpportunisticUsageKey])
    return (v?.volumeAvailableCapacityForOpportunisticUsage ?? 0) > totaal + 2_000_000_000
  }

  @Published private(set) var staat: KleinModel.Staat
  @Published private(set) var nogSeconden: Int?
  private(set) var container: ModelContainer?
  /// Zoals KleinModel.vorige: losgelaten terwijl een antwoord het nog vasthield. Dan dat weer gebruiken, niet nog eens laden.
  private weak var vorige: ModelContainer?
  private var taak: Task<Void, Never>?
  private let netwerk = NWPathMonitor()
  private var netwerkAan = false
  /// Wifi (of kabel), geen mobiele data en geen datalimiet.
  private var wifi = false

  nonisolated static let map: URL = {
    var u = URL.applicationSupportDirectory.appending(path: "Melo-model-groot", directoryHint: .isDirectory)
    try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
    var v = URLResourceValues(); v.isExcludedFromBackup = true; try? u.setResourceValues(v)
    return u.appending(path: "gemma-4-e4b", directoryHint: .isDirectory)
  }()
  nonisolated private static var klaarBestand: URL { map.appending(path: ".klaar-\(versie)") }
  nonisolated static var opgehaald: Bool { FileManager.default.fileExists(atPath: klaarBestand.path) }

  private init() {
#if DEBUG
    if CommandLine.arguments.contains("-vergeetGrootModel") { try? FileManager.default.removeItem(at: Self.map) }
#endif
    staat = Self.opgehaald ? .laden : .nietOpgehaald
    NotificationCenter.default.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { _ in
      MainActor.assumeIsolated { GrootModel.gedeeld.misschienOphalen() }
    }
    NotificationCenter.default.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main) { _ in
      MainActor.assumeIsolated { if os_proc_available_memory() < 300_000_000 { GrootModel.gedeeld.losLaten() } }
    }
  }

  /// Bij het openen van de app: staat het model er, dan de route voor moeilijke vragen klaarzetten (laden pas bij de eerste).
  func start() {
#if DEBUG
    KleinModel.meet("grens voor de app \(Self.limiet / 1_000_000) MB, groot model \(Self.past ? "past" : "past niet")")
    if CommandLine.arguments.contains("-haalGrootOp"), !Self.opgehaald { haalOp(); return }
#endif
    guard Self.past else { return }
    // Zonder Apple Intelligence haalt en laadt KleinModel dit model zelf (KleinModel.groot); niet tegelijk ophalen.
    if KleinModel.groot, KleinModel.eigen(AIStand.nu) { return }
    if Self.opgehaald {
      if staat != .klaar { staat = .laden }
      zetRoute()
      return
    }
#if DEBUG
    if CommandLine.arguments.contains("-grootNietZelf") { return }
#endif
    guard Self.zelf else { return }
    KleinModelRoute.klaarzetten = { GrootModel.gedeeld.zetKlaar() }
    if !netwerkAan {
      netwerkAan = true
      netwerk.pathUpdateHandler = { p in
        let ok = p.status == .satisfied && !p.isExpensive && !p.isConstrained
        Task { @MainActor in GrootModel.gedeeld.wifi = ok; GrootModel.gedeeld.misschienOphalen() }
      }
      netwerk.start(queue: .global(qos: .utility))
    }
    misschienOphalen()
  }

  /// Stil ophalen als alles klopt. Eerst 20 s wachten: de eerste vragen na het openen gaan voor.
  func misschienOphalen() {
    guard Self.past, Self.zelf, !Self.opgehaald, taak == nil, wifi, Self.genoegRuimte else { return }
    Task {
      try? await Task.sleep(for: .seconds(20))
      guard wifi, taak == nil, !Self.opgehaald else { return }
      haalOp(stil: true)
    }
  }

  /// Een moeilijke vraag terwijl het model er nog niet is: op wifi meteen beginnen (niet de 20 s wachten), en de zin terug.
  func zetKlaar() -> String? {
    if Self.zelf, wifi, taak == nil, !Self.opgehaald, Self.genoegRuimte { haalOp(stil: true) }
    return melding
  }

  /// Wat een moeilijke vraag te horen krijgt zolang het model er nog niet is (daarna antwoordt het snelle model).
  var melding: String? {
    guard !Self.opgehaald else { return nil }
    let toestel = UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone"
    if case .ophalen = staat, let s = nogSeconden {
      let m = max(1, (s + 59) / 60)
      return L("Voor dit soort vragen word ik slimmer (nog ongeveer \(m) min). Tot dan doe ik mijn best.",
               "For questions like this I’m getting smarter (about \(m) min left). Until then I’ll do my best.",
               "Für solche Fragen werde ich gerade klüger (noch etwa \(m) Min.). Bis dahin tue ich mein Bestes.")
    }
    if case .ophalen = staat {
      return L("Voor dit soort vragen word ik slimmer. Tot dan doe ik mijn best.",
               "For questions like this I’m getting smarter. Until then I’ll do my best.",
               "Für solche Fragen werde ich gerade klüger. Bis dahin tue ich mein Bestes.")
    }
    guard Self.zelf else {
      return L("Voor dit soort vragen kan ik slimmer worden: Instellingen › Melo slimmer maken. Tot dan doe ik mijn best.",
               "For questions like this I can get smarter: Settings › Make Melo smarter. Until then I’ll do my best.",
               "Für solche Fragen kann ich klüger werden: Einstellungen › Melo klüger machen. Bis dahin tue ich mein Bestes.")
    }
    guard Self.genoegRuimte else { return nil }
    return L("Voor dit soort vragen word ik slimmer zodra je op wifi bent. Tot dan doe ik mijn best.",
             "For questions like this I’ll get smarter once you’re on Wi-Fi. Until then I’ll do my best.",
             "Für solche Fragen werde ich klüger, sobald du im WLAN bist. Bis dahin tue ich mein Bestes.")
  }

  private func zetRoute() {
    KleinModelRoute.klaarzetten = nil
    // Altijd: het gesprek houdt de sessie van het grote model niet vast (ronde 3, 15 nov: op 8 GB telde de iPhone als ruim,
    // de sessie bleef staan en het kleine model laadde ernaast; iOS stopte de app). Na elk antwoord gaat het grote model los.
    KleinModelRoute.zwaarAlleen = true
    KleinModelRoute.zwaar = { instructies, tools in
      guard let c = await GrootModel.gedeeld.voorVraag() else { return nil }
      return KleineSessie(c, instructies: instructies, tools: tools, naam: GrootModel.naam)
    }
    KleinModelRoute.naZwaar = { GrootModel.gedeeld.naAntwoord() }
  }

  /// Het model voor één vraag: geladen als het er al is, anders nu laden (op 6 GB eerst het kleine model eruit).
  func voorVraag() async -> ModelContainer? {
    // Eén wissel tegelijk (GrootGeheugen.ModelWissel): niet door een naAntwoord of terugNaLezen heen.
    await ModelWissel.gedeeld.beurt { await self.voorVraagInWissel() }
  }
  private func voorVraagInWissel() async -> ModelContainer? {
    // Scherm uit (spraakgesprek, af-schermuit 8 nov): iOS laat een app in de achtergrond geen GPU-werk doen, dus MLX faalt.
    // Dan het snelle model van Apple, dat in de achtergrond wel mag (docs/melo-ios/SPRAAK-SCHERM-UIT.md, B12 en B13).
    if UIApplication.shared.applicationState == .background {
      KleinModel.meet("groot model: achtergrond, het snelle model")
      return nil
    }
    // Al geladen: wat er sindsdien bijkwam (het kleine model, Phi, EmbeddingGemma) eerst weer los.
    if let c = container ?? vorige {
      let r = await GrootGeheugen.maakRuimte([KleinLos(), HulpLos(Hulpmodel.wiskunde, "phi"), HulpLos(Hulpmodel.herkenner, "embeddinggemma")],
                                             nodig: 0, beschikbaar: { UInt64(os_proc_available_memory()) }, pogingen: 0) { _ in }
      losVoorGroot += r.losgelaten
      if container == nil { container = c; staat = .klaar }
      return c
    }
    // Zonder Apple Intelligence is het snelle model hier al E4B (KleinModel.groot): dat, niet een tweede kopie.
    if KleinModel.groot, KleinModel.eigen(AIStand.nu) { return KleinModel.gedeeld.container }
    guard Self.opgehaald else { return nil }
    // Nooit naast een ander model (GrootGeheugen, 15 nov: iOS sloot Melo op een iPhone met 8 GB): eerst het kleine model, Phi
    // en EmbeddingGemma los, wachten tot het geheugen echt vrij is, en alleen laden als het model plus een marge past.
    // Anders het snelle model: liever een gewoon antwoord dan dat iOS de app sluit.
    let r = await GrootGeheugen.maakRuimte([KleinLos(), HulpLos(Hulpmodel.wiskunde, "phi"), HulpLos(Hulpmodel.herkenner, "embeddinggemma")],
                                           nodig: Self.nodig, beschikbaar: { UInt64(os_proc_available_memory()) }) { _ in
      MLX.Memory.clearCache(); try? await Task.sleep(for: .milliseconds(100))
    }
    losVoorGroot = r.losgelaten
    guard r.mag else {
      KleinModel.meet("groot model past nu niet (losgelaten: \(r.losgelaten.joined(separator: ", ")))")
      naAntwoord()
      return nil
    }
    laad()
    while staat == .laden, taak != nil { try? await Task.sleep(for: .milliseconds(100)) }
    KleinModel.meet("groot model na laden")
    return container
  }

  // MARK: ophalen

  /// `stil`: vanzelf op de achtergrond (alleen wifi, het scherm mag uit, bij een fout gewoon later opnieuw). Anders: de
  /// gebruiker tikte "Haal op".
  func haalOp(stil: Bool = false) {
    guard taak == nil, Self.past else { return }
    if !stil { Self.zelf = true }
    if Self.opgehaald { zetRoute(); staat = .laden; return }
    staat = .ophalen(0)
    if !stil { UIApplication.shared.isIdleTimerDisabled = true }
    let achtergrond = UIApplication.shared.beginBackgroundTask(withName: "Melo-groot-model")
    taak = Task {
      defer { if !stil { UIApplication.shared.isIdleTimerDisabled = false }; UIApplication.shared.endBackgroundTask(achtergrond) }
      do {
        try FileManager.default.createDirectory(at: Self.map, withIntermediateDirectories: true)
        voortgang = [:]; begin = Date(); nogSeconden = nil
        for b in Self.bestanden {
          let doel = Self.map.appending(path: b.naam)
          if let a = try? FileManager.default.attributesOfItem(atPath: doel.path)[.size] as? Int64, a == b.bytes { meld(b.naam, a); continue }
          let url = URL(string: "https://huggingface.co/\(Self.repo)/resolve/\(Self.versie)/\(b.naam)")!
          try await haal(url, naar: doel, naam: b.naam, bytes: b.bytes, alleenWifi: stil)
        }
        for b in Self.bestanden {
          let doel = Self.map.appending(path: b.naam)
          guard (try? FileManager.default.attributesOfItem(atPath: doel.path)[.size] as? Int64) == b.bytes else { throw URLError(.cannotDecodeContentData) }
          if let sha = b.sha, try await KleinModel.sha256(doel) != sha { try? FileManager.default.removeItem(at: doel); throw URLError(.cannotDecodeContentData) }
        }
        FileManager.default.createFile(atPath: Self.klaarBestand.path, contents: nil)
        Self.logboek.notice("opgehaald in \(Date().timeIntervalSince(self.begin), privacy: .public) s")
        taak = nil
        staat = .laden
        zetRoute()
      } catch {
        Self.logboek.error("ophalen mislukt: \(error.localizedDescription, privacy: .public)")
        taak = nil
        // Vanzelf: geen foutmelding; de stukken blijven staan en het gaat verder bij de volgende wifi of het volgende openen.
        if stil { staat = .nietOpgehaald; return }
        staat = .fout(L("Ophalen lukte niet. Check je wifi en probeer het opnieuw.", "Download failed. Check your Wi-Fi and try again.", "Laden hat nicht geklappt. Prüf dein WLAN und versuch es noch einmal."))
      }
    }
  }

  private var voortgang: [String: Int64] = [:]
  private var begin = Date()
  private func meld(_ naam: String, _ n: Int64) {
    voortgang[naam] = n
    let binnen = voortgang.values.reduce(0, +), deel = Double(binnen) / Double(Self.totaal)
    let duur = Date().timeIntervalSince(begin)
    if duur > 3, binnen > 0 { nogSeconden = Int(duur / deel * (1 - deel)) }
    if case .ophalen(let oud) = staat, deel - oud >= 0.002 || deel >= 1 { staat = .ophalen(min(deel, 1)) }
  }

  /// Zoals KleinModel.haal: in 8 stukken tegelijk, met hervatten.
  private func haal(_ url: URL, naar doel: URL, naam: String, bytes: Int64, alleenWifi: Bool) async throws {
    let stukken = bytes > 50_000_000 ? 8 : 1, maat = (bytes + Int64(stukken) - 1) / Int64(stukken)
    var per = [Int64](repeating: 0, count: stukken)
    let melden: @MainActor (Int, Int64) -> Void = { i, n in per[i] = n; self.meld(naam, per.reduce(0, +)) }
    try await withThrowingTaskGroup(of: Void.self) { groep in
      for i in 0..<stukken {
        let van = Int64(i) * maat, tot = min(bytes, van + maat) - 1
        let stuk = doel.appendingPathExtension("deel\(i)")
        if let a = try? FileManager.default.attributesOfItem(atPath: stuk.path)[.size] as? Int64, a == tot - van + 1 { melden(i, a); continue }
        var vraag = URLRequest(url: url)
        if stukken > 1 { vraag.setValue("bytes=\(van)-\(tot)", forHTTPHeaderField: "Range") }
        if alleenWifi { vraag.allowsExpensiveNetworkAccess = false; vraag.allowsConstrainedNetworkAccess = false }
        groep.addTask { try await KleinModel.haalStuk(vraag, naar: stuk) { n in Task { @MainActor in melden(i, n) } } }
      }
      try await groep.waitForAll()
    }
    let nieuw = URL(filePath: doel.path + ".nieuw")
    FileManager.default.createFile(atPath: nieuw.path, contents: nil)
    let uit = try FileHandle(forWritingTo: nieuw)
    for i in 0..<stukken {
      let stuk = doel.appendingPathExtension("deel\(i)"), lees = try FileHandle(forReadingFrom: stuk)
      // Elk blok meteen opruimen (autoreleasepool): anders bleef alles staan tot het eind, en had Melo bij het samenvoegen van
      // E4B 5,2 GB in gebruik (Jetsam-rapport iPhone 15 Pro, 31 okt; meting op de Mac: 2.702 MB zonder, 23 MB met).
      while try autoreleasepool(invoking: { () throws -> Bool in
        guard let blok = try lees.read(upToCount: 8 << 20), !blok.isEmpty else { return false }
        try uit.write(contentsOf: blok); return true
      }) {}
      try lees.close(); try? FileManager.default.removeItem(at: stuk)
    }
    try uit.close()
    try? FileManager.default.removeItem(at: doel)
    try FileManager.default.moveItem(at: nieuw, to: doel)
  }

  // MARK: laden, loslaten, wissen

  func laad() {
    guard Self.opgehaald, container == nil, taak == nil else { return }
    staat = .laden
    taak = Task {
      // Ruimer dan het kleine model (3,4 GB): het grote model neemt zelf al ruim 5 GB (met het extra geheugenrecht).
      MLX.Memory.cacheLimit = 64 * 1024 * 1024
      MLX.Memory.memoryLimit = Int(max(3_400_000_000, Double(os_proc_available_memory()) - 400_000_000))
      let begin = Date()
      do {
        let c = try await LLMModelFactory.shared.loadContainer(from: Self.map, using: #huggingFaceTokenizerLoader())
        // Alleen de A14 (iPhone 12, 6 GB) gaf de GPU-fout bij heel kleine lagen; op nieuwere chips kost uitpakken alleen geheugen.
        if !Self.ruim { await KleinModel.pakKleineLagenUit(c) }
        container = c
        staat = .klaar
        Self.logboek.notice("geladen in \(Date().timeIntervalSince(begin), privacy: .public) s")
      } catch {
        Self.logboek.error("laden mislukt: \(String(describing: error), privacy: .public)")
        staat = .fout(L("Dat lukte niet. Probeer het opnieuw.", "That didn’t work. Try again.", "Das hat nicht geklappt. Versuch es noch einmal."))
      }
      taak = nil
    }
  }

  /// Wat voor dit model plaats maakte (GrootGeheugen). Na het antwoord: het grote model los en het kleine terug; Phi en
  /// EmbeddingGemma laden zelf weer als ze nodig zijn.
  private var losVoorGroot: [String] = []
  func naAntwoord() {
    // Meteen na elk antwoord, niet pas als het nodig is (ronde 3, 15 nov): het grote model echt los, dan het kleine terug. In
    // één wissel, zodat de volgende vraag pas daarna het grote model weer vraagt.
    losVoorGroot = []
    Task {
      await ModelWissel.gedeeld.beurt {
        await self.laatVrij()
        await KleinModel.gedeeld.herlaad()
      }
    }
  }

  /// Los en wachten tot het echt weg is: geen verwijzing meer (de zwakke `vorige` is nil) en MLX bijna leeg. Houdt nog iets
  /// het model vast (een sessie in het gesprek), dan laat het gesprek zijn sessies los en wacht hij nog eens.
  func laatVrij() async {
    guard taak == nil, container != nil || vorige != nil else { return }
    losLaten()
    let vrij: () async -> Bool = {
      await GrootGeheugen.wachtTotVrij(weg: { self.vorige == nil }, actief: { UInt64(MLX.Memory.activeMemory) }, grens: Self.restGrens,
                                       pogingen: 30) { _ in MLX.Memory.clearCache(); try? await Task.sleep(for: .milliseconds(100)) }
    }
    var ok = await vrij()
    // Alleen als er geen antwoord loopt (ModelRij vrij): anders zou het gesprek midden in een antwoord zijn sessie verliezen.
    if !ok, await ModelRij.gedeeld.probeer() {
      KleinModelRoute.losgelaten?(); vorige = nil
      ok = await vrij()
      await ModelRij.gedeeld.geef()
    }
    KleinModel.meet(ok ? "groot model echt los" : "groot model nog niet helemaal los")
  }
  /// Wat MLX nog actief mag hebben als het grote model weg is (EmbeddingGemma en wat cache).
  nonisolated static let restGrens: UInt64 = 900_000_000

  func losLaten() {
    guard container != nil, taak == nil else { return }
    vorige = container
    container = nil
    MLX.Memory.clearCache()
    staat = Self.opgehaald ? .laden : .nietOpgehaald
    Self.logboek.notice("losgelaten")
  }

  /// Het model van dit toestel halen (5,2 GB terug).
  func wis() {
    taak?.cancel(); taak = nil; container = nil
    KleinModelRoute.zwaar = nil; KleinModelRoute.naZwaar = nil; KleinModelRoute.zwaarAlleen = false; KleinModelRoute.klaarzetten = nil
    Self.zelf = false
    try? FileManager.default.removeItem(at: Self.map)
    staat = .nietOpgehaald
  }
}

/// De modellen die voor het grote model plaats maken (GrootGeheugen).
@MainActor private final class KleinLos: Losbaar {
  let naam = "klein"
  func laatLos() async -> Bool { await KleinModel.gedeeld.losVoorLezen() }
}
@MainActor private final class HulpLos: Losbaar {
  let model: Hulpmodel, naam: String
  init(_ m: Hulpmodel, _ n: String) { model = m; naam = n }
  func laatLos() async -> Bool {
    guard model.container != nil || model.inbedder != nil else { return false }
    model.losLaten()
    return model.container == nil && model.inbedder == nil
  }
}
