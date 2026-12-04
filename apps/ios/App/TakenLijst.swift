// De taken op de iPhone en wie ze uitvoert (Melo-taken, Melo Pro; Taken.swift heeft de stappen zelf).
// - Opslag: Application Support/Taken/taken.json, versleuteld tot de eerste ontgrendeling na het opstarten, zodat een taak om
//   7:30 ook draait als de iPhone op slot ligt. Over jou zit er niet in en blijft .complete (TAKEN.md, "Wat het niet doet").
// - Uitvoeren: `doe` loopt de stappen af, schrijft elke stap in het logboek ("Wat Melo deed") en stuurt een melding.
//   Een stap die iets verandert (afspraken zetten) wacht op jouw tik: in de app op de kaart, of in de melding (Zet erin).
// - Achtergrond: een BGAppRefreshTask na het tijdstip van de taak (iOS kiest het precieze moment), de App Intent
//   "Doe mijn taken" (Opdrachten, ook als automatisering) en, als iOS de app niet wekte, een melding 15 minuten later.
// Proef (alleen DEBUG, App Store 2.5.19): -taakProef "doel" (taak maken en starten), -taakAutoJa (zelf Zet erin),
// -toonTaken (scherm open), -takenWis (alles weg bij de start).
import Foundation
import SwiftUI
import UserNotifications
import BackgroundTasks
import EventKit

@MainActor final class TakenLijst: ObservableObject {
  static let gedeeld = TakenLijst()
  static let achtergrondID = "eu.kamelo.melo.taken"

  enum Bron { case app, achtergrond, opdracht, melding }

  @Published private(set) var taken: [Taak] = []
  /// Een taak uit de chat die op "Start" wacht (TaakKaart).
  @Published var concept: Taak?
  /// Melding aangetikt: het Taken-scherm open, met deze taak.
  @Published var toon: UUID?

  private let map = URL.applicationSupportDirectory.appending(path: "Taken", directoryHint: .isDirectory)
  private var bestand: URL { map.appending(path: "taken.json") }

  private init() {
#if DEBUG
    // Nooit met -droog (14 nov): in de toets op je iPhone zou dit je echte takenlijst weggooien.
    if Proef.args.contains("-takenWis"), !Droog.aan { try? FileManager.default.removeItem(at: bestand) }
#endif
    laad()
#if DEBUG
    // `-belProef`: een taak die op je ja wacht, alleen in het geheugen (voor de stip op de bel, Startscherm.swift).
    if Proef.args.contains("-belProef") {
      taken.insert(Taak(doel: L("Plan drie keer sporten deze week", "Plan three workouts this week", "Plane dreimal Sport diese Woche"), titel: L("Sporten inplannen", "Schedule workouts", "Sport einplanen"),
                        soort: .inplannen, herhaling: .eenmalig, uur: 8, minuut: 0, weekdag: 2, stand: .wachtOpJou), at: 0)
    }
    // `-takenProef`: drie taken met een uitkomst en "Wat Melo deed", alleen in het geheugen (screenshots van de pagina Taken).
    if Proef.args.contains("-takenProef") { taken = Self.proef }
    // `-toonTaak n`: meteen taak n (0 = de eerste) open op de pagina Taken.
    if let w = Proef.waarde("-toonTaak"), let n = Int(w), n < taken.count { toon = taken[n].id }
#endif
  }

#if DEBUG
  static let proef = proefTaken()
  static func proefTaken() -> [Taak] {
    let nu = Date(), kal = Calendar.current
    func om(_ dagen: Int, _ uur: Int, _ min: Int = 0) -> Date { kal.date(bySettingHour: uur, minute: min, second: 0, of: nu.addingTimeInterval(Double(dagen) * 86400))! }
    var dag = Taak(doel: L("Je dag · Elke dag om 07:30", "Your day · Every day at 07:30", "Dein Tag · Jeden Tag um 07:30"), titel: L("Je dag", "Your day", "Dein Tag"),
                   soort: .overzicht, herhaling: .dagelijks, uur: 7, minuut: 30, weekdag: 1)
    dag.keuze = "dag"; dag.volgende = om(1, 7, 30); dag.stand = .klaar
    dag.uitkomst = L("Vandaag: **09:00** stand-up, **12:30** lunch met Sanne, **16:00** tandarts. Vrij tussen 13:30 en 16:00.",
                     "Today: **09:00** stand-up, **12:30** lunch with Sanne, **16:00** dentist. Free between 13:30 and 16:00.",
                     "Heute: **09:00** Stand-up, **12:30** Mittagessen mit Sanne, **16:00** Zahnarzt. Frei zwischen 13:30 und 16:00.")
    dag.log = [Logregel(tijd: om(-1, 7, 30), soort: .gedaan, tekst: L("Je agenda gelezen: 2 afspraken.", "Read your calendar: 2 events.", "Deinen Kalender gelesen: 2 Termine.")),
               Logregel(tijd: om(0, 7, 30), soort: .gedaan, tekst: L("Je agenda gelezen: 3 afspraken.", "Read your calendar: 3 events.", "Deinen Kalender gelesen: 3 Termine.")),
               Logregel(tijd: om(0, 7, 30), soort: .nagekeken, tekst: L("Melding gestuurd.", "Notification sent.", "Mitteilung gesendet."))]
    var sport = Taak(doel: L("Push / Pull / Legs · 3 keer per week, 60 min", "Push / Pull / Legs · 3 times a week, 60 min", "Push / Pull / Legs · 3-mal pro Woche, 60 Min"), titel: "Push / Pull / Legs",
                     soort: .inplannen, herhaling: .wekelijks, uur: 18, minuut: 0, weekdag: 1)
    sport.keuze = "sport"; sport.activiteit = "Gym"; sport.aantal = 3; sport.schema = ["Push", "Pull", "Legs"]; sport.vanaf = 1
    sport.volgende = om(3, 18); sport.stand = .wachtOpJou
    sport.voorstel = [Moment(titel: "Push", begin: om(1, 18), minuten: 60), Moment(titel: "Pull", begin: om(3, 7), minuten: 60), Moment(titel: "Legs", begin: om(5, 10), minuten: 60)]
    sport.log = [Logregel(tijd: om(0, 18), soort: .gedaan, tekst: L("Vrije tijd gezocht in de week die komt.", "Looked for free time in the coming week.", "Freie Zeit in der kommenden Woche gesucht.")),
                 Logregel(tijd: om(0, 18), soort: .wacht, tekst: L("3 momenten gevonden. Wacht op jouw ja.", "Found 3 slots. Waiting for your yes.", "3 Zeiten gefunden. Wartet auf dein Ja."))]
    var eten = Taak(doel: L("Geef me één recept voor vanavond voor 2 personen (vegetarisch), met de ingrediënten en de stappen", "Give me one recipe for tonight for 2 people (vegetarian), with the ingredients and the steps", "Gib mir ein Rezept für heute Abend für 2 Personen (vegetarisch), mit den Zutaten und den Schritten"),
                    titel: L("Recept voor vanavond", "Recipe for tonight", "Rezept für heute Abend"), soort: .vraag, herhaling: .dagelijks, uur: 16, minuut: 30, weekdag: 1)
    eten.keuze = "eten"; eten.volgende = om(1, 16, 30); eten.stand = .mislukt
    eten.uitkomst = L("Dat lukte niet: Apple Intelligence was even niet beschikbaar. Morgen probeer ik het weer.", "That didn't work: Apple Intelligence was briefly unavailable. I'll try again tomorrow.", "Das hat nicht geklappt: Apple Intelligence war kurz nicht verfügbar. Morgen versuche ich es wieder.")
    eten.log = [Logregel(tijd: om(0, 16, 30), soort: .mislukt, tekst: L("Apple Intelligence was niet beschikbaar.", "Apple Intelligence wasn't available.", "Apple Intelligence war nicht verfügbar."))]
    return [sport, dag, eten]
  }
#endif

