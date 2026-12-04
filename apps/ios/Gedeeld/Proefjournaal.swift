// Het journaal van de toets van 1000 met echte gegevens (14 nov 2026: "gebruik ze maar echt.. als je alles maar gwn
// goed terug zet"). Met -opruimen schrijft de app echt in Agenda, Herinneringen, wekkers, notities, de Melo-map, de
// gesprekken en meldingen. Alles wat hij maakt komt op het moment zelf in dit journaal (Caches/toets1000/journaal.json), en
// na elk gesprek haalt de proef precies dat weg, niets anders, en kijkt na of het echt weg is. Bestanden die al bestonden
// en die de proef aanvulde (een notitie) krijgen hun oude inhoud terug; Over jou en de map Gesprekken komen na elk deel
// byte voor byte terug uit een momentopname. Na een crash ruimt de volgende start eerst het oude journaal op.
// Hier de zuivere logica (toets-journaal.swift kijkt hem na op de Mac); de echte wereld (EventKit, AlarmKit, Bewaard,
// meldingen) staat in App/Proef.swift. Alleen in Debug.
#if DEBUG
import Foundation

struct Proefjournaal: Codable, Equatable {
  enum Soort: String, Codable, CaseIterable { case afspraak, herinnering, wekker, bestand, gesprek, melding }
  struct Ding: Codable, Equatable { var soort: Soort; var id: String }
  /// Een bestaand bestand dat de proef aanvulde: de oude inhoud staat in `kopie`.
  struct Terugzet: Codable, Equatable { var pad: String; var kopie: String }

  var run: String
  var dingen: [Ding] = []
  var terugzetten: [Terugzet] = []
  /// Meldingen die er al waren toen de proef begon: die blijven. Alles wat erbij kwam, gaat weg.
  var meldingenVooraf: [String]?

  init(run: String) { self.run = run }

  mutating func noteer(_ soort: Soort, _ id: String) {
    guard !id.isEmpty, !dingen.contains(Ding(soort: soort, id: id)) else { return }
    dingen.append(Ding(soort: soort, id: id))
  }
  func bevat(_ soort: Soort, _ id: String) -> Bool { dingen.contains(Ding(soort: soort, id: id)) }

  /// Wat het opruimen in de echte wereld doet. In de toets een nagemaakte wereld.
  protocol Wereld {
    /// Haal dit ding weg; true als het lukte of al weg was.
    func haalWeg(_ d: Ding) async -> Bool
    /// Bestaat het nog?
    func bestaat(_ d: Ding) async -> Bool
    /// Alle meldingen van Melo nu (gepland en afgeleverd).
    func meldingen() async -> [String]
  }

  struct Telling: Codable, Equatable {
    var gemaakt: [String: Int] = [:], weg: [String: Int] = [:], nogEr: [String] = []
    var teruggezet = 0, nietTeruggezet: [String] = []
    var klopt: Bool { nogEr.isEmpty && nietTeruggezet.isEmpty }
  }

  /// Ruim alles uit het journaal op en kijk na. Daarna is het journaal leeg (behalve wat niet weg kon: dat blijft staan,
  /// zodat een volgende poging het nog eens probeert). Meldingen: alles wat er nu is en niet in `meldingenVooraf` stond.
  mutating func ruimOp(_ w: Wereld, fm: FileManager = .default) async -> Telling {
    var t = Telling()
    if let vooraf = meldingenVooraf {
      for id in await w.meldingen() where !vooraf.contains(id) { noteer(.melding, id) }
    }
    var blijft: [Ding] = []
    // Eerst bestanden in mappen weghalen voordat de mappen zelf weg gaan: langste pad eerst.
    let volgorde = dingen.sorted { a, b in a.soort == .bestand && b.soort == .bestand ? a.id.count > b.id.count : false }
    for d in volgorde {
      t.gemaakt[d.soort.rawValue, default: 0] += 1
      _ = await w.haalWeg(d)
      if await w.bestaat(d) { t.nogEr.append("\(d.soort.rawValue) \(d.id)"); blijft.append(d) }
      else { t.weg[d.soort.rawValue, default: 0] += 1 }
    }
    dingen = blijft
    var nietTerug: [Terugzet] = []
    for z in terugzetten {
      let oud = fm.contents(atPath: z.kopie)
      if let oud, (try? oud.write(to: URL(fileURLWithPath: z.pad), options: .atomic)) != nil, fm.contents(atPath: z.pad) == oud {
        t.teruggezet += 1; try? fm.removeItem(atPath: z.kopie)
      } else { t.nietTeruggezet.append(z.pad); nietTerug.append(z) }
    }
    terugzetten = nietTerug
    return t
  }

