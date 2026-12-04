// Probleem melden (28 nov 2026, Muse-functies stap 14). Een formulier: onderwerp, wat er gebeurde, en als jij dat aanzet een
// schermafbeelding van alleen het venster van Melo. Je ziet vooraf precies wat er weggaat (de JSON, en hoe groot de
// afbeelding is); er gaat niets weg zonder jouw tik op Verstuur. Je krijgt een meldingsnummer. Geen naam, geen mailadres,
// geen gesprekken, geen IP-logboek bij Kamelo (de feedback-worker bewaart alleen wat hier staat, een jaar). Gelijk op iPhone en Mac.
// Alleen Foundation.
import Foundation

struct Melding: Equatable, Sendable {
  enum Onderwerp: String, CaseIterable, Sendable, Codable {
    case werktNiet, antwoordKlopt, idee, anders
    var naam: String {
      switch self {
      case .werktNiet: L("Iets werkt niet", "Something's broken")
      case .antwoordKlopt: L("Antwoord klopt niet", "Wrong answer")
      case .idee: L("Idee", "Idea")
      case .anders: L("Anders", "Other")
      }
    }
  }
  var onderwerp: Onderwerp = .werktNiet
  var tekst = ""
  var versie = ""
  var systeem = ""
  var ticket = Melding.nieuwTicket()
  /// PNG van het venster van Melo, alleen als jij het aanzet.
  var scherm: Data? = nil

  static let adres = URL(string: "https://api.kamelo.eu/melden")!
  static let max = 2000

  /// "MEL-7K3QF9": zes tekens zonder 0/O/1/I.
  static func nieuwTicket() -> String {
    let tekens = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
    return "MEL-" + String((0..<6).map { _ in tekens.randomElement()! })
  }

  /// Kan hij weg? Nil = ja; anders waarom niet.
  var probleem: String? {
    let t = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
    if t.count < 5 { return L("Schrijf in een paar woorden wat er gebeurde.", "Write in a few words what happened.") }
    if t.count > Self.max { return L("Hooguit \(Self.max) tekens.", "At most \(Self.max) characters.") }
    return nil
  }

  /// Wat er precies weggaat (de afbeelding als base64 erin, als die aan staat).
  func json() -> Data {
    var d: [String: Any] = ["ticket": ticket, "onderwerp": onderwerp.rawValue, "tekst": tekst.trimmingCharacters(in: .whitespacesAndNewlines),
                            "versie": versie, "systeem": systeem]
    if let scherm { d["scherm"] = scherm.base64EncodedString() }
    return (try? JSONSerialization.data(withJSONObject: d, options: [.prettyPrinted, .sortedKeys])) ?? Data()
  }
  /// Wat je vooraf ziet: dezelfde JSON, maar de afbeelding als "(afbeelding, 120 kB)".
  func voorbeeld() -> String {
    var d: [String: Any] = ["ticket": ticket, "onderwerp": onderwerp.rawValue, "tekst": tekst.trimmingCharacters(in: .whitespacesAndNewlines),
                            "versie": versie, "systeem": systeem]
    if let scherm { d["scherm"] = L("(afbeelding van het venster van Melo, \(Swift.max(1, scherm.count / 1024)) kB)", "(image of Melo's window, \(Swift.max(1, scherm.count / 1024)) kB)") }
    return (try? JSONSerialization.data(withJSONObject: d, options: [.prettyPrinted, .sortedKeys])).flatMap { String(data: $0, encoding: .utf8) } ?? ""
  }

  func verzoek() -> URLRequest {
    var r = URLRequest(url: Self.adres)
    r.httpMethod = "POST"; r.httpBody = json(); r.timeoutInterval = 20
    r.setValue("application/json", forHTTPHeaderField: "Content-Type")
    r.setValue("Melo", forHTTPHeaderField: "User-Agent")
    return r
  }
}
