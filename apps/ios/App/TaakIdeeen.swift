// Melo stelt voor (15 nov 2026: "nod is proactivly al tasks aan het sturen... dat zou melo ook moeten doen toch?";
// mockup https://claude.ai/artifact/JU5w1CaiZQKyjTjtveFUEZ). 13:47 de maker: kaarten "heeeel vol" -> één rustige lijst: per rij een
// tegel, een korte titel en één korte regel (een feit, of wanneer hij herhaalt). Geen uitleg ("mensen lezen het toch niet").
// De regels, zonder scherm, agenda of model, zodat toets-ideeen.swift ze los kan toetsen. Elk idee is iets wat Melo echt kan:
// een taak (Taken.swift), een vraag in het gesprek, of de regenwacht (Proactief.swift). De regel komt uit wat de app zag, nooit
// uit het model: dan klopt hij altijd. Wat je wegdoet (lang drukken) komt nooit meer terug (`TaakIdeeen.weg`, alleen dit toestel).
import Foundation

struct TaakIdee: Identifiable, Equatable, Sendable {
  enum Bron: String, Sendable { case agenda, herinneringen, weer, pakketten, overJou }
  enum Actie: Equatable, Sendable {
    /// Een taak met deze keuze-id (NieuweAutomatisering.Keuze.id): het blad IdeeBlad zet hem aan.
    case taak(String)
    /// Stel deze vraag in het gesprek.
    case vraag(String)
    /// Zet de regenwacht aan (ProactiefInstelling.regen).
    case regen
  }
  let id: String
  let bron: Bron
  /// Kort: "Morgen botsen 2 afspraken".
  let titel: String
  /// Eén korte regel: een feit ("Allebei om 10:30") of wanneer ("Elke dag om 7:30").
  let regel: String
  /// Toon het herhaal-icoon voor de regel.
  let herhaalt: Bool
  /// Onder de titel in het blad: wat Melo doet, in een paar woorden.
  let wat: String
  let actie: Actie
  let score: Int
}

enum TaakIdeeen {
  struct Afspraak: Equatable, Sendable { var titel: String; var begin: Date; var eind: Date; var heleDag = false }

  struct Stand: Sendable {
    var nu: Date
    var agenda = false
    var weerMag = true
    var regenAan = false
    var afsprakenMorgen: [Afspraak] = []
    /// Over jou: de feiten (tekst en wanneer Melo ze leerde), zonder gevoelige.
    var feiten: [(tekst: String, datum: Date)] = []
    /// Namen van vervoerders met een pakket onderweg.
    var pakketten: [String] = []
    /// Keuze-ids van taken die al lopen (Taak.keuze), plus "dag" als de dagstart aan staat.
    var lopend: Set<String> = []
    /// Wat je wegdeed.
    var weg: Set<String> = []
  }

  static let wegSleutel = "taakIdeeen.weg"
  static var weg: Set<String> {
    get { Set(UserDefaults.standard.stringArray(forKey: wegSleutel) ?? []) }
    set { UserDefaults.standard.set(Array(newValue).sorted(), forKey: wegSleutel) }
  }

  /// De beste `max` ideeën, hoogste score eerst; eerst elk een andere bron.
  static func kies(_ s: Stand, max: Int = 3, kalender k: Calendar = .current) -> [TaakIdee] {
    let alle = kandidaten(s, kalender: k).filter { !s.weg.contains($0.id) }.sorted { $0.score > $1.score }
    var uit: [TaakIdee] = [], bronnen = Set<TaakIdee.Bron>()
    for i in alle where uit.count < max && !bronnen.contains(i.bron) { uit.append(i); bronnen.insert(i.bron) }
    for i in alle where uit.count < max && !uit.contains(i) { uit.append(i) }
    return uit.sorted { $0.score > $1.score }
  }

