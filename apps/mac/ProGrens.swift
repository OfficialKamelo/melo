// ProGrens.swift — wat Free mag en wat bij Pro hoort (17 nov 2026, de maker akkoord met de verdeling; prijs blijft € 9,99).
// Free: mail, agenda, Mijn papieren (25 per maand), Over jou, prijs volgen (3 tegelijk), klussen in één keer (tot 10),
//       zoeken op het web zonder grens (17 nov: "zoeken kan gwn gratis toch? allebei onbeperkt").
// Pro:  WhatsApp (via het Deel-menu: Melo leest WhatsApp niet zelf, op iPhone en Mac niet), klussen zonder grens in blokken
//       van 10 met een stopknop, vaste routines, eigen diensten via MCP (alleen Mac).
// Alleen regels en tellers: geen scherm, geen StoreKit. De aanroeper geeft `pro` mee (iPhone: Plus.gedeeld.actief; Mac: idem).
// Tellers staan in UserDefaults op het toestel; niets gaat naar buiten. Een nieuwe maand of dag begint weer bij nul.
// Hetzelfde bestand in Melo voor iPhone (Gedeeld/ProGrens.swift) en Melo voor Mac (ProGrens.swift): pas ze samen aan.
// Toets: sh toets-progrens.sh.
import Foundation

/// Wat alleen met Pro kan (geen teller, gewoon aan of uit).
enum ProOnderdeel: String, CaseIterable, Sendable {
  case whatsapp, routines, mcp
}

/// Wat Free een aantal keer mag.
enum ProTel: String, CaseIterable, Sendable {
  case papieren

  /// Hoeveel Free mag per periode.
  var gratis: Int {
    switch self {
    case .papieren: ProGrens.papierenPerMaand
    }
  }
  /// De periode waarin de teller loopt.
  var periode: Calendar.Component {
    switch self {
    case .papieren: .month
    }
  }
}

enum ProGrens {
  static let papierenPerMaand = 25
  static let prijsVolgen = 3
  static let reeksGratis = 10
  static let reeksBlok = 10

  /// Mag dit onderdeel? Alleen met Pro.
  static func mag(_ o: ProOnderdeel, pro: Bool) -> Bool { pro }

  /// Mag nog één keer, met dit aantal al gebruikt in de periode?
  static func mag(_ t: ProTel, gebruikt: Int, pro: Bool) -> Bool { pro || gebruikt < t.gratis }

  /// Mag er nog een prijs bij, met dit aantal al gevolgd?
  static func magPrijs(actief: Int, pro: Bool) -> Bool { pro || actief < prijsVolgen }

  // MARK: klussen in één keer

  /// De blokken waarin Melo een reeks klussen doet. Free: alleen de eerste 10, in één blok. Pro: alles, per 10.
  static func blokken(_ aantal: Int, pro: Bool) -> [Range<Int>] {
    let n = pro ? max(0, aantal) : min(max(0, aantal), reeksGratis)
    return stride(from: 0, to: n, by: reeksBlok).map { $0..<min($0 + reeksBlok, n) }
  }

  /// Wat Free laat liggen.
  static func blijftLiggen(_ aantal: Int, pro: Bool) -> Int { pro ? 0 : max(0, aantal - reeksGratis) }

  /// Doet de klussen per blok. Tussen twee blokken (en tussen twee klussen) kijkt hij naar `stop` (de stopknop).
  /// Geeft terug hoeveel er gedaan zijn, en hoeveel er bleven liggen (door de grens of door stop).
  static func doe<T: Sendable>(_ klussen: [T], pro: Bool, stop: @Sendable () async -> Bool,
                               klus: @Sendable (T) async -> Void) async -> (gedaan: Int, liggen: Int) {
    var gedaan = 0
    blok: for r in blokken(klussen.count, pro: pro) {
      for i in r {
        if await stop() || Task.isCancelled { break blok }
        await klus(klussen[i])
        gedaan += 1
      }
    }
    return (gedaan, klussen.count - gedaan)
  }

  // MARK: zinnen

  /// De zin als Free aan de grens zit. Kort, met wat je nog kunt.
  static func zin(_ t: ProTel) -> String {
    switch t {
    case .papieren:
      L("Je bewaarde deze maand \(papierenPerMaand) papieren. Met Pro bewaar je er meer. Zoeken in je papieren blijft gratis.",
        "You saved \(papierenPerMaand) papers this month. With Pro you can save more. Searching your papers stays free.",
        "Du hast diesen Monat \(papierenPerMaand) Unterlagen gespeichert. Mit Pro speicherst du mehr. Suchen bleibt kostenlos.")
    }
  }

  static func zin(_ o: ProOnderdeel) -> String {
    switch o {
    case .whatsapp:
      L("WhatsApp hoort bij Pro. Deel een chat met Melo via het Deel-menu.",
        "WhatsApp is part of Pro. Share a chat with Melo from the Share menu.",
        "WhatsApp gehört zu Pro. Teile einen Chat mit Melo über das Teilen-Menü.")
    case .routines:
      L("Vaste routines horen bij Pro.", "Scheduled routines are part of Pro.", "Feste Routinen gehören zu Pro.")
    case .mcp:
      L("Eigen diensten horen bij Pro.", "Your own services are part of Pro.", "Eigene Dienste gehören zu Pro.")
    }
  }

  static func zinPrijs() -> String {
    L("Je volgt al \(prijsVolgen) prijzen. Stop er één, of volg er meer met Pro.",
      "You already follow \(prijsVolgen) prices. Stop one, or follow more with Pro.",
      "Du verfolgst schon \(prijsVolgen) Preise. Beende einen, oder verfolge mehr mit Pro.")
  }

  static func zinReeks(liggen: Int) -> String {
    L("Melo deed de eerste \(reeksGratis). Er liggen er nog \(liggen). Met Pro doet Melo ze allemaal, per \(reeksBlok).",
      "Melo did the first \(reeksGratis). \(liggen) are left. With Pro, Melo does them all, \(reeksBlok) at a time.",
      "Melo hat die ersten \(reeksGratis) erledigt. \(liggen) bleiben übrig. Mit Pro erledigt Melo alle, je \(reeksBlok).")
  }
}

/// Een teller per periode (maand of dag), op het toestel.
struct ProTeller: Sendable {
  let soort: ProTel
  var opslag: UserDefaults { domein.flatMap(UserDefaults.init(suiteName:)) ?? .standard }
  let domein: String?

  init(_ soort: ProTel, domein: String? = nil) { self.soort = soort; self.domein = domein }

  private var sleutel: String { "proTeller.\(soort.rawValue)" }

  /// "2026-11" voor een maand, "2026-11-17" voor een dag.
  func periode(_ d: Date, kalender: Calendar = .current) -> String {
    let c = kalender.dateComponents([.year, .month, .day], from: d)
    let jm = String(format: "%04d-%02d", c.year ?? 0, c.month ?? 0)
    return soort.periode == .day ? jm + String(format: "-%02d", c.day ?? 0) : jm
  }

  func aantal(op d: Date = Date()) -> Int {
    guard opslag.string(forKey: sleutel + ".periode") == periode(d) else { return 0 }
    return opslag.integer(forKey: sleutel + ".aantal")
  }

  func tel(op d: Date = Date()) {
    let n = aantal(op: d) + 1
    opslag.set(periode(d), forKey: sleutel + ".periode")
    opslag.set(n, forKey: sleutel + ".aantal")
  }

  func mag(pro: Bool, op d: Date = Date()) -> Bool { ProGrens.mag(soort, gebruikt: aantal(op: d), pro: pro) }
}