  /// taken.json is gelezen (of bestaat nog niet). Vóór de eerste ontgrendeling na het opstarten is hij versleuteld: dan
  /// niets schrijven, anders zou een lege lijst alle taken wissen (data-audit 5 nov, D-01).
  private var geladen = false

  /// Lezen. Een kapotte taak valt weg en de rest blijft (D-02); een taak die nog bezig staat van een app die iOS stopte,
  /// wordt na 10 minuten mislukt (D-13).
  func laad() {
    let (t, stand) = Opslag.lees(Taak.self, uit: bestand)
    guard stand.geladen else { print("[Taken] op slot: niet gelezen"); return }
    taken = t; geladen = true
#if DEBUG
    if Proef.args.contains("-takenProef") { taken = Self.proef; return }
    // `-jeDagTaakProef`: een echte taak "Je dag" om 08:15 zoals een oude bouw hem maakte, en de omzetting opnieuw (keuze 4).
    if Proef.args.contains("-jeDagTaakProef"), !proefGedaan {
      proefGedaan = true
      var dag = Taak(doel: L("Je dag · Elke dag om 08:15", "Your day · Every day at 08:15", "Dein Tag · Jeden Tag um 08:15"), titel: L("Je dag", "Your day", "Dein Tag"),
                     soort: .overzicht, herhaling: .dagelijks, uur: 8, minuut: 15, weekdag: 1)
      dag.keuze = "dag"; dag.volgende = Taken.volgende(dag, na: Date())
      taken.insert(dag, at: 0); bewaar()
      UserDefaults.standard.removeObject(forKey: Self.omgezetSleutel); UserDefaults.standard.set(false, forKey: ProactiefInstelling.dagstart)
    }
#endif
    zetVastgelopenTerug()
    zetJeDagOm()
  }
#if DEBUG
  private var proefGedaan = false
#endif

  // MARK: de dagstart als enige ochtendfunctie (keuze 4 van de maker, 8 nov)

  static let omgezetSleutel = "dagstart.omgezet1", omzetBerichtSleutel = "dagstart.omzetBericht"

  /// Eén keer, bij de eerste start na deze bouw: een taak die elke ochtend je dag gaf, wordt de dagstart (App/Proactief.swift).
  /// De taak gaat weg (met haar meldingen), de dagstart gaat aan op die tijd, en Taken toont één keer een zin wat er gebeurde.
  /// Stond de dagstart al aan, dan blijft zijn tijd. Melo vraagt hier niets: meldingen en agenda gaf je al voor de taak.
  private func zetJeDagOm() {
    let d = UserDefaults.standard
    guard geladen, !d.bool(forKey: Self.omgezetSleutel) else { return }
    d.set(true, forKey: Self.omgezetSleutel)
    let kort = taken.map { Dagstart.TaakKort(id: $0.id, overzicht: $0.soort == .overzicht, vanaf: $0.vanaf, dagelijks: $0.herhaling == .dagelijks, uur: $0.uur, minuut: $0.minuut) }
    guard let o = Dagstart.omzetting(kort, dagstartAan: d.bool(forKey: ProactiefInstelling.dagstart),
                                     uur: d.object(forKey: ProactiefInstelling.uur) as? Int ?? 7, minuut: d.object(forKey: ProactiefInstelling.minuut) as? Int ?? 30) else { return }
    taken.removeAll { o.weg.contains($0.id) }
    bewaar()
    for id in o.weg { Meldingen.haalWeg(id) }
    d.set(true, forKey: ProactiefInstelling.dagstart); d.set(o.uur, forKey: ProactiefInstelling.uur); d.set(o.minuut, forKey: ProactiefInstelling.minuut)
    d.set(Dagstart.omzetBericht(o), forKey: Self.omzetBerichtSleutel)
    print("[Taken] 'Je dag' omgezet naar de dagstart om \(o.uur):\(o.minuut) (\(o.weg.count) taak weg)")
    Task { await DagstartMelding.kijk(nu: Date()); self.plan() }
  }

