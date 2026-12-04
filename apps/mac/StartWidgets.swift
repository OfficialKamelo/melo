// Het nieuwe startscherm op de Mac (14 nov 2026: "hz staat het nieuwe design niet op macbook? zoals op de telefoon").
// Overgezet van melo-ios App/StartWidgets.swift (12 nov, "dit design is top.. pas het toe op de melo app"): een groet naar de
// tijd van de dag met een tweede regel over je dag, daaronder widgets zoals op het beginscherm van iOS, uit je eigen apps:
// Agenda en Weer, en vanaf 18:00 Agenda van morgen, Herinneringen en het weer van morgen.
// Anders dan op de iPhone: geen Gezondheid (HealthKit bestaat niet op de Mac) en geen brief uit Mijn papieren (die staan alleen
// op de iPhone). De widgets staan naast elkaar (tot drie op een rij), met een zachte rand bij de muis.
// Regels (gelijk aan de iPhone):
// - Alleen lezen. Een widget met gegevens staat er alleen als je die toestemming al gaf, de koppeling aan staat
//   (Instellingen › Koppelingen) en er iets te tonen is. Het startscherm vraagt nooit zelf om toegang; alleen een klik op de
//   lege weerkaart vraagt macOS om Locatie.
// - Bij het weer de bron: het merk van Apple Weer met een link naar de voorwaarden van WeatherKit.
// - Alles laadt na het eerste beeld, EventKit buiten de main thread; het laatste resultaat blijft bewaard zolang de app draait.
// - Opnieuw bij een wijziging in Agenda of Herinneringen, als de app weer vooraan komt, en om 05:00, 12:00, 18:00 en middernacht.
// - Een klik stuurt Melo een vraag erover.
import SwiftUI
import AppKit
import EventKit
import WeatherKit
import CoreLocation
import MapKit
import CoreServices

// MARK: kleuren

enum StartKleur {
  static func dyn(_ licht: UInt32, _ donker: UInt32) -> Color {
    Color(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(Color(hex: donker)) : NSColor(Color(hex: licht)) })
  }
  /// Licht grijs met een haarlijn en een zachte schaduw, zodat de kaarten op wit te zien zijn (zoals de iPhone).
  static let kaart = dyn(0xF2F2F7, 0x1C1C1E)
  static let kaartBoven = dyn(0xEBEBF0, 0x252527)
  static let blauw = dyn(0x1A8CFF, 0x3D9BFF)
  static let rood = Color(hex: 0xFF3B30)
  static let lijn = Color.primary.opacity(0.08)
}

// MARK: gegevens

struct StartAfspraak: Sendable, Equatable {
  var titel: String
  var begin: Date
  var eind: Date
  var heleDag: Bool
  var kleur: UInt32
}

struct StartWeer: Sendable, Equatable {
  var plaats: String?
  var temp: Int
  var hoog: Int
  var laag: Int
  var symbool: String
  /// "Regen tot 15:00 · nog 5 uur", "Regen 14:00–17:00 · 3 uur", of de soort weer ("Bewolkt"). RegenTijd.kaartRegel.
  var regel: String
  var advies: String?
  var soort: String
  var nacht: Bool
  /// De regel zonder hoe lang ("Regen tot 15:00"), als de kaart smal is. Nil: dezelfde als `regel`.
  var regelKort: String? = nil
}

struct StartWeerBron: Sendable, Equatable {
  var merkLicht: URL
  var merkDonker: URL
  var voorwaarden: URL
}

struct StartGegevens: Sendable, Equatable {
  var nu = Date()
  var avond = false
  var agendaMag = false
  var afspraken: [StartAfspraak] = []
  var herinneringen: [String]? = nil
  var weer: StartWeer? = nil
  /// macOS vroeg nog nooit om Locatie en de koppeling Weer staat aan: een korte rij "Klik voor het weer waar je bent".
  var weerVraag = false
  /// Locatie staat uit (voor de hele Mac, of Melo kreeg nee) en de koppeling Weer staat aan: een korte rij naar
  /// Systeeminstellingen (17 nov: "can op mac niet eens zien": Locatievoorzieningen stond uit, macOS weigert dan stil).
  var weerUit = false
}

// MARK: regels zonder scherm (gelijk aan de iPhone)

enum StartRegels {
  static func avond(_ nu: Date) -> Bool { Calendar.current.component(.hour, from: nu) >= 18 }

  static func vak(_ nu: Date) -> String {
    let k = Calendar.current, u = k.component(.hour, from: nu)
    let deel = u < 5 ? 0 : u < 12 ? 1 : u < 18 ? 2 : 3
    return "\(k.component(.year, from: nu))-\(k.ordinality(of: .day, in: .year, for: nu) ?? 0)-\(deel)"
  }

  static func groet(_ naam: String, nu: Date) -> String {
    let voornaam = naam.split(separator: " ").first.map(String.init) ?? ""
    let u = Calendar.current.component(.hour, from: nu)
    let met = !voornaam.isEmpty
    switch u {
    case 5..<12: return met ? L("Goedemorgen, \(voornaam).", "Good morning, \(voornaam).", "Guten Morgen, \(voornaam).") : L("Goedemorgen.", "Good morning.", "Guten Morgen.")
    case 12..<18: return met ? L("Goedemiddag, \(voornaam).", "Good afternoon, \(voornaam).", "Guten Tag, \(voornaam).") : L("Goedemiddag.", "Good afternoon.", "Guten Tag.")
    default: return met ? L("Goedenavond, \(voornaam).", "Good evening, \(voornaam).", "Guten Abend, \(voornaam).") : L("Goedenavond.", "Good evening.", "Guten Abend.")
    }
  }

  static func hhmm(_ d: Date) -> String {
    let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.dateFormat = "HH:mm"; return f.string(from: d)
  }

  static func onderGroet(_ g: StartGegevens) -> String? {
    guard g.agendaMag else { return nil }
    let echte = g.afspraken.filter { !$0.heleDag }
    if g.avond {
      guard let eerste = echte.first else { return L("Morgen staat er niets in je agenda.", "Nothing in your calendar tomorrow.", "Morgen steht nichts in deinem Kalender.") }
      return L("Morgen begint om \(hhmm(eerste.begin)).", "Tomorrow starts at \(hhmm(eerste.begin)).", "Morgen geht es um \(hhmm(eerste.begin)) los.")
    }
    if echte.count <= 1 { return L("Rustige dag vandaag.", "A quiet day today.", "Ein ruhiger Tag heute.") }
    return L("Nog \(echte.count) afspraken vandaag.", "\(echte.count) more appointments today.", "Heute noch \(echte.count) Termine.")
  }

  static func wanneer(_ a: StartAfspraak, nu: Date, morgen: Bool) -> String {
    if a.heleDag { return L("Hele dag", "All day", "Ganztägig") }
    if morgen { return hhmm(a.begin) + " – " + hhmm(a.eind) }
    if a.begin <= nu { return L("Nu bezig", "Now", "Läuft gerade") + " · " + L("tot \(hhmm(a.eind))", "until \(hhmm(a.eind))", "bis \(hhmm(a.eind))") }
    let min = Int((a.begin.timeIntervalSince(nu) / 60).rounded(.up))
    if min < 60 { return hhmm(a.begin) + " · " + L("over \(min) min", "in \(min) min", "in \(min) Min.") }
    return hhmm(a.begin)
  }

  /// Locatie gegeven. macOS kent alleen "altijd" (authorizedWhenInUse bestaat er niet).
  static func locatieMag(_ s: CLAuthorizationStatus) -> Bool { s == .authorizedAlways }
}

// MARK: laden

@MainActor final class StartLader: ObservableObject {
  static let gedeeld = StartLader()
  @Published private(set) var g = StartGegevens()
  @Published private(set) var geladen = false
  @Published private(set) var weerBron: StartWeerBron?
  private var weerVan: (vak: String, tijd: Date, weer: StartWeer?)?
  private var plaatsen: [String: String] = [:]
  private var bezig = false

