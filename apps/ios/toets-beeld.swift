// Toets voor Gedeeld/Beeld.swift: sh toets-beeld.sh. Tekent proefplaatjes (een som, machten, donkere modus, een bonnetje)
// en kijkt of Vision op deze Mac de regels goed leest, ook de exponenten.
import AppKit


func plaatje(_ regels: [String], donker: Bool = false) -> Data {
  let w = 1179, h = 900, grootte: CGFloat = 44
  let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                             isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
  (donker ? NSColor.black : NSColor.white).setFill()
  NSRect(x: 0, y: 0, width: w, height: h).fill()
  var y = CGFloat(h) - 140
  for (i, r) in regels.enumerated() {
    let f = i == 0 ? NSFont.boldSystemFont(ofSize: grootte * 0.8) : NSFont.systemFont(ofSize: grootte)
    (r as NSString).draw(at: NSPoint(x: 80, y: y), withAttributes: [.font: f, .foregroundColor: donker ? NSColor.white : NSColor.black])
    y -= grootte * 2
  }
  NSGraphicsContext.restoreGraphicsState()
  return rep.representation(using: .png, properties: [:])!
}

@main struct Toets {
  static func main() async {
    let gevallen: [([String], Bool, [String])] = [
      (["Wiskunde, opgave 4", "Los op: 3x + 7 = 22"], false, ["Los op: 3x + 7 = 22"]),
      (["Hoofdstuk 6", "x² − 5x + 6 = 0"], false, ["x²-5x +6=0"]),
      (["Pythagoras", "a² + b² = c²", "2x³ − 4 = 50"], false, ["a²+b² =c²", "2x³-4=50"]),
      (["Opgave 3", "x² + 2x − 8 = 0"], true, ["x²+2x-8=0"]),
      (["Notitie", "Afspraak = dinsdag 14:00, kamer 3"], false, ["Afspraak = dinsdag 14:00, kamer 3"]),
      (["Bonnetje", "Melk 1,29", "Totaal 8,77"], false, ["Melk 1,29", "Totaal 8,77"]),
    ]
    var goed = 0
    for (regels, donker, moet) in gevallen {
      let l = await Beeld.lees(plaatje(regels, donker: donker))
      let gelezen = l.tekst.components(separatedBy: "\n")
      let ok = moet.allSatisfy { m in gelezen.contains { $0.replacingOccurrences(of: " ", with: "") == m.replacingOccurrences(of: " ", with: "") } }
      if ok { goed += 1 }
      print(ok ? "✓" : "✗", regels.dropFirst().joined(separator: " / "), "→", gelezen.joined(separator: " / "))
    }
    print("\(goed)/\(gevallen.count) goed")
    exit(goed == gevallen.count ? 0 : 1)
  }
}