  /// Je dag kiezen in Taken (of "elke ochtend mijn dag" in de chat): geen taak, de dagstart aan op die tijd. Vraagt om
  /// meldingen, agenda, herinneringen en locatie zoals de schakelaar in Instellingen › Meldingen.
  func zetDagstart(uur: Int, minuut: Int) async {
    let d = UserDefaults.standard
    d.set(uur, forKey: ProactiefInstelling.uur); d.set(minuut, forKey: ProactiefInstelling.minuut); d.set(true, forKey: ProactiefInstelling.dagstart)
    objectWillChange.send()
    await DagstartMelding.zetAan()
  }

  @discardableResult func herlaadAlsNodig() -> Bool {
    if !geladen { laad() }
    return geladen
  }

  /// Bezig, maar al meer dan 10 minuten (of van vóór `bezigSinds`, 5 nov): iOS stopte de app midden in de taak.
  func zetVastgelopenTerug(nu: Date = Date()) {
    for t in taken where t.stand == .bezig && nu.timeIntervalSince(t.bezigSinds ?? .distantPast) > 10 * 60 && !lopend.contains(t.id) {
      print("[Taken] \(t.id) stond vast op bezig, nu mislukt")
      let agenda = t.soort == .inplannen && !t.voorstel.isEmpty
      mislukt(t.id, agenda
        ? L("Onderbroken: Melo werd gestopt voordat dit klaar was. Kijk even in Agenda wat er al staat.", "Interrupted: Melo was stopped before this was done. Check Calendar for what’s already there.", "Unterbrochen: Melo wurde gestoppt, bevor das fertig war. Schau im Kalender nach, was schon drinsteht.")
        : L("Onderbroken: Melo werd gestopt voordat dit klaar was.", "Interrupted: Melo was stopped before this was done.", "Unterbrochen: Melo wurde gestoppt, bevor das fertig war."))
    }
  }

  /// Taken die in dit proces nu draaien: die zijn niet vastgelopen, ook niet na 10 minuten.
  private var lopend = Set<UUID>()

  /// iOS beëindigt de achtergrondtijd (App.swift, D-13): wat nu draait, meteen op mislukt, voordat de app stilstaat.
  func onderbreek() {
    for id in lopend where taak(id)?.stand == .bezig {
      print("[Taken] \(id) onderbroken door iOS")
      mislukt(id, L("Onderbroken: iOS gaf Melo geen tijd meer. Het gaat de volgende keer opnieuw.", "Interrupted: iOS gave Melo no more time. It will try again next time.", "Unterbrochen: iOS hat Melo keine Zeit mehr gegeben. Beim nächsten Mal geht es erneut."))
    }
  }

  /// Gegevens wissen (GegevensWissen.swift): alle taken weg, ook de map. De meldingen haalt GegevensWissen in één keer weg.
  func wisAlles() {
    taken = []; concept = nil; toon = nil; geladen = true
    try? FileManager.default.removeItem(at: map)
  }

  /// Niet in de back-up: de uitkomsten bevatten slaap en stappen uit Gezondheid (D-14). Op de map én op het bestand, want
  /// een atomische schrijfactie zet een nieuw bestand neer zonder de vlag.
  private func bewaar() {
    guard herlaadAlsNodig() else { print("[Taken] op slot: niet bewaard"); return }
    try? FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
    Opslag.geenBackup(map)
    Opslag.schrijf(taken, naar: bestand, bescherming: .completeFileProtectionUntilFirstUserAuthentication)
  }

  func taak(_ id: UUID) -> Taak? { taken.first { $0.id == id } }

  private func werk(_ id: UUID, _ f: (inout Taak) -> Void) {
    guard let i = taken.firstIndex(where: { $0.id == id }) else { return }
    f(&taken[i])
    bewaar()
  }

  private func log(_ id: UUID, _ s: Logregel.Soort, _ tekst: String) {
    werk(id) { $0.log.append(Logregel(soort: s, tekst: tekst)); if $0.log.count > 60 { $0.log.removeFirst($0.log.count - 60) } }
  }

  // MARK: aanmaken en wissen

  /// Na "Start" op de kaart. Eenmalig: meteen doen. Anders: op tijd, met de achtergrond en een terugvalmelding.
  func voegToe(_ t: Taak) async {
    // Elke dag je dag van vandaag: dat is de dagstart, geen taak (keuze 4, 8 nov).
    if Dagstart.wordtDagstart(overzicht: t.soort == .overzicht, vanaf: t.vanaf, dagelijks: t.herhaling == .dagelijks) {
      await zetDagstart(uur: t.uur, minuut: t.minuut); return
    }
    var t = t
    t.log = [Logregel(soort: .gedaan, tekst: L("Taak aangenomen", "Task accepted", "Aufgabe angenommen") + ": “" + t.doel + "”")]
    taken.insert(t, at: 0)
    bewaar()
    _ = await Meldingen.vraagToestemming()
    if t.herhaling == .eenmalig { await doe(t.id, bron: .app) } else { plan() }
  }

  func wis(_ id: UUID) {
    taken.removeAll { $0.id == id }
    bewaar()
    Meldingen.haalWeg(id)
    plan()
  }

  // MARK: uitvoeren

  /// Alle taken waarvan het moment voorbij is (of binnen 10 minuten komt: een automatisering om 7:30 die net te vroeg is).
  @discardableResult func doeWatKlaarStaat(bron: Bron) async -> Int {
    laad()
    guard geladen else { return 0 }
    let grens = Date().addingTimeInterval(10 * 60)
    let klaar = taken.filter { ($0.volgende.map { $0 <= grens } ?? false) && $0.stand != .bezig && $0.stand != .wachtOpJou }
    for t in klaar { await doe(t.id, bron: bron) }
    plan()
    return klaar.count
  }

