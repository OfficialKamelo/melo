// iCloud-sync, de bestandskant (12 nov 2026): lezen en schrijven in de iCloud-map van Melo (container iCloud.eu.kamelo.melo),
// met NSFileCoordinator zoals Apple vraagt. Alleen Foundation; gelijk op iPhone en Mac (zelfde bestand in melo-mac).
// Wordt alleen aangeroepen als de schakelaar aan staat (App/ICloudSync.swift, ICloudSync.swift op de Mac).
//
// In iCloud:  <container>/Melo/geheugen.json   je geheugen (naam, eigen woorden, feiten, grafstenen)
//             <container>/Melo/Melo-map/…        de Melo-map, dezelfde mappen en namen als op het toestel
// Niet in Documents van de container: zo staat het niet als losse map in iCloud Drive, alleen Melo leest het.
// Op het toestel: Application Support/(Melo/)icloud-basis.json, de stand na de vorige keer (gaat niet naar iCloud).
import Foundation

enum ICloudOpslag {
  struct Basis: Codable {
    var geheugen: ICloudRegels.Geheugen?
    var bestanden: [String: Date] = [:]
  }

  struct Uitslag: Sendable {
    var geheugen: ICloudRegels.Geheugen?
    /// Nog niet van iCloud gehaald: deze keer overgeslagen, de volgende keer weer.
    var wachtOpDownload = 0
    var gekopieerd = 0
    var gewist = 0
  }

  enum Fout: Error { case geenICloud, nietKlaar }

#if os(macOS)
  /// Naast de andere bestanden van Melo (Kluis.map); de kamelo.eu-versie heeft geen sandbox.
  static let basisBestand: URL = URL.applicationSupportDirectory.appending(path: "Melo/icloud-basis.json")
#else
  static let basisBestand: URL = URL.applicationSupportDirectory.appending(path: "icloud-basis.json")
#endif

  /// De map Melo in de container, of nil als je niet bij iCloud bent ingelogd (of iCloud Drive uit staat voor Melo).
  /// Niet op de main thread aanroepen: de eerste keer kan dit even duren.
  static func map() -> URL? {
    FileManager.default.url(forUbiquityContainerIdentifier: ICloudRegels.container)?.appending(path: "Melo", directoryHint: .isDirectory)
  }

  static func leesBasis() -> Basis {
    guard let d = try? Data(contentsOf: basisBestand), let b = try? JSONDecoder().decode(Basis.self, from: d) else { return Basis() }
    return b
  }

  static func schrijfBasis(_ b: Basis) {
    if Droog.aan { return }
    guard let d = try? JSONEncoder().encode(b) else { return }
    try? FileManager.default.createDirectory(at: basisBestand.deletingLastPathComponent(), withIntermediateDirectories: true)
#if os(iOS)
    try? d.write(to: basisBestand, options: [.atomic, .completeFileProtection])
#else
    try? d.write(to: basisBestand, options: [.atomic])
#endif
    var u = basisBestand, v = URLResourceValues(); v.isExcludedFromBackup = true; try? u.setResourceValues(v)
  }

  /// Uitzetten: de basis weg, zodat aanzetten later weer als eerste keer telt (alleen optellen, nooit wissen).
  static func vergeetBasis() { if Droog.aan { return }; try? FileManager.default.removeItem(at: basisBestand) }

  // MARK: geheugen

