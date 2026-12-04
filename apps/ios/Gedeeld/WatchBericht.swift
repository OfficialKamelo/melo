// Melo op de Apple Watch (28 okt 2026: "apple watch wordt een pro feature"; branch secretaris, na 1.1). Wat iPhone en
// Watch elkaar sturen via WatchConnectivity (geen server): de stand (Pro, open kaarten, volgende vertrek) van de iPhone naar
// de Watch, en ja / nee / een gedicteerde zin / terugdraaien van de Watch naar de iPhone. Alleen Foundation, zodat
// toets-watch.sh het los toetst. Zit in de iPhone-app (App/WatchBrug.swift) en in de Watch-app (Watch/).
// Sinds 11 nov (Meteen: "dit moet sws gebeuren eigenlijk... behalve als je in de app werkt"): een zin die je op je pols
// dicteert gaat meteen in Agenda of Herinneringen, en het antwoord heeft een id om terug te draaien. De open kaarten op de
// Watch zijn taken die in de app startten en op Zet erin wachten.
// De gespiegelde iPhone-melding met Zet erin / Niet doen komt ook zonder Pro op de Watch; dat regelt iOS zelf.
import Foundation

struct WatchKaart: Codable, Hashable, Identifiable, Sendable {
  var id: String
  var titel: String
  /// "vrijdag 20:00 · Agenda"
  var regel: String
  /// SF Symbol: "calendar", "bell", "checklist".
  var icoon: String
}

/// Wat de Watch toont. De iPhone stuurt het als applicationContext: alleen het nieuwste telt.
struct WatchStand: Codable, Equatable, Sendable {
  var pro: Bool
  var kaarten: [WatchKaart]
  /// De volgende afspraak met een vertrektijd (voor de complicatie), of nil.
  var vertrekTitel: String?
  var vertrek: Date?
  var gemaakt = Date()

  static let sleutel = "stand"
  func woordenboek() -> [String: Any] {
    guard let d = try? JSONEncoder().encode(self) else { return [:] }
    return [Self.sleutel: d]
  }
  init(pro: Bool, kaarten: [WatchKaart], vertrekTitel: String? = nil, vertrek: Date? = nil) {
    self.pro = pro; self.kaarten = kaarten; self.vertrekTitel = vertrekTitel; self.vertrek = vertrek
  }
  init?(_ w: [String: Any]) {
    guard let d = w[Self.sleutel] as? Data, let s = try? JSONDecoder().decode(WatchStand.self, from: d) else { return nil }
    self = s
  }
}

/// Van de Watch naar de iPhone. `terug`: draai terug wat een dictaat net meteen erin zette (de id uit WatchAntwoord).
enum WatchVraag: Equatable, Sendable {
  case ja(String), nee(String), zin(String), terug(String), pro

  func woordenboek() -> [String: Any] {
    switch self {
    case .ja(let id): ["soort": "ja", "id": id]
    case .nee(let id): ["soort": "nee", "id": id]
    case .zin(let t): ["soort": "zin", "tekst": t]
    case .terug(let id): ["soort": "terug", "id": id]
    case .pro: ["soort": "pro"]
    }
  }
  init?(_ w: [String: Any]) {
    switch w["soort"] as? String {
    case "ja": guard let id = w["id"] as? String else { return nil }; self = .ja(id)
    case "nee": guard let id = w["id"] as? String else { return nil }; self = .nee(id)
    case "zin": guard let t = w["tekst"] as? String, !t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }; self = .zin(String(t.prefix(300)))
    case "terug": guard let id = w["id"] as? String, !id.isEmpty else { return nil }; self = .terug(id)
    case "pro": self = .pro
    default: return nil
    }
  }
}

/// Het antwoord van de iPhone op een vraag van de Watch: wat er gebeurde, eventueel een kaart, en bij wat meteen erin ging de
/// id om terug te draaien (Meteen.bewaar op de iPhone).
struct WatchAntwoord: Codable, Equatable, Sendable {
  var tekst: String
  var kaart: WatchKaart?
  var terug: String?
  func woordenboek() -> [String: Any] { (try? JSONEncoder().encode(self)).map { ["antwoord": $0] } ?? [:] }
  init(tekst: String, kaart: WatchKaart? = nil, terug: String? = nil) { self.tekst = tekst; self.kaart = kaart; self.terug = terug }
  init?(_ w: [String: Any]) {
    guard let d = w["antwoord"] as? Data, let a = try? JSONDecoder().decode(WatchAntwoord.self, from: d) else { return nil }
    self = a
  }
}
