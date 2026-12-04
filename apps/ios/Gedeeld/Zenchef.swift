// Plek bij een restaurant met Zenchef, vooraf (17 nov 2026: "melo moet al weten dat er plek is of niet"; "altijd
// bellen optie geven als er geen plek is"). Zenchef is het meest gebruikte reserveringssysteem op Nederlandse restaurantsites.
// Tot er een officiële koppeling is (aanvraag bij Zenchef, 17 nov), leest Melo wat de reserveringspagina van Zenchef zelf
// ophaalt: per dag of het restaurant open is en per dienst (lunch, diner) voor hoeveel personen er plek is. Per tijd weet
// Zenchef dat pas bij Reserveren, dus Melo zegt nooit "19:00 is vrij": wel "vrijdagavond is er plek voor 2".
//   - Zenchef.rid: het restaurant-ID uit de HTML van hun eigen site (link of widget van Zenchef).
//   - Zenchef.stand: uit het overzicht (getAvailabilitiesSummary) de stand voor die dag, dat aantal en dat uur.
//   - Zenchef.link: de reserveringspagina met dag, aantal en tijd al gekozen (rid, pax, day, slot; sdk.zenchef.com).
// Alleen lezen, vanaf je eigen iPhone, alleen restaurant-ID en maand gaan naar Zenchef (zoals hun pagina zelf doet).
// Alleen Foundation. Hetzelfde bestand in melo-ios (Gedeeld/) en melo-mac. Toets: sh toets-reserveersite.sh.
import Foundation

enum Zenchef {
  enum Stand: Equatable, Sendable {
    /// Er is plek voor dat aantal in de dienst van dat uur ("Diner").
    case plek(dienst: String)
    /// Open, maar die dienst is vol voor dat aantal. `wachtlijst`: Zenchef biedt een wachtlijst.
    case vol(dienst: String, wachtlijst: Bool)
    /// Dicht op die dag.
    case dicht
    /// Reserveren kan niet meer (te laat).
    case teLaat
    /// Niet te lezen: dan zegt Melo niets over plek.
    case onbekend
    var heeftPlek: Bool { if case .plek = self { true } else { false } }
  }

