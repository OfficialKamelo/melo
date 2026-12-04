// Ideeën (28 nov 2026, Muse-functies stap 3): kant-en-klare taken per onderwerp (Productiviteit, Gezondheid, Geld, Thuis),
// gebouwd op de vier soorten die Taken al draait (overzicht, inplannen, terugblik, vraag). Tik op een idee: "Wat zit erin"
// en Doe maar. Melo zegt pas "Klaar" als de taak echt in Taken staat. "Meer zoals dit" en "Niet voor mij" blijven op deze
// Mac (ideeen.kamelo, versleuteld). Alleen Foundation: de vertaling naar een echte Taak staat in IdeeenPagina.swift.
import Foundation
import Combine

enum IdeeOnderwerp: String, Codable, CaseIterable, Sendable {
  case productiviteit, gezondheid, geld, thuis
  var naam: String {
    switch self {
    case .productiviteit: L("Productiviteit", "Productivity")
    case .gezondheid: L("Gezondheid", "Health")
    case .geld: L("Geld", "Money")
    case .thuis: L("Thuis", "Home")
    }
  }
}

/// Wat de taak wordt: zelfde velden als Taak (Taken.swift), zonder de app.
struct IdeeTaak: Equatable, Sendable {
  enum Soort: String, Sendable { case overzicht, inplannen, terugblik, vraag }
  enum Herhaal: String, Sendable { case dagelijks, wekelijks }
  var soort: Soort
  var herhaal: Herhaal
  var uur: Int
  var minuut = 0
  /// 1 = zondag … 7 = zaterdag (Calendar).
  var weekdag = 1
  var titel: String
  var vraag = ""
  var vanaf = 0
  var dagen = 7
  var aantal = 1
  var minuten = 60
  var activiteit = ""
}

struct Idee: Identifiable, Equatable, Sendable {
  let id: String
  let onderwerp: IdeeOnderwerp
  let titel: String
  /// Eén regel: wat je ervan merkt.
  let regel: String
  let taak: IdeeTaak

  /// "Wat zit erin": de onderdelen, als rijen.
  var onderdelen: [(titel: String, regel: String)] {
    var r: [(String, String)] = [(L("Geplande taak", "Scheduled task"), Ideeen.wanneer(taak))]
    switch taak.soort {
    case .overzicht: r.append((L("Overzicht", "Overview"), L("Je agenda en wat er die dag speelt", "Your calendar and what's on that day")))
    case .terugblik: r.append((L("Weekoverzicht", "Week overview"), L("De week die komt, op één scherm", "The week ahead, on one screen")))
    case .inplannen: r.append((L("Agenda", "Calendar"), L("\(taak.aantal) keer \(taak.minuten) minuten in je vrije tijd, eerst met jouw ja", "\(taak.aantal) × \(taak.minuten) minutes in your free time, after your yes")))
    case .vraag: r.append((L("Antwoord", "Answer"), L("Melo beantwoordt elke keer dezelfde vraag", "Melo answers the same question each time")))
    }
    r.append((L("Melding", "Notification"), L("Eén melding als het klaar is", "One notification when it's ready")))
    return r
  }
}

