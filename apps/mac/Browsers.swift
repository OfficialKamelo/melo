// Melo in je browser (22 okt 2026). Safari: de extensie zit in Melo.app (MeloSafari), je zet hem aan in Safari. Chrome, Edge
// en Firefox: Melo schrijft per browser één klein bestand (eu.kamelo.melo.json) dat zegt dat de extensie van Kamelo, en alleen
// die, melo-brug mag starten (native messaging). Pas als je het aanzet in Instellingen → Browsers; uit = de bestanden weg.
// Melo mag alleen in die drie mappen schrijven (Melo.entitlements, temporary-exception). Zie Brug.swift.
import AppKit
import SafariServices

@MainActor final class Browsers: ObservableObject {
  static let host = "eu.kamelo.melo"
  static let safariID = "eu.kamelo.melo.safari"
  /// De extensie in de Chrome Web Store en in Edge Add-ons (een extensie uit de Chrome-winkel kan ook in Edge staan).
  static let chromeIDs = ["ijmapnnfbjdkldjljobgadjfoabpgjoj", "kjjenbhncoomobcdpbhljmhfcmanhbkj"]
  static let firefoxID = "kamelo@kamelo.eu"

  struct Browser: Identifiable {
    let id: String, naam: String, bundel: String
    /// Waar het bestand komt.
    let map: String
    let firefox: Bool
  }
  static let alle = [
    Browser(id: "chrome", naam: "Chrome", bundel: "com.google.Chrome", map: "Library/Application Support/Google/Chrome/NativeMessagingHosts", firefox: false),
    Browser(id: "edge", naam: "Edge", bundel: "com.microsoft.edgemac", map: "Library/Application Support/Microsoft Edge/NativeMessagingHosts", firefox: false),
    Browser(id: "firefox", naam: "Firefox", bundel: "org.mozilla.firefox", map: "Library/Application Support/Mozilla/NativeMessagingHosts", firefox: true),
  ]

  @Published private(set) var aan = UserDefaults.standard.bool(forKey: "browsersAan")
  @Published private(set) var safariAan: Bool?
  @Published private(set) var fout: String?

  /// De echte thuismap, niet die van de sandbox.
  static var thuis: URL { URL(fileURLWithPath: String(cString: getpwuid(getuid()).pointee.pw_dir)) }
  static var brug: URL { Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS/melo-brug") }
  /// De browsers die op deze Mac staan.
  var gevonden: [Browser] { Browsers.alle.filter { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0.bundel) != nil } }

  init() {
    // Melo verplaatst of bijgewerkt: de bestanden wijzen weer naar deze Melo.app.
    if aan { zet(true) }
    kijkSafari()
  }

  func zet(_ nieuw: Bool) {
    fout = nil
    var mislukt: [String] = []
    for b in Browsers.alle {
      let bestand = Browsers.thuis.appendingPathComponent(b.map).appendingPathComponent("\(Browsers.host).json")
      do {
        if nieuw {
          guard gevonden.contains(where: { $0.id == b.id }) else { continue }
          // Chrome of Edge nog nooit geopend? Dan is er geen map en heeft de browser er nog niets aan. De sandbox laat Melo die
          // map niet zien, dus: alleen NativeMessagingHosts maken, niet de mappen erboven. Firefox leest uit een eigen Mozilla-map.
          do { try FileManager.default.createDirectory(at: bestand.deletingLastPathComponent(), withIntermediateDirectories: b.firefox) }
          catch let e as CocoaError where e.code == .fileWriteFileExists {}
          catch let e as CocoaError where e.code == .fileNoSuchFile { continue }
          try Browsers.manifest(firefox: b.firefox).write(to: bestand, options: .atomic)
        } else if FileManager.default.fileExists(atPath: bestand.path) {
          try FileManager.default.removeItem(at: bestand)
        }
      } catch { mislukt.append(b.naam) }
    }
    aan = nieuw
    UserDefaults.standard.set(nieuw, forKey: "browsersAan")
    if !mislukt.isEmpty { fout = L("Lukte niet voor \(mislukt.joined(separator: ", ")).", "Didn’t work for \(mislukt.joined(separator: ", ")).") }
  }

  static func manifest(firefox: Bool) throws -> Data {
    var m: [String: Any] = ["name": host, "description": "Melo", "path": brug.path, "type": "stdio"]
    if firefox { m["allowed_extensions"] = [firefoxID] } else { m["allowed_origins"] = chromeIDs.map { "chrome-extension://\($0)/" } }
    return try JSONSerialization.data(withJSONObject: m, options: [.prettyPrinted, .sortedKeys])
  }

  func kijkSafari() {
    SFSafariExtensionManager.getStateOfSafariExtension(withIdentifier: Browsers.safariID) { staat, _ in
      Task { @MainActor in self.safariAan = staat?.isEnabled }
    }
  }

  func openSafari() {
    SFSafariApplication.showPreferencesForExtension(withIdentifier: Browsers.safariID) { _ in
      Task { @MainActor in self.kijkSafari() }
    }
  }
}
