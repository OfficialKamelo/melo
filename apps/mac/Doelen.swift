// Doelen (28 nov 2026, Muse-functies stap 5). Je zegt in het gesprek "nieuw doel: elke week hardlopen"; Melo kijkt eerst of je
// al iets gelijks hebt ("Je hebt al Hardlopen. Nieuw doel of erbij?"), stelt een plan in drie stappen voor en zet het pas na
// jouw tik. Elke avond één check-in als gewone melding (met de volgende stap, geen reclame), een lijst Doelen met hoe ver je
// bent en je reeks. Zonder model: de herkenning, het plan en het vergelijken zijn regels. Versleuteld in doelen.kamelo.
// Alleen Foundation; de melding en de schermen staan in DoelenPagina.swift.
import Foundation
import Combine

enum DoelCategorie: String, Codable, CaseIterable, Sendable {
  case gezondheid, relaties, geld, werk, hobby, productiviteit
  var naam: String {
    switch self {
    case .gezondheid: L("Gezondheid", "Health")
    case .relaties: L("Relaties", "Relationships")
    case .geld: L("Geld", "Money")
    case .werk: L("Werk", "Work")
    case .hobby: L("Hobby", "Hobby")
    case .productiviteit: L("Productiviteit", "Productivity")
    }
  }
  var woorden: [String] {
    switch self {
    case .gezondheid: ["sport", "sporten", "hardlopen", "rennen", "lopen", "wandelen", "fitness", "gym", "afvallen", "kilo", "gezond", "eten", "slapen", "slaap", "water", "roken", "alcohol", "yoga", "zwemmen", "fietsen", "run", "running", "workout", "sleep", "health"]
    case .relaties: ["vriend", "vrienden", "vriendin", "familie", "ouders", "moeder", "vader", "oma", "opa", "partner", "relatie", "kinderen", "bellen", "date", "friends", "family"]
    case .geld: ["sparen", "spaar", "geld", "schuld", "schulden", "budget", "euro", "beleggen", "uitgeven", "besparen", "save", "money", "debt"]
    case .werk: ["werk", "baan", "carrière", "promotie", "sollicit", "solliciteren", "klant", "klanten", "project", "cursus", "certificaat", "studie", "studeren", "tentamen", "examen", "job", "career"]
    case .hobby: ["gitaar", "piano", "tekenen", "schilderen", "lezen", "boek", "boeken", "fotografie", "koken", "taal", "spaans", "frans", "italiaans", "duits", "breien", "tuin", "hobby", "learn"]
    case .productiviteit: ["inbox", "mail", "opruimen", "plannen", "focus", "telefoon", "schermtijd", "routine", "ochtend", "vroeg", "uitstellen", "productief", "habit"]
    }
  }
}

struct Subdoel: Codable, Identifiable, Equatable, Sendable {
  var id = UUID()
  var titel: String
  var klaar = false
}

struct DoelCheckIn: Codable, Equatable, Sendable {
  var dag: Date
  var gedaan: Bool
}

struct Doel: Codable, Identifiable, Equatable, Sendable {
  var id = UUID()
  var titel: String
  var categorie: DoelCategorie
  var gemaakt = Date()
  var subdoelen: [Subdoel] = []
  var checkIns: [DoelCheckIn] = []
  var uur = 20
  var minuut = 0
  var actief = true

  /// Hoe ver: klaar / alle stappen (0…1).
  var voortgang: Double { subdoelen.isEmpty ? 0 : Double(subdoelen.filter(\.klaar).count) / Double(subdoelen.count) }
  var volgendeStap: Subdoel? { subdoelen.first { !$0.klaar } }
  /// Dagen achter elkaar met "gedaan", tot en met vandaag of gisteren.
  func reeks(nu: Date = Date(), kalender k: Calendar = .current) -> Int {
    let dagen = Set(checkIns.filter(\.gedaan).map { k.startOfDay(for: $0.dag) })
    var d = k.startOfDay(for: nu)
    if !dagen.contains(d) { d = k.date(byAdding: .day, value: -1, to: d)! }
    var n = 0
    while dagen.contains(d) { n += 1; d = k.date(byAdding: .day, value: -1, to: d)! }
    return n
  }
}

/// Wat Melo voorstelt na "nieuw doel: …", voor de kaart in het gesprek.
struct DoelVoorstel: Equatable, Sendable {
  var titel: String
  var categorie: DoelCategorie
  var plan: [String]
  /// Een doel dat er al op lijkt: dan eerst de vraag "Nieuw doel of erbij?".
  var gelijk: UUID? = nil
  var gelijkTitel: String? = nil
}