  static func kandidaten(_ s: Stand, kalender k: Calendar = .current) -> [TaakIdee] {
    var r: [TaakIdee] = []
    let uur = k.component(.hour, from: s.nu), dag = k.component(.weekday, from: s.nu)
    let ochtend = uur >= 5 && uur < 12, avond = uur >= 17, weekend = dag == 1 || dag == 7

    if s.agenda {
      let echt = s.afsprakenMorgen.filter { !$0.heleDag && $0.eind.timeIntervalSince($0.begin) < 6 * 3600 }
      if let (_, b) = botsing(echt) {
        r.append(.init(id: "botsing", bron: .agenda,
          titel: L("Morgen botsen 2 afspraken", "2 events clash tomorrow", "Morgen überschneiden sich 2 Termine"),
          regel: L("Allebei om \(tijd(b.begin, k))", "Both at \(tijd(b.begin, k))", "Beide um \(tijd(b.begin, k))"), herhaalt: false,
          wat: "",
          actie: .vraag(L("Wat staat er morgen in mijn agenda, en wat botst er?", "What’s on my calendar tomorrow, and what clashes?", "Was steht morgen in meinem Kalender, und was überschneidet sich?")),
          score: 100))
      } else if echt.count >= 4 {
        r.append(.init(id: "drukMorgen", bron: .agenda,
          titel: L("Morgen \(echt.count) afspraken", "\(echt.count) events tomorrow", "Morgen \(echt.count) Termine"),
          regel: L("Eerste om \(tijd(echt.map(\.begin).min()!, k))", "First at \(tijd(echt.map(\.begin).min()!, k))", "Erster um \(tijd(echt.map(\.begin).min()!, k))"), herhaalt: false,
          wat: "",
          actie: .vraag(L("Zet mijn afspraken van morgen op een rij, met wanneer ik tussendoor tijd heb.", "List my events for tomorrow, with when I have time in between.", "Liste meine Termine von morgen auf, mit freier Zeit dazwischen.")),
          score: 80))
      }
      if !s.lopend.contains("dag") {
        r.append(.init(id: "dag", bron: .agenda,
          titel: L("Elke ochtend je dag", "Your day, every morning", "Jeden Morgen dein Tag"),
          regel: L("Elke dag om 7:30", "Every day at 7:30", "Jeden Tag um 7:30"), herhaalt: true,
          wat: L("Je afspraken en je vrije tijd", "Your events and free time", "Deine Termine und freie Zeit"),
          actie: .taak("dag"), score: ochtend ? 75 : 60))
      }
      if avond && !s.lopend.contains("morgen") {
        r.append(.init(id: "morgen", bron: .agenda,
          titel: L("Elke avond klaar voor morgen", "Ready for tomorrow", "Bereit für morgen"),
          regel: L("Elke dag om 21:00", "Every day at 21:00", "Jeden Tag um 21:00"), herhaalt: true,
          wat: L("Je afspraken van morgen", "Tomorrow’s events", "Deine Termine von morgen"),
          actie: .taak("morgen"), score: 72))
      }
      if weekend && !s.lopend.contains("week") {
        r.append(.init(id: "week", bron: .agenda,
          titel: L("Je week vooruit", "Your week ahead", "Deine Woche voraus"),
          regel: L("Elke zondag om 19:00", "Every Sunday at 19:00", "Jeden Sonntag um 19:00"), herhaalt: true,
          wat: L("Wat er komt en welke dagen rustig zijn", "What’s coming and which days are quiet", "Was kommt und welche Tage ruhig sind"),
          actie: .taak("week"), score: 70))
      }
    }

    // Over jou: alleen als je zelf iets zei over bewegen of koken.
    if s.agenda, !s.lopend.contains("sport"), s.feiten.contains(where: { past($0.tekst, sportWoorden) }) {
      r.append(.init(id: "sport", bron: .overJou,
        titel: L("Twee keer per week sporten", "Work out twice a week", "Zweimal pro Woche Sport"),
        regel: L("Elke zondag ingepland", "Planned every Sunday", "Jeden Sonntag geplant"), herhaalt: true,
        wat: L("Melo zoekt vrije tijd in je agenda", "Melo finds free time in your calendar", "Melo sucht freie Zeit im Kalender"),
        actie: .taak("sport"), score: 85))
    }
    if !s.lopend.contains("eten"), s.feiten.contains(where: { past($0.tekst, etenWoorden) }) {
      r.append(.init(id: "eten", bron: .overJou,
        titel: L("Een recept voor vanavond", "A recipe for tonight", "Ein Rezept für heute Abend"),
        regel: L("Elke dag om 16:30", "Every day at 16:30", "Jeden Tag um 16:30"), herhaalt: true,
        wat: L("Met de boodschappen en de stappen", "With the shopping and the steps", "Mit Einkauf und Schritten"),
        actie: .taak("eten"), score: 55))
    }

    if let v = s.pakketten.first {
      let n = s.pakketten.count
      r.append(.init(id: "pakket", bron: .pakketten,
        titel: n == 1 ? L("Waar is je pakket?", "Where’s your parcel?", "Wo ist dein Paket?") : L("Waar zijn je \(n) pakketten?", "Where are your \(n) parcels?", "Wo sind deine \(n) Pakete?"),
        regel: v, herhaalt: false, wat: "",
        actie: .vraag(L("Waar is mijn pakket?", "Where is my parcel?", "Wo ist mein Paket?")), score: 65))
    }

    if s.weerMag && !s.regenAan {
      r.append(.init(id: "regen", bron: .weer,
        titel: L("Waarschuw me voor regen", "Warn me about rain", "Warn mich vor Regen"),
        regel: L("Alleen als het nodig is", "Only when needed", "Nur wenn nötig"), herhaalt: false,
        wat: L("Een melding als het gaat regenen waar je bent", "A notification when rain is coming where you are", "Eine Mitteilung, wenn es bei dir regnet"),
        actie: .regen, score: ochtend ? 50 : 40))
    }
    return r
  }

  // MARK: hulp

  static let sportWoorden = ["sport", "hardlop", "rennen", "fitness", "gym", "zwem", "yoga", "wielren", "workout", "running", " run ", "jog", "swim", "laufen", "joggen", "schwimm", "trainen"]
  static let etenWoorden = ["vegetari", "vegan", "koken", "kook", "recept", "recipe", " cook", "kochen", "rezept", "glutenvrij", "gluten-free"]

  static func past(_ t: String, _ woorden: [String]) -> Bool {
    let l = " " + t.lowercased() + " "
    return woorden.contains { l.contains($0) }
  }

  /// De eerste twee afspraken die elkaar overlappen.
  static func botsing(_ a: [Afspraak]) -> (Afspraak, Afspraak)? {
    let s = a.sorted { $0.begin < $1.begin }
    for i in s.indices { for j in s.indices where j > i && s[j].begin < s[i].eind { return (s[i], s[j]) } }
    return nil
  }

  static func tijd(_ d: Date, _ k: Calendar) -> String {
    let c = k.dateComponents([.hour, .minute], from: d)
    return String(format: "%d:%02d", c.hour ?? 0, c.minute ?? 0)
  }
}
