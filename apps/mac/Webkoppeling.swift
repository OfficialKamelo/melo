// Links naar kamelo.eu die Melo openen (Associated Domains, 12 nov 2026). Alleen paden onder /open/ zijn van de app; de rest
// van de site (ook /melo/, Melo Chat op het web) blijft in Safari. Staat de app er niet op, dan opent dezelfde link een pagina
// op kamelo.eu (kamelo-website, /open/). www.kamelo.eu stuurt door naar kamelo.eu en telt daarom niet mee: Apple volgt voor
// het bestand apple-app-site-association geen doorverwijzing.
//
//   https://kamelo.eu/open/vraag?tekst=…   de chat met die tekst in het veld (nooit vanzelf versturen)
//   https://kamelo.eu/open/pro             het koopscherm van Melo Pro
//   https://kamelo.eu/open                 de chat
//
// Elke site kan zo'n link maken. Daarom, net als bij melo:// (beveiligingsaudit 5 nov): de tekst komt alleen in het veld,
// jij tikt op versturen; hooguit 500 tekens, zonder stuurtekens. Alleen Foundation, te toetsen op de Mac (toets-webkoppeling.sh).
// Zelfde bestand als Gedeeld/Webkoppeling.swift in melo-ios.
import Foundation

enum Webkoppeling {
  static let domein = "kamelo.eu"
  static let maxTekst = 500

  enum Doel: Equatable { case chat, vraag(String), pro }

  /// Wat een link naar kamelo.eu in Melo opent, of nil als het geen link voor de app is (dan doet de app niets).
  static func doel(_ url: URL) -> Doel? {
    guard url.scheme?.lowercased() == "https", url.host?.lowercased() == domein,
          let c = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
    let delen = c.path.split(separator: "/").map { $0.lowercased() }
    guard delen.first == "open" else { return nil }
    switch delen.count > 1 ? delen[1] : "" {
    case "": return .chat
    case "vraag":
      let t = schoon(c.queryItems?.first { $0.name == "tekst" }?.value ?? "")
      return t.isEmpty ? .chat : .vraag(t)
    case "pro": return .pro
    // Ook /open/weekdagboek (tot 15 nov het Weekdagboek op de iPhone, nu weg): gewoon de chat.
    default: return .chat   // een nieuwer pad dat deze versie nog niet kent: gewoon de chat
    }
  }

  /// Geen stuurtekens (wel regeleinden), witruimte eraf, hooguit `maxTekst` tekens.
  static func schoon(_ s: String) -> String {
    let zonder = String(String.UnicodeScalarView(s.unicodeScalars.filter { $0 == "\n" || !CharacterSet.controlCharacters.contains($0) }))
    return String(zonder.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxTekst))
  }
}