  func laad(nu: Date = Date()) async {
    guard !bezig else { return }
    bezig = true; defer { bezig = false }
    var n = StartGegevens(nu: nu, avond: StartRegels.avond(nu))
    let k = Calendar.current
    let vandaag = k.startOfDay(for: nu)
    let dag = n.avond ? k.date(byAdding: .day, value: 1, to: vandaag)! : vandaag
    let eindDag = k.date(byAdding: .day, value: 1, to: dag)!

    let agendaMag = KoppelSchakel.aan("agenda") && EKEventStore.authorizationStatus(for: .event) == .fullAccess
    let herinnerMag = KoppelSchakel.aan("herinneringen") && EKEventStore.authorizationStatus(for: .reminder) == .fullAccess
    n.agendaMag = agendaMag
    if agendaMag {
      let van = n.avond ? dag : nu
      n.afspraken = await Task.detached(priority: .userInitiated) {
        let winkel = EKEventStore()
        return winkel.events(matching: winkel.predicateForEvents(withStart: van, end: eindDag, calendars: nil))
          .filter { $0.endDate > van }
          .sorted { ($0.isAllDay ? 0 : 1, $0.startDate) < ($1.isAllDay ? 0 : 1, $1.startDate) }
          .map { e in
            let c = e.calendar?.color?.usingColorSpace(.sRGB)
            let hex = c.map { UInt32($0.redComponent * 255) << 16 | UInt32($0.greenComponent * 255) << 8 | UInt32($0.blueComponent * 255) } ?? 0x1A8CFF
            return StartAfspraak(titel: e.title ?? "", begin: e.startDate, eind: e.endDate, heleDag: e.isAllDay, kleur: hex)
          }
      }.value
      if !n.avond { let echte = n.afspraken.filter { !$0.heleDag }; if !echte.isEmpty { n.afspraken = echte } }
    }
    if n.avond, herinnerMag {
      let winkel = EKEventStore()
      let p = winkel.predicateForIncompleteReminders(withDueDateStarting: nil, ending: eindDag, calendars: nil)
      n.herinneringen = await withCheckedContinuation { c in winkel.fetchReminders(matching: p) { c.resume(returning: ($0 ?? []).compactMap(\.title)) } }
    }
    if let w = weerVan, w.vak == StartRegels.vak(nu) { n.weer = w.weer } else { n.weer = g.weer }
    let locatie = CLLocationManager().authorizationStatus
    // Staat Locatievoorzieningen voor de hele Mac uit, dan zegt macOS vaak nog "niet gevraagd", maar weigert het zonder
    // vraag. Niet op de hoofdthread (Apple waarschuwt dat deze vraag kan blokkeren).
    let diensten = await Task.detached(priority: .utility) { CLLocationManager.locationServicesEnabled() }.value
    n.weerVraag = KoppelSchakel.aan("weer") && diensten && locatie == .notDetermined
    n.weerUit = KoppelSchakel.aan("weer") && (!diensten || locatie == .denied)
    let weerMag = KoppelSchakel.aan("weer") && StartRegels.locatieMag(locatie)
    if !weerMag { n.weer = nil }
    g = n; geladen = true

    if weerMag {
      if let w = weerVan, w.vak == StartRegels.vak(nu), nu.timeIntervalSince(w.tijd) < 15 * 60, w.weer != nil { g.weer = w.weer }
      else {
        let w = await weer(nu: nu, morgen: n.avond)
        if w != nil { weerVan = (StartRegels.vak(nu), nu, w) }
        g.weer = w ?? g.weer
      }
    } else { g.weer = nil }
    if g.weer != nil, weerBron == nil, let a = try? await WeatherService.shared.attribution {
      weerBron = StartWeerBron(merkLicht: a.combinedMarkLightURL, merkDonker: a.combinedMarkDarkURL, voorwaarden: a.legalPageURL)
    }
  }

  /// Klik op de lege weerkaart: de vraag van macOS om Locatie (Koppelingen.hier), dan het weer.
  func vraagWeer() async {
    _ = await Koppelingen.hier()
    weerVan = nil
    while bezig { try? await Task.sleep(for: .milliseconds(100)) }
    await laad()
  }

  private func weer(nu: Date, morgen: Bool) async -> StartWeer? {
    guard let plek = await Koppelingen.hier() else { return nil }
    // Ook per minuut (Nederland wel): dan klopt "Regen tot" op de minuut in plaats van op het hele uur (17 nov).
    let w: (CurrentWeather, Forecast<MinuteWeather>?, Forecast<HourWeather>, Forecast<DayWeather>)
    do { w = try await WeatherService.shared.weather(for: plek, including: .current, .minute, .hourly, .daily) }
    catch {
      try? await Task.sleep(for: .seconds(2))
      guard let w2 = try? await WeatherService.shared.weather(for: plek, including: .current, .minute, .hourly, .daily) else { return nil }
      w = w2
    }
    let (huidig, minuten, uren, dagen) = w
    let plaats = await plaatsNaam(plek)
    func c(_ m: Measurement<UnitTemperature>) -> Int { Int(m.converted(to: .celsius).value.rounded()) }
    let k = Calendar.current
    if morgen {
      let doel = k.date(byAdding: .day, value: 1, to: k.startOfDay(for: nu))!
      guard let d = dagen.forecast.first(where: { k.isDate($0.date, inSameDayAs: doel) }) else { return nil }
      let soort = Weer.soort(d.condition)
      let ochtend = uren.forecast.first { k.isDate($0.date, inSameDayAs: doel) && k.component(.hour, from: $0.date) == 8 }
      let gevoel = ochtend.map { $0.apparentTemperature.converted(to: .celsius).value } ?? d.lowTemperature.converted(to: .celsius).value
      let advies = d.precipitationChance >= 0.4 ? L("Neem een paraplu mee", "Take an umbrella", "Nimm einen Schirm mit")
        : gevoel < 12 ? L("Neem een jas mee", "Take a coat", "Nimm eine Jacke mit") : nil
      return StartWeer(plaats: plaats, temp: c(d.highTemperature), hoog: c(d.highTemperature), laag: c(d.lowTemperature),
                       symbool: d.symbolName, regel: soort, advies: advies, soort: soort, nacht: true)
    }
    let vandaag = dagen.forecast.first { k.isDate($0.date, inSameDayAs: nu) }
    // Het uur waarin je nu zit telt mee (eerder alleen de uren erna: "Regen tot" sloeg het lopende uur over).
    let m = minuten?.forecast.map { RegenTijd.Minuut(tijd: $0.date, mmPerUur: $0.precipitationIntensity.converted(to: .metersPerSecond).value * 3_600_000, kans: $0.precipitationChance) }
    var u = uren.forecast.map { RegenTijd.Uur(tijd: $0.date, regen: $0.precipitationChance) }
    let nuNat = huidig.precipitationIntensity.value > 0 || [.rain, .heavyRain, .drizzle, .sunShowers].contains(huidig.condition)
    if m == nil, nuNat, let i = u.firstIndex(where: { $0.tijd <= nu && $0.tijd.addingTimeInterval(3600) > nu }) { u[i].regen = max(u[i].regen, 0.5) }
    let soort = Weer.soort(huidig.condition)
    let regel = RegenTijd.kaartRegel(RegenTijd.bui(nu: nu, minuten: m, uren: u), nu: nu, soort: soort)
    return StartWeer(plaats: plaats, temp: c(huidig.temperature), hoog: vandaag.map { c($0.highTemperature) } ?? c(huidig.temperature),
                     laag: vandaag.map { c($0.lowTemperature) } ?? c(huidig.temperature), symbool: huidig.symbolName,
                     regel: regel.lang, advies: nil, soort: soort, nacht: !huidig.isDaylight, regelKort: regel.kort)
  }

  private func plaatsNaam(_ l: CLLocation) async -> String? {
    let sleutel = String(format: "%.2f,%.2f", l.coordinate.latitude, l.coordinate.longitude)
    if let p = plaatsen[sleutel] { return p }
    guard let r = MKReverseGeocodingRequest(location: l), let item = try? await r.mapItems.first else { return nil }
    let naam = item.addressRepresentations?.cityName ?? item.name
    if let naam { plaatsen[sleutel] = naam }
    return naam
  }
}

// MARK: scherm

/// Bovenin een leeg gesprek op de Mac (23 nov, bord "Startscherm"): datum, groet en één kaart over je dag. Een klik opent Je
/// ochtend (of Connectors, als Melo nog niets mag zien). De knoppen staan onder het invoerveld (StartKnoppen).
struct StartScherm: View {
  let naam: String
  @EnvironmentObject private var melo: Melo
  @ObservedObject private var lader = StartLader.gedeeld
  @ObservedObject private var reizen = StartReizen.gedeeld
  @State private var vak = StartRegels.vak(Date())
  @AppStorage(StartKaart.sleutel) private var verborgenTekst = ""

