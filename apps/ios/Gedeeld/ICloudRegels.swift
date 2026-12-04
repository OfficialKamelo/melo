// iCloud-sync (12 nov 2026): je geheugen (Over jou) en de Melo-map gelijk op iPhone en Mac. Alleen als jij het aanzet
// (Instellingen › Privacy, standaard uit). Uit = er gaat niets naar iCloud en Melo kijkt er ook niet in.
// Dit bestand: de regels om twee kanten samen te voegen, zonder iCloud zelf. Alleen Foundation, te toetsen op de Mac
// (toets-icloud.sh). Zelfde bestand in melo-mac. De iCloud-kant: App/ICloudSync.swift (iPhone), ICloudSync.swift (Mac).
//
// Drie standen per ding: wat er hier is (lokaal), wat er in iCloud staat (wolk) en wat er na de vorige keer op beide stond
// (basis, alleen op dit toestel bewaard). Zo is "weg op de Mac" iets anders dan "nooit op de Mac geweest".
import Foundation

enum ICloudRegels {
  static let container = "iCloud.eu.kamelo.melo"
  /// UserDefaults: de schakelaar. Standaard uit.
  static let instelling = "icloudSync"

  // MARK: geheugen

  struct Feit: Codable, Equatable, Sendable {
    var tekst: String
    var datum: Date
    var bron: String?
    var gevoelig: Bool
    /// Gewist: blijft als grafsteen in iCloud staan, zodat het andere toestel het ook wist.
    var weg = false
    var gewijzigd: Date
  }

  struct Geheugen: Codable, Equatable, Sendable {
    var versie = 1
    var naam = ""
    var naamGewijzigd = Date.distantPast
    var overJou = ""
    var overJouGewijzigd = Date.distantPast
    var feiten: [Feit] = []

    /// Zonder grafstenen: wat er in Over jou hoort.
    var levend: [Feit] { feiten.filter { !$0.weg } }
  }
  /// Eén feit uit iCloud, of nil als het niet te lezen is (17 nov).
  struct LosFeit: Decodable { let feit: Feit?; init(from d: Decoder) throws { feit = try? Feit(from: d) } }

  /// Grafstenen ouder dan dit gaan weg.
  static let grafsteenDagen: Double = 90

  /// Hetzelfde feit, ook met andere hoofdletters of witruimte. Op de iPhone heeft een feit geen vaste id (over-jou.txt).
  static func sleutel(_ t: String) -> String {
    t.lowercased().components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.joined(separator: " ")
  }

  /// Lokaal en iCloud samen. `basis`: de uitkomst van de vorige keer (nil = de eerste keer: dan alleen optellen, nooit wissen).
  static func samen(lokaal: Geheugen, wolk: Geheugen?, basis: Geheugen?, nu: Date = Date()) -> Geheugen {
    var uit = Geheugen()
    let w = wolk ?? Geheugen()
    // Naam en eigen woorden: hier veranderd sinds de vorige keer = hier wint; anders wat in iCloud staat.
    func kies(_ l: String, _ wv: String, _ wt: Date, _ b: String?) -> (String, Date) {
      if let b, l != b { return (l, nu) }
      if wolk == nil || (basis == nil && wv.isEmpty) { return (l, l.isEmpty ? .distantPast : nu) }
      return (wv, wt)
    }
    (uit.naam, uit.naamGewijzigd) = kies(lokaal.naam, w.naam, w.naamGewijzigd, basis?.naam)
    (uit.overJou, uit.overJouGewijzigd) = kies(lokaal.overJou, w.overJou, w.overJouGewijzigd, basis?.overJou)

    let l = Dictionary(lokaal.levend.map { (sleutel($0.tekst), $0) }, uniquingKeysWith: { a, _ in a })
    let wo = Dictionary(w.feiten.map { (sleutel($0.tekst), $0) }, uniquingKeysWith: { a, b in a.gewijzigd >= b.gewijzigd ? a : b })
    let b = Dictionary((basis?.levend ?? []).map { (sleutel($0.tekst), $0) }, uniquingKeysWith: { a, _ in a })
    var sleutels = Array(l.keys) + wo.keys.filter { l[$0] == nil }
    sleutels += b.keys.filter { l[$0] == nil && wo[$0] == nil }
    for k in sleutels {
      switch (l[k], wo[k]) {
      case let (hier?, daar?):
        // Hier nog, in iCloud gewist: weg, behalve als het hier nieuw is (na de vorige keer weer onthouden).
        if daar.weg, b[k] != nil || hier.gewijzigd <= daar.gewijzigd { uit.feiten.append(daar) }
        else { uit.feiten.append(daar.weg ? hier : (hier.gewijzigd >= daar.gewijzigd ? hier : daar)) }
      case let (hier?, nil):
        uit.feiten.append(hier)
      case let (nil, daar?):
        // Hier gewist sinds de vorige keer: een grafsteen. Anders (nog niet hier geweest): ophalen.
        if !daar.weg, b[k] != nil { var g = daar; g.weg = true; g.gewijzigd = nu; uit.feiten.append(g) }
        else { uit.feiten.append(daar) }
      case (nil, nil):
        break   // alleen in de basis: al weg aan beide kanten
      }
    }
    let grens = nu.addingTimeInterval(-grafsteenDagen * 86_400)
    uit.feiten.removeAll { $0.weg && $0.gewijzigd < grens }
    uit.feiten.sort { $0.datum < $1.datum }
    return uit
  }

