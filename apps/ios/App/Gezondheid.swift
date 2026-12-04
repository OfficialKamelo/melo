// Gezondheid (22 okt 2026, koers "Your Artificial Intelligence"; idee van 16 okt "Health"): met jouw toestemming leest Melo
// je slaap, stappen en sporten uit de app Gezondheid, op de iPhone. Alleen lezen, nooit schrijven. De code telt en middelt;
// het kleine model krijgt alleen die getallen en legt ze uit, zonder diagnose. Niets gaat van de iPhone af en Melo bewaart
// het niet (App Review 5.1.3: gezondheidsgegevens niet voor reclame, niet in iCloud).
// App Review 2.5.1 (10 nov 2026): Apple wees 1.1 af op HealthKit zonder hoofdfunctie. Deze code zit alleen in een bouw
// met MELO_GEZONDHEID (standaard uit), samen met de entitlement en de NSHealth-teksten (project.yml).
#if MELO_GEZONDHEID
import Foundation
import HealthKit
import FoundationModels

enum Gezondheid {
  static let winkel = HKHealthStore()
  static var kan: Bool { HKHealthStore.isHealthDataAvailable() }
  static let lezen: Set<HKObjectType> = [
    HKCategoryType(.sleepAnalysis), HKQuantityType(.stepCount), HKObjectType.workoutType(),
  ]

  /// Vraagt één keer toestemming (iOS toont het scherm van Gezondheid; jij kiest per soort). Daarna doet iOS niets meer.
  static func toestemming() async -> Bool {
    guard kan else { return false }
    // Eerst Melo's eigen blad met één knop, Doorgaan (App Review 5.1.1, App/Toegang.swift); daarna altijd het blad van iOS.
    guard await Voorvraag.mag(.gezondheid) else { return false }
    do { try await winkel.requestAuthorization(toShare: [], read: lezen); UserDefaults.standard.set(true, forKey: gevraagd); return true } catch { return false }
  }
  /// Moet het blad van iOS nog komen? HealthKit weet het zelf (ook als de toestemming verviel, bijvoorbeeld na bouwen zonder
  /// HealthKit, 10-12 nov); de vlag `gevraagd` hieronder kan dan nog aan staan.
  static func moetVragen() async -> Bool {
    guard kan else { return false }
    return (try? await winkel.statusForAuthorizationRequest(toShare: [], read: lezen)) == .shouldRequest
  }
  /// Je gaf Melo ooit Gezondheid (iOS zegt niet of lezen mag; zonder toestemming komt er gewoon niets terug).
  static let gevraagd = "gezondheidGevraagd"

#if DEBUG
  /// `-gezondheidVul` (alleen DEBUG, simulator): een nacht slaap (23:10–6:25) en gisteren 8.412 stappen in Gezondheid, om
  /// het dagoverzicht te proberen. Vraagt daarvoor schrijfrechten; de echte app schrijft nooit.
  static func vulProef() async {
    // Zonder schrijftekst in de Info.plist (sinds 1.2) zou iOS de app hier stoppen.
    guard Bundle.main.object(forInfoDictionaryKey: "NSHealthUpdateUsageDescription") != nil else { print("[Proef] gezondheid vullen: geen schrijftekst in deze bouw"); return }
    let stap = HKQuantityType(.stepCount), slaap = HKCategoryType(.sleepAnalysis)
    guard (try? await winkel.requestAuthorization(toShare: [stap, slaap], read: lezen)) != nil else { return }
    UserDefaults.standard.set(true, forKey: gevraagd)
    let k = Calendar.current, vandaag = k.startOfDay(for: Date()), gisteren = k.date(byAdding: .day, value: -1, to: vandaag)!
    let s = HKQuantitySample(type: stap, quantity: HKQuantity(unit: .count(), doubleValue: 8412), start: gisteren.addingTimeInterval(9 * 3600), end: gisteren.addingTimeInterval(20 * 3600))
    let n = HKCategorySample(type: slaap, value: HKCategoryValueSleepAnalysis.asleepCore.rawValue, start: gisteren.addingTimeInterval(23 * 3600 + 600), end: vandaag.addingTimeInterval(6 * 3600 + 1500))
    try? await winkel.save([s, n])
    print("[Proef] gezondheid gevuld")
  }
#endif

