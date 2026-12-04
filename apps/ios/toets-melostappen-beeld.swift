// Beeldtoets: wat Melo doet (2 dec 2026, opdracht B punt 5). Tekent de stappen uit MeloStappenVlak.swift zonder venster en
// zonder simulator (ImageRenderer, scale 2), op breedte 390 (iPhone) en 700 (Mac), licht en donker:
//   - MeloStappenRegel(stap:): de live regel, bezig met 2 stappen (de tweede staat er);
//   - MeloStappenKlaar(verslag:open:): ingeklapt, opengeklapt zonder nagedacht en opengeklapt met nagedacht.
// Schrijft de PNG's naar $MELO_MOMENT_MAP en eist per beeld: het bestand bestaat, het is zo breed als gevraagd, het is niet
// één egale kleur. Ingeklapt is één dunne regel; opengeklapt is hoger dan ingeklapt; met nagedacht niet lager dan zonder.
// Print de paden, zodat iemand ze kan bekijken. Aparte toetsschrijver (docs/testen/TOETS-EERST.md), geschreven voordat
// MeloStappenVlak er was. Geen netwerk, verzonnen gegevens.
//   sh toets-melostappen-beeld.sh
import AppKit
import SwiftUI

@MainActor @main struct ToetsMeloStappenBeeld {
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
    while i < b * h { gezien.insert(px[i]); if gezien.count >= genoeg { break }; i += 3 }
    return gezien.count
  }

  static func teken<V: View>(_ v: V, naam: String, breedte: CGFloat, schema: ColorScheme, map: String) -> (CGImage, String)? {
    let s = schema == .dark ? "donker" : "licht"
    let beeld = v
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
    guard let cg, let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else { return nil }
    try? png.write(to: URL(fileURLWithPath: pad))
    return (cg, pad)
  }

  static func main() {
    let env = ProcessInfo.processInfo.environment
    let map = env["MELO_MOMENT_MAP"] ?? ((env["TMPDIR"] ?? "/tmp") + "/melo-stappen-beeld")
    try? FileManager.default.createDirectory(atPath: map, withIntermediateDirectories: true)
    var paden: [String] = []

    // Verzonnen stappen: geen echte zoekterm, geen echte agenda.
    let stappen = [MeloStap(.zoekt, term: "openingstijden bibliotheek Voorbeeldstad"), MeloStap(.agenda, dag: "morgen"),
                   MeloStap(.mail, aantal: 3), MeloStap(.afspraak)]
    let zonder = MeloStappenVerslag(stappen: stappen, duur: 6, nagedacht: nil)
    let met = MeloStappenVerslag(stappen: stappen, duur: 6,
                                 nagedacht: "Eerst kijk ik in de agenda van morgen. Daarna zoek ik de openingstijden en zet ik een afspraak klaar om 10:00.")

    for breedte in [CGFloat(390), 700] {
      for schema in [ColorScheme.light, .dark] {
        let s = schema == .dark ? "donker" : "licht"
        var hoogte: [String: Int] = [:]
        let gevallen: [(String, AnyView)] = [
          ("regel-bezig", AnyView(MeloStappenRegel(stap: stappen[1]))),
          ("klaar-dicht", AnyView(MeloStappenKlaar(verslag: zonder, open: false))),
          ("klaar-open", AnyView(MeloStappenKlaar(verslag: zonder, open: true))),
          ("klaar-dicht-nagedacht", AnyView(MeloStappenKlaar(verslag: met, open: false))),
          ("klaar-open-nagedacht", AnyView(MeloStappenKlaar(verslag: met, open: true)))]
        for (naam, v) in gevallen {
          guard let (cg, pad) = teken(v, naam: naam, breedte: breedte, schema: schema, map: map) else {
            kijk(false, "\(naam) \(Int(breedte)) \(s): getekend"); continue
          }
          let bestaat = FileManager.default.fileExists(atPath: pad)
          kijk(bestaat, "\(naam) \(Int(breedte)) \(s): beeld bestaat", pad)
          kijk(cg.width == Int(breedte) * 2, "\(naam) \(Int(breedte)) \(s): breedte \(Int(breedte) * 2) px", "\(cg.width)")
          kijk(cg.height >= 24, "\(naam) \(Int(breedte)) \(s): minstens een regel hoog", "\(cg.height) px")
          kijk(kleuren(cg) >= 2, "\(naam) \(Int(breedte)) \(s): niet leeg (meer dan één kleur)")
          hoogte[naam] = cg.height
          if bestaat { paden.append(pad) }
        }
        let regel = hoogte["regel-bezig"] ?? 0, dicht = hoogte["klaar-dicht"] ?? 0, open = hoogte["klaar-open"] ?? 0
        let dichtN = hoogte["klaar-dicht-nagedacht"] ?? 0, openN = hoogte["klaar-open-nagedacht"] ?? 0
        kijk(regel > 0 && regel <= 140, "\(Int(breedte)) \(s): de live regel is één rustige regel (hooguit 70 pt)", "\(regel / 2) pt")
        kijk(dicht > 0 && dicht <= 140, "\(Int(breedte)) \(s): ingeklapt is één dunne regel (hooguit 70 pt)", "\(dicht / 2) pt")
        kijk(dichtN > 0 && dichtN <= 140, "\(Int(breedte)) \(s): ingeklapt met nagedacht ook één dunne regel", "\(dichtN / 2) pt")
        kijk(open > dicht, "\(Int(breedte)) \(s): opengeklapt is hoger dan ingeklapt", "\(open) ≤ \(dicht)")
        kijk(open >= dicht + 3 * 24, "\(Int(breedte)) \(s): opengeklapt toont de vier stappen (minstens drie regels meer)", "\(open / 2) pt vs \(dicht / 2) pt")
        kijk(openN >= open, "\(Int(breedte)) \(s): met nagedacht niet lager dan zonder", "\(openN) < \(open)")
      }
    }
    // De live regel zonder stap mag niets of een lege regel tonen, maar moet tekenen zonder te vallen.
    _ = teken(MeloStappenRegel(stap: nil), naam: "regel-leeg", breedte: 390, schema: .light, map: map)
    kijk(true, "regel zonder stap: tekent zonder te vallen")
    kijk(paden.count == 20, "twintig beelden (vijf vormen, twee breedtes, licht en donker)", "\(paden.count)")

    print("\nBeelden in \(map):")
    for p in paden { print("  \(p)") }
    print("\ntoets-melostappen-beeld: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