  /// Eén keer de stappen van een taak. Elke stap komt in het logboek; aan het eind een melding met de uitkomst.
  func doe(_ id: UUID, bron: Bron) async {
    guard herlaadAlsNodig(), let t = taak(id), t.stand != .bezig else { return }
    lopend.insert(id); defer { lopend.remove(id) }
    werk(id) { $0.stand = .bezig }
    if bron != .app { log(id, .gedaan, Self.waar(bron)) }
    Meldingen.haalWeg(id)
    switch t.soort {
    case .overzicht, .terugblik:
      do {
        // Overzicht: vandaag, of morgen bij "Klaar voor morgen" (vanaf 1).
        let dagen = t.soort == .overzicht ? try await Taken.lees(vanaf: min(t.vanaf, 1), dagen: 1) : try await Taken.lees(vanaf: t.vanaf, dagen: t.dagen)
        let n = dagen.reduce(0) { $0 + $1.afspraken.count }
        log(id, .gedaan, L("Agenda gelezen: \(n) \(n == 1 ? "afspraak" : "afspraken")", "Read calendar: \(n) \(n == 1 ? "event" : "events")", "Kalender gelesen: \(n) \(n == 1 ? "Termin" : "Termine")"))
        let (tekst, eigen) = await Taken.vat(dagen, soort: t.soort, morgen: t.soort == .overzicht && t.vanaf >= 1)
        log(id, .nagekeken, eigen
            ? L("De samenvatting van het model noemde iets wat niet in je agenda staat. Melo schreef hem zelf.", "The model’s summary mentioned something that isn’t in your calendar. Melo wrote it himself.", "Die Zusammenfassung des Modells nannte etwas, das nicht in deinem Kalender steht. Melo hat sie selbst geschrieben.")
            : L("Samenvatting nagekeken tegen je agenda", "Summary checked against your calendar", "Zusammenfassung mit deinem Kalender abgeglichen"))
        // Bij het dagoverzicht: slaap en stappen uit Gezondheid erbij, als je dat ooit gaf (Gezondheid.dagRegel).
#if MELO_GEZONDHEID
        if t.soort == .overzicht, KoppelSchakel.aan("gezondheid"), let g = await Gezondheid.dagRegel() {
          log(id, .gedaan, L("Gezondheid gelezen: slaap en stappen", "Read Health: sleep and steps", "Health gelesen: Schlaf und Schritte"))
          // Gezondheid blijft op de iPhone (App Review 5.1.3, 13 nov): naar WhatsApp alleen de agenda, zonder slaap en stappen.
          klaar(id, uitkomst: tekst + "\n\n" + g + ".", naarBuiten: tekst)
        } else {
          klaar(id, uitkomst: tekst)
        }
#else
        klaar(id, uitkomst: tekst)
#endif
      } catch {
        mislukt(id, L("Melo mag je agenda niet lezen. Zet het aan in Instellingen › Apps › Melo › Agenda.", "Melo isn’t allowed to read your calendar. Turn it on in Settings › Apps › Melo › Calendars.", "Melo darf deinen Kalender nicht lesen. Schalte es in Einstellungen › Apps › Melo › Kalender ein."))
      }
    case .inplannen:
      do {
        let dagen = try await Taken.lees(vanaf: t.vanaf, dagen: t.dagen)
        let vrij = dagen.reduce(0) { $0 + $1.vrij.count }
        log(id, .gedaan, L("Vrije tijd gezocht: \(vrij) vrije stukken in \(dagen.count) dagen", "Looked for free time: \(vrij) free slots in \(dagen.count) days", "Freie Zeit gesucht: \(vrij) freie Abschnitte in \(dagen.count) Tagen"))
        // Met een schema (Push, Pull, Legs) om de beurt die namen, anders de activiteit.
        let namen = (t.schema ?? []).filter { !$0.isEmpty }
        let momenten = Taken.kies(aantal: t.aantal, minuten: t.minuten, uit: dagen).enumerated()
          .map { i, d in Moment(titel: namen.isEmpty ? t.activiteit : namen[i % namen.count], begin: d, minuten: t.minuten) }
        guard !momenten.isEmpty else {
          mislukt(id, L("Geen vrije tijd gevonden van \(t.minuten) minuten.", "No free time of \(t.minuten) minutes found.", "Keine freie Zeit von \(t.minuten) Minuten gefunden."))
          return
        }
        if momenten.count < t.aantal {
          log(id, .gedaan, L("Maar \(momenten.count) van de \(t.aantal) gevonden", "Only found \(momenten.count) of \(t.aantal)", "Nur \(momenten.count) von \(t.aantal) gefunden"))
        }
        werk(id) { $0.voorstel = momenten; $0.stand = .wachtOpJou }
        // Buiten de app (op de achtergrond, via Siri of een melding) meteen erin, met Terugdraaien in de melding (Meteen,
        // 11 nov). In de app blijft de kaart met Zet erin.
        if bron != .app { await antwoord(id, ja: true, meteen: true); return }
        log(id, .wacht, L("Wacht op jou: \(momenten.count) \(momenten.count == 1 ? "moment" : "momenten") klaargezet", "Waiting for you: \(momenten.count) \(momenten.count == 1 ? "slot" : "slots") ready", "Wartet auf dich: \(momenten.count) \(momenten.count == 1 ? "Termin" : "Termine") vorbereitet"))
        await Meldingen.stuurVoorstel(taak(id)!)
#if DEBUG
        if Proef.args.contains("-taakAutoJa") { try? await Task.sleep(for: .seconds(2)); await antwoord(id, ja: true) }
#endif
      } catch {
        mislukt(id, L("Melo mag je agenda niet lezen. Zet het aan in Instellingen › Apps › Melo › Agenda.", "Melo isn’t allowed to read your calendar. Turn it on in Settings › Apps › Melo › Calendars.", "Melo darf deinen Kalender nicht lesen. Schalte es in Einstellungen › Apps › Melo › Kalender ein."))
      }
    case .vraag:
      // Hooguit 3 minuten: een recept of antwoord dat blijft hangen (zoeken, vertalen, het model) hield de taak voor
      // altijd op "bezig", met een grijze Nu doen-knop (18 nov, Recept voor vanavond).
      guard let a = await Self.binnen(seconden: 180, { await Taken.beantwoord(t.vraag) }) else {
        mislukt(id, L("Melo kreeg binnen 3 minuten geen antwoord. Tik op Nu doen om het in de chat te vragen.", "Melo got no answer within 3 minutes. Tap Do it now to ask in the chat.", "Melo hat in 3 Minuten keine Antwort bekommen. Tippe auf Jetzt erledigen, um im Chat zu fragen."))
        return
      }
      log(id, .gedaan, L("Vraag beantwoord", "Question answered", "Frage beantwortet"))
      klaar(id, uitkomst: a)
    }
  }