  /// Eén regel voor het dagoverzicht (27 okt: "slaap en stappen in je dagoverzicht"): hoe je sliep en hoeveel je gisteren
  /// liep. Alleen als je Gezondheid al eens gaf; hier vraagt Melo niets. Nil als er niets is.
  static func dagRegel() async -> String? {
    guard kan, UserDefaults.standard.bool(forKey: gevraagd) else { return nil }
    let taal = L("nl", "en", "de")
    var r: [String] = []
    if let n = try? await slaap(dagen: 1).last, n.minuten > 0 { r.append(L("Vannacht \(uren(n.minuten, taal: taal)) geslapen", "Slept \(uren(n.minuten, taal: taal)) last night", "Letzte Nacht \(uren(n.minuten, taal: taal)) geschlafen")) }
    let gisteren = Calendar.current.date(byAdding: .day, value: -1, to: Calendar.current.startOfDay(for: Date()))!
    if let g = try? await stappen(dagen: 2).first(where: { Calendar.current.isDate($0.dag, inSameDayAs: gisteren) }), g.stappen > 0 {
      let f = NumberFormatter(); f.numberStyle = .decimal; f.locale = Locale(identifier: taal)
      r.append(L("gisteren \(f.string(from: g.stappen as NSNumber) ?? "\(g.stappen)") stappen", "\(f.string(from: g.stappen as NSNumber) ?? "\(g.stappen)") steps yesterday", "gestern \(f.string(from: g.stappen as NSNumber) ?? "\(g.stappen)") Schritte"))
    }
    return r.isEmpty ? nil : r.joined(separator: " · ")
  }

  // MARK: rekenen (los te toetsen)

  /// Slaap per nacht in minuten, uit slaapblokken (begin, eind). Een nacht = de dag waarop je wakker werd; overlap telt één keer.
  static func slaapPerNacht(_ blokken: [(begin: Date, eind: Date)], kalender: Calendar = .current) -> [(dag: Date, minuten: Int)] {
    var perDag: [Date: [(Date, Date)]] = [:]
    for b in blokken where b.eind > b.begin { perDag[kalender.startOfDay(for: b.eind), default: []].append((b.begin, b.eind)) }
    return perDag.keys.sorted().map { dag in
      let s = perDag[dag]!.sorted { $0.0 < $1.0 }
      var totaal: TimeInterval = 0, tot: Date? = nil
      for (b, e) in s {
        let start = max(b, tot ?? b)
        if e > start { totaal += e.timeIntervalSince(start) }
        tot = max(tot ?? e, e)
      }
      return (dag, Int(totaal / 60))
    }
  }

  static func uren(_ minuten: Int, taal: String) -> String {
    let u = minuten / 60, m = minuten % 60
    return taal == "en" ? "\(u) h \(m) min" : taal == "de" ? "\(u) Std. \(m) Min." : "\(u) u \(m) min"
  }

  // MARK: lezen