  var body: some View {
    let g = lader.g
    let dag = StartRegels.dag(g, reizen: (reizen.vlucht, reizen.trein, reizen.mail), verborgen: StartKaart.verborgen(verborgenTekst))
    VStack(alignment: .leading, spacing: Ruimte.sectie) {
      StartGroet(datum: StartRegels.datum(g.nu), groet: StartRegels.groet(naam, nu: g.nu))
      VStack(alignment: .leading, spacing: Ruimte.bij) {
        Button {
          if dag.leeg { melo.keuze = .connectors } else { OchtendDag.gedeeld.morgen = g.avond; melo.keuze = .ochtend }
        } label: { StartDagKaart(dag: dag) }
          .buttonStyle(KaalKnop())
          .accessibilityHint(L("Opent je dag", "Opens your day", "Öffnet deinen Tag"))
        // Apple Weer moet erbij staan zodra er weer op de kaart staat.
        if dag.regels.contains(where: \.isWeer) { WeerMerk(bron: lader.weerBron) }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .animation(Beweging.groei, value: dag)
    .task(id: vak) { await lader.laad(); await reizen.laad() }
    .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { nu in
      let v = StartRegels.vak(nu); if v != vak { vak = v }
    }
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in Task { await lader.laad(); await reizen.laad() } }
    .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged).debounce(for: .seconds(1), scheduler: RunLoop.main)) { _ in
      Task { await lader.laad() }
    }
  }
}

/// De drie knoppen onder het invoerveld (bord "Startscherm"): mail, week en brief.
struct StartKnoppen: View {
  let vraag: (String) -> Void
  let brief: (String) -> Void
  var body: some View {
    HStack(spacing: Ruimte.bij) {
      StartKnop(icoon: "envelope", titel: MailActies.ruimOpTitel) { vraag(MailActies.ruimOpTitel) }
      StartKnop(icoon: "calendar", titel: L("Plan mijn week", "Plan my week", "Plane meine Woche")) {
        vraag(L("Wat staat er deze week in mijn agenda, en wanneer heb ik tijd?", "What’s in my calendar this week, and when do I have time?"))
      }
      StartKnop(icoon: "doc.text", titel: L("Lees een brief", "Read a letter", "Lies einen Brief")) {
        brief(L("Wat moet ik met deze brief, en vóór wanneer?", "What do I need to do with this letter, and by when?", "Was muss ich mit diesem Brief tun, und bis wann?"))
      }
    }
  }
}

extension StartRegels {
  static func datum(_ nu: Date) -> String {
    let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.setLocalizedDateFormatFromTemplate("EEEEdMMMM")
    let t = f.string(from: nu)
    return t.prefix(1).uppercased() + t.dropFirst()
  }
  /// De ene kaart (StartDag.swift) uit alles wat het startscherm weet.
  static func dag(_ g: StartGegevens, reizen: (vlucht: StartVlucht?, trein: StartTrein?, mail: StartMail?), verborgen: Set<String>) -> StartDag {
    func toon(_ k: StartKaart) -> Bool { !verborgen.contains(k.rawValue) }
    var d = StartDag(nu: g.nu, avond: g.avond)
    if toon(.agenda) { d.agendaMag = g.agendaMag; d.afspraken = g.afspraken.map { .init(titel: $0.titel, begin: $0.begin, heleDag: $0.heleDag) } }
    if toon(.vlucht), let v = reizen.vlucht, let t = v.stand.vertrekGepland ?? v.vertrek, v.stand.fase != .geannuleerd { d.reis = .init(tekst: "\(v.stand.nummer.naam) · \(vluchtStatus(v.stand))", tijd: t) }
    else if toon(.trein), let t = reizen.trein { d.reis = .init(tekst: L("Trein naar \(t.naar)", "Train to \(t.naar)", "Zug nach \(t.naar)"), tijd: t.vertrek, vlucht: false) }
    if toon(.mail), let m = reizen.mail { d.mails = m.aantal }
    if toon(.weer), let w = g.weer { d.weer = (w.symbool, "\(w.temp)° · \(w.regelKort ?? w.regel)") }
    return d
  }
}

/// Wat niet op de ene kaart past en niet al in Je ochtend staat (23 nov): reizen, herinneringen van morgen en het weer aanzetten.
/// Dezelfde kaartjes als eerst op het startscherm, onderaan Je ochtend. Een klik stelt de vraag in een nieuw gesprek.
struct StartMeer: View {
  let vraag: (String) -> Void
  @ObservedObject private var lader = StartLader.gedeeld
  @ObservedObject private var reizen = StartReizen.gedeeld
  @AppStorage(StartKaart.sleutel) private var verborgenTekst = ""
  private func toon(_ k: StartKaart) -> Bool { !StartKaart.verborgen(verborgenTekst).contains(k.rawValue) }

  var body: some View {
    let g = lader.g
    if heeftWidgets(g) { widgets(g) }
  }

  private func heeftWidgets(_ g: StartGegevens) -> Bool {
    !kleine(g).isEmpty || (toon(.weer) && ((g.avond && g.weer != nil) || g.weerVraag || g.weerUit)) || (toon(.vlucht) && reizen.vlucht != nil) || (toon(.trein) && reizen.trein != nil)
  }

  private enum Klein: Hashable { case agenda, herinneringen, weer, mail }
  private func kleine(_ g: StartGegevens) -> [Klein] {
    var r: [Klein] = []
    if toon(.herinneringen), g.avond && !(g.herinneringen ?? []).isEmpty { r.append(.herinneringen) }
    return r
  }
  private func kaart(_ k: Klein) -> StartKaart {
    switch k {
    case .agenda: .agenda
    case .herinneringen: .herinneringen
    case .weer: .weer
    case .mail: .mail
    }
  }

  @ViewBuilder private func klein(_ k: Klein, _ g: StartGegevens) -> some View {
    switch k {
    case .agenda:
      WidgetKnop { vraag(g.avond ? L("Wat staat er morgen in mijn agenda?", "What’s in my calendar tomorrow?", "Was steht morgen in meinem Kalender?") : L("Wat staat er vandaag nog in mijn agenda?", "What’s left in my calendar today?", "Was steht heute noch in meinem Kalender?")) } label: { AgendaWidget(g: g) }
    case .herinneringen:
      WidgetKnop { vraag(L("Welke herinneringen heb ik voor morgen?", "Which reminders do I have for tomorrow?", "Welche Erinnerungen habe ich für morgen?")) } label: { HerinneringenWidget(titels: g.herinneringen ?? []) }
    case .weer:
      if let w = g.weer {
        WidgetKnop { vraag(L("Wat voor weer wordt het vandaag?", "What’s the weather like today?", "Wie wird das Wetter heute?")) } label: { WeerWidget(w: w) }
          .nieuwTip(.regen)   // Nieuw in Melo 1.2 (MELO_REGEN)
          .overlay(alignment: .topTrailing) { WeerMerk(bron: lader.weerBron, opDonker: true).padding(.top, Ruimte.groep).padding(.trailing, Ruimte.groep) }
      }
    case .mail:
      if let m = reizen.mail {
        WidgetKnop { vraag(L("Welke mails wachten nog op mijn antwoord?", "Which emails are still waiting for my reply?", "Welche E-Mails warten noch auf meine Antwort?")) } label: { MailWidget(m: m) }
      }
    }
  }

  @ViewBuilder private func widgets(_ g: StartGegevens) -> some View {
    let lijst = kleine(g)
    let rijen = stride(from: 0, to: lijst.count, by: 3).map { Array(lijst[$0..<min($0 + 3, lijst.count)]) }
    VStack(spacing: Ruimte.groep) {
      // Reizen eerst: die hebben haast (14 nov).
      if toon(.vlucht), let v = reizen.vlucht {
        WidgetKnop { vraag(L("Is mijn vlucht \(v.stand.nummer.naam) op tijd?", "Is my flight \(v.stand.nummer.naam) on time?", "Ist mein Flug \(v.stand.nummer.naam) pünktlich?")) } label: { VluchtRij(v: v, nu: g.nu) }
          .startWeghalen(.vlucht)
      }
      if toon(.trein), let t = reizen.trein {
        WidgetKnop { vraag(L("Rijdt mijn trein naar \(t.naar) op tijd?", "Is my train to \(t.naar) on time?", "Fährt mein Zug nach \(t.naar) pünktlich?")) } label: { TreinRij(t: t) }
          .startWeghalen(.trein)
      }
      // Tot drie naast elkaar: de Mac heeft de breedte. Minder dan drie rekken mee over de hele breedte.
      ForEach(rijen, id: \.self) { rij in
        HStack(spacing: Ruimte.groep) {
          ForEach(rij, id: \.self) { k in klein(k, g).frame(maxWidth: .infinity).startWeghalen(kaart(k)) }
        }
      }
      // Geen plek: geen lege blauwe kaart, maar één korte rij die zegt wat er moet gebeuren (17 nov).
      if toon(.weer), g.weerVraag || g.weerUit {
        WidgetKnop {
          if g.weerUit {
            if let u = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices") { NSWorkspace.shared.open(u) }
          } else { Task { await lader.vraagWeer() } }
        } label: { WeerLocatieRij(uit: g.weerUit) }
          .startWeghalen(.weer)
      }
      if toon(.weer), g.avond, let w = g.weer {
        WidgetKnop { vraag(L("Wat voor weer wordt het morgen?", "What’s the weather like tomorrow?", "Wie wird das Wetter morgen?")) } label: { WeerMorgenRij(w: w) }
          .overlay(alignment: .topTrailing) { WeerMerk(bron: lader.weerBron).padding(.top, Ruimte.groep).padding(.trailing, Ruimte.groep) }
          .startWeghalen(.weer)
      }
    }
  }
}

