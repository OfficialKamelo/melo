// Melo appt jou eerst (Melo Pro, 24 okt 2026: "oke bouw het"). Deze Mac kijkt elke minuut in je eigen agenda en
// herinneringen (EventKit) en stuurt via wa.kamelo.eu (route /zelf) een WhatsApp-bericht:
// - je dag, één keer per ochtend op de tijd die je kiest, geschreven door Apple Intelligence op deze Mac;
// - 15 minuten vóór een afspraak, en op het tijdstip van een herinnering;
// - een rekening die je via WhatsApp stuurde: 2 dagen vóór de termijn en op de dag zelf (Betalen.vervaldatum).
// De server kent je agenda niet en bewaart het bericht niet; hij zet het alleen in WhatsApp (Pro, hooguit 12 per dag).
// Alleen zolang Melo op deze Mac open is en de Mac wakker is. Alleen met de vlag MELO_WHATSAPP (kamelo.eu-versie).
#if MELO_WHATSAPP
import SwiftUI
import EventKit
import FoundationModels

/// Een rekening uit WhatsApp waar Melo je aan herinnert. Alleen op deze Mac, versleuteld naast Over jou (wa-rekeningen.kamelo;
/// tot 5 nov onversleuteld in de voorkeuren), weg na de termijn.
struct WARekening: Codable, Equatable, Identifiable {
  var id = UUID()
  var titel: String
  var bedrag: String
  var kenmerk: String?
  var vervalt: Date
  var tweeDagen = false
  var opDeDag = false
}
extension WARekening {
  /// Tolerant lezen (data-audit 5 nov, D-02).
  init(from d: Decoder) throws {
    let c = try d.container(keyedBy: CodingKeys.self)
    id = c.of(.id, UUID()); titel = c.of(.titel, ""); bedrag = c.of(.bedrag, ""); kenmerk = c.of(.kenmerk, nil)
    vervalt = try c.decode(Date.self, forKey: .vervalt); tweeDagen = c.of(.tweeDagen, false); opDeDag = c.of(.opDeDag, false)
  }
}

@MainActor final class WhatsAppZelf: ObservableObject {
  static let gedeeld = WhatsAppZelf()
  @AppStorage("waZelfDag") var dag = false
  /// Minuten na middernacht (standaard 7:30).
  @AppStorage("waZelfTijd") var tijd = 450
  @AppStorage("waZelfHerinner") var herinner = false
  @AppStorage("waZelfLaatsteDag") private var laatsteDag = ""
  @Published private(set) var rekeningen: [WARekening] = []
  @Published var melding: String?
  private var verstuurd: Set<String> = []
  /// Bedrag en kenmerk horen niet onversleuteld in de voorkeuren (beveiligingsaudit 5 nov, punt 5). Wat verstuurd is (alleen
  /// ids en tijden, geen inhoud) blijft daar wel.
  private var opslag = KluisLijst<WARekening>(naam: "wa-rekeningen.kamelo")
  private var loopt = false

  private init() {
    rekeningen = opslag.lees(ofUit: "waRekeningen")
    verstuurd = Set(UserDefaults.standard.stringArray(forKey: "waZelfVerstuurd") ?? [])
    NotificationCenter.default.addObserver(forName: .meloVergeten, object: nil, queue: .main) { [weak self] _ in
      MainActor.assumeIsolated { self?.vergeet() }
    }
  }

  /// Vergeet alles en ontkoppelen (data-audit 5 nov, D-09): rekeningen en wat al verstuurd is weg.
  func vergeet() {
    rekeningen = []; verstuurd = []; laatsteDag = ""; opslag.wis()
    for k in ["waRekeningen", "waZelfVerstuurd", "waZelfLaatsteDag"] { UserDefaults.standard.removeObject(forKey: k) }
  }

  var aan: Bool { dag || herinner || Voorstellen.gedeeld.aan }

  /// Elke minuut kijken (WhatsAppMac.start). Eén lus.
  func start() {
    guard !loopt else { return }
    loopt = true
    Task { while true { await tik(); try? await Task.sleep(for: .seconds(60)) } }
  }

