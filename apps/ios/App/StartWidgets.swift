// Het nieuwe startscherm (12 nov 2026, de maker over werkmappen/melo-mockup/melo-mockup.html: "dit design is top.. pas het toe
// op de melo app"). Linksboven de datum en een groet naar de tijd van de dag, daaronder widgets zoals op het beginscherm van
// iOS, uit je eigen apps: Agenda, Weer en de brief uit Mijn papieren met de eerste termijn. Vanaf 18:00 kijkt Melo naar morgen:
// Agenda van morgen, Herinneringen en het weer van morgen.
// Regels:
// - Alleen lezen. Het startscherm schrijft nergens in. Een widget met gegevens staat er alleen als je die toestemming al gaf,
//   de koppeling aan staat (Connectors) en er iets te tonen is.
// - Weer en Gezondheid (12 nov: "voeg health en weer toe waar ik ben"): vroeg iOS nog nooit om Locatie of Gezondheid
//   en staat de koppeling aan, dan staat er een lege kaart ("Tik voor het weer waar je bent"). Pas een tik opent het blad van
//   Melo met één knop, Doorgaan (App/Toegang.swift, App Review 5.1.1), en daarna altijd de vraag van iOS. Geweigerd: de kaart
//   is weg en Melo vraagt het nooit opnieuw.
// - Bij het weer de bron: het merk van Apple Weer met een link naar de voorwaarden van WeatherKit (verplicht bij WeatherKit).
// - Het scherm staat er meteen: alles laadt daarna, buiten de main thread (EventKit, Betalen.lees), en het laatste resultaat
//   blijft bewaard zolang de app draait (StartLader.gedeeld), zodat terugkomen in een leeg gesprek niet knippert.
// - Opnieuw bij terugkeer in de app, bij een wijziging in Agenda of Herinneringen, en om 05:00, 12:00, 18:00 en middernacht.
// - Een tik vraagt het Melo ("Wat staat er vandaag nog in mijn agenda?"); Melo verstuurt die vraag meteen.
// - Het weer van het startscherm telt niet mee voor de regel "niets verstuurd" in een gesprek (App/Verstuurd.swift): het is
//   geen vraag van jou. Het gaat wel naar Apple Weer, net als de dagstart.
import SwiftUI
import TipKit
import EventKit
import WeatherKit
import CoreLocation
import MapKit

// MARK: kleuren

/// De kleuren van het startscherm. Achtergrond: gewoon die van de app (12 nov over het warme grijs: "houd het gwn die
/// achtergrond"); de kaarten licht grijs met een haarlijn en een zachte schaduw, zodat ze op wit te zien zijn. Eén blauw als
/// accent, groen alleen voor "op deze iPhone".
enum StartKleur {
  static func dyn(_ licht: UInt32, _ donker: UInt32) -> Color {
    Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(Color(hex: donker)) : UIColor(Color(hex: licht)) })
  }
  static let achtergrond = Color(.systemBackground)
  static let kaart = Color(.secondarySystemBackground)
  static let blauw = dyn(0x1A8CFF, 0x3D9BFF)
  static let blauwZacht = dyn(0xE4F0FF, 0x14273D)
  static let groen = dyn(0x1FA34A, 0x32D15F)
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
  /// Morgen: "Neem een jas mee", "Neem een paraplu mee".
  var advies: String?
  var soort: String
  var nacht: Bool
  /// De regel zonder hoe lang ("Regen tot 15:00"), als de kaart smal is. Nil: dezelfde als `regel`.
  var regelKort: String? = nil
}

/// Gezondheid op het startscherm: slaap van afgelopen nacht en stappen van vandaag. Nil = niets in Gezondheid.
struct StartGezondheid: Sendable, Equatable {
  var slaapMinuten: Int?
  var stappenVandaag: Int?
}

