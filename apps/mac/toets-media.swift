// Toets voor Media (Media.swift, Muse-functies stap 6). In een tijdelijke map, niet je Melo-map of Foto's. sh toets-media.sh
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ kreeg: String = "") { if ok { goed += 1; print("✓ " + naam) } else { fout += 1; print("✗ " + naam + (kreeg.isEmpty ? "" : " (kreeg: \(kreeg))")) } }

@main struct ToetsMedia {
  static func main() throws {
    let fm = FileManager.default
    let map = fm.temporaryDirectory.appendingPathComponent("toets-media-\(UUID().uuidString)", isDirectory: true)
    defer { try? fm.removeItem(at: map) }
    check(Media.uit(map).isEmpty, "geen map: leeg")
    check(Media.uit(nil).isEmpty, "geen Melo-map: leeg")
    try fm.createDirectory(at: map.appendingPathComponent("2026-11"), withIntermediateDirectories: true)
    let oud = map.appendingPathComponent("Kat.png"), nieuw = map.appendingPathComponent("2026-11/Hond.JPG")
    try Data([1]).write(to: oud); try Data([2]).write(to: nieuw)
    try Data([3]).write(to: map.appendingPathComponent("brief.pdf"))
    try Data([4]).write(to: map.appendingPathComponent(".verborgen.png"))
    try fm.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -3600)], ofItemAtPath: oud.path)
    let l = Media.uit(map)
    check(l.map(\.naam) == ["Hond", "Kat"], "alleen plaatjes, ook in submappen, nieuwste eerst", l.map(\.naam).joined(separator: ","))
    check(Media.vrijeNaam("Kat.png", in: map).lastPathComponent == "Kat 2.png", "bestaat al: Kat 2.png")
    check(Media.vrijeNaam("Vis.png", in: map).lastPathComponent == "Vis.png", "vrij: zelfde naam")
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