  /// Het werk, of nil als het langer duurt dan `seconden`. Wacht niet op werk dat blijft hangen (een TaskGroup doet dat wel).
  static func binnen<T>(seconden: Double, _ werk: @escaping @MainActor () async -> T) async -> T? {
    let e = EenKeer()
    return await withCheckedContinuation { (c: CheckedContinuation<T?, Never>) in
      Task { @MainActor in let r = await werk(); if !e.klaar { e.klaar = true; c.resume(returning: r) } }
      Task { @MainActor in try? await Task.sleep(for: .seconds(seconden)); if !e.klaar { e.klaar = true; c.resume(returning: nil) } }
    }
  }

  /// Nu doen bij een vraag (recept, antwoord): de chat open met een nieuw gesprek, en Melo stelt de vraag daar. Daar staat
  /// het antwoord meteen in beeld, met de receptkaart (18 nov: "hij moet dan naar de chat verwijzen").
  func vraagInChat(_ id: UUID) {
    guard let t = taak(id), t.soort == .vraag else { return }
    let vraag = t.vraag.isEmpty ? t.doel : t.vraag
    log(id, .gedaan, L("In de chat gevraagd", "Asked in the chat", "Im Chat gefragt"))
    let o = VraagOpener.gedeeld
    o.los = []; o.vervolg = vraag; o.gesprek = UUID()
  }

  /// Jouw tik op "Zet erin" of "Niet doen" (kaart of melding). Daarna kijkt Melo in Agenda na of het er echt staat.
  /// `meteen`: de taak liep buiten de app en zet het zonder vragen erin (Meteen); de melding krijgt Terugdraaien.
  func antwoord(_ id: UUID, ja: Bool, meteen: Bool = false) async {
    guard let t = taak(id), t.stand == .wachtOpJou, !t.voorstel.isEmpty else { return }
    guard ja else {
      log(id, .gedaan, L("Je zei: niet doen", "You said: don’t", "Du hast gesagt: lieber nicht"))
      werk(id) { $0.voorstel = []; $0.stand = .klaar; $0.volgende = Taken.volgende($0, na: Taken.naRun($0)) }
      plan()
      return
    }
    log(id, .gedaan, meteen ? L("Buiten de app: meteen erin gezet", "Outside the app: added right away", "Außerhalb der App: sofort eingetragen")
                            : L("Je zei: zet erin", "You said: add it", "Du hast gesagt: eintragen"))
    lopend.insert(id); defer { lopend.remove(id) }
    werk(id) { $0.stand = .bezig }
    do {
      let (gezet, opname) = try await Meteen.neemOp { try await Taken.zetErin(t.voorstel) }
      var terug = opname
      for a in gezet.compactMap(\.afspraak) where !terug.afspraken.contains(a) { terug.afspraken.append(a) }
      let terugID = meteen ? Meteen.bewaar(terug) : nil
      log(id, .gedaan, L("\(gezet.count) in Agenda gezet", "Added \(gezet.count) to Calendar", "\(gezet.count) in den Kalender eingetragen"))
      let staan = await Taken.kijkNa(gezet)
      werk(id) { $0.voorstel = gezet }
      if staan == gezet.count {
        log(id, .nagekeken, L("Nagekeken: alle \(staan) staan in Agenda", "Checked: all \(staan) are in Calendar", "Geprüft: alle \(staan) stehen im Kalender"))
        let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.dateFormat = "EEEE HH:mm"
        let wanneer = gezet.map { f.string(from: $0.begin) }.joined(separator: ", ")
        klaar(id, uitkomst: L("\(t.activiteit) staat erin: \(wanneer).", "\(t.activiteit) is in: \(wanneer).", "\(t.activiteit) ist eingetragen: \(wanneer)."), voorstelWeg: false, terug: terugID)
      } else {
        mislukt(id, L("Nagekeken: \(staan) van de \(gezet.count) staan in Agenda. Kijk even zelf.", "Checked: \(staan) of \(gezet.count) are in Calendar. Have a look yourself.", "Geprüft: \(staan) von \(gezet.count) stehen im Kalender. Schau bitte selbst nach."))
      }
    } catch {
      mislukt(id, L("Melo mag niet in je agenda. Zet het aan in Instellingen › Apps › Melo › Agenda.", "Melo isn’t allowed into your calendar. Turn it on in Settings › Apps › Melo › Calendars.", "Melo darf nicht in deinen Kalender. Schalte es in Einstellungen › Apps › Melo › Kalender ein."))
    }
  }

  /// `naarBuiten`: wat er naar WhatsApp mag als dat anders is dan de uitkomst (zonder gegevens uit Gezondheid).
  private func klaar(_ id: UUID, uitkomst: String, voorstelWeg: Bool = true, terug: String? = nil, naarBuiten: String? = nil) {
    werk(id) {
      $0.uitkomst = uitkomst; $0.stand = .klaar; $0.volgende = Taken.volgende($0, na: Taken.naRun($0))
      if voorstelWeg { $0.voorstel = [] }
    }
    if let t = taak(id) {
      // De dagstart meldt je dag al (Dagstart.taakIsDubbel): dan geen tweede melding met hetzelfde.
      if Dagstart.taakIsDubbel(overzicht: t.soort == .overzicht, vanaf: t.vanaf, uur: t.uur, minuut: t.minuut,
                               dagstartAan: ProactiefInstelling.dagstartAan, dagstartUur: DagstartMelding.uur, dagstartMinuut: DagstartMelding.minuut) {
        log(id, .nagekeken, L("Geen melding: je dagstart meldt je dag al.", "No notification: your morning summary already shows your day.", "Keine Mitteilung: dein Tagesstart zeigt deinen Tag schon."))
      } else {
        Task { await Meldingen.stuurUitkomst(t, terug: terug); await Self.naarWhatsApp(t, tekst: naarBuiten) }
      }
    }
    plan()
  }