  func tik(nu: Date = Date()) async {
    let wa = WhatsAppMac.gedeeld
    guard wa.gekoppeld, wa.pro, wa.kanAppen, aan else { return }
    let k = Calendar.current
    if dag, laatsteDag != Self.dagNaam(nu), let vanaf = k.date(bySettingHour: tijd / 60, minute: tijd % 60, second: 0, of: nu),
       nu >= vanaf, nu < vanaf.addingTimeInterval(4 * 3600) {
      if let t = await Self.jeDag(nu: nu, rekeningen: rekeningen), await stuur("dag", t) != nil { laatsteDag = Self.dagNaam(nu) }
    }
    if herinner {
      for (sleutel, t, velden) in await Self.straks(nu: nu) where !verstuurd.contains(sleutel) {
        if await stuur("herinnering", t, velden) != nil { onthoud(sleutel) }
      }
    }
    for r in rekeningen {
      let vandaag = k.startOfDay(for: nu), vervalt = k.startOfDay(for: r.vervalt)
      let over = k.dateComponents([.day], from: vandaag, to: vervalt).day ?? 99
      if !r.tweeDagen, over <= 2, over >= 1, k.component(.hour, from: nu) >= 9 {
        let wanneer = over == 1 ? L("morgen", "tomorrow") : L("over \(over) dagen", "in \(over) days")
        if await stuur("rekening", L("💶 Over \(over == 1 ? "1 dag" : "\(over) dagen") betalen: \(Self.regel(r))", "💶 Due in \(over == 1 ? "1 day" : "\(over) days"): \(Self.regel(r))"),
                       Self.velden(r, wanneer)) != nil { zet(r.id) { $0.tweeDagen = true } }
      } else if !r.opDeDag, over == 0, k.component(.hour, from: nu) >= 9 {
        if await stuur("rekening", L("💶 Vandaag betalen: \(Self.regel(r))", "💶 Pay today: \(Self.regel(r))"), Self.velden(r, L("vandaag", "today"))) != nil {
          zet(r.id) { $0.opDeDag = true; $0.tweeDagen = true }
        }
      }
    }
    // Melo meldt zich zelf: botsingen, vluchten, pakketjes, abonnementen (Voorstellen.swift).
    await Voorstellen.gedeeld.tik(nu: nu)
    // Opruimen: een dag na de termijn weg.
    let oud = rekeningen.filter { $0.vervalt < k.date(byAdding: .day, value: -1, to: k.startOfDay(for: nu))! }
    if !oud.isEmpty { rekeningen.removeAll { oud.contains($0) }; bewaar() }
  }

  /// Een rekening uit WhatsApp (WhatsAppMac.lees): onthouden als Pro en Melo-appt-je aan staat. Geeft de bevestiging en de
  /// velden voor het sjabloon melo_rekening.
  func rekening(_ g: Betalen.Gegevens, naam: String) -> (String, [String: String])? {
    let wa = WhatsAppMac.gedeeld
    // "Binnen 30 dagen na de dagtekening": de dag vanaf de dagtekening (Betalen.uiterlijk), niet vanaf vandaag.
    guard wa.pro, wa.kanAppen, aan, let w = g.termijn, let vervalt = g.uiterlijk ?? Betalen.vervaldatum(w),
          vervalt >= Calendar.current.startOfDay(for: Date()) else { return nil }
    let titel = naam.isEmpty ? L("Rekening", "Bill") : (naam as NSString).deletingPathExtension
    let r = WARekening(titel: String(titel.prefix(60)), bedrag: g.bedrag, kenmerk: g.kenmerk, vervalt: vervalt)
    rekeningen.removeAll { $0.bedrag == r.bedrag && Calendar.current.isDate($0.vervalt, inSameDayAs: vervalt) }
    rekeningen.append(r); bewaar()
    let f = DateFormatter(); f.locale = Locale(identifier: L("nl_NL", "en_GB")); f.dateFormat = "EEEE d MMMM"
    return (L("🔔 Genoteerd: \(g.bedrag) vóór \(f.string(from: vervalt)). Ik app je 2 dagen van tevoren en op de dag zelf.",
              "🔔 Noted: \(g.bedrag) by \(f.string(from: vervalt)). I’ll message you 2 days before and on the day."),
            Self.velden(r, L("vóór \(f.string(from: vervalt))", "by \(f.string(from: vervalt))")))
  }