/// Wat het startscherm deed met Locatie, Apple Weer en Gezondheid (12 nov: op Robin's iPhone kwam er geen weer en geen
/// gezondheid, en de logs van de iPhone zijn hier niet te lezen). Alleen soorten en foutmeldingen, nooit een plek of een
/// getal uit Gezondheid. Library/Caches/start-diag.txt, hooguit 60 regels; ophalen met devicectl (appDataContainer).
/// Het bestand alleen in bouwen met MELO_DIAG (iphone.sh, de bouw op Robin's iPhone); TestFlight en de App Store schrijven niets.
enum StartDiag {
  static func noteer(_ regel: String) {
#if DEBUG
    print("[Start] \(regel)")
#endif
#if MELO_DIAG
    guard let map = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else { return }
    let f = map.appending(path: "start-diag.txt")
    let tijd = ISO8601DateFormatter().string(from: Date())
    var regels = ((try? String(contentsOf: f, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
    regels.append("\(tijd) \(regel)")
    try? regels.suffix(60).joined(separator: "\n").write(to: f, atomically: true, encoding: .utf8)
#endif
  }
}

/// De bron van het weer (WeatherKit): het merk voor licht en donker en de pagina met de voorwaarden.
struct StartWeerBron: Sendable, Equatable {
  var merkLicht: URL
  var merkDonker: URL
  var voorwaarden: URL
}

struct StartBrief: Sendable, Equatable {
  var naam: String
  var bedrag: String
  var uiterlijk: Date
}

struct StartGegevens: Sendable, Equatable {
  /// Het moment waarop dit gemaakt is; `avond` = vanaf 18:00 kijkt het scherm naar morgen.
  var nu = Date()
  var avond = false
  /// Je gaf Melo Agenda (volledig) en de koppeling staat aan: dan mag de tweede regel van de groet over je dag gaan.
  var agendaMag = false
  /// De afspraken die nog komen (vandaag) of van morgen ('s avonds), op volgorde.
  var afspraken: [StartAfspraak] = []
  /// Open herinneringen tot en met morgen ('s avonds); nil zonder toestemming.
  var herinneringen: [String]? = nil
  var weer: StartWeer? = nil
  /// iOS vroeg nog nooit om Locatie en de koppeling Weer staat aan: de lege weerkaart. Geweigerd of mislukt: geen kaart
  /// (12 nov: geen fouttekst als kaart; volgende keer stil opnieuw).
  var weerVraag = false
  var gezondheid: StartGezondheid? = nil
  /// iOS moet nog om Gezondheid vragen (HealthKit zegt .shouldRequest) en de koppeling staat aan: de lege Gezondheid-rij.
  var gezondheidVraag = false
  /// iOS vroeg al, maar er komt niets (geen slaap, 0 stappen): lezen staat bijna zeker uit, want een iPhone telt altijd
  /// stappen. Een rustige rij "Zet slaap en stappen aan" naar Instellingen (12 nov: "waar is de weer en gezondheid app").
  var gezondheidUit = false
  var brief: StartBrief? = nil
  /// Reizen, mail en pakketten (14 nov). Nil = niets te tonen.
  var vlucht: StartVlucht? = nil
  var trein: StartTrein? = nil
  var mail: StartMail? = nil
  var pakketten: StartPakketten? = nil
}

// MARK: regels zonder scherm

enum StartRegels {
  static func avond(_ nu: Date) -> Bool { Calendar.current.component(.hour, from: nu) >= 18 }

  /// Het vak van de dag: het scherm laadt opnieuw als dat verandert (05:00, 12:00, 18:00, middernacht).
  static func vak(_ nu: Date) -> String {
    let k = Calendar.current, u = k.component(.hour, from: nu)
    let deel = u < 5 ? 0 : u < 12 ? 1 : u < 18 ? 2 : 3
    return "\(k.component(.year, from: nu))-\(k.ordinality(of: .day, in: .year, for: nu) ?? 0)-\(deel)"
  }

  /// "Donderdag 12 november" in de taal van Melo.
  static func datum(_ nu: Date) -> String {
    let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.setLocalizedDateFormatFromTemplate("EEEEdMMMM")
    let t = f.string(from: nu)
    return t.prefix(1).uppercased() + t.dropFirst()
  }

  /// "Goedemorgen, de maker." (05:00-12:00), "Goedemiddag" (12:00-18:00), anders "Goedenavond".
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

  /// De tweede regel van de groet. Alleen met Agenda: anders weet Melo niet of het rustig is.
  static func onderGroet(_ g: StartGegevens) -> String? {
    // Je vliegt vandaag (of morgen, 's avonds): dat gaat voor de agenda.
    if let v = g.vlucht, let t = v.stand.vertrekGepland ?? v.vertrek, t > g.nu, v.stand.fase != .geannuleerd {
      let k = Calendar.current
      if !g.avond, k.isDate(t, inSameDayAs: g.nu) { return L("Je vliegt om \(hhmm(t)).", "You fly at \(hhmm(t)).", "Du fliegst um \(hhmm(t)).") }
      if g.avond, k.isDateInTomorrow(t) { return L("Morgen vlieg je om \(hhmm(t)).", "Tomorrow you fly at \(hhmm(t)).", "Morgen fliegst du um \(hhmm(t)).") }
    }
    guard g.agendaMag else { return nil }
    let echte = g.afspraken.filter { !$0.heleDag }
    if g.avond {
      guard let eerste = echte.first else { return L("Morgen staat er niets in je agenda.", "Nothing in your calendar tomorrow.", "Morgen steht nichts in deinem Kalender.") }
      return L("Morgen begint om \(hhmm(eerste.begin)).", "Tomorrow starts at \(hhmm(eerste.begin)).", "Morgen geht es um \(hhmm(eerste.begin)) los.")
    }
    if echte.count <= 1 { return L("Rustige dag vandaag.", "A quiet day today.", "Ein ruhiger Tag heute.") }
    return L("Nog \(echte.count) afspraken vandaag.", "\(echte.count) more appointments today.", "Heute noch \(echte.count) Termine.")
  }

  /// "10:30 · over 49 min", "nu bezig", morgen "09:00 – 09:45", hele dag "Hele dag".
  static func wanneer(_ a: StartAfspraak, nu: Date, morgen: Bool) -> String {
    if a.heleDag { return L("Hele dag", "All day", "Ganztägig") }
    if morgen { return hhmm(a.begin) + " – " + hhmm(a.eind) }
    if a.begin <= nu { return L("Nu bezig", "Now", "Läuft gerade") + " · " + L("tot \(hhmm(a.eind))", "until \(hhmm(a.eind))", "bis \(hhmm(a.eind))") }
    let min = Int((a.begin.timeIntervalSince(nu) / 60).rounded(.up))
    if min < 60 { return hhmm(a.begin) + " · " + L("over \(min) min", "in \(min) min", "in \(min) Min.") }
    return hhmm(a.begin)
  }

  /// "nog 3 dagen", "morgen", "vandaag".
  static func termijn(_ d: Date, nu: Date) -> String {
    let k = Calendar.current
    let n = k.dateComponents([.day], from: k.startOfDay(for: nu), to: k.startOfDay(for: d)).day ?? 0
    switch n {
    case ..<1: return L("vandaag", "today", "heute")
    case 1: return L("morgen", "tomorrow", "morgen")
    default: return L("nog \(n) dagen", "\(n) days left", "noch \(n) Tage")
    }
  }

  /// De dag waarop een brief uiterlijk af moet: de uitgerekende dag, anders de eerste datum uit de termijn.
  static func uiterlijk(_ g: Betalen.Gegevens) -> Date? {
    if let u = g.uiterlijk { return u }
    for deel in (g.termijn ?? "").components(separatedBy: " of ") {
      if let d = Betalen.leesDatum(deel.trimmingCharacters(in: .whitespaces)) { return d }
    }
    return nil
  }

  /// Uit bewaarde stukken (naam, tekst) de brief met de eerste termijn vanaf vandaag, hooguit 30 dagen vooruit.
  static func dringendste(_ stukken: [(naam: String, tekst: String)], nu: Date) -> StartBrief? {
    let vandaag = Calendar.current.startOfDay(for: nu), grens = vandaag.addingTimeInterval(31 * 86400)
    var beste: StartBrief?
    for s in stukken {
      guard let g = Betalen.lees(s.tekst), let d = uiterlijk(g), d >= vandaag, d < grens else { continue }
      if beste == nil || d < beste!.uiterlijk { beste = StartBrief(naam: s.naam, bedrag: g.bedrag, uiterlijk: d) }
    }
    return beste
  }

  /// "7 u 15 min" / "7 h 15 min" / "7 Std. 15 Min." (zoals Gezondheid.uren, maar ook zonder MELO_GEZONDHEID te toetsen).
  static func slaap(_ minuten: Int, taal: String) -> String {
    let u = minuten / 60, m = minuten % 60
    return taal == "en" ? "\(u) h \(m) min" : taal == "de" ? "\(u) Std. \(m) Min." : "\(u) u \(m) min"
  }

  /// "8.412 stappen" / "8,412 steps" / "8.412 Schritte".
  static func stappen(_ n: Int, taal: String) -> String {
    let f = NumberFormatter(); f.numberStyle = .decimal; f.locale = Locale(identifier: taal)
    let t = f.string(from: n as NSNumber) ?? "\(n)"
    return taal == "en" ? "\(t) steps" : taal == "de" ? "\(t) Schritte" : "\(t) stappen"
  }
}

// MARK: laden

@MainActor final class StartLader: ObservableObject {
  static let gedeeld = StartLader()
  @Published private(set) var g = StartGegevens()
  @Published private(set) var geladen = false
  private var weerVan: (vak: String, tijd: Date, weer: StartWeer?)?
  /// Het merk en de voorwaarden van Apple Weer, één keer opgehaald zodra er weer te tonen is.
  @Published private(set) var weerBron: StartWeerBron?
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

    // Agenda en Herinneringen: alleen lezen, alleen als je ze al gaf. EventKit buiten de main thread.
    let agendaMag = KoppelSchakel.aan("agenda") && EKEventStore.authorizationStatus(for: .event) == .fullAccess
    let herinnerMag = KoppelSchakel.aan("herinneringen") && EKEventStore.authorizationStatus(for: .reminder) == .fullAccess
    n.agendaMag = agendaMag
    if agendaMag {
      let van = n.avond ? dag : nu
      n.afspraken = await Task.detached(priority: .userInitiated) {
        Proactief.afspraken(van: van, tot: eindDag)
          .filter { $0.endDate > van }
          .sorted { ($0.isAllDay ? 0 : 1, $0.startDate) < ($1.isAllDay ? 0 : 1, $1.startDate) }
          .map { e in
            let c = e.calendar?.cgColor.flatMap { UIColor(cgColor: $0) }
            var r: CGFloat = 0, gr: CGFloat = 0.48, b: CGFloat = 1, a: CGFloat = 1
            c?.getRed(&r, green: &gr, blue: &b, alpha: &a)
            let hex = UInt32(r * 255) << 16 | UInt32(gr * 255) << 8 | UInt32(b * 255)
            return StartAfspraak(titel: e.title ?? "", begin: e.startDate, eind: e.endDate, heleDag: e.isAllDay, kleur: hex)
          }
      }.value
      // Vandaag: een afspraak die de hele dag duurt telt niet als "volgende"; die komt pas als er verder niets is.
      if !n.avond { let echte = n.afspraken.filter { !$0.heleDag }; if !echte.isEmpty { n.afspraken = echte } }
    }
    if n.avond, herinnerMag {
      n.herinneringen = await Proactief.herinneringen(tot: eindDag).map(\.titel)
    }
    // Eerst wat er is laten zien (agenda gaat snel), daarna weer en brief.
    if let w = weerVan, w.vak == StartRegels.vak(nu) { n.weer = w.weer } else { n.weer = g.weer }
    n.brief = g.brief
    n.gezondheid = g.gezondheid
    n.vlucht = reisVlucht(nu: nu)
    n.trein = reisTrein(nu: nu)
    n.pakketten = pakketten(nu: nu)
    n.mail = MailBron.ergensAan ? g.mail : nil
    let locatie = CLLocationManager().authorizationStatus
    n.weerVraag = KoppelSchakel.aan("weer") && locatie == .notDetermined
    let weerMag = KoppelSchakel.aan("weer") && (locatie == .authorizedWhenInUse || locatie == .authorizedAlways)
    if !weerMag { n.weer = nil }
#if MELO_GEZONDHEID
    // Niet de eigen vlag "gevraagd" (12 nov: die stond nog aan uit oktober, terwijl de toestemming na de bouwen zonder
    // HealthKit weg was): HealthKit zelf zegt of het blad van iOS nog moet komen.
    let gezondheidAan = KoppelSchakel.aan("gezondheid") && Gezondheid.kan
    n.gezondheidVraag = gezondheidAan ? await Gezondheid.moetVragen() : false
    if !gezondheidAan || n.gezondheidVraag { n.gezondheid = nil }
    n.gezondheidUit = gezondheidAan && !n.gezondheidVraag && g.gezondheidUit
#endif
    StartDiag.noteer("locatie \(locatie.rawValue), weer-koppeling \(KoppelSchakel.aan("weer")), gezondheid-vraag \(n.gezondheidVraag)")
    g = n; geladen = true

    n.brief = await brief(nu: nu)
    g.brief = n.brief
    g.mail = await mail(nu: nu)
#if MELO_GEZONDHEID
    if gezondheidAan, !n.gezondheidVraag {
      g.gezondheid = await gezondheid(nu: nu)
      g.gezondheidUit = g.gezondheid == nil ? await gezondheidLijktUit() : false
    }
#endif
    if weerMag {
      // Een mislukte poging (nil) wordt niet onthouden: de volgende keer stil opnieuw.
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
#if DEBUG
    // Winkel-screenshots (13 nov, 1.2): -schermafdruk vult het startscherm met verzonnen gegevens, in de simulator. Nooit
    // echte gegevens: geen Agenda, geen Gezondheid, geen plek. Alleen in een Debug-bouw.
    if Proef.args.contains("-schermafdruk") { g = StartSchermafdruk.gegevens(nu: nu); geladen = true }
#endif
  }

  /// Tik op de lege weerkaart: Melo's blad (Doorgaan), dan de vraag van iOS (Koppelingen.hier), dan het weer.
  /// Tik op de lege agendakaart (scherm zonder chat): Melo's blad (Doorgaan), dan het blad van iOS, dan je afspraken.
  /// Geweigerd: de kaart is weg en Melo vraagt het niet opnieuw (iOS vraagt maar één keer).
  func vraagAgenda() async {
    if await Voorvraag.mag(.agenda) { _ = try? await EKEventStore().requestFullAccessToEvents() }
    while bezig { try? await Task.sleep(for: .milliseconds(100)) }
    await laad()
  }

  func vraagWeer() async {
    _ = await Koppelingen.hier()
    weerVan = nil
    while bezig { try? await Task.sleep(for: .milliseconds(100)) }
    await laad()
  }

#if MELO_GEZONDHEID
  /// Tik op de lege Gezondheid-kaart: Melo's blad (Doorgaan), dan het blad van iOS, dan slaap en stappen.
  func vraagGezondheid() async {
    _ = await Gezondheid.toestemming()
    while bezig { try? await Task.sleep(for: .milliseconds(100)) }
    await laad()
  }

  /// Slaap van afgelopen nacht (de nacht waarin je vandaag wakker werd) en stappen van vandaag (12 nov: een iPhone telt altijd
  /// stappen; gisteren gaf bij de maker niets). Nil als er niets is: dan geen rij (iOS zegt niet of je lezen weigerde).
  private func gezondheid(nu: Date) async -> StartGezondheid? {
    let k = Calendar.current, vandaag = k.startOfDay(for: nu)
    var fout: [String] = []
    var slaap: Int?, stappen: Int?
    do { slaap = try await Gezondheid.slaap(dagen: 1).last { k.isDate($0.dag, inSameDayAs: vandaag) }?.minuten } catch { fout.append("slaap: \(error)") }
    do { stappen = try await Gezondheid.stappen(dagen: 1).first { k.isDate($0.dag, inSameDayAs: vandaag) }?.stappen } catch { fout.append("stappen: \(error)") }
    StartDiag.noteer("gezondheid: slaap \(slaap.map { _ in "ja" } ?? "nee"), stappen \(stappen.map { $0 > 0 ? "ja" : "0" } ?? "nee") \(fout.joined(separator: "; "))")
    let r = StartGezondheid(slaapMinuten: (slaap ?? 0) > 0 ? slaap : nil, stappenVandaag: (stappen ?? 0) > 0 ? stappen : nil)
    return r.slaapMinuten == nil && r.stappenVandaag == nil ? nil : r
  }

  /// Staat lezen uit? iOS zegt het niet; zonder één stap in een hele week (een iPhone telt altijd stappen) bijna zeker wel.
  /// Vroeg op de dag zijn 0 stappen vandaag gewoon: dan geen "Zet aan" maar niets.
  private func gezondheidLijktUit() async -> Bool {
    let week = (try? await Gezondheid.stappen(dagen: 7)) ?? []
    return week.map(\.stappen).reduce(0, +) == 0
  }
#endif

  // MARK: reizen, mail en pakketten

  private func reisVlucht(nu: Date) -> StartVlucht? {
    let v = VluchtVolgen.gedeeld
    v.herlaadAlsNodig()
    return StartRegels.vlucht(v.lijst.map(\.stand), nu: nu)
  }

  private func reisTrein(nu: Date) -> StartTrein? {
    guard let w = TreinWacht.gevolgd else { return nil }
    let r = w.laatst
    let t = StartTrein(van: r.vanStation.isEmpty ? w.rit.vanStation : r.vanStation, naar: r.naarStation.isEmpty ? w.rit.naarStation : r.naarStation,
                       vertrekGepland: w.rit.van, vertraging: r.vertraging, spoor: r.spoor, vervalt: r.vervalt,
                       afwijking: r.afwijking, gaan: w.gaan, vervoerder: Vervoerder.van(r).naam,
                       soort: StartRegels.treinSoort(r.treinen))
    return StartRegels.trein(t, nu: nu)
  }

  private func pakketten(nu: Date) -> StartPakketten? {
    guard KoppelSchakel.aan(Pakketten.schakel) else { return nil }
    let recent = Pakketten.gedeeld.lijst.reversed()
      .filter { nu.timeIntervalSince($0.sinds) < 7 * 86400 && !StartRegels.bezorgd($0.status) }
    // Met een status (DHL live) eerst: die zegt wanneer hij komt. Verder de nieuwste eerst.
    let open = recent.filter { $0.status != nil } + recent.filter { $0.status == nil }
    guard !open.isEmpty else { return nil }
    return StartPakketten(rijen: open.map { p in
      StartPakketRij(titel: p.link != nil ? (p.naam ?? p.vervoerder.naam) : p.code, vervoerder: p.vervoerder.rawValue, status: p.status)
    })
  }

  /// Mail die op je antwoord wacht, uit elke mailbox die aan staat. Hooguit eens per 10 minuten; mislukt het, dan blijft
  /// de vorige stand staan (of geen kaart).
  private var mailVan: (tijd: Date, mail: StartMail?)?
  private func mail(nu: Date) async -> StartMail? {
    let bronnen = MailBron.allCases.filter { $0.dienst.aan }
    guard !bronnen.isEmpty else { mailVan = nil; return nil }
    if let m = mailVan, nu.timeIntervalSince(m.tijd) < 10 * 60 { return m.mail }
    var alle: [(MailBron, Outlook.Mail)] = []
    var gelukt = false
    for b in bronnen {
      guard let lijst = try? await b.opvolgen(nu: nu) else { StartDiag.noteer("mail \(b.rawValue): mislukt"); continue }
      gelukt = true
      alle += lijst.filter { nu.timeIntervalSince($0.datum) < 7 * 86400 }.map { (b, $0) }
    }
    guard gelukt else { return mailVan?.mail ?? g.mail }
    alle.sort { $0.1.datum > $1.1.datum }
    let m: StartMail? = alle.isEmpty ? nil : StartMail(
      bron: Set(alle.map(\.0)).count == 1 ? alle[0].0.rawValue : nil, aantal: alle.count,
      rijen: alle.prefix(2).map { StartMailRij(van: $0.1.van, onderwerp: $0.1.onderwerp, datum: $0.1.datum) })
    mailVan = (nu, m)
    return m
  }

  /// De brief uit Mijn papieren met de eerste termijn. De teksten haalt de main thread (SQLite van Papieren), het lezen niet.
  private func brief(nu: Date) async -> StartBrief? {
    let p = Papieren.gedeeld
    if p.lijst.isEmpty { p.laad() }
    guard !p.lijst.isEmpty else { return nil }
    let stukken = p.lijst.prefix(25).map { (naam: $0.naam, tekst: p.tekst(van: $0.id)) }
    return await Task.detached(priority: .utility) { StartRegels.dringendste(stukken, nu: nu) }.value
  }

  /// Het weer waar je bent. Alleen met een plek die iOS al weet (Locatie gaf je eerder): het startscherm vraagt er nooit om.
  private func weer(nu: Date, morgen: Bool) async -> StartWeer? {
    // Geen recente plek (iOS bewaart hem maar een tijdje, en de dagstart staat vaak uit): als je Locatie al gaf, één keer
    // nu vragen waar je bent. Zonder die toestemming niets: het startscherm vraagt er nooit om.
    // 17 nov ("hij moet accurater zijn"): eerst waar je nu bent. Een plek van uren oud (of de bewaarde van de dagstart,
    // tot 2 dagen oud en op 1 km afgerond) gaf het weer van een andere plek. Die alleen nog als iOS je plek nu niet geeft.
    let s = CLLocationManager().authorizationStatus
    var plek: CLLocation?
    var bewaard = false
    if s == .authorizedWhenInUse || s == .authorizedAlways {
      if let l = CLLocationManager().location, Date().timeIntervalSince(l.timestamp) < 15 * 60 { plek = l }
      else { plek = await Koppelingen.hier() }
    }
    if plek == nil { plek = Proactief.plek(); bewaard = plek != nil }
    guard let plek else { StartDiag.noteer("weer: geen plek (locatie \(s.rawValue))"); return nil }
    // Ook per minuut (Nederland wel): dan klopt "Regen tot" op de minuut in plaats van op het hele uur.
    let w: (CurrentWeather, Forecast<MinuteWeather>?, Forecast<HourWeather>, Forecast<DayWeather>)
    do { w = try await WeatherService.shared.weather(for: plek, including: .current, .minute, .hourly, .daily) }
    catch {
      StartDiag.noteer("weer: Apple Weer fout (plek \(bewaard ? "bewaard" : "nu")): \(error) | \(String(reflecting: error))")
      // Eén keer opnieuw na een korte pauze (het netwerk is bij het openen van de app soms nog niet klaar).
      try? await Task.sleep(for: .seconds(2))
      guard let w2 = try? await WeatherService.shared.weather(for: plek, including: .current, .minute, .hourly, .daily) else { return nil }
      w = w2
    }
    StartDiag.noteer("weer: gelukt (plek \(bewaard ? "bewaard" : "nu"), minuten \(w.1 != nil ? "ja" : "nee"))")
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
    // Zonder minuten: regent het nu (zegt Apple), dan telt het lopende uur als nat.
    let nuNat = huidig.precipitationIntensity.value > 0 || [.rain, .heavyRain, .drizzle, .sunShowers].contains(huidig.condition)
    if m == nil, nuNat, let i = u.firstIndex(where: { $0.tijd <= nu && $0.tijd.addingTimeInterval(3600) > nu }) { u[i].regen = max(u[i].regen, 0.5) }
    let bui = RegenTijd.bui(nu: nu, minuten: m, uren: u)
    let soort = Weer.soort(huidig.condition)
    let regel = RegenTijd.kaartRegel(bui, nu: nu, soort: soort)
    StartDiag.noteer("weer: \(regel.lang)")
    return StartWeer(plaats: plaats, temp: c(huidig.temperature), hoog: vandaag.map { c($0.highTemperature) } ?? c(huidig.temperature),
                     laag: vandaag.map { c($0.lowTemperature) } ?? c(huidig.temperature), symbool: huidig.symbolName,
                     regel: regel.lang, advies: nil, soort: soort, nacht: !huidig.isDaylight, regelKort: regel.kort)
  }

  /// De naam van de plaats ("Utrecht"), per afgeronde plek onthouden.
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

/// Bovenin een leeg gesprek: datum, groet, widgets. `vraag` stuurt een vraag naar Melo.
struct StartScherm: View {
  let naam: String
  /// Eerste start: geen eigen voorstellen meer hier (23 nov, bord "Startscherm"); die staan in Je ochtend.
  var eersteStart = false
  let vraag: (String) -> Void
  @ObservedObject private var lader = StartLader.gedeeld
  @Environment(\.scenePhase) private var fase
  @State private var vak = StartRegels.vak(Date())
  @State private var dagOpen = false
  @Namespace private var groei
  /// Kaarten die je weghaalde (lang drukken, of Instellingen › Beginscherm): hun regel staat ook niet op de kaart.
  @AppStorage(StartKaart.sleutel) private var verborgenTekst = ""

  var body: some View {
    let g = lader.g
    let dag = StartRegels.dag(g, verborgen: StartKaart.verborgen(verborgenTekst))
    VStack(alignment: .leading, spacing: Ruimte.sectie) {
      // De datum terug boven de groet (bord "Startscherm", 23 nov; 12 nov was hij weg).
      StartGroet(datum: StartRegels.datum(g.nu), groet: StartRegels.groet(naam, nu: g.nu)).binnenkomen(0)
      Group {
        VStack(alignment: .leading, spacing: Ruimte.bij) {
          Button { StartWidgetTip().invalidate(reason: .actionPerformed); dagOpen = true } label: { StartDagKaart(dag: dag) }
            .buttonStyle(KaalKnop())
            .groeiBron("startDag", in: groei, hoek: 16)
            .accessibilityHint(L("Opent je dag", "Opens your day", "Öffnet deinen Tag"))
          // Apple Weer moet erbij staan zodra er weer op de kaart staat.
          if dag.regels.contains(where: \.isWeer) { WeerMerk(bron: lader.weerBron) }
          BeurtTipView(tip: StartWidgetTip(), boven: 8)
          if g.avond { BeurtTipView(tip: AvondTip(), boven: 8) }
        }
        .binnenkomen(1)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .animation(Beweging.groei, value: g)
    .task(id: vak) { await lader.laad() }
    .onChange(of: g.avond, initial: true) { _, a in MeloTips.avondScherm = a }
    // Om 05:00, 12:00, 18:00 en middernacht een ander vak: opnieuw laden.
    .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { nu in
      let v = StartRegels.vak(nu); if v != vak { vak = v }
    }
    .onChange(of: fase) { _, f in if f == .active { Task { await lader.laad() } } }
    .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged).debounce(for: .seconds(1), scheduler: RunLoop.main)) { _ in
      Task { await lader.laad() }
    }
    .sheet(isPresented: $dagOpen) {
      JeOchtendScherm(titel: dag.titel, dag: g.avond ? Calendar.current.date(byAdding: .day, value: 1, to: g.nu) : nil) { v in dagOpen = false; vraag(v) }
        .presentationDragIndicator(.visible).groeitUit("startDag", in: groei)
    }
  }
}

extension StartRegels {
  /// De ene kaart (App/StartDag.swift) uit alles wat het startscherm weet.
  static func dag(_ g: StartGegevens, verborgen: Set<String>) -> StartDag {
    func toon(_ k: StartKaart) -> Bool { !verborgen.contains(k.rawValue) }
    var d = StartDag(nu: g.nu, avond: g.avond)
    if toon(.agenda) { d.agendaMag = g.agendaMag; d.afspraken = g.afspraken.map { .init(titel: $0.titel, begin: $0.begin, heleDag: $0.heleDag) } }
    if toon(.brief), !g.avond, let b = g.brief { d.brief = .init(naam: b.naam, bedrag: b.bedrag, uiterlijk: b.uiterlijk) }
    if toon(.vlucht), let v = g.vlucht, let t = v.vertrek, v.stand.fase != .geannuleerd { d.reis = .init(tekst: "\(v.stand.nummer.naam) · \(vluchtStatus(v.stand))", tijd: t) }
    else if toon(.trein), let t = g.trein { d.reis = .init(tekst: L("Trein naar \(t.naar)", "Train to \(t.naar)", "Zug nach \(t.naar)") + (t.spoor.isEmpty ? "" : " · " + L("spoor \(t.spoor)", "platform \(t.spoor)", "Gleis \(t.spoor)")), tijd: t.vertrek, vlucht: false) }
    if toon(.mail), let m = g.mail { d.mails = m.aantal }
    if toon(.pakketten), let p = g.pakketten?.rijen.first { d.pakket = p.titel == p.vervoerder ? p.vervoerder : "\(p.vervoerder) · \(p.titel)" }
    if toon(.weer), let w = g.weer { d.weer = (w.symbool, "\(w.temp)° · \(w.regelKort ?? w.regel)") }
    if toon(.gezondheid), let m = g.gezondheid?.slaapMinuten { d.slaap = slaap(m, taal: MeloTaal.nu.rawValue) }
    return d
  }
}

/// Wat niet op de ene kaart past en niet al in Je ochtend staat (23 nov): reizen, Gezondheid, weer aanzetten, herinneringen van
/// morgen, de brief en Melo stelt voor. Dezelfde kaartjes als eerst op het startscherm, onderaan Je ochtend.
struct StartMeer: View {
  let vraag: (String) -> Void
  @ObservedObject private var lader = StartLader.gedeeld
  @Environment(\.openURL) private var open
  @AppStorage(StartKaart.sleutel) private var verborgenTekst = ""
  private func toon(_ k: StartKaart) -> Bool { !StartKaart.verborgen(verborgenTekst).contains(k.rawValue) }

  var body: some View {
    let g = lader.g
    VStack(alignment: .leading, spacing: Ruimte.sectie) {
      if agendaVraag(g) { AgendaVraagWidget().frame(maxWidth: .infinity).onTapGesture { Task { await lader.vraagAgenda() } } }
      if heeftWidgets(g) { widgets(g) }
      MeloStelt(vraag: vraag)
    }
    .task { await lader.laad(); await MeloSteltLader.gedeeld.laad(max: 3) }
  }
  /// iOS vroeg nog nooit om Agenda: de lege kaart, één tik vraagt het.
  private func agendaVraag(_ g: StartGegevens) -> Bool { toon(.agenda) && !g.agendaMag && KoppelSchakel.aan("agenda") && EKEventStore.authorizationStatus(for: .event) == .notDetermined }

  private func heeftWidgets(_ g: StartGegevens) -> Bool {
    !kleine(g).isEmpty || (toon(.weer) && g.avond && g.weer != nil) || (toon(.brief) && !g.avond && g.brief != nil)
      || (toon(.gezondheid) && (g.gezondheid != nil || g.gezondheidVraag || g.gezondheidUit))
      || (toon(.vlucht) && g.vlucht != nil) || (toon(.trein) && g.trein != nil)
  }

  /// De kleine widgets, twee naast elkaar, in deze volgorde. Gezondheid is een lange rij eronder (12 nov: "onderste moet
  /// dan gwn een lange zijn").
  private enum Klein: Hashable { case agenda, herinneringen, weer, weerVraag, mail, pakketten }
  private func kleine(_ g: StartGegevens) -> [Klein] {
    var r: [Klein] = []
    if toon(.herinneringen), g.avond && !(g.herinneringen ?? []).isEmpty { r.append(.herinneringen) }
    if toon(.weer) { if g.weerVraag { r.append(.weerVraag) } }
    return r
  }

  private func kaart(_ k: Klein) -> StartKaart {
    switch k {
    case .agenda: .agenda
    case .herinneringen: .herinneringen
    case .weer, .weerVraag: .weer
    case .mail: .mail
    case .pakketten: .pakketten
    }
  }

  /// Een tik op een widget: de widgettip heeft zijn werk gedaan, en Melo krijgt de vraag.
  private func vraagMelo(_ v: String) {
    StartWidgetTip().invalidate(reason: .actionPerformed)
    vraag(v)
  }

  @ViewBuilder private func klein(_ k: Klein, _ g: StartGegevens) -> some View {
    switch k {
    case .agenda: AgendaWidget(g: g).onTapGesture { vraagMelo(g.avond ? L("Wat staat er morgen in mijn agenda?", "What’s in my calendar tomorrow?", "Was steht morgen in meinem Kalender?") : L("Wat staat er vandaag nog in mijn agenda?", "What’s left in my calendar today?", "Was steht heute noch in meinem Kalender?")) }
    case .herinneringen: HerinneringenWidget(titels: g.herinneringen ?? []).onTapGesture { vraagMelo(L("Welke herinneringen heb ik voor morgen?", "Which reminders do I have for tomorrow?", "Welche Erinnerungen habe ich für morgen?")) }
    case .weer:
      if let w = g.weer { WeerWidget(w: w, bron: lader.weerBron).onTapGesture { vraagMelo(L("Wat voor weer wordt het vandaag?", "What’s the weather like today?", "Wie wird das Wetter heute?")) } }
    case .weerVraag:
      // Alleen als iOS nog nooit om Locatie vroeg. Eén tik: Melo's blad (Doorgaan), de vraag van iOS, daarna het weer.
      WeerVraagWidget().onTapGesture { Task { await lader.vraagWeer() } }
    case .mail:
      if let m = g.mail { MailWidget(m: m).onTapGesture { vraagMelo(L("Welke mails wachten nog op mijn antwoord?", "Which emails are still waiting for my reply?", "Welche E-Mails warten noch auf meine Antwort?")) } }
    case .pakketten:
      if let p = g.pakketten { PakketWidget(p: p).onTapGesture { vraagMelo(L("Waar zijn mijn pakketten?", "Where are my parcels?", "Wo sind meine Pakete?")) } }
    }
  }

  @ViewBuilder private func widgets(_ g: StartGegevens) -> some View {
    let lijst = kleine(g)
    let rijen = stride(from: 0, to: lijst.count, by: 2).map { Array(lijst[$0..<min($0 + 2, lijst.count)]) }
    VStack(spacing: Ruimte.groep) {
      // Reizen eerst: die hebben haast (14 nov, mockup).
      if toon(.vlucht), let v = g.vlucht {
        VluchtRij(v: v, nu: g.nu).startWeghalen(.vlucht).onTapGesture { vraagMelo(L("Is mijn vlucht \(v.stand.nummer.naam) op tijd?", "Is my flight \(v.stand.nummer.naam) on time?", "Ist mein Flug \(v.stand.nummer.naam) pünktlich?")) }
      }
      if toon(.trein), let t = g.trein {
        TreinRij(t: t).startWeghalen(.trein).onTapGesture { vraagMelo(L("Rijdt mijn trein naar \(t.naar) op tijd?", "Is my train to \(t.naar) on time?", "Fährt mein Zug nach \(t.naar) pünktlich?")) }
      }
      // Oneven: de laatste over de hele breedte (12 nov: "niet clean dit", geen halve kaart met leegte ernaast).
      ForEach(rijen, id: \.self) { rij in
        HStack(spacing: Ruimte.groep) {
          ForEach(rij, id: \.self) { k in klein(k, g).frame(maxWidth: .infinity).startWeghalen(kaart(k)) }
        }
        .fixedSize(horizontal: false, vertical: true)
      }
      if !toon(.gezondheid) {
      } else if let h = g.gezondheid {
        GezondheidRij(h: h).startWeghalen(.gezondheid).onTapGesture { vraagMelo(L("Hoe heb ik geslapen en hoeveel heb ik bewogen?", "How did I sleep and how much did I move?", "Wie habe ich geschlafen und wie viel habe ich mich bewegt?")) }
      } else if g.gezondheidVraag {
#if MELO_GEZONDHEID
        GezondheidVraagRij(regel: L("Tik voor je slaap en stappen", "Tap for your sleep and steps", "Tippe für Schlaf und Schritte"))
          .onTapGesture { Task { await lader.vraagGezondheid() } }
#endif
      } else if g.gezondheidUit {
        // iOS vraagt het maar één keer; aanzetten gaat via Instellingen › Melo › Gezondheid.
        GezondheidVraagRij(regel: L("Zet slaap en stappen aan", "Turn on sleep and steps", "Schlaf und Schritte einschalten"))
          .accessibilityIdentifier("widgetGezondheidUit")
          .onTapGesture { if let u = URL(string: UIApplication.openSettingsURLString) { open(u) } }
      }
      if toon(.weer), g.avond, let w = g.weer {
        WeerMorgenRij(w: w, bron: lader.weerBron).startWeghalen(.weer).onTapGesture { vraagMelo(L("Wat voor weer wordt het morgen?", "What’s the weather like tomorrow?", "Wie wird das Wetter morgen?")) }
      }
      if toon(.brief), !g.avond, let b = g.brief {
        BriefRij(b: b, nu: g.nu) { vraagMelo(L("Wat moet ik met „\(b.naam)” doen, en vóór wanneer?", "What do I need to do with “\(b.naam)”, and by when?", "Was muss ich mit „\(b.naam)“ tun, und bis wann?")) }
          .startWeghalen(.brief)
      }
    }
  }
}

// MARK: zonder chat

/// Je dag op een iPhone waar chatten niet kan (Chat.protect, 17 nov 2026, de maker koos B in de mockup
/// /mnt/project-files/geen-chat-scherm/mockup.html). Alleen Agenda en Weer: die werken zonder AI. Alleen lezen, en een tik
/// opent de app zelf, niet de chat. Nog geen toestemming: dezelfde lege kaart als op het startscherm ("Tik voor…").
/// Niets te tonen: niets, ook geen kopje.
struct VandaagZonderChat: View {
  @ObservedObject private var lader = StartLader.gedeeld
  @Environment(\.scenePhase) private var fase
  @Environment(\.openURL) private var open

  private enum Tegel: Hashable { case agenda, agendaVraag, weer, weerVraag }
  private func tegels(_ g: StartGegevens) -> [Tegel] {
    var r: [Tegel] = []
    if g.agendaMag && !g.afspraken.isEmpty { r.append(.agenda) }
    else if KoppelSchakel.aan("agenda") && EKEventStore.authorizationStatus(for: .event) == .notDetermined { r.append(.agendaVraag) }
    // 's Avonds is het weer dat van morgen; dat hoort bij "Morgen", net als de agenda.
    if g.weerVraag { r.append(.weerVraag) } else if g.weer != nil { r.append(.weer) }
    return r
  }

  var body: some View {
    let g = lader.g
    let lijst = tegels(g)
    VStack(alignment: .leading, spacing: Ruimte.bij) {
      if !lijst.isEmpty {
        Text(g.avond ? L("Morgen", "Tomorrow", "Morgen") : L("Vandaag", "Today", "Heute"))
          .font(.system(size: meeschalend(13), weight: .semibold)).foregroundStyle(.secondary)
          .accessibilityAddTraits(.isHeader)
          .padding(.leading, Ruimte.tegen).padding(.top, Ruimte.sectie)
        HStack(spacing: Ruimte.groep) {
          ForEach(lijst, id: \.self) { t in tegel(t, g).frame(maxWidth: .infinity) }
        }
        .fixedSize(horizontal: false, vertical: true)
      }
    }
    .animation(Beweging.groei, value: g)
    .task { await lader.laad() }
    .onChange(of: fase) { _, f in if f == .active { Task { await lader.laad() } } }
    .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged).debounce(for: .seconds(1), scheduler: RunLoop.main)) { _ in
      Task { await lader.laad() }
    }
  }

  @ViewBuilder private func tegel(_ t: Tegel, _ g: StartGegevens) -> some View {
    switch t {
    case .agenda:
      AgendaWidget(g: g, hint: L("Opent Agenda", "Opens Calendar", "Öffnet Kalender"))
        .onTapGesture { openApp("calshow:\(Int(g.nu.timeIntervalSinceReferenceDate))") }
    case .agendaVraag:
      AgendaVraagWidget().onTapGesture { Task { await lader.vraagAgenda() } }
    case .weer:
      if let w = g.weer { WeerWidget(w: w, bron: lader.weerBron, hint: L("Opent Weer", "Opens Weather", "Öffnet Wetter")).onTapGesture { openApp("weather://") } }
    case .weerVraag:
      WeerVraagWidget().onTapGesture { Task { await lader.vraagWeer() } }
    }
  }

  private func openApp(_ s: String) { if let u = URL(string: s) { open(u) } }
}

/// De lege agendakaart (scherm zonder chat): iOS vroeg nog nooit om Agenda. Het kopje en één korte regel.
private struct AgendaVraagWidget: View {
  var body: some View {
    WidgetKaart {
      AppLabel(naam: L("Agenda", "Calendar", "Kalender")) { KalenderIcoon(datum: Date()) }
      Spacer(minLength: 0)
      Text(L("Tik voor je agenda", "Tap for your calendar", "Tippe für deinen Kalender"))
        .font(.system(size: meeschalend(14), weight: .semibold)).lineLimit(2)
    }
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(.isButton)
    .accessibilityIdentifier("widgetAgendaVraag")
  }
}

// MARK: widgets

/// Het kopje van een widget: klein app-icoon en de naam van de app.
private struct AppLabel<Icoon: View>: View {
  let naam: String
  var licht = false
  @ViewBuilder let icoon: Icoon
  var body: some View {
    HStack(spacing: Ruimte.tegen) {
      icoon.frame(width: 20, height: 20)
        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(Color.black.opacity(0.12), lineWidth: 0.5))
      Text(naam).font(.system(size: meeschalend(11.5), weight: .semibold)).foregroundStyle(licht ? AnyShapeStyle(.white.opacity(0.85)) : AnyShapeStyle(.secondary))
    }
    .accessibilityHidden(true)
  }
}

/// Het icoon van Agenda: wit, de dag in rood erboven en het nummer eronder.
struct KalenderIcoon: View {
  let datum: Date
  var grootte: CGFloat = 20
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
  var achtergrond: AnyShapeStyle = AnyShapeStyle(StartKleur.kaart)
  @ViewBuilder let inhoud: Inhoud
  var body: some View {
    VStack(alignment: .leading, spacing: Ruimte.bij) { inhoud }
      .padding(.horizontal, Ruimte.groep).padding(.vertical, Ruimte.groep)
      // 17 nov ("dit is niet goed"): de hoogte was vast 164, en wat niet paste liep over de rand naar de kaart eronder.
      // Nu minstens 164 en groeit mee (grote tekst); twee kaarten naast elkaar blijven even hoog (rij met fixedSize).
      .frame(maxWidth: .infinity, minHeight: 164, maxHeight: .infinity, alignment: .topLeading)
      .background(achtergrond, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
      .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(StartKleur.lijn, lineWidth: 0.5))
      .shadow(color: .black.opacity(0.05), radius: 12, y: 8)
      .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
  }
}

private struct AgendaWidget: View {
  let g: StartGegevens
  /// Zonder chat (VandaagZonderChat) opent een tik Agenda zelf.
  var hint = L("Vraagt Melo naar je agenda", "Asks Melo about your calendar", "Fragt Melo nach deinem Kalender")
  var body: some View {
    let toon = g.avond ? Calendar.current.date(byAdding: .day, value: 1, to: g.nu)! : g.nu
    let f = DateFormatter()
    let _ = { f.locale = MeloTaal.nu.locale; f.setLocalizedDateFormatFromTemplate("EEEE") }()
    WidgetKaart {
      AppLabel(naam: L("Agenda", "Calendar", "Kalender")) { KalenderIcoon(datum: toon) }
      Text(g.avond ? L("Morgen", "Tomorrow", "Morgen") : f.string(from: toon))
        .font(.system(size: meeschalend(12), weight: .bold)).tracking(0.4).textCase(.uppercase).foregroundStyle(StartKleur.rood).padding(.top, Ruimte.tegen)
      Text("\(Calendar.current.component(.day, from: toon))").font(.system(size: meeschalend(32), weight: .light)).tracking(-1)
      Spacer(minLength: 0)
      if let a = g.afspraken.first {
        HStack(spacing: Ruimte.bij) {
          RoundedRectangle(cornerRadius: 2).fill(Color(hex: a.kleur)).frame(width: 3.5)
          VStack(alignment: .leading, spacing: Ruimte.tegen) {
            Text(a.titel).font(.system(size: meeschalend(14), weight: .semibold)).lineLimit(1)
            Text(StartRegels.wanneer(a, nu: g.nu, morgen: g.avond)).font(.system(size: meeschalend(12))).foregroundStyle(.secondary).lineLimit(1)
          }
        }
        .fixedSize(horizontal: false, vertical: true)
      }
    }
    .accessibilityElement(children: .combine)
    .accessibilityHint(hint)
    .accessibilityAddTraits(.isButton)
    .accessibilityIdentifier("widgetAgenda")
  }
}

private struct WeerIcoon: View {
  var body: some View {
    LinearGradient(colors: [Color(hex: 0x3D8FF0), Color(hex: 0x6FB6FF)], startPoint: .top, endPoint: .bottom)
      .overlay(Image(systemName: "cloud.sun.fill").symbolRenderingMode(.multicolor).font(.system(size: meeschalend(11, tot: 1.3))))
  }
}

private struct WeerWidget: View {
  let w: StartWeer
  let bron: StartWeerBron?
  /// Zonder chat (VandaagZonderChat) opent een tik Weer zelf.
  var hint = L("Vraagt Melo naar het weer", "Asks Melo about the weather", "Fragt Melo nach dem Wetter")
  var body: some View {
    let lucht = w.nacht ? [Color(hex: 0x0F1C3D), Color(hex: 0x2A3B6B)] : [Color(hex: 0x2F7FE0), Color(hex: 0x5AA6F2)]
    WidgetKaart(achtergrond: AnyShapeStyle(LinearGradient(colors: lucht, startPoint: .top, endPoint: .bottom))) {
      AppLabel(naam: L("Weer", "Weather", "Wetter"), licht: true) { WeerIcoon() }
      // 17 nov: vier rijen in plaats van vijf (de plaats staat nu onderaan bij H en L), zodat alles binnen de kaart past.
      HStack(alignment: .center) {
        Text("\(w.temp)°").font(.system(size: meeschalend(42), weight: .light)).tracking(-1.5)
        Spacer(minLength: 0)
        Image(systemName: w.symbool).symbolRenderingMode(.multicolor).font(.system(size: meeschalend(28, tot: 1.3)))
      }
      Spacer(minLength: 0)
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        // Smalle kaart: zonder "nog 5 uur" ("Regen tot 15:00"), nooit afgekapt.
        ViewThatFits(in: .horizontal) {
          Text(w.regel).lineLimit(1)
          Text(w.regelKort ?? w.regel).lineLimit(1)
        }
        .font(.system(size: meeschalend(12.5), weight: .semibold))
        HStack(spacing: Ruimte.tegen) {
          if let p = w.plaats {
            Text(p).lineLimit(1)
            Image(systemName: "location.fill").font(.system(size: meeschalend(7, tot: 1.3)))
              .padding(.trailing, Ruimte.tegen)
          }
          Text(verbatim: L("H:\(w.hoog)° L:\(w.laag)°", "H:\(w.hoog)° L:\(w.laag)°", "H:\(w.hoog)° T:\(w.laag)°"))
            .lineLimit(1).fixedSize().layoutPriority(1)
        }
        .font(.system(size: meeschalend(12.5), weight: .medium)).opacity(0.85)
      }
    }
    .foregroundStyle(.white)
    .accessibilityElement(children: .combine)
    .accessibilityHint(hint)
    .accessibilityAddTraits(.isButton)
    .accessibilityIdentifier("widgetWeer")
    // Buiten het samengevoegde element: een eigen link voor VoiceOver, en een tik erop opent de voorwaarden, niet de vraag.
    .overlay(alignment: .topTrailing) { WeerMerk(bron: bron, opDonker: true).padding(.top, Ruimte.groep).padding(.trailing, Ruimte.groep) }
  }
}

