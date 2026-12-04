// Maakt melo-bol.png (1024 × 1024, doorzichtig): de bol uit de ronde invoer (MeloBol in Startscherm.swift, stand in rust,
// hoek 210°), groot getekend voor het app-icoon (26 okt 2026: "change the logo of the app to the blue thing").
// Gebruik: swift maak-bol.swift <uit.png> [vlak]. Met "vlak" vult het blauw het hele vierkant tot de rand (26 okt:
// "maak het niet een rondje. maar het blauwe moet tot de zijkant komen"); maak-icoon.swift knipt het in de vorm van het icoon.
import SwiftUI

extension Color { init(hex: UInt32) { self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255) } }

struct Bol: View {
  let grootte: CGFloat
  var body: some View {
    ZStack {
      Circle().fill(AngularGradient(colors: [Color(hex: 0x1559D6), Color(hex: 0x1A8CFF), Color(hex: 0x4FC3E8), Color(hex: 0x13B3A5), Color(hex: 0x1A8CFF), Color(hex: 0x1559D6)], center: .center, angle: .degrees(210)))
        .blur(radius: grootte * 0.12)
      Circle().fill(RadialGradient(colors: [.white.opacity(0.7), .white.opacity(0)], center: UnitPoint(x: 0.32, y: 0.26), startRadius: 0, endRadius: grootte * 0.36))
      Circle().fill(RadialGradient(colors: [.clear, Color(hex: 0x1559D6).opacity(0.35)], center: .center, startRadius: grootte * 0.28, endRadius: grootte * 0.56))
    }
    .frame(width: grootte, height: grootte).clipShape(Circle())
  }
}

/// Hetzelfde verloop, glans en donkere rand, maar als vierkant dat tot de rand loopt.
struct Vlak: View {
  let grootte: CGFloat
  var body: some View {
    ZStack {
      Rectangle().fill(AngularGradient(colors: [Color(hex: 0x1559D6), Color(hex: 0x1A8CFF), Color(hex: 0x4FC3E8), Color(hex: 0x13B3A5), Color(hex: 0x1A8CFF), Color(hex: 0x1559D6)], center: .center, angle: .degrees(210)))
        .frame(width: grootte * 1.4, height: grootte * 1.4).blur(radius: grootte * 0.12)
      Rectangle().fill(RadialGradient(colors: [.white.opacity(0.6), .white.opacity(0)], center: UnitPoint(x: 0.3, y: 0.24), startRadius: 0, endRadius: grootte * 0.5))
      Rectangle().fill(RadialGradient(colors: [.clear, Color(hex: 0x1559D6).opacity(0.3)], center: .center, startRadius: grootte * 0.3, endRadius: grootte * 0.75))
    }
    .frame(width: grootte, height: grootte).clipped()
  }
}

@MainActor func maak() {
  let vlak = CommandLine.arguments.count > 2 && CommandLine.arguments[2] == "vlak"
  let r = vlak ? ImageRenderer(content: AnyView(Vlak(grootte: 1024))) : ImageRenderer(content: AnyView(Bol(grootte: 1024))); r.scale = 1
  guard let cg = r.cgImage else { fatalError("bol niet te tekenen") }
  let doel = CGImageDestinationCreateWithURL(URL(fileURLWithPath: CommandLine.arguments[1]) as CFURL, "public.png" as CFString, 1, nil)!
  CGImageDestinationAddImage(doel, cg, nil); CGImageDestinationFinalize(doel)
}
MainActor.assumeIsolated { maak() }
