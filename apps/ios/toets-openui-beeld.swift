// Beeldtoets OpenUI in Melo (2 dec 2026): tekent elk voorbeeld uit openui-voorbeelden/ met MeloUIVlak (MeloUIVlak.swift) zonder
// venster en zonder simulator (ImageRenderer, scale 2), op breedte 390 (iPhone) en 700 (Mac), licht en donker. Schrijft de
// PNG's naar $MELO_MOMENT_MAP en eist per beeld: het bestand bestaat, het is zo breed als gevraagd, het is hoger dan een
// regel en het is niet één egale kleur (een leeg vlak telt niet). Print de paden, zodat iemand ze kan bekijken.
// Aparte toetsschrijver (docs/testen/TOETS-EERST.md), geschreven voordat MeloUIVlak er was. Geen netwerk, geen echte gegevens.
//   sh toets-openui-beeld.sh
import AppKit
import SwiftUI

@MainActor @main struct ToetsOpenUIBeeld {
  static var goed = 0, fout = 0
  static func kijk(_ ok: Bool, _ naam: String, _ extra: @autoclosure () -> String = "") {
    if ok { goed += 1; print("  ✓ \(naam)") } else { fout += 1; print("  ✗ \(naam) \(extra())") }
  }

  /// Telt de verschillende kleuren in het beeld (tot `genoeg`), zelf uitgerekend uit de pixels.
  static func kleuren(_ c: CGImage, genoeg: Int = 3) -> Int {
    let b = c.width, h = c.height
    guard b > 0, h > 0, let ctx = CGContext(data: nil, width: b, height: h, bitsPerComponent: 8, bytesPerRow: b * 4,
                                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
          let data = ctx.data else { return 0 }
    ctx.draw(c, in: CGRect(x: 0, y: 0, width: b, height: h))
    let px = data.bindMemory(to: UInt32.self, capacity: b * h)
    var gezien = Set<UInt32>()
    var i = 0
    while i < b * h { gezien.insert(px[i]); if gezien.count >= genoeg { break }; i += 7 }
    return gezien.count
  }

  static func main() {
    let env = ProcessInfo.processInfo.environment
    let map = env["MELO_MOMENT_MAP"] ?? ((env["TMPDIR"] ?? "/tmp") + "/melo-openui-beeld")
    let voorbeelden = env["OPENUI_VOORBEELDEN"] ?? "openui-voorbeelden"
    try? FileManager.default.createDirectory(atPath: map, withIntermediateDirectories: true)
    let bestanden = ((try? FileManager.default.contentsOfDirectory(atPath: voorbeelden)) ?? []).filter { $0.hasSuffix(".txt") }.sorted()
    kijk(bestanden.count == 10, "tien voorbeelden in \(voorbeelden)/", "\(bestanden)")
    var paden: [String] = []

    for b in bestanden {
      let naam = String(b.dropLast(4))
      guard let tekst = try? String(contentsOfFile: "\(voorbeelden)/\(b)", encoding: .utf8) else { kijk(false, "\(b) gelezen"); continue }
      guard let antwoord = MeloUIAntwoord.lees(tekst) else {
        // Gewone tekst krijgt de gewone chatweergave, geen vlak. Alleen het voorbeeld met de gewone vraag mag hier komen.
        kijk(naam.contains("gewone-vraag"), "\(naam): geen programma, gewone tekst")
        continue
      }
      for breedte in [CGFloat(390), 700] {
        for (schema, s) in [(ColorScheme.light, "licht"), (.dark, "donker")] {
          let beeld = MeloUIVlak(antwoord: antwoord)
            .frame(width: breedte)
            .fixedSize(horizontal: false, vertical: true)
            .background(schema == .dark ? Color.black : Color.white)
            .environment(\.colorScheme, schema)
          let pad = "\(map)/\(naam)-\(Int(breedte))-\(s).png"
          try? FileManager.default.removeItem(atPath: pad)
          var cg: CGImage?
          NSAppearance(named: schema == .dark ? .darkAqua : .aqua)!.performAsCurrentDrawingAppearance {
            let r = ImageRenderer(content: beeld)
            r.scale = 2
            cg = r.cgImage
          }
          guard let cg, let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else {
            kijk(false, "\(naam) \(Int(breedte)) \(s): getekend"); continue
          }
          try? png.write(to: URL(fileURLWithPath: pad))
          let bestaat = FileManager.default.fileExists(atPath: pad)
          kijk(bestaat && cg.width > 0, "\(naam) \(Int(breedte)) \(s): beeld bestaat", pad)
          kijk(cg.width == Int(breedte) * 2, "\(naam) \(Int(breedte)) \(s): breedte \(Int(breedte) * 2) px", "\(cg.width)")
          kijk(cg.height >= 80, "\(naam) \(Int(breedte)) \(s): hoger dan een regel", "\(cg.height) px")
          kijk(kleuren(cg) >= 2, "\(naam) \(Int(breedte)) \(s): niet leeg (meer dan één kleur)")
          if bestaat { paden.append(pad) }
        }
      }
    }
    kijk(paden.count >= 32, "minstens acht voorbeelden getekend, vier keer elk (\(paden.count) beelden)")

    print("\nBeelden in \(map):")
    for p in paden { print("  \(p)") }
    print("\ntoets-openui-beeld: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