  // MARK: bestanden (de Melo-map)

  enum BestandActie: Equatable, Sendable {
    case naarWolk(String), naarHier(String), wisHier(String), wisWolk(String)
  }

  /// Twee tijden op dezelfde seconde, ook na het kopiëren (iCloud rondt af).
  static let speling: TimeInterval = 2

  /// Wat er met elk bestand moet gebeuren. Paden relatief aan de Melo-map, waarden = wijzigingsdatum. `basis`: de lijst na
  /// de vorige keer (leeg = de eerste keer: dan alleen kopiëren, nooit wissen).
  static func plan(lokaal: [String: Date], wolk: [String: Date], basis: [String: Date]) -> [BestandActie] {
    var uit: [BestandActie] = []
    for pad in Set(lokaal.keys).union(wolk.keys).sorted() {
      switch (lokaal[pad], wolk[pad]) {
      case let (h?, w?):
        if abs(h.timeIntervalSince(w)) <= speling { continue }
        uit.append(h > w ? .naarWolk(pad) : .naarHier(pad))
      case let (h?, nil):
        // Was er de vorige keer al en is hier niet veranderd: op het andere toestel gewist.
        if let b = basis[pad], h.timeIntervalSince(b) <= speling { uit.append(.wisHier(pad)) } else { uit.append(.naarWolk(pad)) }
      case let (nil, w?):
        if let b = basis[pad], w.timeIntervalSince(b) <= speling { uit.append(.wisWolk(pad)) } else { uit.append(.naarHier(pad)) }
      case (nil, nil):
        break
      }
    }
    return uit
  }

  /// Bovenin de map van de app op de iPhone (Documents), maar niet van jou: proefbestanden uit Debug-bouwen.
  static let nooit: Set<String> = ["proef", "koppelcode.txt", "koppelstand.txt"]

  /// Van de app zelf, direct in de Melo-map (op de iPhone de hoofdmap van Documents): `nooit` en uitvoer van een meetrun
  /// (moeilijk-meting.txt, meting.txt). Gaat niet naar iCloud en is nooit een bron in Mijn mappen (15 nov: Melo hing
  /// moeilijk-meting.txt als bestand onder een antwoord over mail).
  static func vanDeApp(_ naam: String) -> Bool {
    let n = naam.lowercased()
    return nooit.contains(n) || (n.hasSuffix(".txt") && (n.hasSuffix("meting.txt") || n.hasPrefix("meting")))
  }

  /// Wat niet meegaat: verborgen bestanden, de plaatshouders van iCloud en `nooit`.
  static func doetMee(_ pad: String) -> Bool {
    let delen = pad.split(separator: "/")
    guard let eerste = delen.first, !vanDeApp(String(eerste)) else { return false }
    return !delen.contains { $0.hasPrefix(".") } && !pad.hasSuffix(".icloud")
  }
}

/// Per feit lezen (17 nov 2026): één feit dat niet te lezen is (een nieuwere Melo, een half gesynchroniseerd bestand) maakte het
/// hele geheugen in iCloud onleesbaar. Nu valt alleen dat feit weg (en staat het in het log); naam, Over jou en de rest blijven.
extension ICloudRegels.Geheugen {
  init(from d: Decoder) throws {
    let c = try d.container(keyedBy: CodingKeys.self)
    self.init()
    versie = (try? c.decodeIfPresent(Int.self, forKey: .versie)) ?? 1
    naam = (try? c.decodeIfPresent(String.self, forKey: .naam)) ?? ""
    naamGewijzigd = (try? c.decodeIfPresent(Date.self, forKey: .naamGewijzigd)) ?? .distantPast
    overJou = (try? c.decodeIfPresent(String.self, forKey: .overJou)) ?? ""
    overJouGewijzigd = (try? c.decodeIfPresent(Date.self, forKey: .overJouGewijzigd)) ?? .distantPast
    let los = (try? c.decodeIfPresent([ICloudRegels.LosFeit].self, forKey: .feiten)) ?? []
    feiten = los.compactMap(\.feit)
    if feiten.count < los.count { print("[iCloud] \(los.count - feiten.count) van \(los.count) feiten niet te lezen: overgeslagen") }
  }
}