  /// Het restaurant-ID uit de HTML van de site van het restaurant. Nil: geen Zenchef gevonden.
  static func rid(inHTML h: String) -> String? {
    func eerste(_ p: String) -> String? {
      guard let r = try? NSRegularExpression(pattern: p, options: [.caseInsensitive]),
            let m = r.firstMatch(in: h, range: NSRange(h.startIndex..., in: h)), let x = Range(m.range(at: 1), in: h) else { return nil }
      return String(h[x])
    }
    // Een link naar de reserveringspagina van Zenchef.
    if let r = eerste(#"bookings\.zenchef\.com/results\?(?:[^"'\s>]*&)?rid=([A-Za-z0-9_-]{3,40})"#) { return r }
    // De widget (sdk.zenchef.com): <div class="zc-widget-config" data-restaurant="…">. Alleen als Zenchef op de pagina staat.
    guard h.range(of: "zenchef", options: .caseInsensitive) != nil else { return nil }
    return eerste(#"data-(?:zc-)?restaurant(?:-?id)?\s*=\s*["']([A-Za-z0-9_-]{3,40})["']"#)
      ?? eerste(#"zenchef[^<]{0,300}?(?:restaurantId|rid)["']?\s*[:=]\s*["']?([A-Za-z0-9_-]{3,40})"#)
  }

  /// Het overzicht van een maand ophalen: alleen lezen. Dezelfde vraag die hun reserveringspagina stelt.
  static func overzichtURL(rid: String, van: String, tot: String) -> URL? {
    var c = URLComponents(string: "https://bookings-middleware.zenchef.com/getAvailabilitiesSummary")
    c?.queryItems = [.init(name: "restaurantId", value: rid), .init(name: "date_begin", value: van), .init(name: "date_end", value: tot)]
    return c?.url
  }

  /// De reserveringspagina met de keuze al ingevuld. Jij vult je naam in en tikt op Reserveren.
  static func link(rid: String, dag: String?, personen: Int, tijd: String?, taal: String = "nl") -> URL? {
    var c = URLComponents(string: "https://bookings.zenchef.com/results")
    c?.queryItems = [.init(name: "rid", value: rid), .init(name: "pax", value: String(personen))]
      + (dag.map { [.init(name: "day", value: $0)] } ?? []) + (tijd.map { [.init(name: "slot", value: $0)] } ?? []) + [.init(name: "lang", value: taal)]
    return c?.url
  }

  private struct Dag: Decodable {
    let date: String
    let isOpen: Bool?
    let bookable_to: String?
    let shifts: [Dienst]?
  }
  private struct Dienst: Decodable {
    let name: String?
    let name_translations: [String: String]?
    let possible_guests: [Int]?
    let waitlist_possible_guests: [Int]?
    let closed: Bool?
    let bookable_to: String?
  }

  /// "Lunch" of "Diner", uit de vertalingen van Zenchef.
  private static func naam(_ d: Dienst) -> String { d.name_translations?["nl"] ?? d.name ?? "" }

  /// Past deze dienst bij het uur? Lunch tot 16:00, diner vanaf 16:00; een andere naam: elke dienst telt.
  private static func past(_ d: Dienst, uur: Int?) -> Bool {
    guard let uur else { return true }
    let n = ((d.name ?? "") + " " + (d.name_translations?.values.joined(separator: " ") ?? "")).lowercased()
    let lunch = n.range(of: #"lunch|déjeuner|dejeuner|mittag|almuerzo|pranzo|middag|brunch"#, options: .regularExpression) != nil
    let diner = n.range(of: #"diner|dinner|dîner|abend|cena|avond|soir"#, options: .regularExpression) != nil
    if lunch && !diner { return uur < 16 }
    if diner && !lunch { return uur >= 16 }
    return true
  }

  /// De stand voor die dag ("2026-11-20"), dat aantal en dat uur. `nu` in de tijdzone van het restaurant, als "2026-11-17 21:30".
  static func stand(_ json: Data, dag: String, personen: Int, uur: Int?, nu: String? = nil) -> Stand {
    guard let dagen = try? JSONDecoder().decode([Dag].self, from: json), let d = dagen.first(where: { $0.date == dag }) else { return .onbekend }
    guard d.isOpen == true, let diensten = d.shifts?.filter({ $0.closed != true }), !diensten.isEmpty else { return .dicht }
    let passend = diensten.filter { past($0, uur: uur) }
    guard !passend.isEmpty else { return .dicht }
    if let nu {
      let open = passend.filter { ($0.bookable_to ?? d.bookable_to).map { $0 > nu } ?? true }
      if open.isEmpty { return .teLaat }
    }
    if let p = passend.first(where: { ($0.possible_guests ?? []).contains(personen) }) { return .plek(dienst: naam(p)) }
    let w = passend.contains { ($0.waitlist_possible_guests ?? []).contains(personen) }
    return .vol(dienst: naam(passend[0]), wachtlijst: w)
  }

  /// Andere dagen in hetzelfde overzicht met plek voor dat aantal op dat uur (hooguit drie, vanaf `vanaf`).
  static func anderePlek(_ json: Data, vanaf: String, personen: Int, uur: Int?) -> [String] {
    guard let dagen = try? JSONDecoder().decode([Dag].self, from: json) else { return [] }
    return dagen.map(\.date).filter { $0 > vanaf }.sorted().filter { stand(json, dag: $0, personen: personen, uur: uur).heeftPlek }.prefix(3).map { $0 }
  }

  /// De zin op de kaart, uit de stand (code, geen model). `dag` als "vrijdag 20 november".
  static func zin(_ s: Stand, dag: String, personen: Int, ander: [String] = []) -> String? {
    switch s {
    case .plek(let d): return L("\(d.isEmpty ? "Er is" : d + ":") plek voor \(personen) op \(dag). De tijd bevestigt het restaurant bij Reserveren.",
                                "\(d.isEmpty ? "There's" : d + ":") room for \(personen) on \(dag). The restaurant confirms the time when you book.",
                                "\(d.isEmpty ? "Es gibt" : d + ":") Platz für \(personen) am \(dag). Die Uhrzeit bestätigt das Restaurant beim Reservieren.")
    case .vol(let d, let w):
      let rest = ander.isEmpty ? "" : L(" Wel plek op ", " Room on ", " Platz am ") + ander.joined(separator: ", ") + "."
      return L("\(d.isEmpty ? "Vol" : d + " is vol") voor \(personen) op \(dag).\(w ? " Er is een wachtlijst." : "")\(rest) Bel het restaurant om het te vragen.",
               "\(d.isEmpty ? "Full" : d + " is full") for \(personen) on \(dag).\(w ? " There's a waiting list." : "")\(rest) Call the restaurant to ask.",
               "\(d.isEmpty ? "Voll" : d + " ist voll") für \(personen) am \(dag).\(w ? " Es gibt eine Warteliste." : "")\(rest) Ruf das Restaurant an.")
    case .dicht:
      let rest = ander.isEmpty ? "" : L(" Wel open op ", " Open on ", " Geöffnet am ") + ander.joined(separator: ", ") + "."
      return L("Dicht op \(dag).\(rest) Bel het restaurant als je twijfelt.", "Closed on \(dag).\(rest) Call the restaurant if unsure.", "Geschlossen am \(dag).\(rest) Ruf an, wenn du unsicher bist.")
    case .teLaat: return L("Online reserveren voor \(dag) kan niet meer. Bel het restaurant.", "Online booking for \(dag) has closed. Call the restaurant.", "Online-Reservierung für \(dag) ist nicht mehr möglich. Ruf an.")
    case .onbekend: return nil
    }
  }
}