enum Ideeen {
  static var alle: [Idee] { [
    Idee(id: "dag-8", onderwerp: .productiviteit, titel: L("Je dag om 8:00", "Your day at 8:00"), regel: L("Wat er vandaag staat, voor je begint", "What's on today, before you start"),
         taak: IdeeTaak(soort: .overzicht, herhaal: .dagelijks, uur: 8, titel: L("Je dag", "Your day"))),
    Idee(id: "week-zo", onderwerp: .productiviteit, titel: L("Je week op zondag", "Your week on Sunday"), regel: L("Zondagavond de week die komt", "Sunday evening, the week ahead"),
         taak: IdeeTaak(soort: .terugblik, herhaal: .wekelijks, uur: 19, weekdag: 1, titel: L("Je week vooruit", "Your week ahead"), vanaf: 1, dagen: 7)),
    Idee(id: "morgen-21", onderwerp: .productiviteit, titel: L("Klaar voor morgen", "Ready for tomorrow"), regel: L("Om 21:00 wat er morgen komt", "At 21:00, what's on tomorrow"),
         taak: IdeeTaak(soort: .overzicht, herhaal: .dagelijks, uur: 21, titel: L("Klaar voor morgen", "Ready for tomorrow"), vanaf: 1, dagen: 1)),
    Idee(id: "sport-3", onderwerp: .gezondheid, titel: L("Drie keer sporten per week", "Work out three times a week"), regel: L("Op zondag ingepland in je vrije tijd", "Scheduled on Sunday in your free time"),
         taak: IdeeTaak(soort: .inplannen, herhaal: .wekelijks, uur: 18, weekdag: 1, titel: L("Sporten inplannen", "Scheduling workouts"), vanaf: 1, dagen: 7, aantal: 3, minuten: 60, activiteit: L("Sporten", "Workout"))),
    Idee(id: "wandel-2", onderwerp: .gezondheid, titel: L("Twee wandelingen per week", "Two walks a week"), regel: L("Een uur naar buiten, in je agenda", "An hour outside, in your calendar"),
         taak: IdeeTaak(soort: .inplannen, herhaal: .wekelijks, uur: 18, weekdag: 1, titel: L("Wandelen inplannen", "Scheduling walks"), vanaf: 1, dagen: 7, aantal: 2, minuten: 60, activiteit: L("Wandelen", "Walk"))),
    Idee(id: "eten-1630", onderwerp: .gezondheid, titel: L("Gezond avondeten", "A healthy dinner"), regel: L("Om 16:30 één recept voor vanavond", "At 16:30, one recipe for tonight"),
         taak: IdeeTaak(soort: .vraag, herhaal: .dagelijks, uur: 16, minuut: 30, titel: L("Recept voor vanavond", "Recipe for tonight"),
                        vraag: L("Geef me één gezond recept voor vanavond voor 2 personen, met de ingrediënten en de stappen", "Give me one healthy recipe for tonight for 2 people, with the ingredients and the steps"))),
    Idee(id: "geld-vr", onderwerp: .geld, titel: L("Geldcheck op vrijdag", "Money check on Friday"), regel: L("Drie dingen om deze week op te letten", "Three things to watch this week"),
         taak: IdeeTaak(soort: .vraag, herhaal: .wekelijks, uur: 17, weekdag: 6, titel: L("Geldcheck", "Money check"),
                        vraag: L("Geef me drie korte, concrete punten om deze week op mijn geld te letten in Nederland. Per punt één zin.", "Give me three short, concrete things to watch with my money this week. One sentence each."))),
    Idee(id: "lasten-zo", onderwerp: .geld, titel: L("Vaste lasten nalopen", "Review fixed costs"), regel: L("Elke zondag een korte lijst om na te kijken", "Every Sunday a short list to check"),
         taak: IdeeTaak(soort: .vraag, herhaal: .wekelijks, uur: 10, weekdag: 1, titel: L("Vaste lasten", "Fixed costs"),
                        vraag: L("Geef me een korte checklist om mijn vaste lasten en abonnementen na te lopen. Hooguit vijf punten.", "Give me a short checklist to review my fixed costs and subscriptions. At most five points."))),
    Idee(id: "spaar-ma", onderwerp: .geld, titel: L("Spaartip op maandag", "Saving tip on Monday"), regel: L("Eén tip om deze week iets over te houden", "One tip to save a little this week"),
         taak: IdeeTaak(soort: .vraag, herhaal: .wekelijks, uur: 8, weekdag: 2, titel: L("Spaartip", "Saving tip"),
                        vraag: L("Geef me één praktische spaartip voor deze week, in twee zinnen.", "Give me one practical saving tip for this week, in two sentences."))),
    Idee(id: "menu-za", onderwerp: .thuis, titel: L("Weekmenu op zaterdag", "Weekly menu on Saturday"), regel: L("Vijf avonden eten en een boodschappenlijst", "Five dinners and a shopping list"),
         taak: IdeeTaak(soort: .vraag, herhaal: .wekelijks, uur: 10, weekdag: 7, titel: L("Weekmenu", "Weekly menu"),
                        vraag: L("Maak een weekmenu voor vijf avonden voor 2 personen en daaronder één boodschappenlijst.", "Make a menu for five dinners for 2 people and one shopping list below it."))),
    Idee(id: "klus-zo", onderwerp: .thuis, titel: L("Klusjes van de week", "Chores of the week"), regel: L("Zondag een korte lijst voor in huis", "Sunday, a short list for the house"),
         taak: IdeeTaak(soort: .vraag, herhaal: .wekelijks, uur: 11, weekdag: 1, titel: L("Klusjes", "Chores"),
                        vraag: L("Geef me een korte lijst met vijf klusjes in huis voor deze week, de snelste eerst.", "Give me a short list of five chores at home for this week, quickest first."))),
    Idee(id: "weekend-vr", onderwerp: .thuis, titel: L("Ideeën voor je weekend", "Ideas for your weekend"), regel: L("Vrijdag om 17:00 drie ideeën", "Friday at 17:00, three ideas"),
         taak: IdeeTaak(soort: .vraag, herhaal: .wekelijks, uur: 17, weekdag: 6, titel: L("Ideeën voor je weekend", "Ideas for your weekend"),
                        vraag: L("Geef me drie ideeën voor dit weekend. Per idee één zin.", "Give me three ideas for this weekend. One sentence per idea."))),
  ] }

  /// "Elke dag om 08:00", "Elke zondag om 19:00".
  static func wanneer(_ t: IdeeTaak) -> String {
    let tijd = String(format: "%02d:%02d", t.uur, t.minuut)
    switch t.herhaal {
    case .dagelijks: return L("Elke dag om \(tijd)", "Every day at \(tijd)")
    case .wekelijks: return L("Elke \(dagnaam(t.weekdag)) om \(tijd)", "Every \(dagnaam(t.weekdag)) at \(tijd)")
    }
  }
  static func dagnaam(_ weekdag: Int) -> String {
    let f = DateFormatter(); f.locale = Locale(identifier: L("nl_NL", "en_GB"))
    return f.weekdaySymbols[(weekdag - 1 + 7) % 7]
  }

