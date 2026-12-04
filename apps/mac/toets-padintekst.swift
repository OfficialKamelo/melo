// Hoort bij toets-padintekst.sh.
import Foundation

@main struct ToetsPadInTekst {
  static func main() throws {
    var fout = 0
    func check(_ ok: Bool, _ wat: String) { print(ok ? "ok  " : "FOUT", wat); if !ok { fout += 1 } }
    let fm = FileManager.default
    let map = fm.temporaryDirectory.appendingPathComponent("NSIRD_screencaptureui_\(UUID().uuidString.prefix(6))")
    try fm.createDirectory(at: map, withIntermediateDirectories: true)
    let shot = map.appendingPathComponent("Schermafbeelding 2026-10-27 om 10.57.11.png")
    let pdf = map.appendingPathComponent("rekening.pdf")
    try Data([0x89, 0x50, 0x4E, 0x47]).write(to: shot); try Data("%PDF".utf8).write(to: pdf)
    defer { try? fm.removeItem(at: map) }

    var r = PadInTekst.scheid(shot.path)
    check(r.bestanden == [shot] && r.rest.isEmpty, "alleen het pad (zoals in het screenshot van Robin): bijlage, geen tekst")
    r = PadInTekst.scheid("what do i reply?\n" + shot.path)
    check(r.bestanden == [shot] && r.rest == "what do i reply?", "vraag + pad: vraag blijft, pad wordt bijlage")
    r = PadInTekst.scheid(shot.absoluteString + "\n" + pdf.path)
    check(r.bestanden == [shot, pdf], "file:// en twee bestanden")
    r = PadInTekst.scheid("'\(shot.path)'")
    check(r.bestanden == [shot], "tussen aanhalingstekens")
    r = PadInTekst.scheid(shot.path.replacingOccurrences(of: " ", with: "\\ "))
    check(r.bestanden == [shot], "met \\ voor de spaties (Terminal-stijl)")
    r = PadInTekst.scheid("/tmp/bestaat-niet-\(UUID().uuidString).png")
    check(r.bestanden.isEmpty && !r.rest.isEmpty, "bestaat niet: blijft gewone tekst")
    r = PadInTekst.scheid(map.path)
    check(r.bestanden.isEmpty, "een map is geen bijlage")
    r = PadInTekst.scheid("Kijk eens naar /etc/hosts en zeg wat je ziet")
    check(r.bestanden.isEmpty, "een pad midden in een zin blijft tekst")
    r = PadInTekst.scheid("/etc/hosts")
    check(r.bestanden.isEmpty, "geen afbeelding of pdf: blijft tekst")
    print(fout == 0 ? "Alles goed." : "\(fout) fout(en)."); if fout > 0 { exit(1) }
  }
}