enum DoelHerkenning {
  /// "nieuw doel: …", "mijn doel is …", "ik heb een nieuw doel: …", "doel: …", "zet als doel …", "new goal: …".
  static func verzoek(_ t: String) -> (titel: String, categorie: DoelCategorie)? {
    let s = t.trimmingCharacters(in: .whitespacesAndNewlines)
    let patronen = [#"^(?:ik heb een )?nieuw(?:e)? doel[:\s]+(.+)$"#, #"^mijn (?:nieuwe )?doel is[:\s]+(.+)$"#, #"^doel[:]\s*(.+)$"#,
                    #"^(?:zet|maak) (?:als|een) doel(?: van)?[:\s]+(.+)$"#, #"^(?:my )?new goal[:\s]+(.+)$"#, #"^my goal is[:\s]+(.+)$"#]
    for p in patronen {
      guard let r = try? NSRegularExpression(pattern: p, options: [.caseInsensitive, .dotMatchesLineSeparators]),
            let m = r.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)), let g = Range(m.range(at: 1), in: s) else { continue }
      var titel = String(s[g]).trimmingCharacters(in: CharacterSet(charactersIn: " .!?\n"))
      guard titel.count >= 3 else { return nil }
      titel = String(titel.prefix(80))
      titel = titel.prefix(1).uppercased() + titel.dropFirst()
      return (titel, categorie(titel))
    }
    return nil
  }

  static func categorie(_ titel: String) -> DoelCategorie {
    let w = Plat.woorden(titel)
    var beste: (DoelCategorie, Int) = (.productiviteit, 0)
    for c in DoelCategorie.allCases {
      let n = w.filter { x in c.woorden.contains { x == Plat.tekst($0) || (x.count > 4 && x.hasPrefix(Plat.tekst($0))) } }.count
      if n > beste.1 { beste = (c, n) }
    }
    return beste.0
  }

  /// Drie kleine stappen, per categorie. Eerlijk en klein: de eerste stap kan deze week.
  static func plan(_ titel: String, _ c: DoelCategorie) -> [String] {
    switch c {
    case .gezondheid: [L("Kies twee vaste momenten in je week", "Pick two fixed moments in your week"), L("Doe de eerste keer kort: twintig minuten", "Keep the first time short: twenty minutes"), L("Na twee weken een keer extra", "After two weeks, add one more")]
    case .relaties: [L("Schrijf op wie je vaker wilt zien", "Write down who you want to see more"), L("Stuur deze week één bericht", "Send one message this week"), L("Prik een vaste afspraak", "Set a regular date")]
    case .geld: [L("Kijk wat er vorige maand uitging", "Look at last month's spending"), L("Kies één post om te verlagen", "Pick one cost to lower"), L("Zet een vast bedrag opzij op de dag dat je loon komt", "Set aside a fixed amount on payday")]
    case .werk: [L("Schrijf op wat klaar betekent", "Write down what done means"), L("Plan een eerste blok van een uur", "Plan a first one-hour block"), L("Kijk na een week wat werkte", "After a week, look at what worked")]
    case .hobby: [L("Zet wat je nodig hebt klaar", "Get what you need ready"), L("Oefen drie keer een kwartier", "Practise three times for fifteen minutes"), L("Kies iets kleins om af te maken", "Pick something small to finish")]
    case .productiviteit: [L("Kies het moment van de dag", "Pick the moment of the day"), L("Begin een week elke dag vijf minuten", "Start with five minutes a day for a week"), L("Maak het daarna één stap groter", "Then make it one step bigger")]
    }
  }

  /// Lijkt dit op een doel dat je al hebt? Zelfde betekenisvolle woorden (zonder kleine woordjes), of de helft overlap.
  static let klein: Set<String> = ["ik", "wil", "een", "de", "het", "en", "of", "elke", "iedere", "per", "keer", "week", "dag", "maand", "meer", "minder", "vaker", "mijn", "te", "om", "naar", "met", "van", "in", "op", "voor", "aan", "to", "a", "the", "more", "less", "every", "my", "doel"]
  static func kern(_ t: String) -> Set<String> {
    Set(Plat.woorden(t).filter { !klein.contains($0) && $0.count > 2 }.map { w in w.count > 5 ? String(w.prefix(5)) : w })
  }
  static func gelijkend(_ titel: String, in doelen: [Doel]) -> Doel? {
    let a = kern(titel)
    guard !a.isEmpty else { return nil }
    return doelen.filter(\.actief).map { d -> (Doel, Double) in
      let b = kern(d.titel)
      let samen = a.intersection(b).count
      return (d, b.isEmpty ? 0 : Double(samen) / Double(min(a.count, b.count)))
    }.filter { $0.1 >= 0.5 }.max { $0.1 < $1.1 }?.0
  }

  static func voorstel(_ titel: String, _ c: DoelCategorie, bestaande: [Doel]) -> DoelVoorstel {
    let g = gelijkend(titel, in: bestaande)
    return DoelVoorstel(titel: titel, categorie: c, plan: plan(titel, c), gelijk: g?.id, gelijkTitel: g?.titel)
  }

  /// De zin bij de kaart.
  static func vraag(_ v: DoelVoorstel) -> String {
    if let g = v.gelijkTitel { return L("Je hebt al \(g). Nieuw doel of erbij?", "You already have \(g). New goal or add to it?") }
    return L("\(v.titel) (\(v.categorie.naam)). Zo pak ik het aan:", "\(v.titel) (\(v.categorie.naam)). Here's the plan:")
  }

  /// Na het zetten, alleen als het doel echt bestaat.
  static func klaarZin(bestaat: Bool, uur: Int, minuut: Int, nu: Date, kalender k: Calendar = .current) -> String? {
    guard bestaat else { return nil }
    let tijd = minuut == 0 ? "\(uur):00" : String(format: "%d:%02d", uur, minuut)
    let nuMin = k.component(.hour, from: nu) * 60 + k.component(.minute, from: nu)
    let wanneer = nuMin < uur * 60 + minuut ? (uur >= 18 ? L("vanavond", "tonight") : L("vandaag", "today")) : L("morgen", "tomorrow")
    return L("Klaar. Je eerste check-in komt \(wanneer) om \(tijd).", "Done. Your first check-in comes \(wanneer) at \(tijd).")
  }

  /// De check-in: kop en tekst van de melding. Nuttig: de volgende stap, geen aansporing zonder inhoud.
  static func checkIn(_ d: Doel) -> (titel: String, tekst: String) {
    let stap = d.volgendeStap.map { L("Volgende stap: \($0.titel).", "Next step: \($0.titel).") } ?? L("Alle stappen zijn klaar.", "All steps are done.")
    return (d.titel, L("Heb je er vandaag aan gewerkt? ", "Did you work on it today? ") + stap)
  }
}