  /// Melo Pro met WhatsApp gekoppeld: de uitkomst van een taak ook als appje (28 okt, zoals Instinct: "stuurt je een
  /// bericht met een samenvatting als een taak klaar is"). De server stuurt het alleen met Pro (402 anders).
  private static func naarWhatsApp(_ t: Taak, tekst: String? = nil) async {
#if MELO_WHATSAPP
    guard UserDefaults.standard.bool(forKey: WhatsApp.taakInstelling), let u = tekst ?? t.uitkomst, !u.isEmpty else { return }
    let kop = L("Melo deed je taak ‘\(t.titel)’:", "Melo did your task ‘\(t.titel)’:", "Melo hat deine Aufgabe ‚\(t.titel)‘ erledigt:")
    _ = await WhatsApp.gedeeld.stuurZelf(kop + "\n" + u)
#endif
  }

  private func mislukt(_ id: UUID, _ tekst: String) {
    log(id, .mislukt, tekst)
    werk(id) { $0.uitkomst = tekst; $0.stand = .mislukt; $0.volgende = Taken.volgende($0, na: Taken.naRun($0)) }
    if let t = taak(id) { Task { await Meldingen.stuurUitkomst(t); await Self.naarWhatsApp(t) } }
    plan()
  }

  private static func waar(_ b: Bron) -> String {
    switch b {
    case .app: L("Gestart in de app", "Started in the app", "In der App gestartet")
    case .achtergrond: L("Gestart op de achtergrond", "Started in the background", "Im Hintergrund gestartet")
    case .opdracht: L("Gestart via Siri of Opdrachten", "Started from Siri or Shortcuts", "Über Siri oder Kurzbefehle gestartet")
    case .melding: L("Gestart vanuit een melding", "Started from a notification", "Aus einer Mitteilung gestartet")
    }
  }

  // MARK: achtergrond

  /// Vraagt iOS de app te wekken na het eerstvolgende moment, en zet per taak een terugvalmelding 15 minuten later.
  func plan() {
    var komend = taken.compactMap(\.volgende).filter { $0 > Date() }.min()
    // Melo let voor je op (Voorstellen.swift): ook zonder taak hooguit elk uur even wakker worden.
    if Voorstellen.aan || MailVoorstellen.aan { komend = min(komend ?? .distantFuture, Date().addingTimeInterval(3600)) }
    // Je gekozen trein (TreinWacht): rond 90, 30 en 10 minuten voor vertrek kijken.
    if let t = TreinWacht.volgende() { komend = min(komend ?? .distantFuture, t) }
    // Dagstart (20 min ervoor, voor vers weer), regen (overdag elk halfuur) en gevolgde vluchten (App/Proactief.swift).
    if let p = Proactief.volgende() { komend = min(komend ?? .distantFuture, p) }
    // "Laat het me weten" op het scherm zonder chat (KleinModel.swift, ChatKanMelder): één keer per dag kijken.
    if let c = ChatKanMelder.volgende() { komend = min(komend ?? .distantFuture, c) }
    // Je nieuws (29 nov): het ophaalmoment van morgen of vandaag.
    if let n = NieuwsKijk.volgende() { komend = min(komend ?? .distantFuture, n) }
    BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.achtergrondID)
    if let komend {
      let r = BGAppRefreshTaskRequest(identifier: Self.achtergrondID)
      r.earliestBeginDate = komend
      try? BGTaskScheduler.shared.submit(r)
    }
    for t in taken { Meldingen.terugval(t) }
  }
}

/// Meldingen: de uitkomst, een voorstel met Zet erin / Niet doen, en de terugval als iOS de app niet op tijd wekte.
/// Time Sensitive (12 nov 2026, Gedeeld/Dringend.swift): alleen nu vertrekken, je trein of vlucht verandert, of een rekening
/// die binnen drie dagen betaald moet zijn, mag door een Focus heen. Al het andere blijft .active (zoals iOS standaard doet).
extension UNMutableNotificationContent {
  func zet(_ s: Dringend.Soort) {
    if Droog.aan { return }
    interruptionLevel = Dringend.doorbreekt(s) ? .timeSensitive : .active
    relevanceScore = Dringend.relevantie(s)
  }
}

enum Meldingen {
  static let voorstelSoort = "MELO_VOORSTEL"
  static let ja = "ZET_ERIN", nee = "NIET_DOEN"
  /// Wat Melo buiten de app meteen deed (Meteen, 11 nov): een melding met Terugdraaien.
  static let gedaanSoort = "MELO_GEDAAN", terugdraaien = "TERUGDRAAIEN"
  /// Melo let voor je op (Voorstellen.swift): een botsing in je agenda, met Ja en Niet doen.
  static let letOpSoort = "MELO_LETOP"
  /// Een antwoord voor Gmail of iCloud Mail (8 nov): Ja opent Melo, die het concept in Mail opent. Versturen doe jij.
  static let letOpMailSoort = "MELO_LETOP_MAIL"
  /// Netjes houden (18 nov): "Ik heb 20 mails naar Archief gezet", stil, met één knop Zet terug.
  static let opgeruimdSoort = "MELO_OPGERUIMD", mailTerug = "MAIL_ZET_TERUG"

  static func registreer() {
    let zet = UNNotificationAction(identifier: ja, title: L("Zet erin", "Add", "Eintragen"), options: [.authenticationRequired])
    let niet = UNNotificationAction(identifier: nee, title: L("Niet doen", "Don’t", "Lieber nicht"), options: [.destructive])
    let jaLetOp = UNNotificationAction(identifier: ja, title: L("Ja", "Yes", "Ja"), options: [.authenticationRequired])
    let terug = UNNotificationAction(identifier: terugdraaien, title: Meteen.terugKnop, options: [.authenticationRequired])
    UNUserNotificationCenter.current().setNotificationCategories([
      UNNotificationCategory(identifier: voorstelSoort, actions: [zet, niet], intentIdentifiers: []),
      UNNotificationCategory(identifier: gedaanSoort, actions: [terug], intentIdentifiers: []),
      UNNotificationCategory(identifier: letOpSoort, actions: [jaLetOp, niet], intentIdentifiers: []),
      UNNotificationCategory(identifier: opgeruimdSoort, actions: [
        UNNotificationAction(identifier: mailTerug, title: L("Zet terug", "Move back", "Zurücklegen"), options: [.authenticationRequired])], intentIdentifiers: []),
      UNNotificationCategory(identifier: letOpMailSoort, actions: [
        UNNotificationAction(identifier: ja, title: L("Open in Mail", "Open in Mail", "In Mail öffnen"), options: [.authenticationRequired, .foreground]), niet],
        intentIdentifiers: []),
    ])
  }