/// " Weer" van Apple met een link naar de voorwaarden van WeatherKit (verplicht als je WeatherKit toont). Het merk komt van
/// Apple (WeatherService.attribution); zolang dat er niet is de tekst. `opDonker`: op de blauwe kaart altijd het lichte merk.
/// Ook in Je ochtend (App/JeOchtend.swift).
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
      .frame(height: 11)
      .padding(.vertical, 6).padding(.leading, 6)   // groter tikvlak
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(L("Apple Weer, voorwaarden", "Apple Weather, legal", "Apple Wetter, Rechtliches"))
    .accessibilityIdentifier("weerBron")
  }
  private func tekst(_ donker: Bool) -> some View {
    Text(verbatim: "\u{F8FF} Weather").font(.system(size: meeschalend(10, tot: 1.3), weight: .semibold))
      .foregroundStyle(donker ? AnyShapeStyle(.white.opacity(0.85)) : AnyShapeStyle(.secondary))
  }
}

/// De lege weerkaart: iOS vroeg nog nooit om Locatie. Rustig: dezelfde lucht, het kopje en één korte regel.
private struct WeerVraagWidget: View {
  var body: some View {
    WidgetKaart(achtergrond: AnyShapeStyle(LinearGradient(colors: [Color(hex: 0x2F7FE0), Color(hex: 0x5AA6F2)], startPoint: .top, endPoint: .bottom))) {
      AppLabel(naam: L("Weer", "Weather", "Wetter"), licht: true) { WeerIcoon() }
      Spacer(minLength: 0)
      Text(L("Tik voor het weer hier", "Tap for the weather here", "Tippe für das Wetter hier"))
        .font(.system(size: meeschalend(14), weight: .semibold)).lineLimit(2)
    }
    .foregroundStyle(.white)
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(.isButton)
    .accessibilityIdentifier("widgetWeerVraag")
  }
}

