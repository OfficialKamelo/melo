// Melo's eigen model op de iPhone (28 okt 2026), als Apple Intelligence er niet is of niet aan staat: Gemma 4 E4B van Google,
// via MLX, dezelfde bestanden als GrootModel.swift. Alleen op toestellen met 8 GB of meer (GrootModel.past).
// 1 nov ("E2B totaal verwijderen. werkt te slecht", "alle telefoons onder iphone pro geen melo", "kwaliteit
// waarborgen"): Gemma 4 E2B voor iPhones met 6 GB is eruit. Een iPhone zonder Apple Intelligence en zonder ruimte voor E4B
// krijgt geen chat, alleen het toetsenbord dat waarschuwt. Oude metingen van E2B: KLEIN-MODEL.md.
// Eén tik haalt het model op bij Hugging Face (vaste versie, SHA-256 nagekeken); daarna draait alles op de iPhone en gaat
// er niets meer naar buiten. Zelfde instructies, Over jou en vangnet als met Apple (Gedeeld/Sessie.swift). Plannen, de agenda
// en rekenen roept de app zelf aan als hij de vraag herkent (zoals Gemma.swift in melo-mac).
// Niet in het toetsenbord en Deel met Melo: daar is te weinig geheugen.
// Proef: `-geenAI toestel` doet alsof Apple Intelligence ontbreekt, `-vergeetKleinModel` gooit het model weg (Debug).
import Foundation
import UserNotifications
import FoundationModels
import SwiftUI
import UIKit
import CryptoKit
import EventKit
import os
import HuggingFace
import MLX
import MLXHuggingFace
import MLXLLM
import MLXLMCommon
import MLXNN
import Tokenizers

@MainActor final class KleinModel: ObservableObject {
  static let gedeeld = KleinModel()
  nonisolated static let logboek = Logger(subsystem: "eu.kamelo.melo", category: "klein-model")

  enum Staat: Equatable { case nietOpgehaald, ophalen(Double), laden, klaar, fout(String) }

  /// Altijd Gemma 4 E4B, ook zonder Apple Intelligence (31 okt, iPhone 15 Pro zonder Apple Intelligence: "hij moet wel
  /// meteen E4B hierop zetten"). Zelfde bestanden en map als GrootModel: het model staat er één keer, en GrootModel.voorVraag
  /// geeft dit model terug in plaats van het nog eens te laden. Blijft als naam staan voor de plekken die erop letten.
  nonisolated static let groot = true
  /// Antwoordt Melo met zijn eigen model in plaats van Apple? Waar E4B past, als Apple Intelligence ontbreekt, uit staat of
  /// nog binnenkomt (31 okt: "moet je niet hoeven aan te zetten … of google E4B").
  nonisolated static func eigen(_ ai: AIStand) -> Bool { past && ai != .klaar }
  nonisolated static let naam = GrootModel.naam
  nonisolated static let repo = GrootModel.repo
  nonisolated static let versie = GrootModel.versie
  nonisolated static let grootte = GrootModel.grootte
  nonisolated static let bestanden = GrootModel.bestanden
  nonisolated static let totaal = GrootModel.totaal

  /// Past het op deze iPhone? Alleen waar E4B past (8 GB of meer). Daaronder geen eigen model meer (1 nov): E2B was te zwak.
  nonisolated static var past: Bool { GrootModel.past }

  @Published private(set) var staat: Staat
  @Published private(set) var nogSeconden: Int?
  private(set) var container: ModelContainer?
  /// Het losgelaten model, zolang iets het nog vasthoudt (een gesprek, een antwoord dat nog loopt). Dan geeft loslaten geen
  /// geheugen terug, en zette opnieuw laden het er een tweede keer naast (~6 GB): iOS sluit de app (testers, 31 okt).
  private weak var vorige: ModelContainer?
  private var taak: Task<Void, Never>?

  nonisolated static let map: URL = GrootModel.map
  nonisolated private static var klaarBestand: URL { map.appending(path: ".klaar-\(versie)") }
  nonisolated static var opgehaald: Bool { FileManager.default.fileExists(atPath: klaarBestand.path) }
  /// Was het model hier al eens klaar? Dan geen kaart meer bij het laden na het openen (28 okt: "dat moet gwn 1x zo
  /// zijn daarna nooit meer").
  nonisolated static var ooitGeladen: Bool {
    get { UserDefaults.standard.bool(forKey: "kleinModelOoitGeladen") }
    set { UserDefaults.standard.set(newValue, forKey: "kleinModelOoitGeladen") }
  }

  private init() {
#if DEBUG
    if CommandLine.arguments.contains("-vergeetKleinModel") { try? FileManager.default.removeItem(at: Self.map.deletingLastPathComponent()) }
    // -haalKleinOp: meteen ophalen, zonder tik op de kaart (nalopen 31 okt: ophalen, hervatten en samenvoegen op een toestel).
    if CommandLine.arguments.contains("-haalKleinOp"), !Self.opgehaald { Task { @MainActor in KleinModel.gedeeld.haalOp() } }
#endif
    staat = Self.opgehaald ? .laden : .nietOpgehaald
    // Weinig geheugen (andere apps open): het model loslaten in plaats van dat iOS de app sluit. Bij de volgende vraag
    // laadt Melo het opnieuw (een paar seconden).
    // Alleen als het echt krap wordt: op de iPhone 12 kwam bij elke vraag een waarschuwing met nog ~330 MB vrij, en dan laadde
    // Melo het model telkens opnieuw (3 tot 5 s per vraag, toets 28 okt).
    NotificationCenter.default.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main) { _ in
      MainActor.assumeIsolated {
        MLX.Memory.clearCache()
        if os_proc_available_memory() < 150_000_000 { KleinModel.gedeeld.losLaten() }
      }
    }
  }

  /// Bij het openen van de chat: is het model er, dan alvast laden.
  func start() { if Self.opgehaald { laad() } }

  /// Een foto of document lezen (Vision) past niet naast het model: met het model geladen had een iPhone 12 Pro Max nog
  /// ~340 MB vrij (28 okt), en bij een foto met "zet in mijn agenda" sloot iOS de app (signal 9, 29 okt). Dus eerst
  /// los, dan lezen, dan weer laden (~3 s). Geeft terug of het model losgelaten is.
  func losVoorLezen() async -> Bool {
    guard container != nil, taak == nil else { return false }
    losLaten()
    try? await Task.sleep(for: .milliseconds(150))
    MLX.Memory.clearCache()
    Self.meet("losgelaten voor lezen")
    return true
  }
  /// Weer laden na het lezen, en wachten tot het model er is.
  func terugNaLezen() async {
    await ModelWissel.gedeeld.beurt { await self.herlaad() }
  }
  /// Binnen een wissel (GrootModel.naAntwoord): eerst het grote model echt los, dan dit laden.
  func herlaad() async {
    await GrootModel.gedeeld.laatVrij()
    // Niet laden zolang het oude model nog in het geheugen zit: dan staat het er twee keer in.
    for _ in 0..<20 where MLX.Memory.activeMemory > 500_000_000 { MLX.Memory.clearCache(); try? await Task.sleep(for: .milliseconds(100)) }
    laad()
    while staat == .laden { try? await Task.sleep(for: .milliseconds(100)) }
    Self.meet("weer geladen")
  }

  /// Proef (Debug): het vrije geheugen per stap in Caches/klein-geheugen.txt, op te halen met devicectl. Een app die iOS
  /// sluit, verliest zijn print-regels; dit bestand blijft.
  nonisolated static func meet(_ waar: String) {
#if DEBUG
    // De simulator heeft geen Metal voor MLX: daar zou het vragen naar het MLX-geheugen de app laten vallen (29 okt).
#if targetEnvironment(simulator)
    let mlx = 0
#else
    let mlx = MLX.Memory.activeMemory / 1_000_000
#endif
    // De piek van de hele app tot nu toe (phys_footprint_peak): zo is te zien of samenvoegen of nakijken veel geheugen nam.
    var info = task_vm_info_data_t()
    var n = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
    let ok = withUnsafeMutablePointer(to: &info) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &n) } }
    let piek = ok == KERN_SUCCESS ? Int(info.ledger_phys_footprint_peak / 1_000_000) : -1
    let regel = String(format: "%@ %@: vrij %d MB, MLX actief %d MB, piek app %d MB\n", Date().formatted(date: .omitted, time: .standard), waar,
                       os_proc_available_memory() / 1_000_000, mlx, piek)
    print("[klein] " + regel, terminator: "")
    let url = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appending(path: "klein-geheugen.txt")
    if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(Data(regel.utf8)); try? h.close() }
    else { try? Data(regel.utf8).write(to: url) }
