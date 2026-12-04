// Melo zet zichzelf in Apps (27 okt 2026: M2 uit docs/onderzoek/INSTALLEREN-SOEPEL-2026-10-27.md).
// Alleen in de versie van kamelo.eu (project-direct.yml). Start Melo uit Downloads, het bureaublad, een DMG of een plek die
// macOS verplaatst heeft (App Translocation), dan vraagt Melo één keer of hij naar Apps mag. Ja: kopiëren naar /Applications,
// het origineel naar de Prullenbak, opnieuw starten vanuit Apps. Daar kan Sparkle hem bijwerken en vind je hem in Spotlight.
// Elders (een bouwmap, ~/Applications) vraagt Melo niets, zodat de toetsen gewoon lopen.
import AppKit

enum NaarApps {
  private static let nietMeerVragen = "naarAppsNietMeerVragen"

  /// Bij het opstarten aanroepen (MeloDelegate), vóór er een venster is.
  @MainActor static func vraag() {
    let hier = Bundle.main.bundleURL.resolvingSymlinksInPath()
    guard moetVragen(hier), !UserDefaults.standard.bool(forKey: nietMeerVragen) else { return }
    let melding = NSAlert()
    melding.messageText = L("Zet Melo in Apps?", "Move Melo to Applications?")
    melding.informativeText = L("Dan vind je Melo terug in Spotlight en Launchpad, en werkt hij zichzelf bij.",
                                "Then you'll find Melo in Spotlight and Launchpad, and it keeps itself up to date.")
    melding.addButton(withTitle: L("Zet in Apps", "Move to Applications"))
    melding.addButton(withTitle: L("Niet nu", "Not now"))
    melding.showsSuppressionButton = true
    melding.suppressionButton?.title = L("Niet meer vragen", "Don't ask again")
    NSApp.activate(ignoringOtherApps: true)
    let antwoord = melding.runModal()
    if melding.suppressionButton?.state == .on { UserDefaults.standard.set(true, forKey: nietMeerVragen) }
    guard antwoord == .alertFirstButtonReturn else { return }
    do {
      try verplaats(hier)
    } catch {
      let fout = NSAlert()
      fout.messageText = L("Melo staat nog niet in Apps", "Melo isn't in Applications yet")
      fout.informativeText = L("\(error.localizedDescription) Sleep Melo zelf naar de map Apps in Finder.", "\(error.localizedDescription) Drag Melo to the Applications folder in Finder yourself.")
      fout.runModal()
    }
  }

  /// Alleen vragen waar mensen een download laten staan.
  static func moetVragen(_ pad: URL) -> Bool {
    let p = pad.path
    if p.hasPrefix("/Applications/") { return false }
    let thuis = FileManager.default.homeDirectoryForCurrentUser.path
    return p.contains("/AppTranslocation/") || p.hasPrefix("/Volumes/")
      || p.hasPrefix(thuis + "/Downloads/") || p.hasPrefix(thuis + "/Desktop/")
  }

  @MainActor private static func verplaats(_ hier: URL) throws {
    let doel = try kopieer(hier, naar: URL(fileURLWithPath: "/Applications"))
    // Opnieuw starten vanuit Apps zodra deze Melo dicht is.
    let start = Process()
    start.executableURL = URL(fileURLWithPath: "/bin/sh")
    start.arguments = ["-c", "while kill -0 \(ProcessInfo.processInfo.processIdentifier) 2>/dev/null; do sleep 0.2; done; /usr/bin/open \"$0\"", doel.path]
    try start.run()
    NSApp.terminate(nil)
  }

  /// Kopieert Melo naar `map` en ruimt op; los van het herstarten, zodat toets-naarapps.sh het kan nalopen.
  static func kopieer(_ hier: URL, naar map: URL) throws -> URL {
    let fm = FileManager.default
    let doel = map.appendingPathComponent(hier.lastPathComponent)
    // Staat er al een Melo (een oudere download, of die uit de App Store), dan gaat die naar de Prullenbak.
    if fm.fileExists(atPath: doel.path) { try fm.trashItem(at: doel, resultingItemURL: nil) }
    try fm.copyItem(at: hier, to: doel)
    // Zonder quarantainevlag start de kopie niet opnieuw verplaatst. Gatekeeper heeft Melo bij de eerste start al nagekeken.
    let x = Process()
    x.executableURL = URL(fileURLWithPath: "/usr/bin/xattr")
    x.arguments = ["-d", "-r", "com.apple.quarantine", doel.path]
    try? x.run(); x.waitUntilExit()
    // Het origineel weg, behalve op een DMG (alleen-lezen; die werp je zelf uit).
    if let origineel = origineelPad(hier), !origineel.path.hasPrefix("/Volumes/") {
      try? fm.trashItem(at: origineel, resultingItemURL: nil)
    }
    return doel
  }

  /// Waar de gebruiker Melo echt neerzette. Bij App Translocation draait Melo vanaf een verborgen kopie; macOS kent het
  /// echte pad via SecTranslocateCreateOriginalPathForURL (geen openbare API, dus via dlsym, zoals LetsMove doet).
  private static func origineelPad(_ hier: URL) -> URL? {
    guard hier.path.contains("/AppTranslocation/") else { return hier }
    typealias Functie = @convention(c) (CFURL, UnsafeMutablePointer<Unmanaged<CFError>?>?) -> Unmanaged<CFURL>?
    guard let lib = dlopen("/System/Library/Frameworks/Security.framework/Security", RTLD_LAZY),
          let sym = dlsym(lib, "SecTranslocateCreateOriginalPathForURL") else { return nil }
    let f = unsafeBitCast(sym, to: Functie.self)
    return f(hier as CFURL, nil)?.takeRetainedValue() as URL?
  }
}