  /// Een voorstel uit Voorstellen.swift (met knoppen), of de uitkomst ervan (zonder).
  static func stuurLetOp(id: String, tekst: String, voorstel: String?, soort: String = letOpSoort) async {
    if Droog.nep { return }
    let c = UNMutableNotificationContent()
    c.title = L("Melo let voor je op", "Melo is looking out for you", "Melo passt für dich auf")
    c.body = String(tekst.prefix(240))
    c.sound = .default
    c.threadIdentifier = "melo-letop"
    // Nep-rekening (28 nov, Rekeningcheck): een rekeningnummer dat Melo niet kent van deze afzender breekt nooit door een Focus.
    let onbekend = Betalen.lees(tekst)?.rekening.map { Rekeningcheck.waarschuwt(Rekeningcheck.gedeeld.kijk(iban: $0, afzender: Rekeningcheck.afzender(in: tekst))) } ?? false
    c.zet(Dringend.soort(letOp: tekst, rekeningOnbekend: onbekend))
    if let voorstel { c.userInfo = ["voorstel": voorstel]; c.categoryIdentifier = soort }
    try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: c, trigger: nil))
  }

  /// Melo ruimde zelf op (MailVoorstellen.ruimOp), of zette terug: stil (geen geluid, geen scherm aan), niet dringend. Met
  /// `voorstel` de knop Zet terug. Elke volgende vervangt de vorige: hooguit één in je meldingen.
  static func stuurOpgeruimd(id: String, tekst: String, voorstel: String?) async {
    if Droog.nep { return }
    let c = UNMutableNotificationContent()
    c.title = L("Inbox opgeruimd", "Inbox tidied", "Posteingang aufgeräumt")
    c.body = String(tekst.prefix(240))
    c.sound = nil
    c.interruptionLevel = .passive
    c.threadIdentifier = "melo-opgeruimd"
    if let voorstel { c.userInfo = ["mailTerug": voorstel]; c.categoryIdentifier = opgeruimdSoort }
    let centrum = UNUserNotificationCenter.current()
    let oud = await centrum.deliveredNotifications().map(\.request.identifier).filter { $0.hasPrefix("mail-opgeruimd-") || $0.hasPrefix("mail-terug-") }
    centrum.removeDeliveredNotifications(withIdentifiers: oud)
    try? await centrum.add(UNNotificationRequest(identifier: id, content: c, trigger: nil))
  }

  static func vraagToestemming() async -> Bool {
    guard await Voorvraag.mag(.meldingen) else { return false }   // eerst Melo's eigen blad (9 nov)
    return (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
  }

  private static func stuur(_ id: String, titel: String, tekst: String, taak: UUID, soort: String? = nil, wanneer: UNNotificationTrigger? = nil, terug: String? = nil) async {
    if Droog.nep { return }   // proef (-droog, 14 nov): geen meldingen
    let c = UNMutableNotificationContent()
    c.title = titel
    c.body = String(tekst.prefix(240))
    c.sound = .default
    c.userInfo = ["taak": taak.uuidString]
    c.threadIdentifier = "melo-taken"
    if let soort { c.categoryIdentifier = soort }
    if let terug { c.categoryIdentifier = gedaanSoort; c.userInfo["terug"] = terug }
    try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: c, trigger: wanneer))
  }

  static func stuurUitkomst(_ t: Taak, terug: String? = nil) async {
    await stuur("uitkomst-\(t.id)", titel: t.titel, tekst: t.uitkomst ?? "", taak: t.id, terug: terug)
  }

  static func stuurVoorstel(_ t: Taak) async {
    let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.dateFormat = "EEE d MMM HH:mm"
    let regels = t.voorstel.map { "\($0.titel) · " + f.string(from: $0.begin) }.joined(separator: "\n")
    await stuur("voorstel-\(t.id)", titel: L("Melo wil dit inplannen", "Melo wants to schedule this", "Melo möchte das einplanen"),
                tekst: regels, taak: t.id, soort: voorstelSoort)
  }

  /// 15 minuten na het moment: "Tik en Melo doet het". Weg zodra de taak gedraaid heeft (haalWeg in TakenLijst.doe).
  static func terugval(_ t: Taak) {
    let c = UNUserNotificationCenter.current()
    c.removePendingNotificationRequests(withIdentifiers: ["terugval-\(t.id)"])
    guard let v = t.volgende?.addingTimeInterval(15 * 60), v > Date() else { return }
    let d = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: v)
    Task {
      await stuur("terugval-\(t.id)", titel: t.titel, tekst: L("Tik en Melo doet het nu.", "Tap and Melo does it now.", "Tippe, und Melo erledigt es jetzt."),
                  taak: t.id, wanneer: UNCalendarNotificationTrigger(dateMatching: d, repeats: false))
    }
  }

  static func haalWeg(_ id: UUID) {
    let c = UNUserNotificationCenter.current()
    c.removePendingNotificationRequests(withIdentifiers: ["terugval-\(id)"])
    c.removeDeliveredNotifications(withIdentifiers: ["terugval-\(id)", "voorstel-\(id)"])
  }
}

/// Een tik op een melding of op Zet erin / Niet doen. Staat in de AppDelegate (App.swift), zodat hij er is vóór de eerste melding.
final class MeldingLuisteraar: NSObject, UNUserNotificationCenterDelegate {
  func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions {
    [.banner, .list, .sound]
  }

