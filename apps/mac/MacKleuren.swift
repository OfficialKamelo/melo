// Namen van de iPhone op de Mac (8 nov 2026, af-mac): ReisKaart.swift, OpeningstijdenKaart.swift en BestandKaart.swift komen
// uit melo-ios (App/) en gebruiken UIImage, Color(.label) en meeschalend(). Hier staan die namen voor AppKit, zodat die
// bestanden op de Mac bijna gelijk kunnen blijven aan de iPhone. Alleen kleuren, beelden en maten; geen gedrag.
import SwiftUI
import AppKit

typealias UIImage = NSImage

extension Image {
  init(uiImage: NSImage) { self.init(nsImage: uiImage) }
}

extension NSColor {
  static var label: NSColor { .labelColor }
  static var secondaryLabel: NSColor { .secondaryLabelColor }
  static var tertiaryLabel: NSColor { .tertiaryLabelColor }
  /// De achtergrond van een kaart: wit, in donker de achtergrond van een venster.
  static var systemBackground: NSColor { .textBackgroundColor }
  static var secondarySystemBackground: NSColor { .controlBackgroundColor }
  /// Het grijze vlak van een knop, zoals tertiarySystemFill op de iPhone.
  static var tertiarySystemFill: NSColor { .quaternaryLabelColor.withAlphaComponent(0.12) }
}

extension Color {
  init(uiColor: NSColor) { self.init(nsColor: uiColor) }
}

/// Lettermaten van de iPhone, iets kleiner op de Mac (zoals NieuweAutomatisering.swift: × 0,85).
func macMaat(_ s: CGFloat) -> CGFloat { (s * 0.85).rounded() }

extension MeloGezicht {
  /// Het blauw van Melo, zoals op de iPhone (App/MeloGezicht.swift).
  static let blauw = Color(hex: 0x1A8CFF)
}
