// Bibliotheek: Media (28 nov 2026, Muse-functies stap 6). De plaatjes die Melo maakte (Plaatjes.swift) staan als kopie in je
// Melo-map, vak Plaatjes (MeloMapBewaar.plaatje). Dit leest die map; niets gaat ergens anders heen tot jij tikt op
// "Bewaar in Foto's" of "Bewaar als…". Alleen Foundation.
import Foundation

struct MediaItem: Identifiable, Equatable, Sendable {
  var id: String { url.path }
  let url: URL
  let naam: String
  let datum: Date
}

enum Media {
  static let soorten: Set<String> = ["png", "jpg", "jpeg", "heic", "gif", "webp", "tiff"]

  /// Alle plaatjes in de map (ook in submappen), nieuwste eerst. Geen map: leeg.
  static func uit(_ map: URL?, fm: FileManager = .default) -> [MediaItem] {
    guard let map, let e = fm.enumerator(at: map, includingPropertiesForKeys: [.contentModificationDateKey, .isRegularFileKey], options: [.skipsHiddenFiles]) else { return [] }
    var uit: [MediaItem] = []
    for case let u as URL in e where soorten.contains(u.pathExtension.lowercased()) {
      let w = try? u.resourceValues(forKeys: [.contentModificationDateKey, .isRegularFileKey])
      guard w?.isRegularFile == true else { continue }
      uit.append(MediaItem(url: u, naam: u.deletingPathExtension().lastPathComponent, datum: w?.contentModificationDate ?? .distantPast))
    }
    return uit.sorted { $0.datum == $1.datum ? $0.naam < $1.naam : $0.datum > $1.datum }
  }

  /// Een vrije naam in een map: "Kat.png", anders "Kat 2.png".
  static func vrijeNaam(_ naam: String, in map: URL, fm: FileManager = .default) -> URL {
    let ext = (naam as NSString).pathExtension, basis = (naam as NSString).deletingPathExtension
    var u = map.appendingPathComponent(naam), n = 2
    while fm.fileExists(atPath: u.path) { u = map.appendingPathComponent("\(basis) \(n)" + (ext.isEmpty ? "" : ".\(ext)")); n += 1 }
    return u
  }
}
