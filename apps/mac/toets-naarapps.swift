// Hoort bij toets-naarapps.sh.
import Foundation

func L(_ nl: String, _ en: String) -> String { nl }   // staat in de app in Geheugen.swift

@main struct ToetsNaarApps {
  static func main() throws {
    var fout = 0
    func check(_ ok: Bool, _ wat: String) { print(ok ? "ok  " : "FOUT", wat); if !ok { fout += 1 } }
    let thuis = FileManager.default.homeDirectoryForCurrentUser.path
    let vraag: [(String, Bool)] = [
      ("/Applications/Melo.app", false),
      (thuis + "/Applications/Melo.app", false),
      (thuis + "/KAMELO/werkmappen/melo-mac/build-direct/Melo.app", false),
      (thuis + "/Downloads/Melo.app", true),
      (thuis + "/Desktop/Melo.app", true),
      ("/Volumes/Melo/Melo.app", true),
      ("/private/var/folders/x/AppTranslocation/ABC/d/Melo.app", true),
    ]
    for (pad, moet) in vraag { check(NaarApps.moetVragen(URL(fileURLWithPath: pad)) == moet, "vraagt \(moet ? "wel" : "niet") bij \(pad)") }

    // Kopiëren in een tijdelijke map; de app heet anders dan Melo, zodat er niets in de Prullenbak lijkt op de echte Melo.
    let fm = FileManager.default
    let basis = fm.temporaryDirectory.appendingPathComponent("naarapps-\(UUID().uuidString)")
    let download = basis.appendingPathComponent("Downloads"), apps = basis.appendingPathComponent("Applications")
    let app = download.appendingPathComponent("NaarAppsToets.app")
    try fm.createDirectory(at: app.appendingPathComponent("Contents/MacOS"), withIntermediateDirectories: true)
    try "nieuw".write(to: app.appendingPathComponent("Contents/MacOS/versie"), atomically: true, encoding: .utf8)
    try fm.createDirectory(at: apps.appendingPathComponent("NaarAppsToets.app"), withIntermediateDirectories: true)
    try "oud".write(to: apps.appendingPathComponent("NaarAppsToets.app/oud"), atomically: true, encoding: .utf8)
    let q = Process(); q.executableURL = URL(fileURLWithPath: "/usr/bin/xattr")
    q.arguments = ["-w", "com.apple.quarantine", "0081;00000000;Safari;", app.path]; try q.run(); q.waitUntilExit()

    let doel = try NaarApps.kopieer(app, naar: apps)
    check((try? String(contentsOf: doel.appendingPathComponent("Contents/MacOS/versie"), encoding: .utf8)) == "nieuw", "nieuwe Melo staat in Apps")
    check(!fm.fileExists(atPath: doel.appendingPathComponent("oud").path), "oude kopie is weg")
    check(!fm.fileExists(atPath: app.path), "origineel in Downloads is weg")
    let l = Process(); let p = Pipe(); l.executableURL = URL(fileURLWithPath: "/usr/bin/xattr"); l.arguments = [doel.path]; l.standardOutput = p
    try l.run(); l.waitUntilExit()
    let attrs = String(decoding: p.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    check(!attrs.contains("com.apple.quarantine"), "geen quarantainevlag op de kopie")
    try? fm.removeItem(at: basis)
    print(fout == 0 ? "Alles goed." : "\(fout) fout(en)."); if fout > 0 { exit(1) }
  }
}