@MainActor final class DoelenLijst: ObservableObject {
  static let gedeeld = DoelenLijst()
  @Published private(set) var lijst = MuseLijst<Doel>()
  var plek: Bewaarplek<Doel> { get { lijst.plek } set { lijst.plek = newValue } }
  init(plek: Bewaarplek<Doel> = .geheugen()) { lijst = MuseLijst(plek: plek) }
  var doelen: [Doel] { lijst.items }
  /// Na elke wijziging: de meldingen opnieuw (DoelenPagina.swift zet dit in de app).
  var naWijziging: ([Doel]) -> Void = { _ in }

  func doel(_ id: UUID) -> Doel? { doelen.first { $0.id == id } }
  private func werk(_ id: UUID, _ f: (inout Doel) -> Void) {
    var l = doelen
    guard let i = l.firstIndex(where: { $0.id == id }) else { return }
    f(&l[i]); lijst.zet(l); naWijziging(l)
  }

  @discardableResult func maak(_ v: DoelVoorstel, nu: Date = Date()) -> Doel {
    let d = Doel(titel: v.titel, categorie: v.categorie, gemaakt: nu, subdoelen: v.plan.map { Subdoel(titel: $0) })
    lijst.zet([d] + doelen); naWijziging(doelen)
    return d
  }
  /// Erbij: het nieuwe als stap bij het doel dat je al had.
  func voegBij(_ v: DoelVoorstel, aan id: UUID) { werk(id) { $0.subdoelen.append(Subdoel(titel: v.titel)) } }
  func vink(_ id: UUID, stap: UUID) { werk(id) { d in if let i = d.subdoelen.firstIndex(where: { $0.id == stap }) { d.subdoelen[i].klaar.toggle() } } }
  func voegStapToe(_ id: UUID, _ titel: String) {
    let t = titel.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !t.isEmpty else { return }
    werk(id) { $0.subdoelen.append(Subdoel(titel: String(t.prefix(80)))) }
  }
  /// Eén check-in per dag; een tweede op dezelfde dag vervangt de eerste.
  func checkIn(_ id: UUID, gedaan: Bool, nu: Date = Date(), kalender k: Calendar = .current) {
    werk(id) { d in d.checkIns.removeAll { k.isDate($0.dag, inSameDayAs: nu) }; d.checkIns.append(DoelCheckIn(dag: nu, gedaan: gedaan)); d.checkIns = Array(d.checkIns.suffix(400)) }
  }
  func zetTijd(_ id: UUID, uur: Int, minuut: Int) { werk(id) { $0.uur = uur; $0.minuut = minuut } }
  func stop(_ id: UUID) { werk(id) { $0.actief = false } }
  func verwijder(_ id: UUID) { lijst.zet(doelen.filter { $0.id != id }); naWijziging(doelen) }
}