  static func slaap(dagen: Int) async throws -> [(dag: Date, minuten: Int)] {
    let van = Calendar.current.date(byAdding: .day, value: -dagen, to: Calendar.current.startOfDay(for: Date()))!
    let wel: Set<Int> = [HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue, HKCategoryValueSleepAnalysis.asleepCore.rawValue,
                         HKCategoryValueSleepAnalysis.asleepDeep.rawValue, HKCategoryValueSleepAnalysis.asleepREM.rawValue]
    let d = HKSampleQueryDescriptor(predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: HKQuery.predicateForSamples(withStart: van, end: Date()))],
                                    sortDescriptors: [SortDescriptor(\.startDate)])
    let s = try await d.result(for: winkel)
    return slaapPerNacht(s.filter { wel.contains($0.value) }.map { ($0.startDate, $0.endDate) })
  }

  static func stappen(dagen: Int) async throws -> [(dag: Date, stappen: Int)] {
    let cal = Calendar.current
    let van = cal.date(byAdding: .day, value: -(dagen - 1), to: cal.startOfDay(for: Date()))!
    let d = HKStatisticsCollectionQueryDescriptor(
      predicate: .quantitySample(type: HKQuantityType(.stepCount), predicate: HKQuery.predicateForSamples(withStart: van, end: Date())),
      options: .cumulativeSum, anchorDate: van, intervalComponents: DateComponents(day: 1))
    let r = try await d.result(for: winkel)
    var uit: [(Date, Int)] = []
    r.enumerateStatistics(from: van, to: Date()) { s, _ in uit.append((s.startDate, Int(s.sumQuantity()?.doubleValue(for: .count()) ?? 0))) }
    return uit
  }

  static func sporten(dagen: Int) async throws -> [(dag: Date, soort: String, minuten: Int)] {
    let van = Calendar.current.date(byAdding: .day, value: -dagen, to: Date())!
    let d = HKSampleQueryDescriptor(predicates: [.workout(HKQuery.predicateForSamples(withStart: van, end: Date()))], sortDescriptors: [SortDescriptor(\.startDate)])
    return try await d.result(for: winkel).map { ($0.startDate, naam($0.workoutActivityType), Int($0.duration / 60)) }
  }

  static func naam(_ t: HKWorkoutActivityType) -> String {
    switch t {
    case .running: return L("hardlopen", "running", "Laufen")
    case .walking: return L("wandelen", "walking", "Gehen")
    case .cycling: return L("fietsen", "cycling", "Radfahren")
    case .swimming: return L("zwemmen", "swimming", "Schwimmen")
    case .traditionalStrengthTraining, .functionalStrengthTraining: return L("krachttraining", "strength training", "Krafttraining")
    case .yoga: return L("yoga", "yoga", "Yoga")
    case .highIntensityIntervalTraining: return L("HIIT", "HIIT", "HIIT")
    default: return L("sporten", "workout", "Training")
    }
  }

  /// Het hele antwoord op een vraag naar je eigen slaap, stappen of sporten, door de app zelf geschreven
  /// (App/GezondheidAntwoord.swift; testerfeedback 17 nov: het model gaf een antwoord zonder getallen).
  static func antwoord(_ w: GezondheidVraag.Wat) async -> String {
    guard await toestemming() else {
      return L("Melo mag Gezondheid niet lezen. Zet het aan in Gezondheid › je profiel › Apps › Melo.",
               "Melo isn’t allowed to read Health. Turn it on in Health › your profile › Apps › Melo.",
               "Melo darf Health nicht lesen. Schalte es ein in Health › Profil › Apps › Melo.")
    }
    // Bij "vandaag": ook gisteren, zodat je een hele dag stappen ziet.
    let sl = w.slaap ? ((try? await slaap(dagen: w.dagen)) ?? []) : nil
    let st = w.stappen ? ((try? await stappen(dagen: w.dagen == 1 ? 2 : w.dagen)) ?? []) : nil
    let sp = w.sporten ? ((try? await sporten(dagen: w.dagen == 1 ? 2 : w.dagen)) ?? []) : nil
    return GezondheidVraag.zin(w, slaap: sl, stappen: st, sporten: sp)
  }

  /// Het overzicht voor het model: alleen getallen die de code telde.
  static func overzicht(wat: String, dagen: Int) async -> String {
    let taal = L("nl", "en", "de")
    let f = DateFormatter(); f.locale = Locale(identifier: taal); f.setLocalizedDateFormatFromTemplate("EEE d MMM")
    var r: [String] = []
    do {
      if wat == "slaap" || wat == "alles" {
        let s = try await slaap(dagen: dagen)
        if s.isEmpty { r.append(L("Slaap: geen gegevens in Gezondheid.", "Sleep: no data in Health.", "Schlaf: keine Daten in Health.")) }
        else {
          let gem = s.map(\.minuten).reduce(0, +) / s.count
          r.append(L("Slaap", "Sleep", "Schlaf") + " (\(s.count) " + L("nachten", "nights", "Nächte") + "), " + L("gemiddeld", "average", "Durchschnitt") + " " + uren(gem, taal: taal) + ":")
          r += s.map { "- \(f.string(from: $0.dag)): " + uren($0.minuten, taal: taal) }
        }
      }
      if wat == "stappen" || wat == "alles" {
        let s = try await stappen(dagen: dagen)
        let totaal = s.map(\.stappen).reduce(0, +)
        // Geen enkele stap: dan staan er geen gegevens, niet "gemiddeld 0 stappen" (review connectors 5 nov). iOS laat niet zien
        // of je lezen weigerde; dan ziet Melo ook nul.
        if totaal == 0 {
          r.append(L("Stappen: Gezondheid gaf geen stappen voor deze dagen. Zeg dat er geen gegevens zijn (of dat Melo stappen niet mag lezen: Gezondheid › je profiel › Apps › Melo); noem geen 0.",
                     "Steps: Health returned no steps for these days. Say there's no data (or Melo may not read steps: Health › your profile › Apps › Melo); don't say 0.",
                     "Schritte: Health gab keine Schritte für diese Tage. Sag, dass keine Daten da sind (oder Melo darf Schritte nicht lesen: Health › Profil › Apps › Melo); nenne keine 0."))
        } else {
        r.append(L("Stappen", "Steps", "Schritte") + ": " + L("gemiddeld", "average", "Durchschnitt") + " \(s.isEmpty ? 0 : totaal / s.count) " + L("per dag", "per day", "pro Tag") + ":")
        r += s.map { "- \(f.string(from: $0.dag)): \($0.stappen)" }
        }
      }
      if wat == "sporten" || wat == "alles" {
        let s = try await sporten(dagen: dagen)
        r.append(L("Sporten", "Workouts", "Training") + ": \(s.count)×, " + L("samen", "total", "zusammen") + " \(s.map(\.minuten).reduce(0, +)) min" + (s.isEmpty ? "." : ":"))
        r += s.map { "- \(f.string(from: $0.dag)): \($0.soort), \($0.minuten) min" }
      }
    } catch {
      return L("Melo mag Gezondheid niet lezen. Zeg dat de gebruiker dit kan aanzetten in Gezondheid › je profiel › Apps › Melo.",
               "Melo isn’t allowed to read Health. Say the user can turn this on in Health › your profile › Apps › Melo.",
               "Melo darf Health nicht lesen. Sag, dass der Nutzer das in Health › Profil › Apps › Melo einschalten kann.")
    }
    return L("(Getallen die de app zelf uit Gezondheid telde. Noem ze precies zo en reken zelf niets. Geen diagnose; bij klachten: de huisarts.)\n",
             "(Numbers the app itself counted from Health. Quote them exactly and do not calculate. No diagnosis; for complaints: a doctor.)\n",
             "(Zahlen, die die App selbst aus Health gezählt hat. Nenne sie genau so und rechne nichts. Keine Diagnose; bei Beschwerden: Hausarzt.)\n") + r.joined(separator: "\n")
  }
}