/// Het icoon van Gezondheid: wit met een rood hart (zoals ToestelTegel; geen nagemaakt icoon van Apple, 5.2.5).
private struct GezondheidIcoon: View {
  var body: some View {
    Color.white.overlay(Image(systemName: "heart.fill").font(.system(size: meeschalend(10, tot: 1.3), weight: .semibold)).foregroundStyle(Color(hex: 0xFF2D55)))
  }
}

/// Het grote hart links in de Gezondheid-rij.
private struct GezondheidTegel: View {
  var body: some View {
    Image(systemName: "heart.fill").font(.system(size: meeschalend(24, tot: 1.3))).foregroundStyle(Color(hex: 0xFF2D55))
      .frame(width: 56, height: 56)
      .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
      .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.black.opacity(0.08), lineWidth: 0.5))
      .accessibilityHidden(true)
  }
}

/// Slaap van afgelopen nacht en stappen van vandaag, over de hele breedte (zoals de brief en het weer van morgen).
private struct GezondheidRij: View {
  let h: StartGezondheid
  var body: some View {
    let taal = L("nl", "en", "de")
    BredeRij { GezondheidTegel() } rechts: {
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        AppLabel(naam: L("Gezondheid", "Health", "Health")) { GezondheidIcoon() }.padding(.bottom, Ruimte.tegen)
        if let m = h.slaapMinuten {
          Text(L("\(StartRegels.slaap(m, taal: taal)) geslapen", "Slept \(StartRegels.slaap(m, taal: taal))", "\(StartRegels.slaap(m, taal: taal)) geschlafen"))
            .font(.system(size: meeschalend(15.5), weight: .semibold)).tracking(-0.2).lineLimit(1)
        }
        if let s = h.stappenVandaag {
          Text(L("\(StartRegels.stappen(s, taal: taal)) vandaag", "\(StartRegels.stappen(s, taal: taal)) today", "\(StartRegels.stappen(s, taal: taal)) heute"))
            .font(.system(size: meeschalend(h.slaapMinuten == nil ? 15.5 : 13), weight: h.slaapMinuten == nil ? .semibold : .regular))
            .foregroundStyle(h.slaapMinuten == nil ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary)).lineLimit(1)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .accessibilityElement(children: .combine)
    .accessibilityHint(L("Vraagt Melo naar je slaap en stappen", "Asks Melo about your sleep and steps", "Fragt Melo nach deinem Schlaf und deinen Schritten"))
    .accessibilityAddTraits(.isButton)
    .accessibilityIdentifier("widgetGezondheid")
  }
}

/// De lege Gezondheid-rij: iOS moet nog om Gezondheid vragen. Eén korte regel.
private struct GezondheidVraagRij: View {
  let regel: String
  var body: some View {
    BredeRij { GezondheidTegel() } rechts: {
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        AppLabel(naam: L("Gezondheid", "Health", "Health")) { GezondheidIcoon() }.padding(.bottom, Ruimte.tegen)
        Text(regel).font(.system(size: meeschalend(15.5), weight: .semibold)).tracking(-0.2).lineLimit(1)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(.isButton)
    .accessibilityIdentifier("widgetGezondheidVraag")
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
              HStack(spacing: 2) { Circle().fill(Color(hex: UInt32(k))).frame(width: 4, height: 4); Capsule().fill(Color(hex: 0xC7C7CC)).frame(width: 8, height: 1.3) }
            }
          }
        }
      }
      Text("\(titels.count)").font(.system(size: meeschalend(28), weight: .light)).padding(.top, Ruimte.tegen)
      Text(L("open voor morgen", "open for tomorrow", "offen für morgen")).font(.system(size: meeschalend(12))).foregroundStyle(.secondary).padding(.top, -6)
      Spacer(minLength: 0)
      VStack(alignment: .leading, spacing: Ruimte.bij) {
        ForEach(Array(titels.prefix(2).enumerated()), id: \.offset) { i, t in
          HStack(spacing: Ruimte.bij) {
            Circle().strokeBorder(Color(hex: i == 0 ? 0xFF9500 : 0x007AFF), lineWidth: 1.6).frame(width: 17, height: 17)
            Text(t).font(.system(size: meeschalend(13.5), weight: .medium)).lineLimit(1)
          }
        }
      }
    }
    .accessibilityElement(children: .combine)
    .accessibilityHint(L("Vraagt Melo naar je herinneringen", "Asks Melo about your reminders", "Fragt Melo nach deinen Erinnerungen"))
    .accessibilityAddTraits(.isButton)
    .accessibilityIdentifier("widgetHerinneringen")
  }
}

