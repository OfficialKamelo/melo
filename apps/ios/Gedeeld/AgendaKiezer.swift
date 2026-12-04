import EventKit
import Foundation

// In welke agenda een nieuwe afspraak komt (5 nov: "ik wil trouwens dat als ik iets in agenda zet dat melo dan automatisch
// de goede tag gebruikt"; zijn Kapper kwam in iCloud › Sociaal). Alles op het apparaat: de namen van je eigen agenda's, wat je
// eerder deed en een vaste woordenlijst. Geen model, niets naar buiten. Onzeker: de standaardagenda, zoals eerst.
// Zelfde bestand in melo-ios (Gedeeld/) en melo-mac. Toets: sh toets-agendakiezer.sh.

enum AgendaKiezer {
  /// Een agenda waar Melo in mag schrijven, als waarde (Sendable, voor de kaart en de toets).
  struct Agenda: Equatable, Hashable, Sendable, Identifiable {
    var id: String
    var naam: String
    var bron: String = ""
    /// Kleur als r, g, b (0–1), voor de stip op de kaart.
    var kleur: [Double] = []
    var standaard = false
  }

  /// Een afspraak die er al staat: titel en agenda. Daarvan leert Melo wat jij doet.
  struct Eerder: Sendable { var titel: String; var agenda: String }

  enum Reden: String, Sendable { case gekozen, eerder, naam, soort }
  struct Keuze: Equatable, Sendable { var agenda: Agenda; var reden: Reden }

  // MARK: de regel (zonder EventKit, voor de toets)

  /// Soorten afspraken. De volgorde is ook de voorrang bij gelijkspel ("lunch met klant" is werk).
  enum Soort: String, CaseIterable, Sendable { case werk, school, sport, zorg, familie, sociaal, thuis }

