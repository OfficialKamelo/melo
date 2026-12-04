// Uitnodigen en een code inwisselen (28 nov 2026, Muse-functies stap 16). Alleen de rijen en een controle op dit apparaat van de
// vorm van een code; er wordt niets verzilverd, niets verstuurd en niets aan Stripe of het abonnement veranderd (dat hoort bij
// de draad van de herbouw). Alleen in een bouw met -D MELO_UITNODIGEN; standaard niet (de App Store wil geen verborgen
// schakelaars, 2.5.19: zonder de vlag zit het er niet in). Alleen Foundation.
// iPhone: het hele bestand achter de vlag, zodat zonder vlag ook de teksten niet in de bouw zitten.
import Foundation

#if MELO_UITNODIGEN
enum Uitnodigen {
  static let link = URL(string: "https://kamelo.eu")!
  static var bericht: String { L("Ik gebruik Melo, een AI die op je eigen Mac en iPhone werkt: \(link.absoluteString)", "I use Melo, an AI that works on your own Mac and iPhone: \(link.absoluteString)") }

  enum Uitslag: Equatable, Sendable { case vormGoed(String), fout(String) }
  static let tekens = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")

  /// "KAM-ABCD-EFG7": KAM, dan acht tekens zonder 0/O/1/I, het laatste is een controleteken. Hoofdletters en streepjes maken
  /// niet uit. Alleen de vorm: of de code echt iets geeft, weet deze versie niet.
  static func controleer(_ invoer: String) -> Uitslag {
    let s = invoer.uppercased().filter { $0.isLetter || $0.isNumber }
    guard s.hasPrefix("KAM"), s.count == 11 else { return .fout(L("Een code ziet eruit als KAM-ABCD-EFGH.", "A code looks like KAM-ABCD-EFGH.")) }
    let deel = Array(s.dropFirst(3))
    guard deel.allSatisfy({ tekens.contains($0) }) else { return .fout(L("Deze code bevat een teken dat niet kan (0, O, 1 of I).", "This code has a character that can't be in it (0, O, 1 or I).")) }
    guard deel.last == controleteken(Array(deel.dropLast())) else { return .fout(L("Deze code klopt niet. Kijk hem nog eens na.", "This code isn't right. Check it again.")) }
    let net = "KAM-" + String(deel[0..<4]) + "-" + String(deel[4..<8])
    return .vormGoed(net)
  }
  static func controleteken(_ d: [Character]) -> Character {
    let som = d.enumerated().reduce(0) { $0 + (tekens.firstIndex(of: $1.element) ?? 0) * ($1.offset + 1) }
    return tekens[som % tekens.count]
  }
  /// Voor de toets en voor wie codes uitdeelt: een geldige code bij zeven tekens.
  static func maak(_ zeven: String) -> String {
    let d = Array(zeven.uppercased()); return "KAM-" + String(d[0..<4]) + "-" + String(d[4..<7]) + String(controleteken(d))
  }
}
#endif