  /// Delete data (GegevensWissen.swift): alle rekeningen en wat al verstuurd is weg.
  func wisAlles() {
    rekeningen = []; verstuurd = []; melding = nil
    for k in ["waRekeningen", "waZelfVerstuurd"] { UserDefaults.standard.removeObject(forKey: k) }
  }

  func vergeetRekening(_ id: UUID) { rekeningen.removeAll { $0.id == id }; bewaar() }

  /// Naar de server. `velden` vullen buiten 24 uur het sjabloon van Meta (herinnering: wat, wanneer; rekening: wat, bedrag,
  /// wanneer). Nil als het niet lukte; anders de status (204 verstuurd, 402/409/410/412/429: niet nog eens proberen).
  @discardableResult func stuur(_ soort: String, _ tekst: String, _ velden: [String: String] = [:]) async -> Int? {
    // De poort (Poort.swift): een bericht aan jezelf vraagt geen tik, maar in een proef gaat er niets weg.
    guard Poort.mag(Handeling(soort: .jezelf, dienst: "whatsapp"), nil) == .ja else { return nil }
    let body = velden.merging(["soort": soort, "tekst": tekst]) { _, nieuw in nieuw }
    guard let s = await WhatsAppMac.gedeeld.getekendStatus("zelf", body) else { return nil }
    switch s {
    case 204: melding = nil; return s
    case 402: melding = L("Melo appt je alleen met Melo Pro.", "Melo only messages you first with Melo Pro."); return s
    case 409: melding = L("Stuur Melo eerst één bericht in WhatsApp.", "Send Melo one message in WhatsApp first."); return s
    case 410: melding = L("Je stuurde ‘stop’ in WhatsApp. Zet het hier weer aan.", "You sent ‘stop’ in WhatsApp. Turn it back on here."); return s
    case 412, 429: return s   // 412: ochtendoverzicht buiten 24 uur, en de server stuurt dat niet als marketing
    default: return nil
    }
  }

  /// Na "stop" in WhatsApp weer aanzetten (alleen vanuit de app).
  func zetAan() async { _ = await WhatsAppMac.gedeeld.getekendStatus("zelf", ["soort": "aan"]); melding = nil }

  private func onthoud(_ sleutel: String) {
    verstuurd.insert(sleutel)
    if verstuurd.count > 300 { verstuurd = Set(verstuurd.sorted().suffix(200)) }
    UserDefaults.standard.set(Array(verstuurd), forKey: "waZelfVerstuurd")
  }
  private func zet(_ id: UUID, _ f: (inout WARekening) -> Void) {
    guard let i = rekeningen.firstIndex(where: { $0.id == id }) else { return }
    f(&rekeningen[i]); bewaar()
  }
  private func bewaar() { opslag.schrijf(rekeningen) }

  nonisolated static func dagNaam(_ d: Date) -> String {
    let c = Calendar.current.dateComponents([.year, .month, .day], from: d); return "\(c.year!)-\(c.month!)-\(c.day!)"
  }
  nonisolated static func velden(_ r: WARekening, _ wanneer: String) -> [String: String] {
    ["wat": r.titel, "bedrag": r.bedrag, "wanneer": wanneer]
  }
  nonisolated static func regel(_ r: WARekening) -> String {
    "\(r.titel), \(r.bedrag)" + (r.kenmerk.map { L(" (kenmerk \($0))", " (reference \($0))") } ?? "")
  }

  // MARK: wat er staat (EventKit, alleen lezen)