#endif
  }

  // MARK: ophalen

  /// Het ophalen loopt door als je Melo sluit of van app wisselt (iOS nam de klus aan). Anders: laat Melo even open.
  @Published private(set) var looptDoor = false
  /// Je begon met ophalen en het is nog niet af (23 nov): bij de volgende opening gaat Melo vanzelf verder.
  nonisolated static let begonnenSleutel = "kleinModel.ophalenBegonnen"
  nonisolated static var halverwege: Bool { UserDefaults.standard.bool(forKey: begonnenSleutel) && !opgehaald }

  func haalOp() {
    guard taak == nil else { return }
    if Self.opgehaald { laad(); return }
    staat = .ophalen(0)
    UserDefaults.standard.set(true, forKey: Self.begonnenSleutel)
    UIApplication.shared.isIdleTimerDisabled = true   // scherm aan: ophalen stopt als de app lang op de achtergrond staat
    let achtergrond = UIApplication.shared.beginBackgroundTask(withName: "Melo-model")
    taak = Task {
      defer { UIApplication.shared.isIdleTimerDisabled = false; UIApplication.shared.endBackgroundTask(achtergrond) }
      do {
        // Een eerder model (Gemma 3n van de proef van 17 okt) weg: niets ongebruikts op de iPhone.
        let ouder = Self.map.deletingLastPathComponent()
        for oud in (try? FileManager.default.contentsOfDirectory(at: ouder, includingPropertiesForKeys: nil)) ?? [] where oud.lastPathComponent != Self.map.lastPathComponent {
          try? FileManager.default.removeItem(at: oud)
        }
        try FileManager.default.createDirectory(at: Self.map, withIntermediateDirectories: true)
        voortgang = [:]; begin = Date(); nogSeconden = nil
        for b in Self.bestanden {
          let doel = Self.map.appending(path: b.naam)
          if let a = try? FileManager.default.attributesOfItem(atPath: doel.path)[.size] as? Int64, a == b.bytes { meld(b.naam, a); continue }
          let url = URL(string: "https://huggingface.co/\(Self.repo)/resolve/\(Self.versie)/\(b.naam)")!
          try await haal(url, naar: doel, naam: b.naam, bytes: b.bytes)
        }
        Self.meet("opgehaald en samengevoegd")
        try await Self.kijkNa()
        Self.meet("nagekeken")
        FileManager.default.createFile(atPath: Self.klaarBestand.path, contents: nil)
        Self.logboek.notice("opgehaald in \(Date().timeIntervalSince(self.begin), privacy: .public) s")
        UserDefaults.standard.removeObject(forKey: Self.begonnenSleutel)
        taak = nil
        looptDoor = false
        await Self.meldKlaar()
        // Op de achtergrond niet laden (de GPU mag daar niet zomaar): pas als je Melo weer opent.
        if UIApplication.shared.applicationState == .background { laadAlsJeTerugBent() } else { laad() }
      } catch {
        looptDoor = false
        Self.logboek.error("ophalen mislukt: \(error.localizedDescription, privacy: .public)")
        taak = nil
        staat = .fout(L("Ophalen lukte niet. Check je wifi en probeer het opnieuw.", "Download failed. Check your Wi-Fi and try again.", "Laden hat nicht geklappt. Prüf dein WLAN und versuch es noch einmal."))
      }
    }
    // Je mag Melo sluiten (23 nov, bord "Op weg naar offline"): iOS laat het ophalen doorlopen, met zijn eigen voortgang.
    if let t = taak {
      looptDoor = Doorwerken.meld(.ophalen, titel: L("Melo komt op je iPhone", "Melo is moving to your iPhone", "Melo kommt auf dein iPhone"), taak: t) { [weak self] in
        if case .ophalen(let d)? = self?.staat { return Int(d * 1000) }
        return 1000
      }
    }
  }

  private func laadAlsJeTerugBent() {
    Task { @MainActor in
      for await _ in NotificationCenter.default.notifications(named: UIApplication.didBecomeActiveNotification).map({ _ in () }) { break }
      laad()
    }
  }

  /// "Ik meld me als ik klaar ben": één melding, alleen als Meldingen al aan staat en Melo niet vooraan is. Anders zie je het
  /// bij de volgende opening.
  static func meldKlaar() async {
    guard UIApplication.shared.applicationState != .active,
          await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .authorized else { return }
    let m = UNMutableNotificationContent()
    m.title = L("Melo is klaar", "Melo is ready", "Melo ist bereit")
    m.body = L("Ik werk nu ook zonder internet.", "I now work without the internet too.", "Ich funktioniere jetzt auch ohne Internet.")
    m.sound = .default
    try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "modelKlaar", content: m, trigger: nil))
  }

  /// Staat elk bestand er, in de goede grootte? Snel (geen SHA): voor na een mislukte keer laden.
  nonisolated static var bestandenHeel: Bool {
    bestanden.allSatisfy { b in (try? FileManager.default.attributesOfItem(atPath: map.appending(path: b.naam).path)[.size] as? Int64) == b.bytes }
  }

  /// Grootte van alles, SHA-256 van het model en de tokenizer. Klopt het niet, dan weg (de volgende tik haalt het opnieuw).
  nonisolated static func kijkNa() async throws {
    for b in bestanden {
      let doel = map.appending(path: b.naam)
      guard (try? FileManager.default.attributesOfItem(atPath: doel.path)[.size] as? Int64) == b.bytes else { throw URLError(.cannotDecodeContentData) }
      if let sha = b.sha, try await sha256(doel) != sha {
        try? FileManager.default.removeItem(at: doel)
        logboek.error("SHA-256 klopt niet: \(b.naam, privacy: .public)")
        throw URLError(.cannotDecodeContentData)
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

  /// In stukken van 8 tegelijk (één verbinding haalde op de iPhone ~16 MB/s, meerdere 2–3× zoveel), met hervatten: een
  /// stuk dat er al helemaal staat, wordt niet opnieuw opgehaald.
  private func haal(_ url: URL, naar doel: URL, naam: String, bytes: Int64) async throws {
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
        groep.addTask { try await Self.haalStuk(vraag, naar: stuk) { n in Task { @MainActor in melden(i, n) } } }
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

  /// Hervat waar het vorige keer stopte (31 okt): eerst maakte dit het `.bezig`-bestand bij elke start weer leeg. Een stuk van
  /// E4B is ~650 MB; ging de app dicht voordat een stuk af was, dan begon het ophalen opnieuw (iPhone 15 Pro: 1 GB binnen,
  /// na het openen weer 0, en iOS meldde "disk writes" voor Melo).
  nonisolated static func haalStuk(_ vraag: URLRequest, naar doel: URL, voortgang: @escaping @Sendable (Int64) -> Void) async throws {
    let bezig = URL(filePath: doel.path + ".bezig")
    let origineel = vraag
    var vraag = vraag, al = (try? FileManager.default.attributesOfItem(atPath: bezig.path)[.size] as? Int64) ?? 0
    if al > 0 {
      let delen = vraag.value(forHTTPHeaderField: "Range")?.dropFirst(6).split(separator: "-") ?? []
      if delen.count == 2, let van = Int64(delen[0]), let tot = Int64(delen[1]) {
        // Helemaal binnen, alleen nog niet hernoemd.
        if van + al > tot { try? FileManager.default.removeItem(at: doel); try FileManager.default.moveItem(at: bezig, to: doel); voortgang(al); return }
        vraag.setValue("bytes=\(van + al)-\(tot)", forHTTPHeaderField: "Range")
      } else {
        vraag.setValue("bytes=\(al)-", forHTTPHeaderField: "Range")
      }
    }
    let (bytes, antwoord) = try await URLSession.shared.bytes(for: vraag)
    guard let h = antwoord as? HTTPURLResponse else { throw URLError(.badServerResponse) }
    // 416: wat er stond klopt niet met de server; weggooien en opnieuw.
    if al > 0, h.statusCode == 416 { try? FileManager.default.removeItem(at: bezig); return try await haalStuk(origineel, naar: doel, voortgang: voortgang) }
    guard (200...299).contains(h.statusCode) else { throw URLError(.badServerResponse) }
    // Geen 206: de server stuurt alles vanaf het begin, dus ook vanaf het begin schrijven.
    if al > 0, h.statusCode != 206 { al = 0 }
    if al == 0 { FileManager.default.createFile(atPath: bezig.path, contents: nil) }
    let uit = try FileHandle(forWritingTo: bezig)
    try uit.seekToEnd()
    var buffer = Data(); buffer.reserveCapacity(1 << 20); var n: Int64 = al
    voortgang(n)
    for try await b in bytes {
      buffer.append(b)
      if buffer.count >= 1 << 20 { try uit.write(contentsOf: buffer); n += Int64(buffer.count); buffer.removeAll(keepingCapacity: true); voortgang(n) }
    }
    try uit.write(contentsOf: buffer); n += Int64(buffer.count); voortgang(n)
    try uit.close()
    try? FileManager.default.removeItem(at: doel)
    try FileManager.default.moveItem(atPath: doel.path + ".bezig", toPath: doel.path)
  }

  nonisolated static func sha256(_ u: URL) async throws -> String {
    try await Task.detached(priority: .utility) {
      var h = SHA256(); let f = try FileHandle(forReadingFrom: u)
      // Zie het samenvoegen in haal: elk blok meteen opruimen, anders 2,7 tot 5 GB in gebruik bij het nakijken.
      while try autoreleasepool(invoking: { () throws -> Bool in
        guard let blok = try f.read(upToCount: 16 << 20), !blok.isEmpty else { return false }
        h.update(data: blok); return true
      }) {}
      try f.close()
      return h.finalize().map { String(format: "%02x", $0) }.joined()
    }.value
  }

  // MARK: laden, loslaten, wissen

  func laad() {
    guard Self.opgehaald, container == nil, taak == nil else { return }
    // Nooit naast het grote model (GrootGeheugen, 15 nov): dat eerst los.
    GrootModel.gedeeld.losLaten()
    // Nog in het geheugen (zie `vorige`): dat model weer gebruiken in plaats van een tweede kopie te laden.
    if let v = vorige { gebruik(v); Self.logboek.notice("losgelaten model weer in gebruik"); return }
    staat = .laden
#if DEBUG
    print(String(format: "[klein] laden begint, vrij %d MB", os_proc_available_memory() / 1_000_000))
#endif
    taak = Task {
      // Nooit naast het grote model: wachten tot dat echt weg is (ronde 3, 15 nov), niet alleen losgelaten.
      await GrootModel.gedeeld.laatVrij()
      // Grenzen voor de iPhone: de rest van de app heeft ook geheugen nodig (proef 17 okt: iOS sloot de app bij 3,3 GB).
      MLX.Memory.cacheLimit = 64 * 1024 * 1024
      // E4B neemt zelf al ruim 4 GB: dezelfde grens als GrootModel.laad.
      MLX.Memory.memoryLimit = Int(max(3_400_000_000, Double(os_proc_available_memory()) - 400_000_000))
      let begin = Date()
      do {
        let c = try await LLMModelFactory.shared.loadContainer(from: Self.map, using: #huggingFaceTokenizerLoader())
#if DEBUG
        print(String(format: "[klein] gewichten geladen, vrij %d MB, MLX actief %d MB", os_proc_available_memory() / 1_000_000, MLX.Memory.activeMemory / 1_000_000))
#endif
        gebruik(c)
        Self.logboek.notice("geladen in \(Date().timeIntervalSince(begin), privacy: .public) s")
#if DEBUG
        print(String(format: "[klein] geladen in %.1f s, vrij %d MB", Date().timeIntervalSince(begin), os_proc_available_memory() / 1_000_000))
#endif
      } catch {
        Self.logboek.error("laden mislukt: \(String(describing: error), privacy: .public)")
        // Staan alle bestanden er nog in de goede grootte (audit 18 nov), dan was het iets van dit moment (weinig geheugen,
        // de app ging naar de achtergrond): het model blijft, en een tik laadt opnieuw. Eerst ging het "klaar"-teken altijd
        // weg, en dan volgde een controle van 4,8 GB.
        if Self.bestandenHeel {
          staat = .fout(L("Dat lukte niet. Probeer het opnieuw.", "That didn’t work. Try again.", "Das hat nicht geklappt. Versuch es noch einmal."))
        } else {
          staat = .fout(L("Dat lukte niet. Tik op Probeer opnieuw.", "That didn’t work. Tap Try again.", "Das hat nicht geklappt. Tippe auf Erneut versuchen."))
          try? FileManager.default.removeItem(at: Self.klaarBestand)
        }
      }
      taak = nil
    }
  }

  /// De GPU van de A14 (iPhone 12) gaf een "GPU Address Fault" bij de 4-bit-vermenigvuldiging met heel kleine lagen
  /// (proef 17 okt met Gemma 3n: laurel, per_layer_projection). Gemma 4 heeft dezelfde soort lagen (per_layer_input_gate,
  /// per_layer_projection, 256 breed). Die pakken we na het laden uit naar gewone getallen (~100 MB extra).
  static func pakKleineLagenUit(_ c: ModelContainer) async {
    await c.perform { (model: any LanguageModel, _: any MLXLMCommon.Tokenizer) in
      guard let m = model as? Module else { return }
      var nieuw: [(String, Module)] = []
      for (pad, laag) in m.leafModules().flattened() {
        guard let q = laag as? QuantizedLinear else { continue }
        let uit = q.weight.dim(0), in_ = q.weight.dim(1) * 32 / q.bits
        guard min(uit, in_) <= 256 else { continue }
        let w = dequantized(q.weight, scales: q.scales, biases: q.biases, groupSize: q.groupSize, bits: q.bits, mode: q.mode)
        eval(w)
        nieuw.append((pad, Linear(weight: w, bias: q.bias)))
      }
      if !nieuw.isEmpty { m.update(modules: ModuleChildren.unflattened(nieuw)) }
      logboek.notice("uitgepakt: \(nieuw.count, privacy: .public) kleine lagen")
    }
  }

  private func gebruik(_ c: ModelContainer) {
    container = c
    staat = .klaar
    Self.ooitGeladen = true
    KleinModelRoute.maak = { instructies, tools in
      guard let c = KleinModel.gedeeld.container else { return nil }
      return KleineSessie(c, instructies: instructies, tools: tools)
    }
    // Gedicteerde tekst netjes maken (Gedeeld/Opschonen.swift) als Apple's model er niet is: met dit model, alleen zolang het
    // geladen is. Kort, zonder denken, temperatuur 0.
    Opschonen.eigenModel = { instructies, tekst in
      guard let c = await MainActor.run(body: { KleinModel.gedeeld.container }) else { return nil }
      let s = ChatSession(c, instructions: instructies, generateParameters: ZuinigGeheugen.parameters(maxTokens: 200, temperature: 0, prefillStepSize: 128),
                          additionalContext: KleineSessie.zonderDenken)
      return try? await s.respond(to: tekst)
    }
  }

  /// Bij weinig geheugen: het model los; de volgende vraag laadt het opnieuw.
  func losLaten() {
    guard container != nil, taak == nil else { return }
    vorige = container
    container = nil; KleinModelRoute.maak = nil
    SnelMotor.vergeet()   // grammatica en prefixcache van de snelle takenmotor (App/SnelMotor.swift) ook los
    // Het gesprek laat zijn sessie los; anders houdt die het model vast en komt er niets vrij.
    KleinModelRoute.losgelaten?()
    MLX.Memory.clearCache()
    staat = Self.opgehaald ? .laden : .nietOpgehaald
    Self.logboek.notice("losgelaten (weinig geheugen)")
  }

  /// Het model van deze iPhone halen.
  func wis() {
    taak?.cancel(); taak = nil; container = nil; KleinModelRoute.maak = nil
    SnelMotor.vergeet()
    UserDefaults.standard.removeObject(forKey: Self.begonnenSleutel); looptDoor = false
    try? FileManager.default.removeItem(at: Self.map)
    staat = .nietOpgehaald
  }
}

// ModelRij (één antwoord tegelijk op de GPU) staat sinds 15 nov in Gedeeld/ModelRij.swift, met een toets.

// MARK: - De sessie: Melo's instructies op het kleine model

/// Zoals een LanguageModelSession van Apple, op het kleine model: dezelfde instructies, zonder tools in het model. Herkent
/// de app een plan-, agenda- of rekenvraag, dan roept de app de echte tool zelf aan en krijgt het model de uitkomst.
final class KleineSessie: KleineAI, @unchecked Sendable {
  private let sessie: ChatSession
  private let container: ModelContainer
  private let tools: [any FoundationModels.Tool]
  /// Wat het model zelf niet zag: een vraag die de app beantwoordde (agenda, verdelen, rekening, rekenen) of die op een
  /// agendakaart eindigde. Die gaat bij de volgende vraag mee; anders wist het model niet waar het over ging (iPhone 15 Pro,
  /// 31 okt: foto van een uitnodiging → kaart, dan "Waar is het feest van Sanne?" → "op [datum] in [locatie]").
  private let nietGezien = OSAllocatedUnfairLock<String?>(initialState: nil)

  init(_ container: ModelContainer, instructies: String, tools: [any FoundationModels.Tool], naam: String = KleinModel.naam) {
    self.container = container; self.tools = tools
    // De regels van Melo zeggen "je draait op het kleine AI-model van Apple"; hier is dat Gemma 4 E4B.
    let waar = instructies
      .replacingOccurrences(of: "het kleine AI-model van Apple dat op deze iPhone staat", with: "\(naam), een open model van Google dat op dit toestel staat")
      .replacingOccurrences(of: "Apple's small AI model on this iPhone", with: "\(naam), an open model by Google on this device")
      .replacingOccurrences(of: "dem kleinen KI-Modell von Apple, das auf diesem iPhone ist", with: "\(naam), einem offenen Modell von Google auf diesem Gerät")
    sessie = ChatSession(container, instructions: KleineSessie.vooraf + waar + KleineSessie.extra + KleineSessie.extraGroot,
                         generateParameters: ZuinigGeheugen.parameters(maxTokens: 600, temperature: 0.4, prefillStepSize: 256),
                         additionalContext: KleineSessie.zonderDenken)
  }

  /// Wat het kleine model extra nodig had (toets op de iPhone, 28 okt): het noemde zichzelf "Gemma 4 van Google DeepMind".
  /// De regel voor brieven gaat sinds 29 okt alleen mee als er een bijlage is (MeloRegels.briefAanwijzing): in de vaste
  /// instructies las het model hem op "hi melo" als antwoord voor.
  static let vooraf = "Your name is Melo. You are Melo, made by Kamelo. Never say you are Gemma, Google or a language model.\n\n"
  /// Alleen voor het grotere model (moeilijke vragen, iPad-toets 29 okt): de KLM-klacht werd uitleg hoe je een brief schrijft,
  /// en bij de proeftijd verzon het een regel ("dringende reden nodig").
  static let extraGroot = "\n\nAsked to write a letter, email or complaint: write the whole text right away, ready to send, with [fill-in fields] for what you don't know. Don't explain how to write it.\nLaw, contracts and money: state a rule only if you are sure it applies in the user's country (the Netherlands unless they say otherwise). If you are not sure, say so in one sentence and say where to check (in the Netherlands: Het Juridisch Loket). Never invent a rule."
  static let extra = "\n\nYou run on this iPhone. You cannot open apps, send messages or change anything yourself: the app does that with cards the user taps."

  /// Zegt het model toch dat het Gemma of een taalmodel van Google is, dan de ware zin over Melo.
  static let andereNaam = try! NSRegularExpression(pattern: #"\b(ik ben|i am|i'm|ich bin)\b.{0,30}\b(gemma|google|deepmind|taalmodel|language model|sprachmodell)\b"#, options: [.caseInsensitive])
  static func alsMelo(_ t: String) -> String {
    guard andereNaam.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil else { return t }
    return L("Ik ben Melo, van Kamelo. Ik draai hier op je iPhone, met een eigen model van Google (\(KleinModel.naam)). Wat kan ik voor je doen?",
             "I’m Melo, by Kamelo. I run here on your iPhone, with my own model by Google (\(KleinModel.naam)). What can I do for you?",
             "Ich bin Melo, von Kamelo. Ich laufe hier auf deinem iPhone, mit einem eigenen Modell von Google (\(KleinModel.naam)). Was kann ich für dich tun?")
  }

  /// Zonder denkstappen: sneller (zoals op de Mac).
  static let zonderDenken: [String: any Sendable] = ["enable_thinking": false]

  #if DEBUG
  static let log = ProcessInfo.processInfo.environment["KLEIN_LOG"] != nil || CommandLine.arguments.contains("-kleinLog")
  #else
  static let log = false // geen verborgen debugschakelaar in een winkelbouw (App Store 2.5.19)
  #endif

  private func tool(_ naam: String) -> (any FoundationModels.Tool)? { tools.first { $0.name == naam } }

  func stroom(_ prompt: String, maxTokens: Int?, temperatuur: Double?) -> AsyncThrowingStream<String, Error> {
    if let temperatuur { sessie.generateParameters.temperature = Float(temperatuur) }
    // Alleen naar de vraag zelf kijken, niet naar de aanwijzingen die Gesprek eromheen zet.
    let vraag = KleineSessie.vraagUit(prompt)
    let r = NSRange(vraag.startIndex..., in: vraag)
    // "Wat heb ik vandaag in mijn agenda?" is lezen, geen plannen: dat werd een afspraak met de vraag als titel (iPhone-run 29 okt).
    let leest = KleineSessie.watStaat.firstMatch(in: vraag, range: r) != nil && vraag.range(of: #"agenda|kalender|calendar|planning|afspraken|termine"#, options: [.regularExpression, .caseInsensitive]) != nil
    let isAgenda = tool("agenda") != nil && (leest || Plannen.agendaVraag.firstMatch(in: vraag, range: r) != nil || KleineSessie.ookAgenda.firstMatch(in: vraag, range: r) != nil)
    let isPlan = !isAgenda && tool("plan") != nil && Plannen.planVraag.firstMatch(in: vraag, range: r) != nil
    // Een kloktijd is geen som: "nee, maak er 15:00 van" en "als het hier 15:00 is…" gingen naar de rekenroute ("Dat kon ik
    // niet uitrekenen", één keer met de interne zin erbij; review 30 okt). ":" als deelteken ("84:6") blijft een som.
    let zonderTijd = KleineSessie.kloktijd.stringByReplacingMatches(in: vraag, range: r, withTemplate: "tijd")
    let isReken = tool("reken") != nil && Rekenen.heeftGetal(zonderTijd)
      && KleineSessie.rekenVraag.firstMatch(in: zonderTijd, range: NSRange(zonderTijd.startIndex..., in: zonderTijd)) != nil
    let isZoek = !isAgenda && !isPlan && !isReken && tool("zoek") != nil && KleineSessie.zoekVraag.firstMatch(in: vraag, range: r) != nil
    // Wat de app zelf beter kan dan dit kleine model (iPhone-run 29 okt): de agenda van één dag voorlezen, rekenen, een
    // geldbedrag verdelen, en bij een rekening bedrag, termijn, rekening en kenmerk bovenaan.
    let eenDag = isAgenda ? KleineSessie.eenDag(vraag) : nil
    let vrij = isAgenda && eenDag == nil && KleineSessie.vrijVraag.firstMatch(in: vraag, range: r) != nil
    let verdeeld = isPlan ? nil : KleineSessie.verdeel(vraag)
    let bericht = !isAgenda && !isPlan && KleineSessie.schrijfBericht.firstMatch(in: vraag, range: r) != nil
    let taal = MeloTaal.nu.rawValue
    let rekening = !isAgenda && !isPlan && vraag.count > 120 ? Betalen.lees(vraag) : nil
    let terug = !isAgenda && !isPlan && rekening == nil && vraag.count > 120 ? Betalen.teruggave(vraag) : nil
    // Een bericht kort: het model schreef drie opties met uitleg en "Ik hoop dat dit je helpt!".
    // Bij een rekening staat het belangrijkste al in de kop: daaronder twee zinnen (het model herhaalde alles in een "analyse").
    sessie.generateParameters.maxTokens = bericht ? 160 : rekening != nil ? 110 : min(maxTokens ?? 600, 900)
    let s = Bak(sessie)
    let eerder = nietGezien.withLock { v in defer { v = nil }; return v }
    return AsyncThrowingStream { c in
      let t = Task {
        // Eén antwoord tegelijk op de GPU (ModelRij); vulPlanIn, zoekTerm en schrijfSom vallen binnen deze beurt.
        await ModelRij.gedeeld.neem()
        defer { Task { await ModelRij.gedeeld.geef() } }
        // Gestopt terwijl dit antwoord op zijn beurt wachtte: niet alsnog uitrekenen (de volgende vraag zou erop wachten).
        if Task.isCancelled { c.finish(throwing: CancellationError()); return }
        // Niet voorop (achtergrond, scherm op slot): geen GPU-werk beginnen (MLXVeilig, crash 15 nov 23:45).
        if MLXVeilig.nietVoorop { c.yield(MLXVeilig.pauzeZin); c.finish(); return }
        _ = MLXVeilig.neemFout()
        var tot = ""
        // Kreeg het model deze vraag niet zelf (zie nietGezien), dan bij de volgende vraag de vraag en wat de app antwoordde.
        var modelZag = false, vanApp = ""
        defer {
          if !modelZag {
            func kort(_ t: String, _ n: Int) -> String { t.count > n ? String(t.prefix(n)) + "…" : t }
            // Gewone gespreksregels in de taal van de vraag, zoals de context voor het grotere model (MeloGesprek.stroom).
            let vraagDeel = prompt.components(separatedBy: "\n\n").filter { !$0.hasPrefix("(Aanwijzing") && !$0.hasPrefix("(Note") && !$0.hasPrefix("(Hinweis") }.joined(separator: "\n")
            let regel = L("Eerder in dit gesprek:", "Earlier in this chat:", "Früher in diesem Gespräch:") + "\n" + L("Gebruiker: ", "User: ", "Nutzer: ") + kort(vraagDeel, 1200)
              + (vanApp.isEmpty ? "" : "\nMelo: " + kort(vanApp, 400)) + "\n\n"
            self.nietGezien.withLock { $0 = regel }
          }
        }
        func vanDeApp(_ t: String) { vanApp = t; c.yield(t); c.finish() }
        do {
          if let d = eenDag, let tekst = try? await KleineSessie.dagInAgenda(d) { vanDeApp(tekst); return }
          if vrij, let tekst = try? await KleineSessie.vrijeTijd(minuten: KleineSessie.minuten(in: vraag) ?? 60, alleen: Plannen.dagInVraag(vraag)) { vanDeApp(tekst); return }
          // Een rekening met afzender of onderwerp: de kop en die regel, zonder model (dat schreef "De afzender heeft de afzender…").
          if let g = rekening, let van = KleineSessie.afzender(vraag) { vanDeApp(Betalen.kop(g, taal: taal) + "\n\n" + van); return }
          if let v = verdeeld { vanDeApp(v); return }
          if isReken, let som = await self.schrijfSom(vraag), let a = KleineSessie.rekenAntwoord(Rekenen.reken(som), vraag: vraag) { vanDeApp(a); return }
          // Na de vraag: het kleine model volgt wat het laatst staat; E2B negeerde de notitie ervoor ("Ik heb geen informatie").
          var naarModel = prompt + (eerder.map { "\n\n" + $0.trimmingCharacters(in: .whitespacesAndNewlines) } ?? "")
          let kop = rekening.map { Betalen.kop($0, taal: taal) + "\n\n" } ?? terug.map { Betalen.kopTeruggave($0, taal: taal) + "\n\n" } ?? ""
          if let g = terug { naarModel += "\n\n" + Betalen.voorModelTeruggave(g, taal: taal) }
          if let g = rekening { naarModel += "\n\n" + Betalen.voorModel(g, taal: taal) + "\n(Answer in at most two short sentences: who sent it and what for, and anything else the letter asks. No list, no summary at the end.)" }
          if bericht { naarModel += "\n\n" + KleineSessie.alleenHetBericht }
          // "maandag", "over drie dagen", "half drie": de app rekent ze uit, het model niet (Datumfeiten in Vorm.swift, 12 nov).
          if let feiten = Datumfeiten.aanwijzing(vraag) { naarModel += "\n\n" + feiten }
          if isAgenda, let agenda = self.tool("agenda") {
            let uit = try await KleineSessie.roep(agenda, args: ["dagen": 7, "minuten": KleineSessie.minuten(in: vraag) ?? 60])
            naarModel += "\n\n(The app looked in the calendar for you. Use this to answer:)\n" + uit
          } else if isPlan, let plan = self.tool("plan") {
            // De kaart verschijnt; PlanTool stopt het antwoord met een vaste zin (MeloKlaar) zodra jij tikt.
            // Met een foto of document erbij gaat die tekst mee: eerst zag het model alleen "zet dit in mijn agenda" en wist
            // het de datum niet (29 okt, iPhone 12 Pro Max met het kleine model).
            let bron = await (plan as? PlanTool)?.planner.bronTekst ?? ""
            KleinModel.meet("plan invullen")
            let gelezen = Beeld.gelezen(uit: bron) ?? bron
            let punt = await self.vulPlanIn(vraag, bron: KleineSessie.datumRegels(gelezen))
            KleinModel.meet("plan ingevuld")
#if DEBUG
            KleinModel.meet("gelezen:\n\(gelezen)\nmodel: \(punt)")
#endif
            let uit = try await KleineSessie.roep(plan, args: punt)
            naarModel += "\n\n(The app already prepared this: \(uit) Answer in one short sentence.)"
          } else if isReken, let reken = self.tool("reken"), let som = await self.schrijfSom(vraag) {
            let uit = try await KleineSessie.roep(reken, args: ["som": som])
            naarModel += "\n\n(The app calculated this; use exactly this result:)\n" + uit
          } else if isZoek, let zoek = self.tool("zoek") {
            // De zoekkaart verschijnt (Zoeken.swift): jij keurt de term goed, de iPhone zoekt zelf via DuckDuckGo.
            let term = await self.zoekTerm(vraag)
            let uit = try await KleineSessie.roep(zoek, args: ["term": term])
            naarModel += "\n\n(The app searched the web for you. Answer from these results only; if they don't answer it, say so:)\n" + uit
          }
          let begin = Date(); var eerste: TimeInterval?
          modelZag = true
          // Een gedachte die toch meekomt (Denklek in Sessie.swift, 12 nov): nooit tonen, een open gedachte vroeg stoppen, en
          // bleef er geen antwoord over, dan één keer opnieuw zonder denken.
          var vraagNu = naarModel, opnieuw = false
          if MLXVeilig.nietVoorop { vanDeApp(MLXVeilig.pauzeZin); return }
          var onderbroken: String?
          while true {
            tot = ""
            for try await stuk in s.inhoud.streamResponse(to: vraagNu) {
              // Gestopt (jij, of de waakhond in Gesprek): meteen ophouden, zodat de GPU (ModelRij) vrijkomt voor de volgende vraag.
              // Anders schreef het model door tot zijn plafond en wachtte de volgende vraag daarop (13 nov).
              if Task.isCancelled { break }
              // Naar de achtergrond of een MLX-fout: meteen stoppen (MLXVeilig), nooit verder op de GPU.
              if MLXVeilig.nietVoorop { onderbroken = MLXVeilig.pauzeZin; break }
              if MLXVeilig.neemFout() != nil { onderbroken = MLXVeilig.foutZin; break }
              if eerste == nil { eerste = Date().timeIntervalSince(begin) }
              tot += stuk
              let zien = KleineSessie.schoon(Denklek.zichtbaar(tot))
              c.yield(kop + (bericht ? KleineSessie.alsBericht(zien) : zien))
              if Denklek.afbreken(tot) { break }
            }
            if KleineSessie.log, Denklek.scheid(tot).lek { print("[klein] denklek: \(tot.prefix(300).debugDescription)") }
            if onderbroken != nil { break }
            guard !opnieuw, Denklek.opnieuw(tot) else { break }
            opnieuw = true
            KleinModel.logboek.notice("denklek: alleen een gedachte, één keer opnieuw")
            vraagNu = naarModel + Denklek.aanwijzing
          }
          tot = Denklek.scheid(tot).antwoord
          if let z = onderbroken {
            // Wat er al stond blijft staan, met de zin erachter; leeg: alleen de zin.
            tot = tot.isEmpty ? z : tot + "\n\n" + z
            c.yield(kop + tot)
          }
          if tot.isEmpty {
            tot = L("Dat lukte me nu even niet. Vraag het nog een keer, dan probeer ik het opnieuw.",
                    "That didn’t work just now. Ask me again and I’ll try once more.",
                    "Das hat gerade nicht geklappt. Frag mich noch einmal, dann versuche ich es erneut.")
            c.yield(kop + tot)
          }
          KleinModel.logboek.notice("antwoord: eerste woord \(eerste ?? 0, privacy: .public) s, klaar \(Date().timeIntervalSince(begin), privacy: .public) s")
#if DEBUG
          // Voor toets-klein.sh: tijden en geheugen op de iPhone zelf.
          print(String(format: "[klein] eerste woord %.1f s, klaar %.1f s, vrij %d MB, MLX piek %d MB", eerste ?? 0, Date().timeIntervalSince(begin),
                       os_proc_available_memory() / 1_000_000, MLX.Memory.peakMemory / 1_000_000))
#endif
          let eind = KleineSessie.alsMelo(KleineSessie.schoon(tot))
          if eind != KleineSessie.schoon(tot) { c.yield(kop + eind) }
          else if bericht { c.yield(KleineSessie.alsBericht(eind, klaar: true)) }
          if KleineSessie.log { print("[klein] ruw: \(tot.debugDescription)") }
          MLX.Memory.clearCache()
          c.finish()
        } catch {
          MLX.Memory.clearCache()
          if KleineSessie.log { print("[klein] fout: \(error)") }
          c.finish(throwing: error)
        }
      }
      c.onTermination = { _ in t.cancel() }
    }
  }

  /// Gesprek zet de vraag tussen aanwijzingen (MeloRegels.prompt, Kennis, schrijfstijl). Voor het herkennen telt alleen wat
  /// de gebruiker typte: de eerste alinea zonder de taal-aanwijzing.
  static func vraagUit(_ prompt: String) -> String {
    let regels = prompt.components(separatedBy: "\n\n")
    return regels.first { !$0.hasPrefix("(") && !$0.hasPrefix("[") && !$0.isEmpty }?.trimmingCharacters(in: .whitespacesAndNewlines) ?? prompt
  }

  /// Een korte zoekterm uit de vraag (hooguit 6 woorden, geen namen); lukt dat niet, dan de vraag zelf ingekort.
  private func zoekTerm(_ vraag: String) async -> String {
    let o = await KleineSessie.json(container, instructies: """
      Write a short web search query (at most 6 words) for the user's question, in the user's language, without names or \
      personal details. Answer only with JSON: {"term": "..."}
      """, vraag: vraag, maxTokens: 40)
    let t = (o?["term"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    if KleineSessie.log { print("[klein] zoekterm: \(t)") }
    return Zoeken.kort(t.isEmpty ? vraag : t)
  }

  /// Een vraag naar actuele feiten van buiten (een klein model koos de tool zoek zelf niet goed): openingstijden, nieuws,
  /// prijzen, weer, uitslagen, of "zoek op".
  static let zoekVraag = try! NSRegularExpression(pattern: #"zoek .{0,30}op|opzoeken|googl|openingstijd|hoe laat (is|gaat|sluit|opent)|wanneer (begint|speelt)|nieuws|actueel|wat kost|prijs van|weer(bericht)? (in|voor|morgen|vandaag)|wie (won|wint|heeft gewonnen)|uitslag|(look|search) .{0,20}up|opening hours|\bnews\b|weather|who won"#, options: [.caseInsensitive])

  /// Uit de tekst van een foto of document alleen wat het kleine model voor een afspraak nodig heeft: de bovenste regels (wat
  /// het is) en de regels met een cijfer (dag, tijd, plek met huisnummer). Hooguit 600 tekens: elke token extra kost geheugen,
  /// en dat is op een iPhone 12 bijna op.
  static func datumRegels(_ t: String) -> String {
    // De uitleg van de app om de tekst heen ("(Bij dit bericht zit een document…", "Gebruik alleen dit…") hoort er niet bij.
    let regels = t.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
      .filter { !$0.isEmpty && !$0.hasPrefix("(") && !$0.hasSuffix("):") && $0.range(of: #"^(Gebruik alleen|Use only|Nutze nur)"#, options: .regularExpression) == nil }
    var uit: [String] = []
    for (i, r) in regels.enumerated() where i < 2 || r.contains(where: \.isNumber) {
      guard uit.joined(separator: "\n").count + r.count < 600 else { break }
      uit.append(r)
    }
    return uit.joined(separator: "\n")
  }

  /// Een klein model vult één afspraak of herinnering in als JSON (de velden van de tool plan).
  private func vulPlanIn(_ vraag: String, bron: String = "") async -> [String: Any] {
    let tekst = bron.isEmpty ? vraag : vraag + "\n\nText from the photo or document:\n" + String(bron.prefix(600))
    let o = await KleineSessie.json(container, instructies: """
      Read the user's message and fill in one calendar item. Answer only with JSON: \
      {"soort": "afspraak" or "herinnering", "titel": short title in the user's language, "dag": the day in the user's own words \
      (morgen, dinsdag, volgende week vrijdag, 28 oktober), "tijd": HH:MM in 24 hours or empty, "minuten": duration in minutes (60 if not said), \
      "plek": the place or empty}. A reminder (herinner, remind) is "herinnering". Never invent a time or place. \
      If there is text from a photo or document, the item is in that text: copy the date with day and month (7 november, 18/11) \
      and the time exactly as written there, and name it after what it is (Verjaardag Sanne, Tandarts), not after the sender.
      """, vraag: tekst, maxTokens: 160) ?? [:]
    if KleineSessie.log { print("[klein] plan: \(o)") }
    return o
  }

  /// Het model schrijft alleen de som uit de vraag; Rekenen.reken rekent (een klein model rekent zelf vaak fout).
  private func schrijfSom(_ vraag: String) async -> String? {
    // "15% van 240" kan Rekenen zelf; het model liet het procentteken weg ("15 * 240", vergelijking 28 okt).
    // "15% fooi op 84,60" werd "1269" (iPhone-run 29 okt): ook "op", "on" en "auf", en een woord ertussen.
    if let som = Rekenen.procentSom(vraag) { return som }
    let o = await KleineSessie.json(container, instructies: """
      Write the calculation or equation the user needs as one formula, with * for times, / for divided by, ^ for a power and % for percent \
      (15% of 240 is 15% * 240). An equation keeps its = and its letter. Answer only with JSON: {"som": "..."}. If nothing needs calculating, {"som": ""}.
      """, vraag: vraag, maxTokens: 80)
    guard let som = (o?["som"] as? String)?.trimmingCharacters(in: .whitespaces), !som.isEmpty else { return nil }
    if KleineSessie.log { print("[klein] som: \(som)") }
    return som
  }

  static func json(_ c: ModelContainer, instructies: String, vraag: String, maxTokens: Int) async -> [String: Any]? {
    // Kleine stukken bij het inlezen: het laatste stuk krijgt uitkomsten voor de hele woordenlijst (262.000) per token. Met de
    // standaard 512 en de tekst van een foto erbij sloot iOS de app (29 okt, iPhone 12 Pro Max, ~355 MB vrij).
    let s = ChatSession(c, instructions: instructies, generateParameters: ZuinigGeheugen.parameters(maxTokens: maxTokens, temperature: 0, prefillStepSize: 128), additionalContext: zonderDenken)
    let t = (try? await s.respond(to: vraag)) ?? ""
    guard let r = t.range(of: #"\{[\s\S]*\}"#, options: .regularExpression) else { return nil }
    return try? JSONSerialization.jsonObject(with: Data(t[r].utf8)) as? [String: Any]
  }

  // MARK: wat de app zelf doet (iPhone-run 29 okt)

  /// "Wat staat er morgen in mijn agenda?": één dag. Het model kreeg zeven dagen en praatte over "de lijst die je gaf".
  static let watStaat = try! NSRegularExpression(pattern: #"wat (staat|heb ik|moet ik)|welke afspraken|heb ik .{0,20}(afspraken|iets)|what'?s on|what do i have|was steht|was habe ich|welche termine"#, options: [.caseInsensitive])
  static func eenDag(_ vraag: String) -> Date? {
    guard watStaat.firstMatch(in: vraag, range: NSRange(vraag.startIndex..., in: vraag)) != nil else { return nil }
    return Plannen.dagInVraag(vraag)
  }
  /// Wat er die dag in de agenda staat, zoals de app het zegt.
  static func dagInAgenda(_ dag: Date) async throws -> String {
    let winkel = EKEventStore()
    guard await Voorvraag.mag(.agenda), try await winkel.requestFullAccessToEvents() else { throw Plannen.Fout.geenToegang }
    let k = Calendar.current, begin = k.startOfDay(for: dag)
    guard let eind = k.date(byAdding: .day, value: 1, to: begin) else { return "" }
    let items = winkel.events(matching: winkel.predicateForEvents(withStart: begin, end: eind, calendars: nil))
      .filter { $0.startDate != nil && $0.endDate != nil }
      .sorted { ($0.isAllDay ? 0 : 1, $0.startDate) < ($1.isAllDay ? 0 : 1, $1.startDate) }
    let uur = DateFormatter(); uur.locale = MeloTaal.nu.locale; uur.dateFormat = "HH:mm"
    let naam = DateFormatter(); naam.locale = MeloTaal.nu.locale; naam.dateFormat = "EEEE d MMMM"
    let datum = naam.string(from: dag)
    let wanneer = k.isDateInToday(dag) ? L("Vandaag", "Today", "Heute") + " (\(datum))"
      : k.isDateInTomorrow(dag) ? L("Morgen", "Tomorrow", "Morgen") + " (\(datum))" : datum.prefix(1).uppercased() + datum.dropFirst()
    guard !items.isEmpty else { return L("\(wanneer) staat er niets in je agenda.", "\(wanneer) there’s nothing in your calendar.", "\(wanneer) steht nichts in deinem Kalender.") }
    let regels = items.prefix(12).map { e -> String in
      let titel = (e.title?.isEmpty == false ? e.title! : L("Afspraak", "Event", "Termin")) + (e.location.map { $0.isEmpty ? "" : " (\($0))" } ?? "")
      if e.isAllDay { return "- " + L("Hele dag", "All day", "Ganztägig") + ": " + titel }
      // Over meer dagen ("09:00–08:00" klopte niet): vanaf, of tot, of de hele dag.
      let vanaf = e.startDate >= begin, totEind = e.endDate <= eind
      if vanaf && totEind { return "- \(uur.string(from: e.startDate))–\(uur.string(from: e.endDate)) " + titel }
      if vanaf { return "- " + L("Vanaf", "From", "Ab") + " \(uur.string(from: e.startDate)) " + titel }
      if totEind { return "- " + L("Tot", "Until", "Bis") + " \(uur.string(from: e.endDate)) " + titel }
      return "- " + L("Hele dag", "All day", "Ganztägig") + ": " + titel
    }
    return L("\(wanneer) staat in je agenda:", "\(wanneer) in your calendar:", "\(wanneer) steht in deinem Kalender:") + "\n" + regels.joined(separator: "\n")
  }

  /// "Wanneer heb ik deze week een uur vrij?": de vrije blokken tussen 8:00 en 22:00, uitgerekend door de app. Een afspraak
  /// over meer dagen (een reis) telt per dag alleen het stuk op die dag; het model zag eerst "09:00–08:00".
  static let vrijVraag = try! NSRegularExpression(pattern: #"(wanneer|when|wann).{0,40}(vrij|tijd|free|time|zeit)|tijd vrij|vrije tijd|free time|freie zeit"#, options: [.caseInsensitive])
  /// `alleen`: de gebruiker noemde één dag ("morgen"): alleen die dag.
  static func vrijeTijd(minuten: Int, alleen: Date? = nil, nu: Date = Date()) async throws -> String {
    let winkel = EKEventStore()
    guard await Voorvraag.mag(.agenda), try await winkel.requestFullAccessToEvents() else { throw Plannen.Fout.geenToegang }
    let k = Calendar.current, duur = TimeInterval(max(15, min(minuten, 480)) * 60)
    let uur = DateFormatter(); uur.locale = MeloTaal.nu.locale; uur.dateFormat = "HH:mm"
    let naam = DateFormatter(); naam.locale = MeloTaal.nu.locale; naam.dateFormat = "EEEE d MMM"
    var blokken: [String] = []
    let dagen = alleen.map { a -> [Int] in let n = k.dateComponents([.day], from: k.startOfDay(for: nu), to: k.startOfDay(for: a)).day ?? 0; return (0...13).contains(n) ? [n] : [] } ?? Array(0..<7)
    for d in dagen where blokken.count < 5 {
      guard let dag = k.date(byAdding: .day, value: d, to: k.startOfDay(for: nu)),
            let acht = k.date(bySettingHour: 8, minute: 0, second: 0, of: dag), let tien = k.date(bySettingHour: 22, minute: 0, second: 0, of: dag) else { continue }
      // Vandaag vanaf nu, naar boven afgerond op een kwartier.
      var vanaf = acht
      if d == 0 { let m = k.component(.minute, from: nu); vanaf = max(acht, k.date(byAdding: .minute, value: (15 - m % 15) % 15, to: k.date(bySettingHour: k.component(.hour, from: nu), minute: m, second: 0, of: dag) ?? nu) ?? nu) }
      let bezet = winkel.events(matching: winkel.predicateForEvents(withStart: acht, end: tien, calendars: nil))
        .filter { !$0.isAllDay && $0.startDate != nil && $0.endDate != nil }
        .map { (max($0.startDate, acht), min($0.endDate, tien)) }.sorted { $0.0 < $1.0 }
      var opDag: [String] = []
      for (b, e) in bezet {
        if b.timeIntervalSince(vanaf) >= duur { opDag.append("\(uur.string(from: vanaf))–\(uur.string(from: b))") }
        vanaf = max(vanaf, e)
      }
      if tien.timeIntervalSince(vanaf) >= duur { opDag.append("\(uur.string(from: vanaf))–\(uur.string(from: tien))") }
      let wanneer = d == 0 ? L("Vandaag", "Today", "Heute") : d == 1 ? L("Morgen", "Tomorrow", "Morgen") : { let t = naam.string(from: dag); return t.prefix(1).uppercased() + t.dropFirst() }()
      for b in opDag.prefix(alleen == nil ? 2 : 5) where blokken.count < 5 { blokken.append("- \(wanneer) \(b)") }
    }
    let lengte = minuten % 60 == 0 ? (minuten == 60 ? L("een uur", "an hour", "eine Stunde") : "\(minuten / 60) " + L("uur", "hours", "Stunden")) : "\(minuten) min"
    if blokken.isEmpty, alleen != nil { return L("Die dag zie ik tussen 8:00 en 22:00 geen \(lengte) vrij.", "That day I don’t see \(lengte) free between 8:00 and 22:00.", "An dem Tag sehe ich zwischen 8:00 und 22:00 nicht \(lengte) frei.") }
    guard !blokken.isEmpty else { return L("De komende 7 dagen zie ik tussen 8:00 en 22:00 geen \(lengte) vrij.", "In the next 7 days I don’t see \(lengte) free between 8:00 and 22:00.", "In den nächsten 7 Tagen sehe ich zwischen 8:00 und 22:00 nicht \(lengte) frei.") }
    return L("Hier heb je \(lengte) of meer vrij:", "Here you have \(lengte) or more free:", "Hier hast du \(lengte) oder mehr frei:") + "\n" + blokken.joined(separator: "\n")
  }

  /// Afzender en onderwerp van een geplakte brief: "Gemeente Utrecht. Onderwerp: aanslag …" → "Van Gemeente Utrecht, over aanslag …".
  static func afzender(_ brief: String) -> String? {
    let eerste = brief.split(whereSeparator: { $0 == "." || $0.isNewline }).first.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
    let van = eerste.count >= 3 && eerste.count <= 40 && !eerste.contains(":") ? eerste : nil
    var over: String?
    if let r = brief.range(of: #"(?:Onderwerp|Betreft|Subject|Re|Betreff):\s*([^.\n]{3,80})"#, options: [.regularExpression, .caseInsensitive]) {
      over = brief[r].split(separator: ":", maxSplits: 1).last.map { $0.trimmingCharacters(in: .whitespaces) }
    }
    switch (van, over) {
    case let (v?, o?): return L("Van \(v), over \(o).", "From \(v), about \(o).", "Von \(v), zum Thema \(o).")
    case let (v?, nil): return L("Van \(v).", "From \(v).", "Von \(v).")
    case let (nil, o?): return L("Over \(o).", "About \(o).", "Zum Thema \(o).")
    default: return nil
    }
  }

  /// "Verdeel 66,50 euro over 3 personen": in centen, zodat het samen precies klopt.
  /// Verdelen en rekenen doet de app zelf, ook voor Apple (Gedeeld/Rekenen.swift, review 30 okt).
  static func verdeel(_ vraag: String) -> String? { Rekenen.verdeel(vraag) }
  static func rekenAntwoord(_ uit: String, vraag: String) -> String? { Rekenen.antwoord(uit, vraag: vraag) }

  /// "Schrijf een berichtje aan mijn baas dat …": alleen het bericht, klaar om te sturen.
  static let schrijfBericht = try! NSRegularExpression(pattern: #"(schrijf|stuur|maak|tik|formuleer).{0,25}(bericht|berichtje|appje|mailtje|sms|whatsapp|briefje|tekstje|kaartje)|(write|send|draft).{0,25}(message|text|note|email)|(schreib|schick).{0,25}(nachricht|sms|mail)"#, options: [.caseInsensitive])
  static let alleenHetBericht = "(Write only the message itself, ready to send, in the user's language and in the first person as the user: one to three short sentences. No options, no title, no explanation before or after, no placeholders in square brackets, no 'I hope this helps'.)"
  /// Invulvelden en een losse slotzin eruit: "Hoi [Naam Baas]," wordt "Hoi,". `klaar`: ook de slotzin weghalen.
  static func alsBericht(_ t: String, klaar: Bool = false) -> String {
    var t = t.replacingOccurrences(of: #"\s*\[[^\]\n]{1,40}\]"#, with: "", options: .regularExpression)
      .replacingOccurrences(of: #"(?m)^(Hoi|Hallo|Hey|Hi|Beste|Dag|Lieve)\s*,"#, with: "$1,", options: .regularExpression)
    if klaar {
      t = t.replacingOccurrences(of: #"(?m)^.*(ik hoop dat dit|laat het me weten|i hope this helps|let me know|succes ermee).*$\n?"#, with: "", options: [.regularExpression, .caseInsensitive])
    }
    return t.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  /// Breder dan Plannen.agendaVraag: "Wanneer heb ik de komende dagen een uur vrij?"
  static let ookAgenda = try! NSRegularExpression(pattern: #"wanneer\b.{0,50}\b(vrij|tijd)\b|when\b.{0,50}\b(free|time)\b"#, options: [.caseInsensitive])

  /// Een vraag die om rekenen vraagt (met een getal erin, zie Rekenen.heeftGetal).
  /// 15:00, 9:30, 08.15 uur: een tijd, geen som.
  static let kloktijd = try! NSRegularExpression(pattern: #"(?<![\d:])(?:[01]?\d|2[0-3]):[0-5]\d(?![\d:])|(?<![\d.])(?:[01]?\d|2[0-3])\.[0-5]\d(?=\s*uur)"#, options: [.caseInsensitive])
  static let rekenVraag = try! NSRegularExpression(pattern: #"bereken|reken|fooi|tip\b|trinkgeld|los .{0,20}op|oploss|uitrekenen|hoeveel (is|kost|betaalt|krijgt|moet)|wat is \d|%|procent|\d\s*[-+*/×x:^=]\s*\d|[a-z]\s*=|calculate|solve|what is \d|percent|berechne|löse"#, options: [.caseInsensitive])

  /// "een uur", "2 uur", "90 minuten", "half uur".
  static func minuten(in t: String) -> Int? {
    let l = t.lowercased()
    if l.contains("half uur") || l.contains("half an hour") { return 30 }
    if let m = l.range(of: #"(\d+)\s*(minuten|min|minutes)"#, options: .regularExpression), let n = Int(l[m].filter(\.isNumber)) { return n }
    if let m = l.range(of: #"(\d+)\s*(uur|hours?)"#, options: .regularExpression), let n = Int(l[m].filter(\.isNumber)) { return n * 60 }
    if l.contains("een uur") || l.contains("an hour") || l.contains("1 hour") { return 60 }
    return nil
  }

  /// Denkstappen en sjabloonresten horen niet in het antwoord.
  static func schoon(_ t: String) -> String {
    var t = t
    if let r = t.range(of: "<think>"), let e = t.range(of: "</think>", range: r.upperBound..<t.endIndex) { t.removeSubrange(r.lowerBound..<e.upperBound) }
    for rest in ["<end_of_turn>", "<turn|>", "<|turn>", "<eos>"] { t = t.replacingOccurrences(of: rest, with: "") }
    return t.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  /// Een tool aanroepen met argumenten als woordenboek (door de app ingevuld), via de Arguments van de tool.
  static func roep(_ t: any FoundationModels.Tool, args a: [String: Any]) async throws -> String {
    // Stappen (Gedeeld/Stappen.swift): de app roept de tool aan voor het model; het boek van de vraag telt hem mee.
    StappenBoek.huidig?.noteer(t.name, json: (try? JSONSerialization.data(withJSONObject: a)).map { String(decoding: $0, as: UTF8.self) } ?? "")
    var args = a
    if t is PlanTool {
      func tekst(_ v: Any?) -> String { (v as? String) ?? (v as? NSNumber)?.stringValue ?? "" }
      let min = (a["minuten"] as? NSNumber)?.intValue ?? Int(tekst(a["minuten"]).filter(\.isNumber)) ?? 60
      args = ["punten": [["soort": tekst(a["soort"]) == "herinnering" ? "herinnering" : "afspraak", "titel": tekst(a["titel"]), "dag": tekst(a["dag"]),
                          "tijd": tekst(a["tijd"]), "minuten": Swift.min(600, Swift.max(5, min)), "plek": tekst(a["plek"])]]]
    }
    let json = String(decoding: try JSONSerialization.data(withJSONObject: args), as: UTF8.self)
    return try await roep(t, json: json)
  }
  private static func roep<T: FoundationModels.Tool>(_ t: T, json: String) async throws -> String {
    let a = try T.Arguments(GeneratedContent(json: json))
    return "\(try await t.call(arguments: a))"
  }
}

/// ChatSession is niet Sendable; één antwoord tegelijk gebruikt hem (Gesprek wacht tot het vorige klaar is).
private struct Bak<T>: @unchecked Sendable { let inhoud: T; init(_ t: T) { inhoud = t } }

// MARK: - Het scherm zonder Apple Intelligence

/// Op een iPhone zonder Apple Intelligence: eerlijk zeggen wat het kleine model is, en één tik om het op te halen.
struct KleinModelKaart: View {
  @ObservedObject var model = KleinModel.gedeeld
  var body: some View {
    if model.staat == .laden && KleinModel.ooitGeladen { EmptyView() } else { kaart }
  }
  private var kaart: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text(AIStand.nu != .toestel
           ? L("Melo kan slimmer worden op je iPhone. Dan hoeft Apple Intelligence niet aan, en alles blijft op je iPhone.",
               "Melo can get smarter on your iPhone. Then Apple Intelligence doesn’t need to be on, and everything stays on your iPhone.",
               "Melo kann auf deinem iPhone klüger werden. Dann muss Apple Intelligence nicht an sein, und alles bleibt auf deinem iPhone.")
           : L("Deze iPhone heeft geen Apple Intelligence. Melo kan zelf slimmer worden op je iPhone. Alles blijft op je iPhone.",
               "This iPhone doesn’t have Apple Intelligence. Melo can get smarter on your iPhone by itself. Everything stays on your iPhone.",
               "Dieses iPhone hat kein Apple Intelligence. Melo kann auf deinem iPhone selbst klüger werden. Alles bleibt auf deinem iPhone."))
        .font(.system(size: meeschalend(16))).foregroundStyle(.secondary)
      switch model.staat {
      case .ophalen(let d):
        ProgressView(value: d).tint(MeloGezicht.blauw)
        Text(L("Ophalen… \(Int(d * 100))%", "Downloading… \(Int(d * 100))%", "Laden… \(Int(d * 100))%")
             + (model.nogSeconden.map { " · " + L("nog ±\(max(1, $0 / 60)) min", "±\($0 / 60 + 1) min left", "noch ±\(max(1, $0 / 60)) Min.") } ?? ""))
          .font(.system(size: meeschalend(14))).foregroundStyle(.secondary).monospacedDigit()
      case .laden:
        HStack(spacing: 8) { ProgressView(); Text(L("Laden…", "Loading…", "Laden…")).font(.system(size: meeschalend(14))).foregroundStyle(.secondary) }
      case .nietOpgehaald, .fout:
        if case .fout(let f) = model.staat { Text(f).font(.system(size: meeschalend(14))).foregroundStyle(.red) }
        // Staat het model er nog (alleen laden mislukte): opnieuw laden, niet opnieuw ophalen (audit 18 nov).
        Button(KleinModel.opgehaald ? L("Probeer opnieuw", "Try again", "Erneut versuchen")
               : L("Maak Melo slimmer (\(KleinModel.grootte))", "Make Melo smarter (\(KleinModel.grootte))", "Mach Melo klüger (\(KleinModel.grootte))")) { model.haalOp() }
          .font(.system(size: meeschalend(17), weight: .semibold)).foregroundStyle(Color(.systemBackground))
          .padding(.horizontal, 22).frame(height: 46)
          .background(Capsule().fill(Color.primary))
          .buttonStyle(.plain).padding(.top, 4)
          .accessibilityIdentifier("kleinModelOphalen")
        Text(L("Een paar minuten, het liefst via wifi. Daarna werkt het ook zonder internet.",
               "A few minutes, preferably on Wi-Fi. After that it works without the internet too.",
               "Ein paar Minuten, am besten im WLAN. Danach geht es auch ohne Internet."))
          .font(.system(size: meeschalend(15))).foregroundStyle(.secondary)
      case .klaar:
        EmptyView()
      }
    }
  }
}


// MARK: - Laat het me weten (17 nov 2026)

/// De schakelaar "Laat het me weten" op het scherm zonder chat (Chat.protect). Alles op de iPhone: geen e-mail, geen server.
/// Melo kijkt op de achtergrond (TakenLijst.plan, hooguit één keer per dag) of chatten hier nu kan, bijvoorbeeld na een update
/// die dit toestel erbij neemt. Zo ja: één melding, en de schakelaar gaat uit. In de app zelf zie je het meteen, dus daar
/// gaat de schakelaar stil uit (Chat.bekijkAI).
@MainActor enum ChatKanMelder {
  static let sleutel = "meldAlsChatKan"
  static var aan: Bool {
    get { UserDefaults.standard.bool(forKey: sleutel) }
    set { UserDefaults.standard.set(newValue, forKey: sleutel) }
  }
  /// Dezelfde regel als Chat.alleenProtect, omgekeerd.
  static var chatKan: Bool { !(AIStand.nu == .toestel && !KleinModel.past) }

  /// Aanzetten vraagt eerst of Melo meldingen mag sturen. Geweigerd: de schakelaar blijft uit.
  static func zetAan() async -> Bool {
    let ok = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    aan = ok
    if ok { TakenLijst.gedeeld.plan() }
    return ok
  }

  /// Het volgende moment om te kijken: een dag na nu, alleen als de schakelaar aan staat.
  static func volgende() -> Date? { aan ? Date().addingTimeInterval(24 * 3600) : nil }

  /// Op de achtergrond: kan chatten nu, dan één melding.
  static func kijk() async {
    guard aan, chatKan else { return }
    aan = false
    let m = UNMutableNotificationContent()
    m.title = L("Chatten kan nu", "Chat is available now", "Chatten geht jetzt")
    m.body = L("Melo kan nu met je praten op dit toestel.", "Melo can now talk with you on this device.", "Melo kann jetzt auf diesem Gerät mit dir sprechen.")
    m.sound = .default
    try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "chatKan", content: m, trigger: nil))
  }
}
