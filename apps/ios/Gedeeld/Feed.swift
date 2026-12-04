// Feed en Ochtendkrant (28 nov 2026, Muse-functies stap 4). Alleen Foundation, getoetst in toets-feed.swift.
// Feed: wat in je mail om iets vraagt (pakket gemist, een deadline, kaartjes) uit de koppen die Melo al ophaalt voor Je ochtend,
// plus nieuws over wat jij als interesse opgaf, alleen als jij dat aanzet (dan gaat de zoekterm naar DuckDuckGo, zonder je naam).
// Bovenaan een eigen instructie; die geldt vanaf de volgende editie. Elk item: Bespreek (een gesprek met het item in het veld).
// Ochtendkrant: één pagina pdf elke ochtend (agenda, pakketjes en deadlines, het weer), in een gesprek "Ochtendkrant" zodat hij
// in Artefacten staat. Instellingen en de laatste editie versleuteld in muse.kamelo.
import Foundation
import Combine

struct FeedItem: Identifiable, Equatable, Codable, Sendable {
  enum Soort: String, Codable, Sendable, CaseIterable { case pakket, deadline, kaartje, bestelling, nieuws }
  var id: String
  var soort: Soort
  var titel: String
  var regel: String
  var datum: Date
  /// Bij nieuws: de link.
  var adres: String? = nil

  var soortNaam: String {
    switch soort {
    case .pakket: L("Pakket", "Parcel")
    case .deadline: L("Deadline", "Deadline")
    case .kaartje: L("Kaartjes", "Tickets")
    case .bestelling: L("Bestelling", "Order")
    case .nieuws: L("Nieuws", "News")
    }
  }
  /// Wat er in het veld komt bij Bespreek.
  var bespreek: String {
    L("Help me met dit: \(titel)", "Help me with this: \(titel)") + (regel.isEmpty ? "" : " (\(regel))")
  }
}

enum FeedRegels {
  static let pakket = #"(we hebben je gemist|niet thuis|bezorgpoging|kon niet worden bezorgd|ophalen bij|afhaalpunt|missed your (delivery|parcel)|delivery attempt)"#
  static let kaartje = #"(je tickets|jouw tickets|e-ticket|eticket|toegangsbewijs|boarding ?pass|instapkaart|your tickets|reservering bevestigd|booking confirmed)"#
  static let deadline = #"(betaal (vóór|voor|uiterlijk)|uiterlijk|deadline|verloopt|vervalt|laatste kans|herinnering.*betal|aanmaning|due (on|by)|expires)"#
  static let datum = #"(\d{1,2} (januari|februari|maart|april|mei|juni|juli|augustus|september|oktober|november|december|jan|feb|mrt|apr|jun|jul|aug|sep|okt|nov|dec))|(\d{1,2}[-/]\d{1,2}([-/]\d{2,4})?)"#

  /// Uit mailkoppen: per mail hooguit één item. Een verdachte mail (phishing) nooit.
  static func uitMail(_ mails: [(id: String, van: String, onderwerp: String, datum: Date, verdacht: Bool)]) -> [FeedItem] {
    var uit: [FeedItem] = []
    for m in mails where !m.verdacht {
      let t = (m.onderwerp + " " ).lowercased()
      func treft(_ p: String) -> Bool { t.range(of: p, options: [.regularExpression, .caseInsensitive]) != nil }
      // Stap 18: een pakketmail die om geld vraagt nooit als gewoon item, maar als waarschuwing; een bestelling met haar stand.
      if let w = NaAankoop.pakketVraagtGeld(m.onderwerp) {
        uit.append(FeedItem(id: "mail:" + m.id, soort: .pakket, titel: m.onderwerp.trimmingCharacters(in: .whitespaces), regel: w, datum: m.datum)); continue
      }
      let besteld = NaAankoop.stand(m.onderwerp)
      let soort: FeedItem.Soort? = treft(pakket) ? .pakket : treft(kaartje) ? .kaartje : besteld != nil ? .bestelling : treft(deadline) ? .deadline : nil
      guard let soort else { continue }
      var regel = m.van
      if soort == .deadline, let r = m.onderwerp.range(of: datum, options: [.regularExpression, .caseInsensitive]) {
        regel = L("Vóór \(m.onderwerp[r])", "By \(m.onderwerp[r])") + (m.van.isEmpty ? "" : " · " + m.van)
      }
      uit.append(FeedItem(id: "mail:" + m.id, soort: soort, titel: m.onderwerp.trimmingCharacters(in: .whitespaces), regel: regel, datum: m.datum))
    }
    return uit
  }