/// Een rij over de hele breedte (brief, weer van morgen).
private struct BredeRij<Links: View, Rechts: View>: View {
  @ViewBuilder let links: Links
  @ViewBuilder let rechts: Rechts
  var body: some View {
    HStack(spacing: Ruimte.groep) { links; rechts }
      .padding(.horizontal, Ruimte.groep).padding(.vertical, Ruimte.groep)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(StartKleur.kaart, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
      .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(StartKleur.lijn, lineWidth: 0.5))
      .shadow(color: .black.opacity(0.05), radius: 12, y: 8)
      .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
  }
}

private struct BriefRij: View {
  let b: StartBrief
  let nu: Date
  let bekijk: () -> Void
  var body: some View {
    // 14 nov (de maker over het scheve papiertje en "Bekijk": "dit vind ik nog wel lelijk"): links een vakje met de dagen die
    // je nog hebt, in rood, dan de brief met bedrag en datum, rechts een pijltje. De hele kaart is de knop, zoals de rest.
    let dagen = max(0, Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: nu), to: Calendar.current.startOfDay(for: b.uiterlijk)).day ?? 0)
    BredeRij {
      VStack(spacing: Ruimte.tegen) {
        Text(dagen == 0 ? "!" : "\(dagen)").font(.system(size: meeschalend(24), weight: .semibold)).tracking(-0.5).monospacedDigit()
        Text(dagen == 0 ? L("vandaag", "today", "heute") : dagen == 1 ? L("dag", "day", "Tag") : L("dagen", "days", "Tage"))
          .font(.system(size: meeschalend(10), weight: .bold)).textCase(.uppercase).tracking(0.5)
      }
      .foregroundStyle(StartKleur.dyn(0xE5342A, 0xFF6B61))
      .frame(width: 56, height: 56)
      .background(StartKleur.dyn(0xFFF0EF, 0x3A1715), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
      .accessibilityHidden(true)
    } rechts: {
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        AppLabel(naam: L("Mijn papieren", "My papers", "Meine Unterlagen")) {
          LinearGradient(colors: [Color(hex: 0x43A7FF), Color(hex: 0x1A8CFF)], startPoint: .top, endPoint: .bottom)
            .overlay(Image(systemName: "folder.fill").font(.system(size: meeschalend(10, tot: 1.3))).foregroundStyle(.white))
        }
        .padding(.bottom, Ruimte.tegen)
        Text(b.naam).font(.system(size: meeschalend(15.5), weight: .semibold)).tracking(-0.2).lineLimit(1)
        (Text(b.bedrag).fontWeight(.semibold).foregroundStyle(.primary)
         + Text(" " + L("betalen vóór \(datum)", "due by \(datum)", "fällig bis \(datum)")).foregroundStyle(.secondary))
          .font(.system(size: meeschalend(13))).lineLimit(1)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      Image(systemName: "chevron.right").font(.system(size: meeschalend(14, tot: 1.3), weight: .semibold)).foregroundStyle(.tertiary)
    }
    .onTapGesture(perform: bekijk)
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(.isButton)
    .accessibilityHint(L("Vraagt Melo wat je met deze brief moet doen", "Asks Melo what to do with this letter", "Fragt Melo, was du mit diesem Brief tun musst"))
    .accessibilityIdentifier("widgetBrief")
  }
  /// "17 november".
  private var datum: String {
    let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.setLocalizedDateFormatFromTemplate("dMMMM")
    return f.string(from: b.uiterlijk)
  }
}