  /// Het geheugen uit iCloud. nil = er staat nog niets; `Fout.nietKlaar` = het staat er wel maar is nog niet gedownload
  /// (dan deze keer niets schrijven, anders zou een lege stand winnen).
  static func leesGeheugen(in map: URL) throws -> ICloudRegels.Geheugen? {
    let url = map.appending(path: "geheugen.json")
    let plaatshouder = map.appending(path: ".geheugen.json.icloud")
    let fm = FileManager.default
    if fm.fileExists(atPath: plaatshouder.path) || (fm.fileExists(atPath: url.path) && !klaar(url)) {
      try? fm.startDownloadingUbiquitousItem(at: url)
      throw Fout.nietKlaar
    }
    guard fm.fileExists(atPath: url.path) else { return nil }
    var data: Data?
    var fout: NSError?
    NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &fout) { u in data = try? Data(contentsOf: u) }
    guard let data else { throw Fout.nietKlaar }
    return try JSONDecoder().decode(ICloudRegels.Geheugen.self, from: data)
  }

  static func schrijfGeheugen(_ g: ICloudRegels.Geheugen, in map: URL) {
    if Droog.aan { return }
    let url = map.appending(path: "geheugen.json")
    guard let data = try? JSONEncoder().encode(g) else { return }
    try? FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
    var fout: NSError?
    NSFileCoordinator().coordinate(writingItemAt: url, options: .forReplacing, error: &fout) { u in try? data.write(to: u, options: .atomic) }
  }

  // MARK: de Melo-map

  /// Alle bestanden onder `wortel` met hun wijzigingsdatum, relatief pad als sleutel. `nietKlaar`: in iCloud maar nog niet
  /// gedownload (de download start meteen).
  static func lijst(_ wortel: URL, wolk: Bool) -> (bestanden: [String: Date], nietKlaar: Set<String>) {
    var uit: [String: Date] = [:], wacht = Set<String>()
    let sleutels: [URLResourceKey] = [.isRegularFileKey, .contentModificationDateKey, .ubiquitousItemDownloadingStatusKey]
    guard let e = FileManager.default.enumerator(at: wortel, includingPropertiesForKeys: sleutels, options: []) else { return ([:], []) }
    let basis = wortel.standardizedFileURL.path
    for case let u as URL in e {
      var pad = String(u.standardizedFileURL.path.dropFirst(basis.count))
      while pad.hasPrefix("/") { pad.removeFirst() }
      // Een plaatshouder ("map/.Brief.pdf.icloud") van een bestand dat nog niet hier staat (oudere systemen).
      if wolk, u.lastPathComponent.hasPrefix("."), u.lastPathComponent.hasSuffix(".icloud") {
        let naam = String(u.lastPathComponent.dropFirst().dropLast(".icloud".count))
        let echt = (pad as NSString).deletingLastPathComponent
        wacht.insert(echt.isEmpty ? naam : echt + "/" + naam)
        try? FileManager.default.startDownloadingUbiquitousItem(at: u.deletingLastPathComponent().appending(path: naam))
        continue
      }
      guard ICloudRegels.doetMee(pad), let v = try? u.resourceValues(forKeys: Set(sleutels)), v.isRegularFile == true else { continue }
      if wolk, !klaar(u) { wacht.insert(pad); try? FileManager.default.startDownloadingUbiquitousItem(at: u); continue }
      if let d = v.contentModificationDate { uit[pad] = d }
    }
    return (uit, wacht)
  }

  /// Is een bestand in iCloud ook echt hier (niet alleen de naam)?
  static func klaar(_ u: URL) -> Bool {
    guard let s = try? u.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]).ubiquitousItemDownloadingStatus else { return true }
    return s == .current
  }

  /// De Melo-map en iCloud gelijk maken. `verwijderHier`: hoe dit toestel een bestand weghaalt (Mac: Prullenmand).
  static func synchroniseerMap(hier: URL, wolkMap: URL, basis: [String: Date], verwijderHier: (URL) -> Void) -> (basis: [String: Date], gekopieerd: Int, gewist: Int, wacht: Int) {
    if Droog.aan { return (basis, 0, 0, 0) }
    let wolk = wolkMap.appending(path: "Melo-map", directoryHint: .isDirectory)
    try? FileManager.default.createDirectory(at: wolk, withIntermediateDirectories: true)
    let l = lijst(hier, wolk: false), w = lijst(wolk, wolk: true)
    // Wat nog niet gedownload is, doet deze keer helemaal niet mee: anders lijkt het in iCloud gewist.
    var lokaal = l.bestanden, b = basis
    for p in w.nietKlaar { lokaal[p] = nil; b[p] = nil }
    var gekopieerd = 0, gewist = 0
    let c = NSFileCoordinator()
    for actie in ICloudRegels.plan(lokaal: lokaal, wolk: w.bestanden, basis: b) {
      var fout: NSError?
      switch actie {
      case .naarWolk(let p):
        let van = hier.appending(path: p), naar = wolk.appending(path: p)
        c.coordinate(writingItemAt: naar, options: .forReplacing, error: &fout) { u in if kopieer(van, naar: u) { gekopieerd += 1 } }
      case .naarHier(let p):
        let van = wolk.appending(path: p), naar = hier.appending(path: p)
        c.coordinate(readingItemAt: van, options: [], error: &fout) { u in if kopieer(u, naar: naar) { gekopieerd += 1 } }
      case .wisHier(let p):
        verwijderHier(hier.appending(path: p)); gewist += 1
      case .wisWolk(let p):
        c.coordinate(writingItemAt: wolk.appending(path: p), options: .forDeleting, error: &fout) { u in try? FileManager.default.removeItem(at: u) }
        gewist += 1
      }
    }
    // De nieuwe basis: wat nu hier staat (en dus ook in iCloud), plus wat nog wacht zoals het de vorige keer was.
    var nieuw = lijst(hier, wolk: false).bestanden
    for p in w.nietKlaar { nieuw[p] = basis[p] }
    return (nieuw, gekopieerd, gewist, w.nietKlaar.count)
  }

  /// Kopiëren met dezelfde wijzigingsdatum, zodat de volgende ronde ze gelijk ziet.
  private static func kopieer(_ van: URL, naar: URL) -> Bool {
    if Droog.aan { return false }
    let fm = FileManager.default
    guard let datum = (try? van.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate else { return false }
    try? fm.createDirectory(at: naar.deletingLastPathComponent(), withIntermediateDirectories: true)
    let tijdelijk = naar.deletingLastPathComponent().appending(path: ".melo-\(UUID().uuidString)")
    do {
      try fm.copyItem(at: van, to: tijdelijk)
      _ = try fm.replaceItemAt(naar, withItemAt: tijdelijk)
      try fm.setAttributes([.modificationDate: datum], ofItemAtPath: naar.path)
      return true
    } catch {
      try? fm.removeItem(at: tijdelijk)
      return false
    }
  }

  /// "Wis uit iCloud": alles van Melo uit je iCloud. Alleen na jouw tik.
  static func wisAlles() throws {
    if Droog.aan { return }
    guard let m = map() else { throw Fout.geenICloud }
    var fout: NSError?
    NSFileCoordinator().coordinate(writingItemAt: m, options: .forDeleting, error: &fout) { u in try? FileManager.default.removeItem(at: u) }
    vergeetBasis()
  }
}
