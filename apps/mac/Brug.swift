// De brug van de extensie naar Melo voor Mac (22 okt 2026). "Vraag Melo" in Chrome, Edge, Firefox of Safari geeft de vraag
// aan een klein programma in Melo.app: in Chrome, Edge en Firefox is dat melo-brug (native messaging, BrugHost/), in Safari de
// extensie zelf (MeloSafari/). Die legt de vraag in de gedeelde map van Melo op deze Mac en opent Melo, dat hem oppakt.
// De vraag gaat nooit over internet en nooit in een adres (melo://vraag draagt geen tekst). Hetzelfde bestand in alle drie.
import AppKit

enum Brug {
  /// De gedeelde map van Melo, melo-brug en de Safari-extensie (zelfde team, dus geen toestemming nodig).
  static let groep = "XXXXXXXXXX.eu.kamelo.melo"
  static let adres = URL(string: "melo://vraag")!
  /// Hoe lang een vraag mag blijven liggen voordat Melo hem oppakt. Daarna weg, net als in de extensie (2 minuten).
  static let houdbaar: TimeInterval = 120
  static let maxTekens = 20000

  struct Vraag: Codable {
    let tekst: String
    /// Typte je de vraag zelf? Dan stelt Melo hem meteen; zette de site hem in het veld, dan eerst laten zien (zoals de extensie).
    let direct: Bool
    let op: Date
    /// "Melo, doe hier iets mee" in de extensie (26 okt): 'agenda', 'herinner' of 'rekening'. Ontbreekt bij "Vraag Melo".
    /// De opdracht staat al in de tekst; bij 'rekening' leest de app zelf bedrag, datum en rekening (Betalen.swift).
    var actie: String? = nil
  }

  static var bestand: URL? {
    FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groep)?.appendingPathComponent("vraag.json")
  }

  /// Legt de vraag klaar: alleen leesbaar voor jou, en een nieuwe vraag vervangt een oude.
  static func leg(_ v: Vraag) throws {
    guard let bestand else { throw CocoaError(.fileNoSuchFile) }
    try FileManager.default.createDirectory(at: bestand.deletingLastPathComponent(), withIntermediateDirectories: true)
    try JSONEncoder().encode(v).write(to: bestand, options: [.atomic])
    try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: bestand.path)
  }

  /// Pakt de klaargelegde vraag en wist hem meteen. Ouder dan twee minuten: weg, niet gesteld.
  static func pak() -> Vraag? {
    guard let bestand, let data = try? Data(contentsOf: bestand) else { return nil }
    try? FileManager.default.removeItem(at: bestand)
    guard let v = try? JSONDecoder().decode(Vraag.self, from: data), abs(v.op.timeIntervalSinceNow) < houdbaar else { return nil }
    return v
  }

  /// Opent Melo.app waar dit programma in zit (niet een andere kopie op de Mac), met melo://vraag.
  static func openMelo(vanuit binnen: URL) {
    var app = binnen
    while app.pathExtension != "app" && app.pathComponents.count > 1 { app.deleteLastPathComponent() }
    let config = NSWorkspace.OpenConfiguration()
    config.activates = true
    let klaar = DispatchSemaphore(value: 0)
    if app.pathExtension == "app" {
      NSWorkspace.shared.open([adres], withApplicationAt: app, configuration: config) { _, _ in klaar.signal() }
    } else {
      NSWorkspace.shared.open(adres, configuration: config) { _, _ in klaar.signal() }
    }
    _ = klaar.wait(timeout: .now() + 5)
  }

  /// Eén bericht van de extensie. "ping": staat Melo klaar? "vraag": vraag klaarleggen en Melo openen. "open": alleen Melo openen.
  static func behandel(_ bericht: [String: Any], vanuit binnen: URL) -> [String: Any] {
    switch bericht["type"] as? String {
    case "ping":
      return ["ok": true, "versie": Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""]
    case "vraag":
      let tekst = String((bericht["tekst"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxTekens))
      guard !tekst.isEmpty else { return ["ok": false, "fout": "leeg"] }
      let actie = (bericht["actie"] as? String).flatMap { ["agenda", "herinner", "rekening"].contains($0) ? $0 : nil }
      do { try leg(Vraag(tekst: tekst, direct: bericht["direct"] as? Bool ?? false, op: Date(), actie: actie)) } catch { return ["ok": false, "fout": "map"] }
      openMelo(vanuit: binnen)
      return ["ok": true]
    case "open":
      openMelo(vanuit: binnen)
      return ["ok": true]
    default:
      return ["ok": false, "fout": "onbekend"]
    }
  }
}
