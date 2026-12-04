// Een bestand dat op het invoerveld viel of met ⌘V uit Finder kwam, belandt als pad in de tekst (27 okt 2026: 
// "als ik een screenshot maak wil ik dat ie het document kan zien en lezen"). Het tekstveld vangt het slepen zelf op, dus
// .onDrop op het venster ziet het niet. Daarom: regels die een bestaand bestand aanwijzen, gaan uit de tekst en worden een
// bijlage (ChatView.neemPaden, Stuk.uit). Ook file://-adressen, ~/ en paden tussen aanhalingstekens.
import Foundation

enum PadInTekst {
  static let soorten: Set<String> = ["png", "jpg", "jpeg", "heic", "heif", "tif", "tiff", "gif", "bmp", "webp", "pdf", "csv", "tsv", "m4a", "mp3", "wav", "aiff", "aif", "caf", "aac"]

  /// De bestanden in de tekst en wat er overblijft. Alleen hele regels, alleen bestanden die bestaan.
  static func scheid(_ tekst: String) -> (bestanden: [URL], rest: String) {
    var bestanden: [URL] = [], rest: [Substring] = []
    for regel in tekst.split(separator: "\n", omittingEmptySubsequences: false) {
      if let u = bestand(String(regel)) { bestanden.append(u) } else { rest.append(regel) }
    }
    return (bestanden, rest.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines))
  }

  /// Kan er een pad in staan (scheid): een regel die begint met /, ~, file:// of een aanhalingsteken. Zonder dit liep
  /// scheid bij elke toets over elke regel van een lang contract (met een "/" in een datum).
  nonisolated static func magPad(_ t: String) -> Bool {
    var begin = true
    for b in t.utf8 {
      if begin {
        if b == 0x20 || b == 0x09 { continue }
        if b == 0x2F || b == 0x7E || b == 0x27 || b == 0x22 || b == 0x66 || b >= 0x80 { return true }
        begin = false
      }
      if b == 0x0A { begin = true }
    }
    return false
  }

  static func bestand(_ regel: String) -> URL? {
    var r = regel.trimmingCharacters(in: .whitespaces)
    if r.count > 1, let a = r.first, a == r.last, a == "'" || a == "\"" { r = String(r.dropFirst().dropLast()) }
    let u: URL
    if r.hasPrefix("file://"), let f = URL(string: r) { u = f }
    else if r.hasPrefix("/") { u = URL(fileURLWithPath: r.replacingOccurrences(of: "\\ ", with: " ")) }
    else if r.hasPrefix("~/") { u = URL(fileURLWithPath: (r as NSString).expandingTildeInPath) }
    else { return nil }
    var map: ObjCBool = false
    guard soorten.contains(u.pathExtension.lowercased()), FileManager.default.fileExists(atPath: u.path, isDirectory: &map), !map.boolValue else { return nil }
    return u
  }
}
