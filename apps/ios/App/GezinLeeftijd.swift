// Wie in een Family-account 18 wordt (30 nov 2026: "als iemand 18 is in een familie account ze zelf ook gwn een pro
// account gebruiken automatisch en dat ouders niks meer kunnen doen"). Vanaf de 18e verjaardag, uit de geboortedatum die de
// ouder invulde (Apple Delen met gezin als controle waar dat kan): een eigen Pro met de gratis week, uit de pot van het gezin,
// geen Junior-grenzen en geen goedkeuring van ouders meer, en ouders zien niets meer. Chats en geheugen blijven van het lid zelf.
// Zelfde bestand op de iPhone (App/) en de Mac.
import Foundation

enum GezinLeeftijd {
  static let volwassen = 18
  /// Hoe oud iemand is op `nu`, in hele jaren (verjaardag telt mee op de dag zelf).
  static func leeftijd(geboren: Date, nu: Date = Date(), kalender: Calendar = .current) -> Int {
    max(0, kalender.dateComponents([.year], from: kalender.startOfDay(for: geboren), to: kalender.startOfDay(for: nu)).year ?? 0)
  }
  static func isVolwassen(geboren: Date?, nu: Date = Date(), kalender: Calendar = .current) -> Bool {
    guard let geboren else { return false }
    return leeftijd(geboren: geboren, nu: nu, kalender: kalender) >= volwassen
  }
  /// Wat ouders nog mogen bij dit lid: bij een volwassene niets.
  static func ouderMag(geboren: Date?, nu: Date = Date()) -> Bool { !isVolwassen(geboren: geboren, nu: nu) }
  /// Wanneer iemand 18 wordt (voor het seintje vooraf).
  static func achttien(geboren: Date, kalender: Calendar = .current) -> Date? {
    kalender.date(byAdding: .year, value: volwassen, to: kalender.startOfDay(for: geboren))
  }
}