  /// Woorden in de titel per soort (nl, en, de). Korte woorden (< 5 letters) tellen alleen als heel woord; langere ook vooraan of
  /// achteraan in een samenstelling ("tandartsafspraak", "voetbaltraining", "teamoverleg").
  static let woorden: [Soort: [String]] = [
    .werk: ["werk", "vergadering", "vergaderen", "meeting", "overleg", "standup", "stand-up", "sync", "call", "klant", "klanten",
            "client", "presentatie", "presentation", "deadline", "sollicitatie", "sollicitatiegesprek", "interview",
            "kantoor", "office", "demo", "review", "sprint", "retro", "kickoff", "kick-off", "congres", "conference", "webinar",
            "beurs", "functioneringsgesprek", "besprechung", "arbeit", "büro", "buero", "teams", "zoom", "pitch", "investeerder",
            "investor", "boekhouder", "accountant", "salesgesprek", "onboarding", "workshop", "1:1", "one-on-one"],
    .school: ["school", "college", "hoorcollege", "werkcollege", "werkgroep", "les", "lessen", "bijles", "tentamen", "toets",
              "examen", "exam", "huiswerk", "homework", "scriptie", "practicum", "studie", "studiedag", "lecture", "class",
              "seminar", "vorlesung", "prüfung", "pruefung", "klausur", "unterricht", "schule", "uni", "ouderavond", "mentor",
              "rijles"],
    .sport: ["sport", "sporten", "training", "trainen", "sportschool", "gym", "fitness", "hardlopen", "run", "running", "joggen",
             "voetbal", "football", "soccer", "tennis", "padel", "hockey", "zwemmen", "swim", "swimming", "yoga", "pilates",
             "crossfit", "wielrennen", "spinning", "boksen", "boxing", "kickboksen", "basketbal", "basketball", "volleybal",
             "squash", "golf", "marathon", "wedstrijd", "match", "workout", "klimmen", "boulderen", "bootcamp", "fußball",
             "fussball", "schwimmen", "laufen", "turnen", "dansles", "dansen", "personal trainer", "pt"],
    .zorg: ["kapper", "kapsalon", "barbier", "barber", "hairdresser", "haircut", "friseur", "tandarts", "dentist", "zahnarzt",
            "mondhygiënist", "mondhygienist", "huisarts", "doctor", "dokter", "arts", "arzt", "ärztin", "fysio", "fysiotherapie",
            "fysiotherapeut", "physio", "physiotherapie", "ziekenhuis", "hospital", "krankenhaus", "apotheek", "opticien",
            "oogarts", "dermatoloog", "psycholoog", "psychiater", "therapie", "therapy", "therapeut", "massage", "manicure",
            "pedicure", "nagels", "nagelstudio", "schoonheidsspecialist", "vaccinatie", "griepprik", "bloedprikken", "prikken",
            "verloskundige", "consult", "orthodontist", "beautysalon", "wimpers"],
    .familie: ["familie", "family", "oma", "opa", "mama", "papa", "moeder", "vader", "ouders", "zus", "zusje", "broer", "broertje",
               "schoonouders", "schoonmoeder", "oom", "tante", "neef", "nicht", "kinderen", "kids", "eltern", "mutter", "vater",
               "schwester", "bruder", "grandma", "grandpa", "mum", "mom", "dad", "parents", "sister", "brother", "gezin",
               "kinderfeestje", "schoolfeest"],
    .sociaal: ["etentje", "eten", "uit eten", "diner", "dinner", "lunch", "lunchen", "brunch", "ontbijt", "borrel", "borrelen",
               "drinks", "drankje", "biertje", "bier", "wijn", "feest", "feestje", "party", "verjaardag", "jarig", "birthday",
               "geburtstag", "bruiloft", "wedding", "hochzeit", "bbq", "barbecue", "bioscoop", "film", "cinema", "kino", "concert",
               "festival", "theater", "musical", "date", "koffie", "coffee", "kaffee", "vrienden", "vriend", "vriendin", "friends",
               "freunde", "uitje", "spelletjesavond", "housewarming", "kroeg", "café", "cafe", "restaurant", "essen", "abendessen",
               "afspreken", "stappen", "museum", "weekendje", "logeren", "high tea", "picknick"],
    .thuis: ["boodschappen", "groceries", "garage", "apk", "monteur", "loodgieter", "plumber", "elektricien", "schoonmaak",
             "schoonmaker", "cleaner", "verhuizen", "verhuizing", "moving", "notaris", "bank", "hypotheek", "gemeente", "belasting",
             "pakket", "bezorging", "levering", "reparatie", "onderhoud", "handwerker", "oppas", "babysit", "dierenarts", "vet",
             "tierarzt", "hond", "kat", "klussen", "klusjes", "wassen", "stofzuigen", "ophalen", "afval"],
  ]

  /// Namen van agenda's per soort. Een agenda hoort bij een soort als een woord in de naam erin staat.
  static let namen: [Soort: [String]] = [
    .werk: ["werk", "work", "job", "kantoor", "office", "business", "zakelijk", "arbeit", "büro", "buero", "beruf", "bedrijf",
            "company", "firma"],
    .school: ["school", "studie", "study", "uni", "universiteit", "university", "college", "hogeschool", "schule", "studium",
              "lessen", "klas", "class", "rooster"],
    .sport: ["sport", "sports", "training", "trainingen", "fitness", "gym", "sporten", "workout", "workouts"],
    .zorg: ["gezondheid", "health", "medisch", "medical", "zorg", "gesundheit", "afspraken arts"],
    .familie: ["familie", "family", "gezin", "kinderen", "kids", "familie-agenda", "huishouden", "household"],
    .sociaal: ["sociaal", "social", "vrienden", "friends", "uitjes", "sozial", "freunde", "feestjes", "uitgaan", "privé-sociaal"],
    .thuis: ["privé", "prive", "private", "personal", "persoonlijk", "priv", "privat", "persönlich", "personlich", "thuis", "home",
             "zuhause", "eigen", "mijn", "me", "ik"],
  ]