  func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse) async {
    // Terugdraaien (Meteen): haal weg wat Melo meteen zette, en zeg hoe het afliep.
    if r.actionIdentifier == Meldingen.terugdraaien, let id = r.notification.request.content.userInfo["terug"] as? String {
      let zin = Meteen.teruggedraaid(await Meteen.draaiTerug(id, toestemming: Poort.naTik(Meteen.terugHandeling(id))))
      await Meteen.meld(zin)
      return
    }
    // Zet terug onder "Inbox opgeruimd" (MailVoorstellen.ruimOp, 18 nov): jouw tik, alleen die mails terug naar de inbox.
    if r.actionIdentifier == Meldingen.mailTerug, let id = r.notification.request.content.userInfo["mailTerug"] as? String {
      await MailVoorstellen.gedeeld.zetTerug(id)
      return
    }
    // Een tik op de melding zelf (23 nov): het blad met wat er opgeruimd is, met Zet terug.
    if r.actionIdentifier == UNNotificationDefaultActionIdentifier, let id = r.notification.request.content.userInfo["mailTerug"] as? String {
      await MainActor.run { OpgeruimdOpener.gedeeld.open = .init(id: id) }
      return
    }
    // Een antwoord van Vraag Melo dat langer duurde dan Siri wacht (App/MeloIngang.swift, 2 dec): een tik opent dat gesprek.
    if r.actionIdentifier == UNNotificationDefaultActionIdentifier, let s = r.notification.request.content.userInfo["gesprek"] as? String, let id = UUID(uuidString: s) {
      await MainActor.run { Bewaard.gedeeld.laad(); VraagOpener.gedeeld.gesprek = id }
      return
    }
    // Je dag (App/Proactief.swift): de chat opent met hetzelfde overzicht als kaart.
    // Je nieuws staat klaar (29 nov): de pagina open.
    if r.notification.request.content.userInfo["ochtendnieuws"] is String {
      await MainActor.run { NieuwsKijk.open() }
      return
    }
    if r.notification.request.content.userInfo["dagstart"] is String {
      await MainActor.run { DagstartOpener.gedeeld.open = true }
      return
    }
    if let v = r.notification.request.content.userInfo["voorstel"] as? String {
      if r.actionIdentifier == Meldingen.ja || r.actionIdentifier == Meldingen.nee {
        // Een botsing (Voorstellen.swift) of mail (MailVoorstellen.swift): elk kent alleen zijn eigen voorstellen.
        await Voorstellen.gedeeld.antwoord(v, ja: r.actionIdentifier == Meldingen.ja)
        await MailVoorstellen.gedeeld.antwoord(v, ja: r.actionIdentifier == Meldingen.ja)
      }
      return
    }
    guard let s = r.notification.request.content.userInfo["taak"] as? String, let id = UUID(uuidString: s) else { return }
    let actie = r.actionIdentifier, terugval = r.notification.request.identifier.hasPrefix("terugval-")
    await TakenLijst.gedeeld.reageer(id, actie: actie, terugval: terugval)
  }
}

extension TakenLijst {
  func reageer(_ id: UUID, actie: String, terugval: Bool) async {
    switch actie {
    case Meldingen.ja: await antwoord(id, ja: true)
    case Meldingen.nee: await antwoord(id, ja: false)
    default:
      toon = id
      if terugval { await doe(id, bron: .melding) }
    }
  }
}

#if DEBUG
/// Alleen in de simulator en vanuit Xcode (startargumenten in Chat.swift); niet in een release-build (App Store 2.5.19).
@MainActor enum TakenProef {
  static func vulAgenda() async {
    if Droog.aan { return }
    let w = EKEventStore()
    guard await Voorvraag.mag(.agenda), (try? await w.requestFullAccessToEvents()) == true else { print("[Proef] geen agendatoegang"); return }
    let k = Calendar.current, vandaag = k.startOfDay(for: Date())
    let oud = w.events(matching: w.predicateForEvents(withStart: vandaag, end: k.date(byAdding: .day, value: 14, to: vandaag)!, calendars: nil))
    for e in oud where e.notes == "melo-proef" { try? w.remove(e, span: .thisEvent, commit: false) }
    func zet(_ dag: Int, _ van: Int, _ tot: Int, _ titel: String) {
      if Droog.aan { return }
      let d = k.date(byAdding: .day, value: dag, to: vandaag)!
      let e = EKEvent(eventStore: w)
      e.title = titel; e.notes = "melo-proef"
      e.startDate = k.date(bySettingHour: van / 100, minute: van % 100, second: 0, of: d)!
      e.endDate = k.date(bySettingHour: tot / 100, minute: tot % 100, second: 0, of: d)!
      e.calendar = w.defaultCalendarForNewEvents
      try? w.save(e, span: .thisEvent, commit: false)
    }
    for d in 0..<7 where ![0, 6].contains((k.component(.weekday, from: k.date(byAdding: .day, value: d, to: vandaag)!) - 1)) { zet(d, 900, 1700, L("Werk", "Work", "Arbeit")) }
    zet(0, 1830, 1930, L("Etentje met Sam", "Dinner with Sam", "Essen mit Sam"))
    zet(1, 1730, 2200, L("Verjaardag Noor", "Noor’s birthday", "Geburtstag Noor"))
    zet(2, 1300, 1400, L("Tandarts", "Dentist", "Zahnarzt"))
    try? w.commit()
    print("[Proef] agenda gevuld")
  }

  static func intents() async {
    try? await Task.sleep(for: .seconds(4))
    let a = try? await WatStaatErVandaagIntent().perform()
    print("[Proef] intent Wat staat er vandaag: \(String(describing: a?.value ?? nil))")
    _ = try? await DoeTakenIntent().perform()
    print("[Proef] intent Doe mijn taken: klaar")
  }
}
#endif

/// Voor TakenLijst.binnen: wie het eerst klaar is (het werk of de klok), geeft de uitkomst. Beide op de main actor.
@MainActor private final class EenKeer { var klaar = false }
