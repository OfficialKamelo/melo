// Soepel lezen (data-audit 5 nov, D-02). Eén kapot element, een veld dat een oudere bouw nog niet kende of een waarde uit
// een nieuwere bouw (TestFlight gaat heen en weer) mag nooit een hele lijst laten verdwijnen. Lijsten lezen we daarom per
// element, en velden met een standaard lezen we met decodeIfPresent. Alleen Foundation: ook het toetsenbord, Delen en de
// widget bouwen dit bestand mee.
import Foundation

/// Eén element uit een lijst. Lukt het niet, dan nil in plaats van een fout voor de hele lijst.
struct Misschien<T: Decodable>: Decodable {
  let waarde: T?
  init(from decoder: Decoder) throws { waarde = try? T(from: decoder) }
}

/// Een lijst op schijf, of in een envelop met versie. Oude bestanden zijn een kale lijst; nieuwe bestanden kunnen
/// `{"versie": 1, "lijst": [...]}` zijn. Lezen kan allebei.
struct SoepeleLijst<T: Decodable>: Decodable {
  let versie: Int?
  let lijst: [T]
  /// Hoeveel elementen niet te lezen waren.
  let weg: Int
  private enum Sleutel: String, CodingKey { case versie, lijst }
  init(from decoder: Decoder) throws {
    let ruw: [Misschien<T>]
    if let kaal = try? decoder.singleValueContainer().decode([Misschien<T>].self) {
      ruw = kaal; versie = nil
    } else {
      let c = try decoder.container(keyedBy: Sleutel.self)
      versie = try? c.decodeIfPresent(Int.self, forKey: .versie)
      ruw = try c.decode([Misschien<T>].self, forKey: .lijst)
    }
    lijst = ruw.compactMap(\.waarde)
    weg = ruw.count - lijst.count
  }
}

extension KeyedDecodingContainer {
  /// Een veld met een standaard: ontbreekt het of klopt het niet, dan de standaard.
  func of<T: Decodable>(_ k: Key, _ standaard: T) -> T { ((try? decodeIfPresent(T.self, forKey: k)) ?? nil) ?? standaard }
  /// Een optioneel veld dat niet te lezen is: nil, geen fout.
  func misschien<T: Decodable>(_ k: Key) -> T? { (try? decodeIfPresent(T.self, forKey: k)) ?? nil }
  /// Een lijst waarin een kapot element wegvalt, niet de hele lijst. nil als het veld er niet is.
  func soepel<T: Decodable>(_ k: Key) -> [T]? { ((try? decodeIfPresent([Misschien<T>].self, forKey: k)) ?? nil)?.compactMap(\.waarde) }
}