  /// Wat de feed toont: wat om je vraagt eerst (pakket, deadline, kaartjes), nieuws erna; per soort nieuwste eerst; geen dubbele.
  static func editie(mail: [FeedItem], nieuws: [FeedItem], verborgen: Set<String> = [], max: Int = 30) -> [FeedItem] {
    var gezien = Set<String>()
    let orde: [FeedItem.Soort] = [.pakket, .deadline, .kaartje, .bestelling, .nieuws]
    return (mail + nieuws).filter { !verborgen.contains($0.id) }
      .sorted { (orde.firstIndex(of: $0.soort)!, -$0.datum.timeIntervalSince1970) < (orde.firstIndex(of: $1.soort)!, -$1.datum.timeIntervalSince1970) }
      .filter { gezien.insert(Plat.tekst($0.titel)).inserted }
      .prefix(max).map { $0 }
  }

  /// De instructie van de editie toepassen, zonder model: "geen nieuws", "alleen pakketjes en deadlines". Wat de regels niet
  /// begrijpen, verandert niets (beter alles tonen dan stilletjes iets weglaten).
  static func pasToe(_ instructie: String, op items: [FeedItem]) -> [FeedItem] {
    let w = Set(Plat.woorden(instructie))
    func noemt(_ s: FeedItem.Soort) -> Bool {
      switch s {
      case .pakket: !w.isDisjoint(with: ["pakket", "pakketje", "pakketjes", "pakketten", "parcel", "parcels"])
      case .deadline: !w.isDisjoint(with: ["deadline", "deadlines", "rekening", "rekeningen", "betalen", "bills"])
      case .kaartje: !w.isDisjoint(with: ["kaartje", "kaartjes", "tickets", "ticket"])
      case .bestelling: !w.isDisjoint(with: ["bestelling", "bestellingen", "order", "orders"])
      case .nieuws: !w.isDisjoint(with: ["nieuws", "news"])
      }
    }
    let soorten = FeedItem.Soort.allCases.filter(noemt)
    if w.contains("alleen") || w.contains("only"), !soorten.isEmpty { return items.filter { soorten.contains($0.soort) } }
    if w.contains("geen") || w.contains("no") || w.contains("zonder") { return items.filter { !soorten.contains($0.soort) } }
    return items
  }

  /// Een vast id voor een mail (hashValue verschilt per start).
  static func vastID(_ s: String) -> String {
    var h: UInt64 = 5381
    for b in s.utf8 { h = (h &* 33) &+ UInt64(b) }
    return String(h, radix: 36)
  }

  /// De zoektermen voor nieuws: jouw interesses, hooguit vijf, elk kort. Nooit iets uit Over jou.
  static func zoektermen(_ interesses: [String]) -> [String] {
    var gezien = Set<String>()
    return interesses.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
      .map { String($0.split(separator: " ").prefix(5).joined(separator: " ").prefix(40)) }
      .filter { gezien.insert(Plat.tekst($0)).inserted }
      .prefix(5).map { $0 + L(" nieuws", " news") }
  }
}

/// Wat je instelde voor feed en krant. Eén record in muse.kamelo.
struct MuseInstellingen: Codable, Equatable, Sendable {
  var krantAan = false
  var krantLaatst: Date? = nil
  var feedInstructie = ""
  /// De instructie die nu geldt (de vorige editie); een nieuwe geldt vanaf de volgende.
  var feedInstructieNu = ""
  var interesses: [String] = []
  var nieuwsAan = false
  var verborgen: [String] = []
  var editie = 0
  /// Stap 8: de naam die je Melo gaf (leeg = "Melo").
  var naam = ""
  /// Stap 18: bestelnummers van Melo's eigen bonnen (alleen het nummer), voor track & trace uit de mail.
  var bestellingen: [String] = []
  init() {}
}