// MARK: widgets

/// Een widget als knop: met de muis erboven iets donkerder en een handje (de Mac heeft geen tik).
private struct WidgetKnop<Label: View>: View {
  let doe: () -> Void
  @ViewBuilder let label: Label
  @State private var boven = false
  var body: some View {
    Button(action: doe) { label }
      .buttonStyle(.plain)
      .environment(\.widgetBoven, boven)
      .scaleEffect(boven ? 1.01 : 1)
      .animation(Beweging.snel, value: boven)
      .onHover { boven = $0; if $0 { NSCursor.pointingHand.push() } else { NSCursor.pop() } }
  }
}

private struct WidgetBovenSleutel: EnvironmentKey { static let defaultValue = false }
private extension EnvironmentValues {
  var widgetBoven: Bool { get { self[WidgetBovenSleutel.self] } set { self[WidgetBovenSleutel.self] = newValue } }
}

private struct AppLabel<Icoon: View>: View {
  let naam: String
  var licht = false
  @ViewBuilder let icoon: Icoon
  var body: some View {
    HStack(spacing: Ruimte.tegen) {
      icoon.frame(width: 18, height: 18)
        .clipShape(RoundedRectangle(cornerRadius: 4.5, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 4.5, style: .continuous).strokeBorder(Color.black.opacity(0.12), lineWidth: 0.5))
      Text(naam).font(.system(size: 11, weight: .semibold)).foregroundStyle(licht ? AnyShapeStyle(.white.opacity(0.85)) : AnyShapeStyle(.secondary))
    }
    .accessibilityHidden(true)
  }
}

struct KalenderIcoon: View {
  let datum: Date
  var grootte: CGFloat = 18
  var body: some View {
    let f = DateFormatter()
    let _ = { f.locale = MeloTaal.nu.locale; f.setLocalizedDateFormatFromTemplate("EEE") }()
    VStack(spacing: -1) {
      Text(f.string(from: datum).uppercased().replacingOccurrences(of: ".", with: "").prefix(2))
        .font(.system(size: grootte * 0.24, weight: .bold)).foregroundStyle(StartKleur.rood)
      Text("\(Calendar.current.component(.day, from: datum))").font(.system(size: grootte * 0.52)).foregroundStyle(Color(hex: 0x111111))
    }
    .frame(width: grootte, height: grootte)
    .background(Color.white)
  }
}

private struct WidgetKaart<Inhoud: View>: View {
  var achtergrond: AnyShapeStyle? = nil
  @ViewBuilder let inhoud: Inhoud
  @Environment(\.widgetBoven) private var boven
  var body: some View {
    VStack(alignment: .leading, spacing: Ruimte.bij) { inhoud }
      .padding(.horizontal, Ruimte.groep).padding(.vertical, Ruimte.groep)
      .frame(maxWidth: .infinity, minHeight: 150, maxHeight: 150, alignment: .topLeading)
      .background(achtergrond ?? AnyShapeStyle(boven ? StartKleur.kaartBoven : StartKleur.kaart), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
      .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(StartKleur.lijn, lineWidth: 0.5))
      .shadow(color: .black.opacity(boven ? 0.08 : 0.05), radius: 12, y: 8)
      .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
  }
}

private struct AgendaWidget: View {
  let g: StartGegevens
  var body: some View {
    let toon = g.avond ? Calendar.current.date(byAdding: .day, value: 1, to: g.nu)! : g.nu
    let f = DateFormatter()
    let _ = { f.locale = MeloTaal.nu.locale; f.setLocalizedDateFormatFromTemplate("EEEE") }()
    WidgetKaart {
      AppLabel(naam: L("Agenda", "Calendar", "Kalender")) { KalenderIcoon(datum: toon) }
      HStack(alignment: .firstTextBaseline, spacing: Ruimte.bij) {
        Text("\(Calendar.current.component(.day, from: toon))").font(.system(size: 30, weight: .light)).tracking(-1)
        Text(g.avond ? L("Morgen", "Tomorrow", "Morgen") : f.string(from: toon))
          .font(.system(size: 11, weight: .bold)).tracking(0.4).textCase(.uppercase).foregroundStyle(StartKleur.rood)
      }
      .padding(.top, Ruimte.tegen)
      Spacer(minLength: 0)
      if let a = g.afspraken.first {
        HStack(spacing: Ruimte.bij) {
          RoundedRectangle(cornerRadius: 2).fill(Color(hex: a.kleur)).frame(width: 3.5)
          VStack(alignment: .leading, spacing: Ruimte.tegen) {
            Text(a.titel).font(.system(size: 13, weight: .semibold)).lineLimit(1)
            Text(StartRegels.wanneer(a, nu: g.nu, morgen: g.avond)).font(.system(size: 11.5)).foregroundStyle(.secondary).lineLimit(1)
          }
        }
        .fixedSize(horizontal: false, vertical: true)
      }
    }
    .accessibilityElement(children: .combine)
    .accessibilityHint(L("Vraagt Melo naar je agenda", "Asks Melo about your calendar", "Fragt Melo nach deinem Kalender"))
    .accessibilityIdentifier("widgetAgenda")
  }
}

private struct WeerIcoon: View {
  var body: some View {
    LinearGradient(colors: [Color(hex: 0x3D8FF0), Color(hex: 0x6FB6FF)], startPoint: .top, endPoint: .bottom)
      .overlay(Image(systemName: "cloud.sun.fill").symbolRenderingMode(.multicolor).font(.system(size: 10)))
  }
}

private struct WeerWidget: View {
  let w: StartWeer
  @Environment(\.widgetBoven) private var boven
  var body: some View {
    let lucht = w.nacht ? [Color(hex: 0x0F1C3D), Color(hex: 0x2A3B6B)] : [Color(hex: 0x2F7FE0), Color(hex: 0x5AA6F2)]
    WidgetKaart(achtergrond: AnyShapeStyle(LinearGradient(colors: lucht, startPoint: .top, endPoint: .bottom).opacity(boven ? 0.92 : 1))) {
      AppLabel(naam: L("Weer", "Weather", "Wetter"), licht: true) { WeerIcoon() }
      // 17 nov ("dit is niet goed"): vijf rijen pasten niet in 150 punten en liepen over de rand. Nu vier: de plaats
      // staat onderaan bij H en L.
      HStack(alignment: .center) {
        Text("\(w.temp)°").font(.system(size: 38, weight: .light)).tracking(-1.5)
        Spacer(minLength: 0)
        Image(systemName: w.symbool).symbolRenderingMode(.multicolor).font(.system(size: 26))
      }
      Spacer(minLength: 0)
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        // Smalle kaart (drie naast elkaar): zonder "nog 5 uur", nooit afgekapt.
        ViewThatFits(in: .horizontal) {
          Text(w.regel).lineLimit(1)
          Text(w.regelKort ?? w.regel).lineLimit(1)
        }
        .font(.system(size: 12, weight: .semibold))
        HStack(spacing: Ruimte.tegen) {
          if let p = w.plaats {
            Text(p).lineLimit(1)
            Image(systemName: "location.fill").font(.system(size: 7)).padding(.trailing, Ruimte.tegen)
          }
          Text(verbatim: L("H:\(w.hoog)° L:\(w.laag)°", "H:\(w.hoog)° L:\(w.laag)°", "H:\(w.hoog)° T:\(w.laag)°"))
            .lineLimit(1).fixedSize().layoutPriority(1)
        }
        .font(.system(size: 12, weight: .medium)).opacity(0.85)
      }
    }
    .foregroundStyle(.white)
    .accessibilityElement(children: .combine)
    .accessibilityHint(L("Vraagt Melo naar het weer", "Asks Melo about the weather", "Fragt Melo nach dem Wetter"))
    .accessibilityIdentifier("widgetWeer")
  }
}