  /// Afspraken die over 14–16 minuten beginnen, en herinneringen waarvan het tijdstip net is: (sleutel, bericht, velden).
  nonisolated static func straks(nu: Date) async -> [(String, String, [String: String])] {
    let winkel = EKEventStore(), uur = DateFormatter(); uur.dateFormat = "HH:mm"
    var uit: [(String, String, [String: String])] = []
    if EKEventStore.authorizationStatus(for: .event) == .fullAccess {   // 2 dec: op de achtergrond nooit vragen
      let p = winkel.predicateForEvents(withStart: nu.addingTimeInterval(13 * 60), end: nu.addingTimeInterval(16 * 60), calendars: nil)
      for e in winkel.events(matching: p) where !e.isAllDay {
        guard let s = e.startDate, s > nu.addingTimeInterval(13 * 60) else { continue }
        let plek = (e.location ?? "").split(separator: "\n").first.map { " · \($0)" } ?? ""
        uit.append(("a:\(e.calendarItemIdentifier):\(Int(s.timeIntervalSince1970))",
                    L("⏰ Over 15 minuten: \(e.title ?? "Afspraak") om \(uur.string(from: s))", "⏰ In 15 minutes: \(e.title ?? "Appointment") at \(uur.string(from: s))") + plek,
                    ["wat": (e.title ?? L("Afspraak", "Appointment")) + plek, "wanneer": L("om \(uur.string(from: s))", "at \(uur.string(from: s))")]))
      }
    }
    for r in await herinneringen(van: nu.addingTimeInterval(-90), tot: nu.addingTimeInterval(30)) {
      guard let d = r.dueDateComponents?.date, r.dueDateComponents?.hour != nil else { continue }
      uit.append(("h:\(r.calendarItemIdentifier):\(Int(d.timeIntervalSince1970))", L("🔔 Herinnering: \(r.title ?? "")", "🔔 Reminder: \(r.title ?? "")"),
                  ["wat": r.title ?? "", "wanneer": L("om \(uur.string(from: d))", "at \(uur.string(from: d))")]))
    }
    return uit
  }

  /// Open herinneringen met een tijdstip tussen `van` en `tot` (of vóór `tot` als `van` nil is: wat vandaag of eerder moest).
  nonisolated static func herinneringen(van: Date?, tot: Date) async -> [EKReminder] {
    let winkel = EKEventStore()
    guard EKEventStore.authorizationStatus(for: .reminder) == .fullAccess else { return [] }   // 2 dec: nooit vragen op de achtergrond
    let p = winkel.predicateForIncompleteReminders(withDueDateStarting: van, ending: tot, calendars: nil)
    return await withCheckedContinuation { c in winkel.fetchReminders(matching: p) { c.resume(returning: $0 ?? []) } }
  }