private struct WeerMorgenRij: View {
  let w: StartWeer
  let bron: StartWeerBron?
  var body: some View {
    BredeRij {
      Image(systemName: w.symbool).symbolRenderingMode(.multicolor).font(.system(size: meeschalend(26, tot: 1.3)))
        .frame(width: 56, height: 56)
        .background(LinearGradient(colors: [Color(hex: 0x0F1C3D), Color(hex: 0x2A3B6B)], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityHidden(true)
    } rechts: {
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        AppLabel(naam: L("Weer morgen", "Weather tomorrow", "Wetter morgen")) { WeerIcoon() }.padding(.bottom, Ruimte.tegen)
        Text(L("\(w.hoog)° en \(w.soort)", "\(w.hoog)° and \(w.soort)", "\(w.hoog)° und \(w.soort)")).font(.system(size: meeschalend(15.5), weight: .semibold)).tracking(-0.2).lineLimit(1)
        if let a = w.advies { Text(a).font(.system(size: meeschalend(13))).foregroundStyle(.secondary).lineLimit(1) }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(.isButton)
    .accessibilityHint(L("Vraagt Melo naar het weer van morgen", "Asks Melo about tomorrow’s weather", "Fragt Melo nach dem Wetter morgen"))
    .accessibilityIdentifier("widgetWeerMorgen")
    .overlay(alignment: .topTrailing) { WeerMerk(bron: bron).padding(.top, Ruimte.groep).padding(.trailing, Ruimte.groep) }
  }
}

// MARK: reizen, mail en pakketten (14 nov 2026)
//
// 14 nov: "kijk hoe nu gezondheid, weer etc staan op het beginscherm. zo moet het met mail enzo ook", "important mail
// bijvoorbeeld", "als je een trein hebt gevraagd of vlucht, dan komen die op het beginscherm natuurlijk". Bij de mockup
// (/mnt/project-files/beginscherm-koppelingen): "zorg dat alles mooi is in het thema van die specifieke app", het aantal rechts
// naast de naam, alles strak uitgelijnd. Regels:
// - Vlucht: een vlucht die je volgt (VluchtVolgen), van 24 uur voor vertrek tot de landing. Kleuren van de maatschappij
//   (Maatschappij, zoals de vluchtkaart), geen logo's.
// - Trein: de trein die je koos (TreinWacht), van 3 uur ervoor tot hij vertrokken is. Kleuren van de vervoerder (Vervoerder).
// - Mail: wat in Gmail, Outlook of iCloud Mail nog op jouw antwoord wacht (MailBron.opvolgen: een vraag of belangrijke mail
//   van een mens), van de laatste 7 dagen. Alleen met een koppeling die aan staat; iOS laat geen app de Mail-app lezen. Het
//   gaat rechtstreeks van je iPhone naar je eigen mailbox, nooit via Kamelo, en hooguit eens per 10 minuten.
// - Pakketten: wat Melo onthoudt (Pakketten) en nog niet bezorgd is, van de laatste 7 dagen. In de kleuren van de bezorger.
// Het startscherm haalt zelf geen nieuwe vlucht-, trein- of pakketstatus op: het toont wat de app al weet.

/// De vlucht die je volgt, zoals het startscherm hem toont.
struct StartVlucht: Sendable, Equatable {
  var stand: VluchtStand
  var vertrek: Date? { stand.vertrekEcht ?? stand.vertrekVerwacht ?? stand.vertrekGepland }
  var aankomst: Date? { stand.aankomstEcht ?? stand.aankomstVerwacht ?? stand.aankomstGepland }
}

/// De trein die je koos. Eigen velden: TreinRit is niet Sendable.
struct StartTrein: Sendable, Equatable {
  var van: String
  var naar: String
  var vertrekGepland: Date
  var vertraging: Int
  var spoor: String
  var vervalt: Bool
  var afwijking: String?
  var gaan: Date
  /// De naam van de vervoerder uit Vervoerder ("NS", "Arriva"), voor de kleuren.
  var vervoerder: String
  /// Het soort trein ("Intercity", "Sprinter"), uit NS' omschrijving; leeg als die er niet is.
  var soort: String = ""
  var vertrek: Date { vertrekGepland.addingTimeInterval(TimeInterval(vertraging * 60)) }
}

struct StartMailRij: Sendable, Equatable {
  var van: String
  var onderwerp: String
  var datum: Date
}

struct StartMail: Sendable, Equatable {
  /// MailBron.rawValue als alles uit één mailbox komt, anders nil (dan de gewone Mail-stijl).
  var bron: String?
  var aantal: Int
  var rijen: [StartMailRij]
}

struct StartPakketRij: Sendable, Equatable {
  var titel: String
  var vervoerder: String
  var status: String?
}

struct StartPakketten: Sendable, Equatable {
  var rijen: [StartPakketRij]
}

extension StartRegels {
  /// De vlucht om te tonen: de eerste die nog niet klaar is en binnen 24 uur vertrekt, of al vertrokken is en nog niet geland.
  static func vlucht(_ lijst: [VluchtStand], nu: Date) -> StartVlucht? {
    lijst.map { StartVlucht(stand: $0) }
      .filter { v in
        guard !v.stand.klaar, let vertrek = v.vertrek else { return false }
        if let a = v.aankomst, a.addingTimeInterval(30 * 60) < nu { return false }
        return vertrek.timeIntervalSince(nu) < 24 * 3600 && (vertrek.addingTimeInterval(30 * 60) > nu || v.aankomst != nil)
      }
      .min { ($0.vertrek ?? .distantFuture) < ($1.vertrek ?? .distantFuture) }
  }

  /// De trein om te tonen: binnen 3 uur, nog niet vertrokken.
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

  /// Bezorgd of klaar volgens de status (DHL live): niet meer op het startscherm.
  static func bezorgd(_ status: String?) -> Bool {
    guard let s = status?.lowercased() else { return false }
    return s.range(of: #"(bezorgd|afgeleverd|delivered|zugestellt|opgehaald|picked up|abgeholt)"#, options: .regularExpression) != nil
      && s.range(of: #"(wordt|vandaag|morgen|verwacht|expected|will be|wird)"#, options: .regularExpression) == nil
  }

  /// Hoe het met de vlucht staat, kort: "Op tijd", "+25 min", "Boarding", "In de lucht".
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

// MARK: reizen, mail en pakketten: de kaarten

/// De stijl van de app waar een widget vandaan komt (14 nov: "in het thema van die specifieke app").
private struct AppStijl {
  var achtergrond: AnyShapeStyle
  /// Hoofdtekst, de naam in het kopje, en de tweede tekst.
  var tekst: Color
  var kop: Color
  var zacht: Color
  /// Het accent (een datum, de status) en de teller rechtsboven.
  var accent: Color
  var teller: Color
  var tellerTekst: Color
  var icoonAchter: Color
  var icoon: Color
  var symbool: String

  static func verloop(_ a: UInt32, _ b: UInt32) -> AnyShapeStyle {
    AnyShapeStyle(LinearGradient(colors: [Color(hex: a), Color(hex: b)], startPoint: .topLeading, endPoint: .bottomTrailing))
  }

  /// Mail: Gmail wit met rood, Outlook blauw, iCloud Mail het blauw van Apple; uit meer mailboxen de gewone kaart.
  static func mail(_ bron: String?) -> AppStijl {
    switch bron.flatMap(MailBron.init(rawValue:)) {
    case .gmail:
      return AppStijl(achtergrond: AnyShapeStyle(StartKleur.dyn(0xFFFFFF, 0x1F1F1F)), tekst: StartKleur.dyn(0x1F1F1F, 0xE3E3E3),
                      kop: StartKleur.dyn(0x5F6368, 0x9AA0A6), zacht: StartKleur.dyn(0x5F6368, 0x9AA0A6), accent: Color(hex: 0xD93025),
                      teller: Color(hex: 0xEA4335), tellerTekst: .white, icoonAchter: .white, icoon: Color(hex: 0xEA4335), symbool: "envelope.fill")
    case .outlook:
      return AppStijl(achtergrond: verloop(0x0F6CBD, 0x0A4F8F), tekst: .white, kop: .white.opacity(0.85), zacht: .white.opacity(0.75),
                      accent: .white, teller: .white, tellerTekst: Color(hex: 0x0F6CBD), icoonAchter: .white, icoon: Color(hex: 0x0F6CBD), symbool: "envelope.fill")
    case .icloud:
      return AppStijl(achtergrond: verloop(0x2E9BFF, 0x1462D6), tekst: .white, kop: .white.opacity(0.85), zacht: .white.opacity(0.78),
                      accent: .white, teller: .white, tellerTekst: Color(hex: 0x1462D6), icoonAchter: .white, icoon: Color(hex: 0x1A7CF5), symbool: "envelope.fill")
    case nil:
      return AppStijl(achtergrond: AnyShapeStyle(StartKleur.kaart), tekst: .primary, kop: .secondary, zacht: .secondary, accent: StartKleur.blauw,
                      teller: StartKleur.blauw, tellerTekst: .white, icoonAchter: Color(hex: 0x1A7CF5), icoon: .white, symbool: "envelope.fill")
    }
  }

  /// Pakketten in de kleuren van de bezorger. Geen logo's (merkregels), wel hun kleuren.
  static func pakket(_ vervoerder: String) -> AppStijl {
    func s(_ a: UInt32, _ b: UInt32, tekst: Color = .white, accent: Color = .white, teller: Color = .white, tellerTekst: Color, icoon: Color) -> AppStijl {
      AppStijl(achtergrond: verloop(a, b), tekst: tekst, kop: tekst.opacity(0.85), zacht: tekst.opacity(0.75), accent: accent,
               teller: teller, tellerTekst: tellerTekst, icoonAchter: teller, icoon: icoon, symbool: "shippingbox.fill")
    }
    switch PakketVervoerder(rawValue: vervoerder) {
    case .dhl:
      var d = s(0xFFCC00, 0xFFC000, tekst: Color(hex: 0x1A1A1A), accent: Color(hex: 0xD40511), teller: Color(hex: 0xD40511), tellerTekst: .white, icoon: Color(hex: 0xFFCC00))
      d.kop = Color(hex: 0xD40511); return d
    case .postnl: return s(0xFF6200, 0xF25500, tellerTekst: Color(hex: 0xFF6200), icoon: Color(hex: 0xFF6200))
    case .dpd: return s(0xDC0032, 0xB8002A, tellerTekst: Color(hex: 0xDC0032), icoon: Color(hex: 0xDC0032))
    case .gls: return s(0x061AB1, 0x04128A, accent: Color(hex: 0xFFD100), teller: Color(hex: 0xFFD100), tellerTekst: Color(hex: 0x061AB1), icoon: Color(hex: 0x061AB1))
    case .ups: return s(0x4A2A1D, 0x351C15, accent: Color(hex: 0xFFB500), teller: Color(hex: 0xFFB500), tellerTekst: Color(hex: 0x351C15), icoon: Color(hex: 0x351C15))
    case .amazon: return s(0x232F3E, 0x131A22, accent: Color(hex: 0xFF9900), teller: Color(hex: 0xFF9900), tellerTekst: Color(hex: 0x131A22), icoon: Color(hex: 0x232F3E))
    default: return s(0xD9A86C, 0xB67D3C, tellerTekst: Color(hex: 0xB67D3C), icoon: Color(hex: 0xB67D3C))
    }
  }
}

/// Het kopje met rechts het aantal (14 nov: "die 2 belangrijk kan je beter rechts naast mail zetten").
private struct KopMetTeller: View {
  let naam: String
  let aantal: Int
  let stijl: AppStijl
  var body: some View {
    HStack(spacing: Ruimte.tegen) {
      Image(systemName: stijl.symbool).font(.system(size: meeschalend(10, tot: 1.3), weight: .semibold)).foregroundStyle(stijl.icoon)
        .frame(width: 20, height: 20)
        .background(stijl.icoonAchter, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(Color.black.opacity(0.12), lineWidth: 0.5))
      Text(naam).font(.system(size: meeschalend(11.5), weight: .semibold)).foregroundStyle(stijl.kop).lineLimit(1)
      Spacer(minLength: Ruimte.tegen)
      if aantal > 0 {
        Text("\(aantal)").font(.system(size: meeschalend(11.5), weight: .bold)).monospacedDigit().foregroundStyle(stijl.tellerTekst)
          .frame(minWidth: 20, minHeight: 20).padding(.horizontal, aantal > 9 ? 4 : 0)
          .background(stijl.teller, in: Capsule())
      }
    }
  }
}

private struct MailWidget: View {
  let m: StartMail
  var body: some View {
    let st = AppStijl.mail(m.bron)
    let naam = m.bron.flatMap(MailBron.init(rawValue:))?.naam ?? L("Mail", "Mail", "Mail")
    WidgetKaart(achtergrond: st.achtergrond) {
      KopMetTeller(naam: naam, aantal: m.aantal, stijl: st)
      // Eén mail: de onderwerpregel mag twee regels; twee mails: elk één regel, zodat niets tegen de rand komt.
      VStack(alignment: .leading, spacing: Ruimte.groep) {
        ForEach(Array(m.rijen.enumerated()), id: \.offset) { _, r in
          VStack(alignment: .leading, spacing: Ruimte.tegen) {
            Text(r.van).font(.system(size: meeschalend(14.5), weight: .semibold)).foregroundStyle(st.tekst).lineLimit(1)
            Text(r.onderwerp).font(.system(size: meeschalend(12.5))).foregroundStyle(st.zacht).lineLimit(m.rijen.count == 1 ? 2 : 1)
          }
        }
        if m.rijen.count == 1 {
          Text(L("Wacht op je antwoord", "Waiting for your reply", "Wartet auf deine Antwort"))
            .font(.system(size: meeschalend(12), weight: .semibold)).foregroundStyle(st.accent).lineLimit(1)
        }
      }
      .padding(.top, Ruimte.bij)
      Spacer(minLength: 0)
    }
    .accessibilityElement(children: .combine)
    .accessibilityHint(L("Vraagt Melo welke mails op je antwoord wachten", "Asks Melo which emails are waiting for your reply", "Fragt Melo, welche E-Mails auf deine Antwort warten"))
    .accessibilityAddTraits(.isButton)
    .accessibilityIdentifier("widgetMail")
  }
}

private struct PakketWidget: View {
  let p: StartPakketten
  var body: some View {
    let eerste = p.rijen[0]
    let st = AppStijl.pakket(eerste.vervoerder)
    let vervoerder = PakketVervoerder(rawValue: eerste.vervoerder)
    let andere = p.rijen.dropFirst()
    WidgetKaart(achtergrond: st.achtergrond) {
      KopMetTeller(naam: vervoerder.map { $0 == .anders ? L("Pakketten", "Parcels", "Pakete") : $0.naam } ?? L("Pakketten", "Parcels", "Pakete"),
                   aantal: p.rijen.count, stijl: st)
      Text(eerste.titel).font(.system(size: meeschalend(17), weight: .bold)).tracking(-0.3).foregroundStyle(st.tekst).lineLimit(1)
        .padding(.top, Ruimte.bij)
      Text(eerste.status ?? L("Onderweg", "On its way", "Unterwegs"))
        .font(.system(size: meeschalend(12.5), weight: .semibold)).foregroundStyle(st.accent).lineLimit(2)
      Spacer(minLength: 0)
      if !andere.isEmpty {
        VStack(alignment: .leading, spacing: 0) {
          Rectangle().fill(st.tekst.opacity(0.18)).frame(height: 0.5).padding(.bottom, 8)
          Text(ookRegel(Array(andere))).font(.system(size: meeschalend(12))).foregroundStyle(st.zacht).lineLimit(1)
        }
      } else if eerste.status == nil, let v = vervoerder, v != .anders {
        Text(L("Volg bij \(v.naam)", "Track at \(v.naam)", "Bei \(v.naam) verfolgen")).font(.system(size: meeschalend(12))).foregroundStyle(st.zacht).lineLimit(1)
      }
    }
    .accessibilityElement(children: .combine)
    .accessibilityHint(L("Vraagt Melo waar je pakketten zijn", "Asks Melo where your parcels are", "Fragt Melo, wo deine Pakete sind"))
    .accessibilityAddTraits(.isButton)
    .accessibilityIdentifier("widgetPakketten")
  }
  /// "+1 bij PostNL", "+2 bij PostNL en DHL".
  private func ookRegel(_ r: [StartPakketRij]) -> String {
    var namen: [String] = []
    for v in r.compactMap({ PakketVervoerder(rawValue: $0.vervoerder)?.naam }) where !namen.contains(v) { namen.append(v) }
    let en = L("en", "and", "und")
    let lijst = namen.count <= 1 ? (namen.first ?? "") : namen.dropLast().joined(separator: ", ") + " \(en) " + namen.last!
    return "+\(r.count) " + L("bij", "with", "bei") + " " + lijst
  }
}

/// De vlucht die je volgt, in de kleuren van de maatschappij (zoals VluchtKaart): route groot, eronder status en gate.
private struct VluchtRij: View {
  let v: StartVlucht
  let nu: Date
  var body: some View {
    let m = Maatschappij.van(v.stand.nummer)
    let s = v.stand
    VStack(alignment: .leading, spacing: Ruimte.bij) {
      HStack(spacing: Ruimte.tegen) {
        Image(systemName: "airplane").font(.system(size: meeschalend(10, tot: 1.3), weight: .bold)).foregroundStyle(m.tekst)
          .frame(width: 20, height: 20).background(m.tekst.opacity(0.22), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
        Text("\(m.naam) · \(s.nummer.naam)").font(.system(size: meeschalend(11.5), weight: .semibold)).opacity(0.88).lineLimit(1)
        Spacer(minLength: Ruimte.tegen)
        if let t = v.vertrek { Text(dag(t)).font(.system(size: meeschalend(11.5), weight: .semibold)).opacity(0.88) }
      }
      HStack(alignment: .top, spacing: Ruimte.bij) {
        plek(s.van, tijd: v.vertrek, rechts: false)
        HStack(spacing: Ruimte.tegen) {
          Rectangle().fill(m.tekst.opacity(0.55)).frame(height: 1.2)
          Image(systemName: "airplane").font(.system(size: meeschalend(15, tot: 1.3), weight: .semibold)).foregroundStyle(m.accent ?? m.tekst)
          Rectangle().fill(m.tekst.opacity(0.55)).frame(height: 1.2)
        }
        .frame(height: meeschalend(34))
        plek(s.naar, tijd: v.aankomst, rechts: true)
      }
      HStack(spacing: Ruimte.bij) {
        chip(StartRegels.vluchtStatus(s), vol: true, m: m)
        if let g = s.gate, !g.isEmpty { chip(L("Gate \(g)", "Gate \(g)", "Gate \(g)"), vol: false, m: m) }
        if let t = s.terminal, !t.isEmpty, s.gate == nil { chip(L("Terminal \(t)", "Terminal \(t)", "Terminal \(t)"), vol: false, m: m) }
        Spacer(minLength: 0)
      }
    }
    .foregroundStyle(m.tekst)
    .padding(.horizontal, Ruimte.groep).padding(.vertical, Ruimte.groep)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(LinearGradient(colors: [Color(hex: m.van), Color(hex: m.tot)], startPoint: .topLeading, endPoint: .bottomTrailing),
                in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    .shadow(color: Color(hex: m.tot).opacity(0.25), radius: 12, y: 8)
    .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(.isButton)
    .accessibilityHint(L("Vraagt Melo hoe het met je vlucht staat", "Asks Melo about your flight", "Fragt Melo nach deinem Flug"))
    .accessibilityIdentifier("widgetVlucht")
  }

  private func plek(_ p: String?, tijd: Date?, rechts: Bool) -> some View {
    let code = (p ?? "").trimmingCharacters(in: .whitespaces)
    let kort = code.count <= 4
    return VStack(alignment: rechts ? .trailing : .leading, spacing: Ruimte.tegen) {
      Text(code.isEmpty ? "—" : (kort ? code.uppercased() : code))
        .font(.system(size: meeschalend(kort ? 30 : 17), weight: .semibold)).tracking(kort ? -0.8 : -0.3).lineLimit(1).minimumScaleFactor(0.7)
      Text(tijd.map { StartRegels.hhmm($0) } ?? " ").font(.system(size: meeschalend(12), weight: .medium)).monospacedDigit().opacity(0.85)
    }
    .fixedSize(horizontal: !kort ? false : true, vertical: true)
  }

  private func chip(_ t: String, vol: Bool, m: Maatschappij) -> some View {
    Text(t).font(.system(size: meeschalend(12.5), weight: .semibold)).lineLimit(1)
      .foregroundStyle(vol ? Color(hex: m.van) : m.tekst)
      .padding(.horizontal, 9).padding(.vertical, 4)
      .background(vol ? AnyShapeStyle(m.tekst) : AnyShapeStyle(m.tekst.opacity(0.2)), in: Capsule())
  }

  private func dag(_ t: Date) -> String {
    let k = Calendar.current
    if k.isDate(t, inSameDayAs: nu) { return L("vandaag", "today", "heute") }
    if k.isDateInTomorrow(t) { return L("morgen", "tomorrow", "morgen") }
    return StartRegels.datum(t)
  }
}

/// De trein die je koos, in de kleuren van de vervoerder (NS geel met donkerblauw): links het spoor, rechts de vertrektijd.
private struct TreinRij: View {
  let t: StartTrein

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
          else { Image(systemName: "tram.fill").font(.system(size: meeschalend(10, tot: 1.3), weight: .semibold)).foregroundStyle(Color(hex: v.kring)).frame(maxWidth: .infinity, maxHeight: .infinity).background(donker) }
        }
        .frame(width: 20, height: 20).clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(donker.opacity(0.25), lineWidth: 0.5))
        Text(soort).font(.system(size: meeschalend(11.5), weight: .semibold)).foregroundStyle(donker).lineLimit(1)
      }
      HStack(alignment: .firstTextBaseline, spacing: Ruimte.groep) {
        Text("\(t.van) → \(t.naar)").font(.system(size: meeschalend(17), weight: .semibold)).tracking(-0.3).lineLimit(1).minimumScaleFactor(0.8)
        Spacer(minLength: 0)
        Text(StartRegels.hhmm(t.vertrek)).font(.system(size: meeschalend(17), weight: .semibold)).tracking(-0.3).monospacedDigit().strikethrough(t.vervalt)
      }
      HStack(alignment: .firstTextBaseline, spacing: Ruimte.groep) {
        (Text(status).fontWeight(.bold) + Text(t.vervalt ? "" : " · " + L("ga om \(StartRegels.hhmm(t.gaan))", "leave at \(StartRegels.hhmm(t.gaan))", "los um \(StartRegels.hhmm(t.gaan))")))
          .font(.system(size: meeschalend(13))).opacity(0.85).lineLimit(1)
        Spacer(minLength: 0)
        if !t.spoor.isEmpty {
          Text(L("Spoor \(t.spoor)", "Track \(t.spoor)", "Gleis \(t.spoor)")).font(.system(size: meeschalend(12.5), weight: .bold)).monospacedDigit()
            .foregroundStyle(Color(hex: v.kring)).padding(.horizontal, 9).padding(.vertical, 3).background(donker, in: Capsule())
        }
      }
    }
    .foregroundStyle(Color(hex: v.tekst))
    .padding(.horizontal, Ruimte.groep).padding(.vertical, Ruimte.groep)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Color(hex: v.kleur), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    .shadow(color: donker.opacity(0.14), radius: 12, y: 8)
    .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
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

// MARK: kaarten weghalen en terugzetten (14 nov 2026)
//
// 14 nov: "kan je het makkelijk verwijderen en toevoegen op je beginscherm?". Zoals op het beginscherm van iOS: lang
// drukken op een kaart, "Haal weg van beginscherm". Terugzetten in Instellingen › Beginscherm (een schakelaar per kaart). De
// koppeling zelf blijft aan; dit gaat alleen over wat het beginscherm toont. Bewaard in UserDefaults (start.verborgen).

enum StartKaart: String, CaseIterable, Identifiable {
  case vlucht, trein, agenda, herinneringen, weer, mail, pakketten, gezondheid, brief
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
    case .pakketten: L("Pakketten", "Parcels", "Pakete")
    case .gezondheid: L("Gezondheid", "Health", "Gesundheit")
    case .brief: L("Brief uit Mijn papieren", "Letter from My papers", "Brief aus Meine Papiere")
    }
  }
  var icoon: String {
    switch self {
    case .vlucht: "airplane"
    case .trein: "tram.fill"
    case .agenda: "calendar"
    case .herinneringen: "checklist"
    case .weer: "cloud.sun.fill"
    case .mail: "envelope.fill"
    case .pakketten: "shippingbox.fill"
    case .gezondheid: "heart.fill"
    case .brief: "doc.text.fill"
    }
  }
  var tint: Color {
    switch self {
    case .vlucht, .weer, .mail: Color(hex: 0x1A8CFF)
    case .trein: Color(hex: 0x003082)
    case .agenda, .gezondheid: Color(hex: 0xFF3B30)
    case .herinneringen: Color(hex: 0xFF9500)
    case .pakketten: Color(hex: 0xB67D3C)
    case .brief: Color(hex: 0xF5A623)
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
  /// Lang drukken: "Haal weg van beginscherm".
  func startWeghalen(_ k: StartKaart) -> some View {
    contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 22, style: .continuous))
      .contextMenu {
        Button(role: .destructive) {
          withAnimation(Beweging.groei) { StartKaart.zet(k, zichtbaar: false) }
        } label: {
          Label(L("Haal weg van beginscherm", "Remove from start screen", "Vom Startbildschirm entfernen"), systemImage: "minus.circle")
        }
      }
  }
}

/// Instellingen › Beginscherm: welke kaarten het beginscherm mag tonen.
struct BeginschermInstellingen: View {
  @AppStorage(StartKaart.sleutel) private var verborgenTekst = ""
  var body: some View {
    InstPaginaScherm(titel: L("Beginscherm", "Start screen", "Startbildschirm")) {
      InstKaart(voet: L("Een kaart staat er alleen als er iets te tonen is. Houd een kaart op het beginscherm ingedrukt om hem weg te halen.",
                        "A card only shows when there's something to show. Press and hold a card on the start screen to remove it.",
                        "Eine Karte erscheint nur, wenn es etwas zu zeigen gibt. Halte eine Karte auf dem Startbildschirm gedrückt, um sie zu entfernen.")) {
        ForEach(StartKaart.allCases) { k in
          InstSchakelRij(icoon: k.icoon, tint: k.tint, titel: k.naam, aan: Binding(
            get: { !StartKaart.verborgen(verborgenTekst).contains(k.rawValue) },
            set: { StartKaart.zet(k, zichtbaar: $0) }))
            .accessibilityIdentifier("beginscherm-" + k.rawValue)
        }
      }
    }
  }
}