  /// Vóór de proef een bestaand bestand aanvult: de oude inhoud apart zetten (één keer per bestand).
  mutating func bewaarOrigineel(_ pad: String, in map: URL, fm: FileManager = .default) {
    guard !terugzetten.contains(where: { $0.pad == pad }), !bevat(.bestand, pad), let d = fm.contents(atPath: pad) else { return }
    try? fm.createDirectory(at: map, withIntermediateDirectories: true)
    let kopie = map.appending(path: "origineel-\(UUID().uuidString)").path
    guard (try? d.write(to: URL(fileURLWithPath: kopie))) != nil else { return }
    terugzetten.append(Terugzet(pad: pad, kopie: kopie))
  }

  // MARK: momentopname (Over jou, de map Gesprekken)

  /// Kopie van bestanden en mappen naar `naar`. Bestond iets niet, dan staat dat in `ontbrak.txt` (terugzetten = weghalen).
  static func momentopname(_ paden: [URL], naar: URL, fm: FileManager = .default) throws {
    try? fm.removeItem(at: naar)
    try fm.createDirectory(at: naar, withIntermediateDirectories: true)
    var ontbrak: [String] = []
    for (i, p) in paden.enumerated() {
      if fm.fileExists(atPath: p.path) { try fm.copyItem(at: p, to: naar.appending(path: "\(i)")) } else { ontbrak.append(p.path) }
    }
    try Data(ontbrak.joined(separator: "\n").utf8).write(to: naar.appending(path: "ontbrak.txt"))
  }

  /// Zet de momentopname terug, byte voor byte: wat erbij kwam gaat weg, wat veranderde krijgt de oude inhoud. Geeft de
  /// paden die daarna niet precies gelijk zijn (leeg: alles klopt).
  @discardableResult static func zetTerug(_ paden: [URL], van: URL, fm: FileManager = .default) -> [String] {
    let ontbrak = Set(((try? String(contentsOf: van.appending(path: "ontbrak.txt"), encoding: .utf8)) ?? "").split(separator: "\n").map(String.init))
    var mis: [String] = []
    for (i, p) in paden.enumerated() {
      let kopie = van.appending(path: "\(i)")
      if ontbrak.contains(p.path) { try? fm.removeItem(at: p); if fm.fileExists(atPath: p.path) { mis.append(p.path) }; continue }
      guard fm.fileExists(atPath: kopie.path) else { mis.append(p.path); continue }
      try? fm.removeItem(at: p)
      do { try fm.copyItem(at: kopie, to: p) } catch { mis.append(p.path); continue }
      if !gelijk(p, kopie, fm: fm) { mis.append(p.path) }
    }
    return mis
  }

  /// Twee bestanden of mappen met precies dezelfde inhoud (namen en bytes).
  static func gelijk(_ a: URL, _ b: URL, fm: FileManager = .default) -> Bool {
    var isMapA: ObjCBool = false, isMapB: ObjCBool = false
    guard fm.fileExists(atPath: a.path, isDirectory: &isMapA), fm.fileExists(atPath: b.path, isDirectory: &isMapB), isMapA.boolValue == isMapB.boolValue else { return false }
    if !isMapA.boolValue { return fm.contents(atPath: a.path) == fm.contents(atPath: b.path) }
    let la = ((try? fm.contentsOfDirectory(atPath: a.path)) ?? []).sorted(), lb = ((try? fm.contentsOfDirectory(atPath: b.path)) ?? []).sorted()
    return la == lb && la.allSatisfy { gelijk(a.appending(path: $0), b.appending(path: $0), fm: fm) }
  }

  // MARK: op schijf

  static func lees(_ url: URL) -> Proefjournaal? { FileManager.default.contents(atPath: url.path).flatMap { try? JSONDecoder().decode(Proefjournaal.self, from: $0) } }
  func schrijf(_ url: URL) {
    try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    if let d = try? JSONEncoder().encode(self) { try? d.write(to: url, options: .atomic) }
  }
}
#endif