  /// Je dag: afspraken van vandaag, open herinneringen tot en met vandaag, rekeningen die binnen 3 dagen moeten.
  /// Apple Intelligence maakt er een kort bericht van; lukt dat niet, dan een gewone lijst.
  nonisolated static func jeDag(nu: Date, rekeningen: [WARekening]) async -> String? {
    let k = Calendar.current, uur = DateFormatter(); uur.dateFormat = "HH:mm"
    let winkel = EKEventStore()
    var regels: [String] = []
    if EKEventStore.authorizationStatus(for: .event) == .fullAccess {   // 2 dec: op de achtergrond nooit vragen
      let eind = k.date(byAdding: .day, value: 1, to: k.startOfDay(for: nu))!
      let alles = winkel.events(matching: winkel.predicateForEvents(withStart: k.startOfDay(for: nu), end: eind, calendars: nil))
        .sorted { ($0.startDate ?? nu) < ($1.startDate ?? nu) }
      regels += alles.prefix(8).map { e in
        (e.isAllDay ? L("hele dag", "all day") : uur.string(from: e.startDate ?? nu)) + " " + (e.title ?? "") + ((e.location ?? "").isEmpty ? "" : " (\(e.location!.split(separator: "\n")[0]))")
      }
    }
    let eindVandaag = k.date(byAdding: .day, value: 1, to: k.startOfDay(for: nu))!
    regels += await herinneringen(van: nil, tot: eindVandaag).prefix(6).map { L("taak: ", "to do: ") + ($0.title ?? "") }
    regels += rekeningen.filter { (k.dateComponents([.day], from: k.startOfDay(for: nu), to: $0.vervalt).day ?? 99) <= 3 }
      .map { L("rekening: ", "bill: ") + regel($0) }
    let lijst = regels.isEmpty ? L("Niets in je agenda vandaag.", "Nothing in your calendar today.") : regels.map { "• " + $0 }.joined(separator: "\n")
    let kaal = L("Goedemorgen! Je dag:\n", "Good morning! Your day:\n") + lijst
    guard !regels.isEmpty else { return kaal }
    // Via de gekozen route (Klusroute, 2 dec): met Melo Cloud of je eigen AI dat model, anders Apple; lukt het niet, de lijst.
    let instructies = L(
      "Je bent Melo. Schrijf een kort WhatsApp-bericht voor de ochtend: begin met ‘Goedemorgen!’, zet daarna elke regel uit de lijst op een eigen regel met de tijd vooraan, en sluit af met hooguit één korte zin. Gebruik alleen wat in de lijst staat; verzin niets. Geen kopjes, geen vragen.",
      "You are Melo. Write a short morning WhatsApp message: start with ‘Good morning!’, then put each line from the list on its own line with the time first, and end with at most one short sentence. Use only what’s in the list; invent nothing. No headings, no questions.")
    guard let t = await Klusroute.tekst(systeem: instructies, vraag: lijst, toestel: {
      guard case .available = SystemLanguageModel.default.availability else { return nil }
      return try? await LanguageModelSession(instructions: instructies).respond(to: lijst, options: GenerationOptions(maximumResponseTokens: 300)).content
    }) else { return kaal }
    // Het model mag niets weglaten: staat een tijd uit de lijst er niet in, dan de gewone lijst.
    let tijden = regels.compactMap { r in r.range(of: "^\\d{2}:\\d{2}", options: .regularExpression).map { String(r[$0]) } }
    return t.isEmpty || tijden.contains(where: { !t.contains($0) }) ? kaal : String(t.prefix(800))
  }
}

// MARK: weergave (Instellingen → WhatsApp)

struct InstWhatsAppZelf: View {
  @ObservedObject private var wa = WhatsAppMac.gedeeld
  @ObservedObject private var z = WhatsAppZelf.gedeeld
  private var tijdBinding: Binding<Date> {
    Binding(get: { Calendar.current.date(bySettingHour: z.tijd / 60, minute: z.tijd % 60, second: 0, of: Date()) ?? Date() },
            set: { let c = Calendar.current.dateComponents([.hour, .minute], from: $0); z.tijd = (c.hour ?? 7) * 60 + (c.minute ?? 30) })
  }
  var body: some View {
    Section {
      Group {
        InstSchakel(icoon: "sun.max.fill", kleur: .orange, titel: L("Je dag", "Your day"),
                    uitleg: L("Elke ochtend je afspraken, taken en rekeningen in één appje.", "Every morning your appointments, to-dos and bills in one message."),
                    aan: $z.dag) {
          if z.dag { DatePicker("", selection: tijdBinding, displayedComponents: .hourAndMinute).labelsHidden().fixedSize() }
        }
        InstSchakel(icoon: "bell.fill", kleur: .red, titel: L("Herinneringen", "Reminders"),
                    uitleg: L("15 minuten vóór een afspraak, en op tijd om een rekening te betalen.", "15 minutes before an appointment, and in time to pay a bill."),
                    aan: $z.herinner)
        InstVoorstellen()
      }
      .disabled(!wa.pro)
      if let m = z.melding { Text(m).font(.system(size: 11)).foregroundStyle(.secondary) }
      if z.melding != nil, z.aan { Button(L("Weer aanzetten", "Turn back on")) { Task { await z.zetAan() } } }
    } header: {
      HStack(spacing: 6) {
        Text(L("Melo appt jou", "Melo messages you"))
        InstStand(tekst: "Pro", goed: wa.pro)
      }
    } footer: {
      Text(wa.pro ? L("Alles gebeurt op deze Mac.", "Everything happens on this Mac.") : L("Met Melo Pro.", "With Melo Pro."))
        .font(.system(size: 11)).foregroundStyle(.secondary)
    }
    .onChange(of: z.aan) { _, nu in if nu { Task { await z.zetAan(); await z.tik() } } }
  }
}
#endif