// Tolerant lezen: een veld dat later bijkwam (naam, bestellingen) kost niet de rest van je instellingen.
extension MuseInstellingen {
  init(from d: Decoder) throws {
    let c = try d.container(keyedBy: CodingKeys.self)
    func of<T: Decodable>(_ k: CodingKeys, _ s: T) -> T { (try? c.decodeIfPresent(T.self, forKey: k)) ?? s }
    krantAan = of(.krantAan, false); krantLaatst = of(.krantLaatst, nil); feedInstructie = of(.feedInstructie, "")
    feedInstructieNu = of(.feedInstructieNu, ""); interesses = of(.interesses, []); nieuwsAan = of(.nieuwsAan, false)
    verborgen = of(.verborgen, []); editie = of(.editie, 0); naam = of(.naam, ""); bestellingen = of(.bestellingen, [])
  }
}

@MainActor final class MuseStand: ObservableObject {
  static let gedeeld = MuseStand()
  @Published private(set) var lijst = MuseLijst<MuseInstellingen>()
  var plek: Bewaarplek<MuseInstellingen> { get { lijst.plek } set { lijst.plek = newValue } }
  init(plek: Bewaarplek<MuseInstellingen> = .geheugen()) { lijst = MuseLijst(plek: plek) }
  var w: MuseInstellingen { lijst.items.first ?? MuseInstellingen() }
  func werk(_ f: (inout MuseInstellingen) -> Void) { var x = w; f(&x); lijst.zet([x]) }

  /// Bewaar de instructie: de zin die je ziet. Hij geldt vanaf de volgende editie.
  @discardableResult func bewaarInstructie(_ t: String) -> String {
    let schoon = String(t.trimmingCharacters(in: .whitespacesAndNewlines).prefix(500))
    werk { $0.feedInstructie = schoon }
    return L("Bewaard. Geldt vanaf de volgende editie.", "Saved. Applies from the next edition.")
  }
  /// Een nieuwe editie: de bewaarde instructie gaat nu gelden.
  func nieuweEditie() { werk { $0.editie += 1; $0.feedInstructieNu = $0.feedInstructie } }
}

enum Ochtendkrant {
  /// Vanaf 6:00, één keer per dag, alleen als hij aan staat.
  static func moetMaken(aan: Bool, laatst: Date?, nu: Date, vanaf uur: Int = 6, kalender k: Calendar = .current) -> Bool {
    guard aan, k.component(.hour, from: nu) >= uur else { return false }
    guard let laatst else { return true }
    return !k.isDate(laatst, inSameDayAs: nu)
  }

  /// De tekst van de krant (opmaak zoals Bestanden: # kop, ## kopje, - punt). Lege delen staan er niet; per deel hooguit vijf.
  static func tekst(datum: Date, afspraken: [(tijd: String, titel: String)], deadlines: [String], pakketten: [String],
                    weer: String?, mail: [String], taal: String = "nl") -> String {
    let dag = datum.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: taal)))
    var r = ["# " + L("Ochtendkrant", "Morning paper"), dag.prefix(1).uppercased() + dag.dropFirst()]
    func deel(_ kop: String, _ regels: [String]) {
      guard !regels.isEmpty else { return }
      r.append(""); r.append("## " + kop)
      r += regels.prefix(5).map { "- " + $0 }
      if regels.count > 5 { r.append("- " + L("en nog \(regels.count - 5)", "and \(regels.count - 5) more")) }
    }
    if let weer, !weer.isEmpty { r.append(""); r.append("## " + L("Weer", "Weather")); r.append(weer) }
    deel(L("Agenda", "Calendar"), afspraken.map { $0.tijd.isEmpty ? $0.titel : $0.tijd + "  " + $0.titel })
    deel(L("Deadlines", "Deadlines"), deadlines)
    deel(L("Pakketjes", "Parcels"), pakketten)
    deel(L("Mail die op je wacht", "Mail waiting for you"), mail)
    if r.count == 2 { r.append(""); r.append(L("Niets bijzonders vandaag.", "Nothing special today.")) }
    return r.joined(separator: "\n")
  }
}