  /// Het eerste moment na `nu`, zoals Taken.volgende.
  static func eerste(_ t: IdeeTaak, na nu: Date, kalender k: Calendar = .current) -> Date? {
    var c = DateComponents(); c.hour = t.uur; c.minute = t.minuut; c.second = 0
    if t.herhaal == .wekelijks { c.weekday = t.weekdag }
    return k.nextDate(after: nu, matching: c, matchingPolicy: .nextTime)
  }

  /// De zin na Doe maar, alleen als de taak echt bestaat: "Klaar. De eerste komt morgen om 8:00." Anders nil.
  static func klaarZin(bestaat: Bool, eerste: Date?, nu: Date, kalender k: Calendar = .current) -> String? {
    guard bestaat, let d = eerste else { return nil }
    let h = k.component(.hour, from: d), m = k.component(.minute, from: d)
    let tijd = m == 0 ? "\(h):00" : String(format: "%d:%02d", h, m)
    let dag: String
    if k.isDate(d, inSameDayAs: nu) { dag = L("vandaag", "today") }
    else if let morgen = k.date(byAdding: .day, value: 1, to: nu), k.isDate(d, inSameDayAs: morgen) { dag = L("morgen", "tomorrow") }
    else { dag = L("op ", "on ") + dagnaam(k.component(.weekday, from: d)) }
    return L("Klaar. De eerste komt \(dag) om \(tijd).", "Done. The first one comes \(dag) at \(tijd).")
  }
}

/// Wat je met een idee deed, op deze Mac.
struct IdeeKeuze: Codable, Equatable, Sendable {
  enum Soort: String, Codable, Sendable { case gedaan, nietVoorMij, meer }
  var idee: String
  var soort: Soort
  /// Bij gedaan: de taak in Taken. Weg uit Taken = geen vinkje meer.
  var taak: UUID? = nil
  var op = Date()
}

@MainActor final class IdeeVoorkeuren: ObservableObject {
  static let gedeeld = IdeeVoorkeuren()
  @Published private(set) var lijst = MuseLijst<IdeeKeuze>()
  var plek: Bewaarplek<IdeeKeuze> { get { lijst.plek } set { lijst.plek = newValue } }
  init(plek: Bewaarplek<IdeeKeuze> = .geheugen()) { lijst = MuseLijst(plek: plek) }

  private func zet(_ k: IdeeKeuze) {
    var l = lijst.items.filter { !($0.idee == k.idee && $0.soort == k.soort) }
    if k.soort == .meer { l.removeAll { $0.idee == k.idee && $0.soort == .nietVoorMij } }
    if k.soort == .nietVoorMij { l.removeAll { $0.idee == k.idee && $0.soort == .meer } }
    lijst.zet(l + [k])
  }
  func meer(_ id: String) { zet(IdeeKeuze(idee: id, soort: .meer)) }
  func nietVoorMij(_ id: String) { zet(IdeeKeuze(idee: id, soort: .nietVoorMij)) }
  func ongedaan(_ id: String) { lijst.zet(lijst.items.filter { !($0.idee == id && $0.soort == .nietVoorMij) }) }
  /// Alleen als de taak echt bestaat (TakenLijst.taak(id) != nil).
  @discardableResult func gedaan(_ id: String, taak: UUID, bestaat: Bool) -> Bool {
    guard bestaat else { return false }
    zet(IdeeKeuze(idee: id, soort: .gedaan, taak: taak)); return true
  }
  func taak(_ id: String) -> UUID? { lijst.items.last { $0.idee == id && $0.soort == .gedaan }?.taak }
  func verborgen(_ id: String) -> Bool { lijst.items.contains { $0.idee == id && $0.soort == .nietVoorMij } }

  /// Per onderwerp de ideeën die je niet wegdeed; onderwerpen met "Meer zoals dit" eerst, en daarin dat idee eerst.
  func zichtbaar(_ alle: [Idee] = Ideeen.alle) -> [(IdeeOnderwerp, [Idee])] {
    let meer = Set(lijst.items.filter { $0.soort == .meer }.map(\.idee))
    let favoriet = Set(alle.filter { meer.contains($0.id) }.map(\.onderwerp))
    let onderwerpen = IdeeOnderwerp.allCases.sorted { (favoriet.contains($0) ? 0 : 1, IdeeOnderwerp.allCases.firstIndex(of: $0)!) < (favoriet.contains($1) ? 0 : 1, IdeeOnderwerp.allCases.firstIndex(of: $1)!) }
    return onderwerpen.compactMap { o in
      let l = alle.filter { $0.onderwerp == o && !verborgen($0.id) }.sorted { (meer.contains($0.id) ? 0 : 1) < (meer.contains($1.id) ? 0 : 1) }
      return l.isEmpty ? nil : (o, l)
    }
  }
}