/// `gezondheid`: slaap, stappen en sporten van de afgelopen dagen, uit de app Gezondheid op deze iPhone.
struct GezondheidTool: Tool {
  let name = "gezondheid"
  /// De vraag van de gebruiker (Planner.vraagTekst). Toets op de iPhone 5 nov: het model riep deze tool aan bij "onthoud het
  /// woord ananas" en iOS toonde het scherm van Gezondheid. Toestemming vragen alleen als de vraag er echt over gaat.
  var vraag: @Sendable @MainActor () -> String = { "" }
  nonisolated static let gaatErOver = try! NSRegularExpression(pattern: #"slaap|sliep|geslapen|nacht|stappen|gelopen|loop|wandel|sport|work-?out|training|getraind|fiets|hardl|beweg|gezondheid|sleep|slept|steps?|walk|exercise|health|schlaf|schritte|gesundheit"#, options: [.caseInsensitive])
  let description = L("Leest uit de app Gezondheid hoe de gebruiker de afgelopen dagen sliep, hoeveel stappen hij zette of hoe vaak hij sportte. Alleen als de gebruiker vraagt naar zijn eigen slaap, stappen of sporten.",
                      "Reads from the Health app how the user slept in the past days, how many steps they took or how often they worked out. Only when the user asks about their own sleep, steps or workouts.",
                      "Liest aus der App Health, wie der Nutzer in den letzten Tagen geschlafen hat, wie viele Schritte er ging oder wie oft er trainierte. Nur wenn der Nutzer nach seinem eigenen Schlaf, seinen Schritten oder seinem Training fragt.")

  @Generable struct Arguments {
    @Guide(description: "What to read: slaap (sleep), stappen (steps), sporten (workouts) or alles (everything)", .anyOf(["slaap", "stappen", "sporten", "alles"]))
    var wat: String
    @Guide(description: "How many days back, 1 to 14", .range(1...14))
    var dagen: Int
  }

  func call(arguments: Arguments) async throws -> String {
    let v = await vraag()
    if !UserDefaults.standard.bool(forKey: Gezondheid.gevraagd), !v.isEmpty,
       Self.gaatErOver.firstMatch(in: v, range: NSRange(v.startIndex..., in: v)) == nil {
      return L("De gebruiker vroeg niet naar slaap, stappen of sporten. Beantwoord de vraag zonder Gezondheid.",
               "The user did not ask about sleep, steps or workouts. Answer without Health.",
               "Der Nutzer fragte nicht nach Schlaf, Schritten oder Training. Antworte ohne Health.")
    }
    guard await Gezondheid.toestemming() else {
      return L("Gezondheid is niet beschikbaar op dit toestel.", "Health isn’t available on this device.", "Health ist auf diesem Gerät nicht verfügbar.")
    }
    return await Gezondheid.overzicht(wat: arguments.wat, dagen: arguments.dagen)
  }
}
#endif
