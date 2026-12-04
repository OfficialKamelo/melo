// De kleuren van de borden (23 nov 2026, Mobbin-mockups), licht en donker. Werkt op iPhone en Mac en in een toets zonder venster.
import SwiftUI

enum MeloKleur {
  /// Een kleur die zelf licht of donker wordt.
  static func paar(_ licht: UInt32, _ donker: UInt32) -> Color {
#if canImport(UIKit)
    Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex6: donker) : UIColor(hex6: licht) })
#else
    Color(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(hex6: donker) : NSColor(hex6: licht) })
#endif
  }
  /// Een kaart die bovenop ligt (de goedkeuringskaart): wit, donker een tint lichter dan de achtergrond.
  static let kaart = paar(0xFFFFFF, 0x1C1C1E)
  /// Een rustig vlak (de bon, Je ochtend, een rij).
  static let vlak = paar(0xF5F5F7, 0x1C1C1E)
  /// Een knop op een rustig vlak.
  static let knop = paar(0xFFFFFF, 0x2C2C2E)
  static let lijn = paar(0xE5E5EA, 0x38383A)
  static let tekst = paar(0x1D1D1F, 0xF5F5F7)
  static let grijs = paar(0x6E6E73, 0xA1A1A6)
  /// De grote knop: donker op licht, licht op donker.
  static let hoofd = paar(0x1D1D1F, 0xF5F5F7)
  static let opHoofd = paar(0xFFFFFF, 0x1D1D1F)
  static let uitKnop = paar(0xE5E5EA, 0x2C2C2E)
  static let vinkRand = paar(0xC7C7CC, 0x636366)
  /// "Wacht op jou".
  static let wachtTekst = paar(0xA15C00, 0xFFC266)
  static let wachtVlak = paar(0xFFF4E0, 0x3A2A10)
  static let groen = paar(0x1A7F3C, 0x30B158)
  static let link = paar(0x0A6CD6, 0x4DA6FF)
  static let rood = paar(0xD70015, 0xFF453A)
  static let blauw = paar(0x1A8CFF, 0x1A8CFF)
  /// De balk "Zet terug": donker in allebei.
  static let balk = paar(0x1D1D1F, 0x2C2C2E)
  static let tijdlijn = paar(0x4DA6FF, 0x4DA6FF)
}

/// Een knop zonder eigen stijl: iets lichter bij een tik, en niet vager als hij uit staat (de kleur zegt dat al).
struct KaalKnop: ButtonStyle {
  func makeBody(configuration c: Configuration) -> some View { c.label.opacity(c.isPressed ? 0.7 : 1).contentShape(Rectangle()) }
}

#if canImport(UIKit)
private extension UIColor {
  convenience init(hex6 h: UInt32) { self.init(red: CGFloat((h >> 16) & 0xFF) / 255, green: CGFloat((h >> 8) & 0xFF) / 255, blue: CGFloat(h & 0xFF) / 255, alpha: 1) }
}
#else
private extension NSColor {
  convenience init(hex6 h: UInt32) { self.init(srgbRed: CGFloat((h >> 16) & 0xFF) / 255, green: CGFloat((h >> 8) & 0xFF) / 255, blue: CGFloat(h & 0xFF) / 255, alpha: 1) }
}
#endif