/// " Weather" van Apple met een link naar de voorwaarden van WeatherKit (verplicht als je WeatherKit toont).
/// Ook in Je ochtend (JeOchtend.swift).
struct WeerMerk: View {
  let bron: StartWeerBron?
  var opDonker: Bool? = nil
  @Environment(\.colorScheme) private var schema
  @Environment(\.openURL) private var open
  var body: some View {
    let donker = opDonker ?? (schema == .dark)
    Button {
      open(bron?.voorwaarden ?? URL(string: "https://weatherkit.apple.com/legal-attribution.html")!)
    } label: {
      Group {
        if let b = bron {
          AsyncImage(url: donker ? b.merkDonker : b.merkLicht) { i in i.resizable().scaledToFit() } placeholder: { tekst(donker) }
        } else { tekst(donker) }
      }
      .frame(height: 10)
      .padding(.vertical, Ruimte.tegen).padding(.leading, Ruimte.tegen)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .help(L("Apple Weer, voorwaarden", "Apple Weather, legal", "Apple Wetter, Rechtliches"))
    .accessibilityLabel(L("Apple Weer, voorwaarden", "Apple Weather, legal", "Apple Wetter, Rechtliches"))
    .accessibilityIdentifier("weerBron")
  }
  private func tekst(_ donker: Bool) -> some View {
    Text(verbatim: "\u{F8FF} Weather").font(.system(size: 10, weight: .semibold))
      .foregroundStyle(donker ? AnyShapeStyle(.white.opacity(0.85)) : AnyShapeStyle(.secondary))
  }
}

/// Het weer zonder plek (17 nov: "can op mac niet eens zien"): geen lege blauwe kaart van 150 hoog, maar een korte rij
/// zoals Weer morgen, met wat je moet doen. `uit`: Locatie staat uit, de klik opent Systeeminstellingen.
private struct WeerLocatieRij: View {
  let uit: Bool
  @Environment(\.widgetBoven) private var boven
  var body: some View {
    HStack(spacing: Ruimte.groep) {
      Image(systemName: "location.fill").font(.system(size: 18, weight: .semibold)).foregroundStyle(.white)
        .frame(width: 48, height: 48)
        .background(LinearGradient(colors: [Color(hex: 0x2F7FE0), Color(hex: 0x5AA6F2)], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        AppLabel(naam: L("Weer", "Weather", "Wetter")) { WeerIcoon() }.padding(.bottom, Ruimte.tegen)
        Text(uit ? L("Locatie staat uit op deze Mac", "Location is off on this Mac", "Ortung ist auf diesem Mac aus")
                 : L("Het weer waar je bent", "The weather where you are", "Das Wetter, wo du bist"))
          .font(.system(size: 14, weight: .semibold)).tracking(-0.2).lineLimit(1)
        Text(uit ? L("Klik om Locatie aan te zetten in Systeeminstellingen", "Click to turn on Location in System Settings", "Klicke, um die Ortung in den Systemeinstellungen einzuschalten")
                 : L("Klik om Melo je plek te laten gebruiken", "Click to let Melo use your location", "Klicke, damit Melo deinen Ort nutzen darf"))
          .font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(.tertiary).accessibilityHidden(true)
    }
    .padding(.horizontal, Ruimte.groep).padding(.vertical, Ruimte.groep)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(boven ? StartKleur.kaartBoven : StartKleur.kaart, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(StartKleur.lijn, lineWidth: 0.5))
    .shadow(color: .black.opacity(0.05), radius: 12, y: 8)
    .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(.isButton)
    .accessibilityIdentifier(uit ? "widgetWeerUit" : "widgetWeerVraag")
  }
}

private struct HerinneringenWidget: View {
  let titels: [String]
  var body: some View {
    WidgetKaart {
      AppLabel(naam: L("Herinneringen", "Reminders", "Erinnerungen")) {
        ZStack {
          Color.white
          VStack(alignment: .leading, spacing: 2) {
            ForEach([0x007AFF, 0xFF3B30, 0xFF9500], id: \.self) { k in
              HStack(spacing: 2) { Circle().fill(Color(hex: UInt32(k))).frame(width: 3.5, height: 3.5); Capsule().fill(Color(hex: 0xC7C7CC)).frame(width: 7, height: 1.2) }
            }
          }
        }
      }
      HStack(alignment: .firstTextBaseline, spacing: Ruimte.bij) {
        Text("\(titels.count)").font(.system(size: 28, weight: .light))
        Text(L("open voor morgen", "open for tomorrow", "offen für morgen")).font(.system(size: 11.5)).foregroundStyle(.secondary)
      }
      .padding(.top, Ruimte.tegen)
      Spacer(minLength: 0)
      VStack(alignment: .leading, spacing: Ruimte.bij) {
        ForEach(Array(titels.prefix(2).enumerated()), id: \.offset) { i, t in
          HStack(spacing: Ruimte.bij) {
            Circle().strokeBorder(Color(hex: i == 0 ? 0xFF9500 : 0x007AFF), lineWidth: 1.5).frame(width: 14, height: 14)
            Text(t).font(.system(size: 12.5, weight: .medium)).lineLimit(1)
          }
        }
      }
    }
    .accessibilityElement(children: .combine)
    .accessibilityHint(L("Vraagt Melo naar je herinneringen", "Asks Melo about your reminders", "Fragt Melo nach deinen Erinnerungen"))
    .accessibilityIdentifier("widgetHerinneringen")
  }
}

private struct WeerMorgenRij: View {
  let w: StartWeer
  @Environment(\.widgetBoven) private var boven
  var body: some View {
    HStack(spacing: Ruimte.groep) {
      Image(systemName: w.symbool).symbolRenderingMode(.multicolor).font(.system(size: 22))
        .frame(width: 48, height: 48)
        .background(LinearGradient(colors: [Color(hex: 0x0F1C3D), Color(hex: 0x2A3B6B)], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        AppLabel(naam: L("Weer morgen", "Weather tomorrow", "Wetter morgen")) { WeerIcoon() }.padding(.bottom, Ruimte.tegen)
        Text(L("\(w.hoog)° en \(w.soort)", "\(w.hoog)° and \(w.soort)", "\(w.hoog)° und \(w.soort)")).font(.system(size: 14, weight: .semibold)).tracking(-0.2).lineLimit(1)
        if let a = w.advies { Text(a).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1) }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .padding(.horizontal, Ruimte.groep).padding(.vertical, Ruimte.groep)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(boven ? StartKleur.kaartBoven : StartKleur.kaart, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(StartKleur.lijn, lineWidth: 0.5))
    .shadow(color: .black.opacity(0.05), radius: 12, y: 8)
    .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    .accessibilityElement(children: .combine)
    .accessibilityHint(L("Vraagt Melo naar het weer van morgen", "Asks Melo about tomorrow’s weather", "Fragt Melo nach dem Wetter morgen"))
    .accessibilityIdentifier("widgetWeerMorgen")
  }
}

// MARK: reizen en mail (14 nov 2026, zoals de iPhone)
//
// 14 nov: "zo moet het met mail enzo ook", "important mail bijvoorbeeld", "als je een trein hebt gevraagd of vlucht,
// dan komen die op het beginscherm". Overgezet van melo-ios App/StartWidgets.swift. Anders dan op de iPhone:
// - Mail komt uit Outlook (de koppeling, als die aan staat) of uit Mail.app. Mail.app alleen als die al open is en je Melo
//   eerder toestemming gaf (macOS vraagt het nooit vanaf het startscherm, en Melo opent Mail nooit zelf). Uit Mail.app: mail van
//   vandaag die om een antwoord vraagt of belangrijk is (MailRegels.label), van een mens.
// - Geen pakketten: die onthoudt alleen de iPhone.
// - Weghalen met rechtsklik op een kaart; terugzetten in Instellingen › Algemeen › Beginscherm.

struct StartVlucht: Sendable, Equatable {
  var stand: VluchtStand
  var vertrek: Date? { stand.vertrekEcht ?? stand.vertrekVerwacht ?? stand.vertrekGepland }
  var aankomst: Date? { stand.aankomstEcht ?? stand.aankomstVerwacht ?? stand.aankomstGepland }
}

struct StartTrein: Sendable, Equatable {
  var van: String
  var naar: String
  var vertrekGepland: Date
  var vertraging: Int
  var spoor: String
  var vervalt: Bool
  var afwijking: String?
  var gaan: Date
  var vervoerder: String
  /// Het soort trein ("Intercity", "Sprinter"), uit NS' omschrijving; leeg als die er niet is.
  var soort: String = ""
  var vertrek: Date { vertrekGepland.addingTimeInterval(TimeInterval(vertraging * 60)) }
}

struct StartMailRij: Sendable, Equatable {
  var van: String
  var onderwerp: String
}

struct StartMail: Sendable, Equatable {
  /// "outlook" of "mailapp".
  var bron: String
  var aantal: Int
  var rijen: [StartMailRij]
  /// Alle open mails met datum, voor Je ochtend (JeOchtend.swift, 18 nov): dezelfde ophaalronde, niet nog eens.
  var alle: [Ochtend.Mail] = []
}

extension StartRegels {
  static func vlucht(_ lijst: [VluchtStand], nu: Date) -> StartVlucht? {
    lijst.map { StartVlucht(stand: $0) }
      .filter { v in
        guard !v.stand.klaar, let vertrek = v.vertrek else { return false }
        if let a = v.aankomst, a.addingTimeInterval(30 * 60) < nu { return false }
        return vertrek.timeIntervalSince(nu) < 24 * 3600 && (vertrek.addingTimeInterval(30 * 60) > nu || v.aankomst != nil)
      }
      .min { ($0.vertrek ?? .distantFuture) < ($1.vertrek ?? .distantFuture) }
  }

  /// "NS Intercity 3045, Sprinter 6012" → "Intercity"; "Arriva Stoptrein" → "Stoptrein".
  static func treinSoort(_ treinen: String) -> String {
    let eerste = treinen.split(separator: ",").first.map(String.init) ?? ""
    for w in ["Intercity direct", "Intercity", "Sprinter", "Stoptrein", "Sneltrein", "ICE", "Eurocity", "Eurostar", "Nightjet"]
      where eerste.range(of: w, options: .caseInsensitive) != nil { return w }
    return ""
  }

  static func trein(_ t: StartTrein?, nu: Date) -> StartTrein? {
    guard let t, t.vertrek > nu, t.vertrek.timeIntervalSince(nu) < 3 * 3600 else { return nil }
    return t
  }

  static func vluchtStatus(_ s: VluchtStand) -> String {
    switch s.fase {
    case .boarding: return L("Boarding", "Boarding", "Boarding")
    case .gateDicht: return L("Gate dicht", "Gate closed", "Gate geschlossen")
    case .vertrokken, .inDeLucht: return L("In de lucht", "In the air", "In der Luft")
    case .geannuleerd: return L("Geannuleerd", "Cancelled", "Annulliert")
    case .omgeleid: return L("Omgeleid", "Diverted", "Umgeleitet")
    case .geland: return L("Geland", "Landed", "Gelandet")
    default: return s.vertraging > 0 ? "+\(s.vertraging) min" : (s.bronnen == [.agenda] ? L("Uit je agenda", "From your calendar", "Aus deinem Kalender") : L("Op tijd", "On time", "Pünktlich"))
    }
  }
}

/// Wat het startscherm toont naast agenda en weer. Een eigen opslag, zodat StartGegevens gelijk blijft aan de iPhone-vorm.
@MainActor final class StartReizen: ObservableObject {
  static let gedeeld = StartReizen()
  @Published private(set) var vlucht: StartVlucht?
  @Published private(set) var trein: StartTrein?
  @Published private(set) var mail: StartMail?
  private var mailVan: Date?
  private var bezig = false

  func laad(nu: Date = Date()) async {
    guard !bezig else { return }
    bezig = true; defer { bezig = false }
    vlucht = StartRegels.vlucht(VluchtVolgen.gedeeld.lijst.map(\.stand), nu: nu)
    if let w = TreinWacht.gevolgd {
      let r = w.laatst
      trein = StartRegels.trein(StartTrein(van: r.vanStation.isEmpty ? w.rit.vanStation : r.vanStation, naar: r.naarStation.isEmpty ? w.rit.naarStation : r.naarStation,
                                           vertrekGepland: w.rit.van, vertraging: r.vertraging, spoor: r.spoor, vervalt: r.vervalt,
                                           afwijking: r.afwijking, gaan: w.gaan, vervoerder: Vervoerder.van(r).naam,
                       soort: StartRegels.treinSoort(r.treinen)), nu: nu)
    } else { trein = nil }
    // Mail hooguit eens per 10 minuten; mislukt het, dan blijft de vorige stand.
    if let t = mailVan, nu.timeIntervalSince(t) < 10 * 60 { return }
    if ConnectorDienst.outlook.aan {
      if let m = await outlook(nu: nu) { mail = m.rijen.isEmpty ? nil : m; mailVan = nu }
    } else if KoppelSchakel.aan("mail") {
      if let m = await mailApp() { mail = m.rijen.isEmpty ? nil : m; mailVan = nu }
    } else { mail = nil; mailVan = nil }
  }

  /// Outlook: wat de laatste 7 dagen op jouw antwoord wacht (Outlook.opvolgen). Nil = ophalen mislukt.
  private func outlook(nu: Date) async -> StartMail? {
    let sinds = ISO8601DateFormatter().string(from: nu.addingTimeInterval(-7 * 86400))
    guard let inbox = try? await Microsoft.haal("/me/mailFolders/inbox/messages?$filter=\(Tekst.q("receivedDateTime ge \(sinds)"))&$select=\(Outlook.selectie)&$top=40"),
          let weg = try? await Microsoft.haal("/me/mailFolders/sentitems/messages?$select=conversationId,sentDateTime&$orderby=sentDateTime%20desc&$top=60")
    else { return nil }
    let open = Outlook.opvolgen(Outlook.mails(uit: inbox), verstuurd: Outlook.verstuurd(uit: weg)).sorted { $0.datum > $1.datum }
    return StartMail(bron: "outlook", aantal: open.count, rijen: open.prefix(2).map { StartMailRij(van: $0.van, onderwerp: $0.onderwerp) },
                     alle: open.map { Ochtend.Mail(van: $0.van, onderwerp: $0.onderwerp, datum: $0.datum) })
  }

  /// Mail.app: alleen als Mail al draait en Melo Mail al mocht besturen. Nil = niet gelezen.
  private func mailApp() async -> StartMail? {
    guard NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.mail").first != nil, StartReizen.mailMag() else { return nil }
    return await Task.detached(priority: .utility) { () -> StartMail? in
      let r = AppleNotities.voer(MailApp.vandaag())
      guard let u = r.uit else { return nil }
      let open = MailApp.berichten(u).filter {
        let l = MailRegels.label(afzender: $0.van, onderwerp: $0.onderwerp, stukje: "", belangrijk: false)
        return l == .vraag || l == .belangrijk
      }
      func naam(_ v: String) -> String { v.replacingOccurrences(of: #"\s*<[^>]*>"#, with: "", options: .regularExpression) }
      // Mail.app geeft de datum als tekst; MailApp.vandaag() is alleen mail van vandaag, dus Je ochtend toont daar geen tijd.
      return StartMail(bron: "mailapp", aantal: open.count, rijen: open.prefix(2).map { StartMailRij(van: naam($0.van), onderwerp: $0.onderwerp) },
                       alle: open.map { Ochtend.Mail(van: naam($0.van), onderwerp: $0.onderwerp, datum: Date()) })
    }.value
  }

  /// Mocht Melo Mail al besturen? Zonder te vragen (askUserIfNeeded: false): het startscherm laat macOS nooit een blad tonen.
  nonisolated static func mailMag() -> Bool {
    var doel = AEAddressDesc()
    let id = "com.apple.mail"
    let gelukt = id.withCString { AECreateDesc(typeApplicationBundleID, $0, strlen($0), &doel) } == noErr
    guard gelukt else { return false }
    defer { AEDisposeDesc(&doel) }
    return AEDeterminePermissionToAutomateTarget(&doel, typeWildCard, typeWildCard, false) == noErr
  }
}

/// De stijl van de mailbox (14 nov: "in het thema van die specifieke app"): Outlook blauw, Mail.app het blauw van Apple.
private struct MailStijl {
  var achtergrond: AnyShapeStyle
  var icoon: Color
  var tellerTekst: Color
  var naam: String
  static func van(_ bron: String) -> MailStijl {
    bron == "outlook"
      ? MailStijl(achtergrond: AnyShapeStyle(LinearGradient(colors: [Color(hex: 0x0F6CBD), Color(hex: 0x0A4F8F)], startPoint: .topLeading, endPoint: .bottomTrailing)),
                  icoon: Color(hex: 0x0F6CBD), tellerTekst: Color(hex: 0x0F6CBD), naam: "Outlook")
      : MailStijl(achtergrond: AnyShapeStyle(LinearGradient(colors: [Color(hex: 0x2E9BFF), Color(hex: 0x1462D6)], startPoint: .topLeading, endPoint: .bottomTrailing)),
                  icoon: Color(hex: 0x1A7CF5), tellerTekst: Color(hex: 0x1462D6), naam: "Mail")
  }
}

private struct MailWidget: View {
  let m: StartMail
  var body: some View {
    let st = MailStijl.van(m.bron)
    WidgetKaart(achtergrond: st.achtergrond) {
      HStack(spacing: Ruimte.tegen) {
        Image(systemName: "envelope.fill").font(.system(size: 9, weight: .semibold)).foregroundStyle(st.icoon)
          .frame(width: 18, height: 18).background(.white, in: RoundedRectangle(cornerRadius: 4.5, style: .continuous))
        Text(st.naam).font(.system(size: 11, weight: .semibold)).opacity(0.85)
        Spacer(minLength: Ruimte.tegen)
        Text("\(m.aantal)").font(.system(size: 11, weight: .bold)).monospacedDigit().foregroundStyle(st.tellerTekst)
          .frame(minWidth: 18, minHeight: 18).padding(.horizontal, m.aantal > 9 ? 4 : 0).background(.white, in: Capsule())
      }
      VStack(alignment: .leading, spacing: Ruimte.bij) {
        ForEach(Array(m.rijen.enumerated()), id: \.offset) { _, r in
          VStack(alignment: .leading, spacing: Ruimte.tegen) {
            Text(r.van).font(.system(size: 13.5, weight: .semibold)).lineLimit(1)
            Text(r.onderwerp).font(.system(size: 12)).opacity(0.78).lineLimit(m.rijen.count == 1 ? 2 : 1)
          }
        }
        if m.rijen.count == 1 {
          Text(L("Wacht op je antwoord", "Waiting for your reply", "Wartet auf deine Antwort")).font(.system(size: 11.5, weight: .semibold)).lineLimit(1)
        }
      }
      .padding(.top, Ruimte.bij)
      Spacer(minLength: 0)
    }
    .foregroundStyle(.white)
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier("widgetMail")
  }
}

private struct VluchtRij: View {
  let v: StartVlucht
  let nu: Date
  @Environment(\.widgetBoven) private var boven
  var body: some View {
    let m = Maatschappij.van(v.stand.nummer)
    let s = v.stand
    HStack(alignment: .center, spacing: Ruimte.groep) {
      VStack(alignment: .leading, spacing: Ruimte.bij) {
        HStack(spacing: Ruimte.tegen) {
          Image(systemName: "airplane").font(.system(size: 9, weight: .bold))
            .frame(width: 18, height: 18).background(m.tekst.opacity(0.22), in: RoundedRectangle(cornerRadius: 4.5, style: .continuous))
          Text("\(m.naam) · \(s.nummer.naam) · \(dag)").font(.system(size: 11, weight: .semibold)).opacity(0.88).lineLimit(1)
        }
        HStack(spacing: Ruimte.bij) {
          chip(StartRegels.vluchtStatus(s), vol: true, m: m)
          if let g = s.gate, !g.isEmpty { chip(L("Gate \(g)", "Gate \(g)", "Gate \(g)"), vol: false, m: m) }
          if let t = s.terminal, !t.isEmpty, s.gate == nil { chip(L("Terminal \(t)", "Terminal \(t)", "Terminal \(t)"), vol: false, m: m) }
        }
      }
      Spacer(minLength: Ruimte.groep)
      plek(s.van, tijd: v.vertrek, rechts: false)
      HStack(spacing: Ruimte.tegen) {
        Rectangle().fill(m.tekst.opacity(0.55)).frame(width: 34, height: 1.2)
        Image(systemName: "airplane").font(.system(size: 14, weight: .semibold)).foregroundStyle(m.accent ?? m.tekst)
        Rectangle().fill(m.tekst.opacity(0.55)).frame(width: 34, height: 1.2)
      }
      plek(s.naar, tijd: v.aankomst, rechts: true)
    }
    .foregroundStyle(m.tekst)
    .padding(.horizontal, Ruimte.groep).padding(.vertical, Ruimte.groep)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(LinearGradient(colors: [Color(hex: m.van), Color(hex: m.tot)], startPoint: .topLeading, endPoint: .bottomTrailing),
                in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    .shadow(color: Color(hex: m.tot).opacity(boven ? 0.32 : 0.22), radius: 12, y: 8)
    .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier("widgetVlucht")
  }
  private var dag: String {
    guard let t = v.vertrek else { return "" }
    let k = Calendar.current
    if k.isDate(t, inSameDayAs: nu) { return L("vandaag", "today", "heute") }
    if k.isDateInTomorrow(t) { return L("morgen", "tomorrow", "morgen") }
    return StartRegels.hhmm(t)
  }
  private func plek(_ p: String?, tijd: Date?, rechts: Bool) -> some View {
    let code = (p ?? "").trimmingCharacters(in: .whitespaces)
    let kort = code.count <= 4
    return VStack(alignment: rechts ? .trailing : .leading, spacing: Ruimte.tegen) {
      Text(code.isEmpty ? "—" : (kort ? code.uppercased() : code)).font(.system(size: kort ? 26 : 16, weight: .semibold)).tracking(kort ? -0.6 : -0.2).lineLimit(1)
      Text(tijd.map { StartRegels.hhmm($0) } ?? " ").font(.system(size: 11.5, weight: .medium)).monospacedDigit().opacity(0.85)
    }
  }
  private func chip(_ t: String, vol: Bool, m: Maatschappij) -> some View {
    Text(t).font(.system(size: 12, weight: .semibold)).lineLimit(1)
      .foregroundStyle(vol ? Color(hex: m.van) : m.tekst)
      .padding(.horizontal, 9).padding(.vertical, 4)
      .background(vol ? AnyShapeStyle(m.tekst) : AnyShapeStyle(m.tekst.opacity(0.2)), in: Capsule())
  }
}

private struct TreinRij: View {
  let t: StartTrein
  @Environment(\.widgetBoven) private var boven
  var body: some View {
    // 14 nov ("dit ook nie goed opgelijnd"): zoals de vluchtkaart in twee kolommen. Links het kopje, de route en de
    // status; rechts de vertrektijd op dezelfde lijn als de route en het spoor op dezelfde lijn als de status.
    let v = Vervoerder.tabel.first { $0.v.naam == t.vervoerder }?.v ?? Vervoerder.melo
    let donker = Color(hex: v.donker)
    VStack(alignment: .leading, spacing: Ruimte.bij) {
      HStack(spacing: Ruimte.tegen) {
        // NS: het echte logo (14 nov: "gebruik gwn het ns logo"), zoals bij de koppeling. Andere vervoerders: een trein.
        Group {
          if t.vervoerder == "NS" { Image("LogoNS").resizable().scaledToFill() }
          else { Image(systemName: "tram.fill").font(.system(size: 10, weight: .semibold)).foregroundStyle(Color(hex: v.kring)).frame(maxWidth: .infinity, maxHeight: .infinity).background(donker) }
        }
        .frame(width: 20, height: 20).clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(donker.opacity(0.25), lineWidth: 0.5))
        Text(soort).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(donker).lineLimit(1)
      }
      HStack(alignment: .firstTextBaseline, spacing: Ruimte.groep) {
        Text("\(t.van) → \(t.naar)").font(.system(size: 17, weight: .semibold)).tracking(-0.3).lineLimit(1).minimumScaleFactor(0.8)
        Spacer(minLength: 0)
        Text(StartRegels.hhmm(t.vertrek)).font(.system(size: 17, weight: .semibold)).tracking(-0.3).monospacedDigit().strikethrough(t.vervalt)
      }
      HStack(alignment: .firstTextBaseline, spacing: Ruimte.groep) {
        (Text(status).fontWeight(.bold) + Text(t.vervalt ? "" : " · " + L("ga om \(StartRegels.hhmm(t.gaan))", "leave at \(StartRegels.hhmm(t.gaan))", "los um \(StartRegels.hhmm(t.gaan))")))
          .font(.system(size: 13)).opacity(0.85).lineLimit(1)
        Spacer(minLength: 0)
        if !t.spoor.isEmpty {
          Text(L("Spoor \(t.spoor)", "Track \(t.spoor)", "Gleis \(t.spoor)")).font(.system(size: 12.5, weight: .bold)).monospacedDigit()
            .foregroundStyle(Color(hex: v.kring)).padding(.horizontal, 9).padding(.vertical, 3).background(donker, in: Capsule())
        }
      }
    }
    .foregroundStyle(Color(hex: v.tekst))
    .padding(.horizontal, Ruimte.groep).padding(.vertical, Ruimte.groep)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Color(hex: v.kleur), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    .shadow(color: donker.opacity(boven ? 0.2 : 0.12), radius: 12, y: 8)
    .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(.isButton)
    .accessibilityIdentifier("widgetTrein")
  }
  /// "NS · Intercity" (het soort trein uit de rit als dat er is), anders de naam van de vervoerder.
  private var soort: String { t.soort.isEmpty || t.soort == t.vervoerder ? t.vervoerder : "\(t.vervoerder) · \(t.soort)" }
  private var status: String {
    if t.vervalt { return L("Rijdt niet", "Cancelled", "Fällt aus") }
    if let a = t.afwijking { return a }
    return t.vertraging > 0 ? "+\(t.vertraging) min" : L("Op tijd", "On time", "Pünktlich")
  }
}

// MARK: kaarten weghalen en terugzetten

enum StartKaart: String, CaseIterable, Identifiable {
  case vlucht, trein, agenda, herinneringen, weer, mail
  static let sleutel = "start.verborgen"
  var id: String { rawValue }
  var naam: String {
    switch self {
    case .vlucht: L("Vlucht die je volgt", "Flight you follow", "Flug, dem du folgst")
    case .trein: L("Trein die je koos", "Train you picked", "Zug, den du gewählt hast")
    case .agenda: L("Agenda", "Calendar", "Kalender")
    case .herinneringen: L("Herinneringen", "Reminders", "Erinnerungen")
    case .weer: L("Weer", "Weather", "Wetter")
    case .mail: L("Belangrijke mail", "Important email", "Wichtige E-Mails")
    }
  }
  static func verborgen(_ tekst: String) -> Set<String> { Set(tekst.split(separator: ",").map(String.init)) }
  static func zet(_ k: StartKaart, zichtbaar: Bool) {
    var v = verborgen(UserDefaults.standard.string(forKey: sleutel) ?? "")
    if zichtbaar { v.remove(k.rawValue) } else { v.insert(k.rawValue) }
    UserDefaults.standard.set(v.sorted().joined(separator: ","), forKey: sleutel)
  }
}

extension View {
  /// Rechtsklik: "Haal weg van beginscherm".
  func startWeghalen(_ k: StartKaart) -> some View {
    contextMenu {
      Button(L("Haal weg van beginscherm", "Remove from start screen", "Vom Startbildschirm entfernen")) {
        withAnimation(Beweging.groei) { StartKaart.zet(k, zichtbaar: false) }
      }
    }
  }
}

/// Instellingen › Algemeen › Beginscherm: een schakelaar per kaart.
struct BeginschermSchakelaars: View {
  @AppStorage(StartKaart.sleutel) private var verborgenTekst = ""
  var body: some View {
    ForEach(StartKaart.allCases) { k in
      Toggle(isOn: Binding(get: { !StartKaart.verborgen(verborgenTekst).contains(k.rawValue) }, set: { StartKaart.zet(k, zichtbaar: $0) })) {
        Text(k.naam)
      }
      .toggleStyle(RijSchakel())
    }
  }
}

/// Wanneer het regent en hoe lang (17 nov: "ik wil dat melo weergeeft hoelang het gaat regenen", "en hij moet
/// accurater zijn"). Eerst per minuut (Apple heeft dat in Nederland voor het komende uur), daarna per uur. Een droog
/// gat korter dan 10 minuten telt niet als het eind van de bui. Los van WeatherKit, zodat de toets het kan nakijken.
enum RegenTijd {
  struct Minuut: Equatable, Sendable { var tijd: Date; var mmPerUur: Double; var kans: Double }
  struct Uur: Equatable, Sendable { var tijd: Date; var regen: Double }
  /// `eind` nil: na de verwachting nog nat (of langer dan Apple vooruit kijkt).
  struct Bui: Equatable, Sendable { var begin: Date; var eind: Date?; var nuAl: Bool }

  /// Nat per minuut: echte neerslag (0,1 mm per uur of meer) met minstens 40% kans. Per uur: 50% kans of meer.
  static func nat(_ m: Minuut) -> Bool { m.mmPerUur >= 0.1 && m.kans >= 0.4 }
  static func nat(_ u: Uur) -> Bool { u.regen >= 0.5 }
  /// Zo lang moet het droog blijven voor de bui voorbij is.
  static let droogGat: Int = 10

  /// De eerstvolgende bui binnen `binnen` (standaard 24 uur). Nil: droog.
  static func bui(nu: Date, minuten: [Minuut]?, uren: [Uur], binnen: TimeInterval = 24 * 3600) -> Bui? {
    let m = (minuten ?? []).filter { $0.tijd >= nu.addingTimeInterval(-60) }.sorted { $0.tijd < $1.tijd }
    let u = uren.filter { $0.tijd.addingTimeInterval(3600) > nu }.sorted { $0.tijd < $1.tijd }
    let mEind = m.last.map { $0.tijd.addingTimeInterval(60) }
    var begin: Date?
    if let i = m.firstIndex(where: nat) {
      begin = i == 0 ? nu : m[i].tijd
    } else if let mEind {
      // Het komende uur droog per minuut: daarna telt de uurverwachting.
      begin = u.first { $0.tijd.addingTimeInterval(3600) > mEind && nat($0) }.map { max($0.tijd, mEind) }
    } else {
      begin = u.first(where: nat).map { max($0.tijd, nu) }
    }
    guard let begin, begin.timeIntervalSince(nu) <= binnen else { return nil }
    return Bui(begin: begin, eind: eind(na: begin, minuten: m, uren: u), nuAl: begin <= nu)
  }

  /// Wanneer de bui die op `begin` loopt ophoudt. Nil: tot na de verwachting nat.
  static func eind(na begin: Date, minuten: [Minuut], uren: [Uur]) -> Date? {
    let m = minuten.filter { $0.tijd >= begin }.sorted { $0.tijd < $1.tijd }
    let u = uren.sorted { $0.tijd < $1.tijd }
    var vanaf = begin
    if !m.isEmpty {
      var i = 0
      while i < m.count {
        if nat(m[i]) { i += 1; continue }
        let droog = m[i...].prefix(while: { !nat($0) }).count
        if droog >= droogGat { return m[i].tijd }
        // Droog tot het eind van de minuten, maar korter dan het gat: het uur erna beslist.
        if i + droog == m.count {
          let na = m[m.count - 1].tijd.addingTimeInterval(60)
          if let uur = u.first(where: { $0.tijd.addingTimeInterval(3600) > na }), !nat(uur) { return m[i].tijd }
          vanaf = na
          break
        }
        i += droog
      }
      if i >= m.count { vanaf = m[m.count - 1].tijd.addingTimeInterval(60) }
    }
    // Per uur: het eerste droge uur vanaf `vanaf`.
    return u.first { $0.tijd.addingTimeInterval(3600) > vanaf && !nat($0) }.map { max($0.tijd, vanaf) }
  }

  /// "25 min", "1 uur", "1,5 uur", "5 uur".
  static func duur(_ s: TimeInterval) -> String {
    let min = Int((s / 60).rounded())
    if min < 55 {
      let n = max(5, Int((Double(min) / 5).rounded()) * 5)
      return L("\(n) min", "\(n) min", "\(n) Min.")
    }
    let half = Int((Double(min) / 30).rounded())
    if half % 2 == 0 {
      let h = half / 2
      return L("\(h) uur", h == 1 ? "1 hour" : "\(h) hours", h == 1 ? "1 Stunde" : "\(h) Stunden")
    }
    let h = half / 2
    return L("\(h),5 uur", "\(h).5 hours", "\(h),5 Stunden")
  }

  static func hhmm(_ d: Date, kal: Calendar = .current) -> String {
    let c = kal.dateComponents([.hour, .minute], from: d)
    return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
  }

  /// De regel op de weerkaart van vandaag. `lang` met hoe lang; `kort` als de kaart smal is. Geen regen vandaag: de soort.
  static func kaartRegel(_ b: Bui?, nu: Date, soort: String, kal: Calendar = .current) -> (lang: String, kort: String) {
    let s = soort.prefix(1).uppercased() + soort.dropFirst()
    guard let b, kal.isDate(b.begin, inSameDayAs: nu) else { return (s, s) }
    let eindVandaag = b.eind.flatMap { kal.isDate($0, inSameDayAs: nu) || $0 == kal.startOfDay(for: nu).addingTimeInterval(86400) ? $0 : nil }
    if b.nuAl {
      guard let e = eindVandaag else {
        let r = L("Regen de rest van de dag", "Rain for the rest of the day", "Regen für den Rest des Tages")
        return (r, r)
      }
      let kort = L("Regen tot \(hhmm(e, kal: kal))", "Rain until \(hhmm(e, kal: kal))", "Regen bis \(hhmm(e, kal: kal))")
      let d = duur(e.timeIntervalSince(nu))
      return (kort + L(" · nog \(d)", " · \(d) left", " · noch \(d)"), kort)
    }
    let van = hhmm(b.begin, kal: kal)
    guard let e = eindVandaag else {
      let r = L("Regen vanaf \(van)", "Rain from \(van)", "Regen ab \(van)")
      return (r, r)
    }
    let kort = L("Regen \(van)–\(hhmm(e, kal: kal))", "Rain \(van)–\(hhmm(e, kal: kal))", "Regen \(van)–\(hhmm(e, kal: kal))")
    return (kort + " · " + duur(e.timeIntervalSince(b.begin)), kort)
  }

  /// Voor de regenmelding: ", tot ongeveer 17:00 (3 uur)". Leeg als het eind niet bekend is.
  static func totZin(begin: Date, eind: Date?, kal: Calendar = .current) -> String {
    guard let eind, eind > begin else { return "" }
    let t = hhmm(eind, kal: kal), d = duur(eind.timeIntervalSince(begin))
    return L(", tot ongeveer \(t) (\(d))", " and lasts until about \(t) (\(d))", ", bis etwa \(t) (\(d))")
  }
}