  /// Waar een soort heen gaat als er geen agenda met die naam is. Werk en school nooit in iets anders: liever de standaard.
  static let volgorde: [Soort: [Soort]] = [
    .werk: [.werk], .school: [.school], .sport: [.sport, .thuis], .zorg: [.zorg, .thuis],
    .familie: [.familie, .sociaal, .thuis], .sociaal: [.sociaal, .familie, .thuis], .thuis: [.thuis, .familie],
  ]

  /// Kleine letters, zonder accenten (Privé = prive).
  static func plat(_ s: String) -> String {
    s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en")).lowercased()
  }

  /// Woorden die niets zeggen over de soort: weg uit titel en geschiedenis.
  static let leeg: Set<String> = ["met", "bij", "van", "voor", "naar", "het", "een", "de", "en", "op", "om", "in", "aan", "the",
    "with", "and", "for", "at", "to", "a", "an", "of", "mit", "und", "der", "die", "das", "beim", "zum", "zur", "bei", "afspraak",
    "appointment", "termin", "event", "nieuwe", "new", "nog", "even", "mijn", "my", "mein", "meine"]

  static func woordenIn(_ s: String) -> [String] {
    plat(s).split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "-" && $0 != ":" }).map(String.init)
      .filter { $0.count >= 2 && !leeg.contains($0) }
  }

  /// Telt het trefwoord mee in deze woorden? Woordgroepen ("uit eten") als stuk tekst, korte woorden alleen heel.
  static func treft(_ trefwoord: String, _ ws: [String], tekst: String) -> Bool {
    let k = plat(trefwoord)
    if k.contains(" ") { return (" " + ws.joined(separator: " ") + " ").contains(" " + k + " ") || tekst.contains(k) && k.count >= 6 }
    return ws.contains { w in w == k || (k.count >= 5 && w.count > k.count && (w.hasPrefix(k) || w.hasSuffix(k))) }
  }

  /// Het trefwoord dat dit woord het best beschrijft: het langste dat treft ("sportschool" is sport, niet school).
  static func besteSoort(_ w: String) -> (Soort, Int)? {
    var beste: (Soort, Int)?
    for s in Soort.allCases {
      for k in woorden[s] ?? [] where !k.contains(" ") && treft(k, [w], tekst: w) {
        let n = plat(k).count
        if n > (beste?.1 ?? 0) { beste = (s, n) }
      }
    }
    return beste
  }

  /// De soort van een titel, of nil. Elk woord telt voor één soort; meeste treffers wint, gelijk: de volgorde van Soort.
  static func soort(_ titel: String) -> Soort? {
    let ws = woordenIn(titel), t = " " + ws.joined(separator: " ") + " "
    var tel: [Soort: Int] = [:]
    for w in ws { if let (s, _) = besteSoort(w) { tel[s, default: 0] += 1 } }
    for s in Soort.allCases { for k in woorden[s] ?? [] where k.contains(" ") && t.contains(" " + plat(k) + " ") { tel[s, default: 0] += 1 } }
    return Soort.allCases.filter { (tel[$0] ?? 0) > 0 }.max { (tel[$0] ?? 0) < (tel[$1] ?? 0) || ((tel[$0] ?? 0) == (tel[$1] ?? 0) && Soort.allCases.firstIndex(of: $0)! > Soort.allCases.firstIndex(of: $1)!) }
  }

  /// De soorten waar een agenda bij hoort, aan zijn naam. "voorbeeldagenda@gmail.com" hoort nergens bij.
  static func soorten(van agenda: Agenda) -> [Soort] {
    let ws = woordenIn(agenda.naam), t = plat(agenda.naam)
    if agenda.naam.contains("@") { return [] }
    return Soort.allCases.filter { s in (namen[s] ?? []).contains { k in
      let p = plat(k); return k.contains(" ") ? t.contains(p) : ws.contains { $0 == p || (p.count >= 5 && ($0.hasPrefix(p) || $0.hasSuffix(p))) }
    } }
  }

  /// De keuze voor een nieuwe afspraak, of nil (dan de standaardagenda).
  /// 1. wat jij eerder op de kaart koos voor dit woord; 2. waar dit soort afspraken al staat (minstens 2, duidelijke meerderheid);
  /// 3. een agenda die zo heet als een woord in de titel ("Training" in agenda Training); 4. de soort uit de woordenlijst.
  static func kies(titel: String, plek: String = "", agendas: [Agenda], eerder: [Eerder] = [], gekozen: [String: String] = [:]) -> Keuze? {
    let kan = agendas
    guard kan.count > 1 else { return nil }
    let ws = woordenIn(titel)
    guard !ws.isEmpty || !woordenIn(plek).isEmpty else { return nil }
    let perId = Dictionary(kan.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })

    // 1. Jouw eigen keuze op de kaart.
    var stemmen: [String: Int] = [:]
    for w in ws { if let id = gekozen[w], perId[id] != nil { stemmen[id, default: 0] += 1 } }
    if let (id, _) = stemmen.max(by: { $0.value < $1.value || ($0.value == $1.value && $0.key > $1.key) }), let a = perId[id] {
      return Keuze(agenda: a, reden: .gekozen)
    }

    // 2. Waar zulke afspraken al staan. Eén keer is toeval (of Melo zette hem in de standaard), dus minstens twee.
    let titelSet = Set(ws)
    var tel: [String: Int] = [:]
    for e in eerder where perId[e.agenda] != nil {
      if !titelSet.isDisjoint(with: woordenIn(e.titel)) { tel[e.agenda, default: 0] += 1 }
    }
    let rij = tel.sorted { $0.value > $1.value || ($0.value == $1.value && $0.key < $1.key) }
    if let eerste = rij.first, eerste.value >= 2, eerste.value * 3 >= rij.reduce(0) { $0 + $1.value } * 2,
       rij.count < 2 || eerste.value > rij[1].value, let a = perId[eerste.key] {
      return Keuze(agenda: a, reden: .eerder)
    }

    // 3. Een agenda die zo heet als een woord in de titel (niet de standaardnamen als Privé: daar gaat stap 4 over).
    let tekst = plat(titel + " " + plek)
    for a in kan where !a.naam.contains("@") {
      let n = plat(a.naam).trimmingCharacters(in: .whitespaces)
      guard n.count >= 3, !(namen[.thuis] ?? []).map(plat).contains(n) else { continue }
      let eigen = soorten(van: a)
      // Een woord dat een ander soort is ("sportschool" bij agenda School) telt niet.
      let wsHier = ws.filter { w in besteSoort(w).map { eigen.isEmpty || eigen.contains($0.0) || plat(w) == n } ?? true }
      if treft(n, wsHier, tekst: wsHier.isEmpty ? "" : tekst) { return Keuze(agenda: a, reden: .naam) }
    }

    // 4. De soort.
    guard let s = soort(titel) ?? (plek.isEmpty ? nil : soort(plek)) else { return nil }
    for doel in volgorde[s] ?? [s] {
      let pas = kan.filter { soorten(van: $0).contains(doel) }
      if pas.isEmpty { continue }
      // Meer dan één (Werk in iCloud én Werk in Google): de standaard, anders die je het meest gebruikt, anders de eerste.
      let beste = pas.first(where: \.standaard)
        ?? pas.max { a, b in eerder.filter { $0.agenda == a.id }.count < eerder.filter { $0.agenda == b.id }.count }
        ?? pas[0]
      return Keuze(agenda: beste, reden: .soort)
    }
    return nil
  }

  // MARK: jouw keuzes onthouden

  static let sleutel = "agendaGekozen"
  static var gekozen: [String: String] { UserDefaults.standard.dictionary(forKey: sleutel) as? [String: String] ?? [:] }

  /// Je koos op de kaart zelf een andere agenda: voortaan gaat een afspraak met deze woorden daarheen. Hooguit 300 woorden.
  static func onthoud(titel: String, agenda id: String) {
    var g = gekozen
    for w in woordenIn(titel) where w.count >= 3 { g[w] = id }
    if g.count > 300 { g = Dictionary(uniqueKeysWithValues: g.shuffled().prefix(300).map { ($0.key, $0.value) }) }
    UserDefaults.standard.set(g, forKey: sleutel)
  }

  // MARK: EventKit

  /// Lezen mag alleen met volledige toegang; met alleen schrijven ziet Melo je agenda's niet en blijft het de standaard.
  static var magLezen: Bool { EKEventStore.authorizationStatus(for: .event) == .fullAccess }

  static func agenda(_ k: EKCalendar, standaard: String?) -> Agenda {
    var kleur: [Double] = []
    if let c = k.cgColor, let rgb = c.converted(to: CGColorSpace(name: CGColorSpace.sRGB)!, intent: .defaultIntent, options: nil),
       let d = rgb.components, d.count >= 3 { kleur = [Double(d[0]), Double(d[1]), Double(d[2])] }
    return Agenda(id: k.calendarIdentifier, naam: k.title, bron: k.source?.title ?? "", kleur: kleur, standaard: k.calendarIdentifier == standaard)
  }

  /// De agenda's waar Melo in mag schrijven, gegroepeerd per bron zoals in Agenda (iCloud, Gmail). Leeg zonder leestoegang.
  static func schrijfbaar(_ w: EKEventStore = EKEventStore()) -> [Agenda] {
    guard magLezen else { return [] }
    let std = w.defaultCalendarForNewEvents?.calendarIdentifier
    return w.calendars(for: .event).filter { $0.allowsContentModifications && !$0.isSubscribed && !$0.isImmutable }
      .sorted { ($0.source?.title ?? "", $0.title) < ($1.source?.title ?? "", $1.title) }
      .map { agenda($0, standaard: std) }
  }

  /// Voor het menu op de kaart: de lijst hooguit 30 seconden bewaren, zodat typen geen nieuwe EventKit-winkel per toets maakt.
  @MainActor private static var menuLijst: (op: Date, lijst: [Agenda])?
  @MainActor static func voorMenu(nu: Date = Date()) -> [Agenda] {
    if let m = menuLijst, nu.timeIntervalSince(m.op) < 30 { return m.lijst }
    let l = schrijfbaar(); menuLijst = (nu, l); return l
  }

  /// Afspraken van het afgelopen half jaar en de komende maand: titel en agenda. Hooguit 1500.
  static func eerder(_ w: EKEventStore, nu: Date = Date()) -> [Eerder] {
    guard magLezen else { return [] }
    let van = nu.addingTimeInterval(-183 * 86_400), tot = nu.addingTimeInterval(31 * 86_400)
    return (Droog.nep ? [] : w.events(matching: w.predicateForEvents(withStart: van, end: tot, calendars: nil))).suffix(1500)
      .filter { $0.notes != "melo-proef" }
      .compactMap { e in e.title.flatMap { t in e.calendar.map { Eerder(titel: t, agenda: $0.calendarIdentifier) } } }
  }

  /// De beste agenda voor deze titel op dit apparaat: de keuze, of de standaard (nil zonder leestoegang).
  /// `anders`: de standaard als Melo twijfelt (op de Mac de agenda uit Instellingen); nil = die van Apple Agenda.
  static func voor(titel: String, plek: String = "", winkel w: EKEventStore = EKEventStore(), nu: Date = Date(),
                   anders: EKCalendar? = nil) -> Agenda? {
    let lijst = schrijfbaar(w)
    guard !lijst.isEmpty else { return nil }
    if let k = kies(titel: titel, plek: plek, agendas: lijst, eerder: eerder(w, nu: nu), gekozen: gekozen) { return k.agenda }
    return lijst.first { $0.id == anders?.calendarIdentifier } ?? lijst.first(where: \.standaard) ?? lijst.first
  }

  /// De EKCalendar om in te schrijven: de gekozen agenda als die er nog is en beschrijfbaar, anders `anders`.
  static func kalender(_ id: String?, in w: EKEventStore, anders: EKCalendar?) -> EKCalendar? {
    if let id, let k = w.calendar(withIdentifier: id), k.allowsContentModifications { return k }
    return anders
  }
}
