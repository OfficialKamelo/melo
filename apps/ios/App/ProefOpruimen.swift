// De toets van 1000 met echte gegevens (-opruimen, 14 nov 2026; "gebruik ze maar echt.. als je alles maar gwn goed
// terug zet"). Hier de echte wereld van het journaal (Gedeeld/Proefjournaal.swift): wat de proef maakte in Agenda,
// Herinneringen, wekkers, bestanden, Gesprekken en meldingen weghalen en nakijken; Over jou en de map Gesprekken uit een
// momentopname terugzetten; en de namen, nummers en titels uit Robin's eigen Contacten en Agenda uit de uitslag halen
// voordat die naar de Mac gaat. Alleen in Debug, alleen met -opruimen.
#if DEBUG
import Foundation
import EventKit
import AlarmKit
import UserNotifications
import Contacts

final class ProefOpruimen: @unchecked Sendable {
  static let gedeeld = ProefOpruimen()
  static let map = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appending(path: "toets1000", directoryHint: .isDirectory)
  static let journaalURL = map.appending(path: "journaal.json")
  static let momentopnameMap = map.appending(path: "momentopname", directoryHint: .isDirectory)
  static let gesprekkenMap = URL.applicationSupportDirectory.appending(path: "Gesprekken", directoryHint: .isDirectory)
  /// Wat na elk deel byte voor byte terugkomt.
  /// Over jou: hetzelfde pad als Geheugen.bestand (App/OverJou.swift); hier los, want Geheugen hoort bij de main actor.
  static let overJouBestand = URL.applicationSupportDirectory.appending(path: "over-jou.txt")
  static var terugzetPaden: [URL] { [overJouBestand, gesprekkenMap] }

  private let slot = NSLock()
  private var j = Proefjournaal(run: "")
  /// Met alleen schrijftoegang tot Agenda kan iOS een afspraak niet terugzoeken: dan telt of het weghalen lukte.
  private var wegGelukt = Set<String>()

  // MARK: bij de start

  /// Heel vroeg in App.init, vóór Over jou en Gesprekken geladen zijn: bleef er van een vorige run (crash) een momentopname
  /// staan, dan eerst die terug. Alleen met -opruimen: een oude momentopname mag nooit zomaar nieuwere gesprekken weggooien.
  static func herstelBijStart() {
    guard Droog.opruimen, !alleenJournaal, FileManager.default.fileExists(atPath: momentopnameMap.path) else { return }
    let mis = Proefjournaal.zetTerug(terugzetPaden, van: momentopnameMap)
    print("[Opruimen] momentopname van een vorige run teruggezet, \(mis.isEmpty ? "alles klopt" : "niet gelijk: \(mis)")")
    if mis.isEmpty { try? FileManager.default.removeItem(at: momentopnameMap) }
  }

  /// -alleenJournaal (15 nov 2026): alleen weghalen wat in het journaal staat (wat de proef zelf maakte), niets terugzetten.
  /// Over jou en Gesprekken blijven zoals ze nu zijn (de maker kan sinds de proef nieuwe feiten en gesprekken hebben), en
  /// meldingen alleen als ze in het journaal staan: niet "alles wat er nu is en er toen niet was", want dat kunnen nu
  /// echte meldingen zijn. Daarna de momentopname weg en de app dicht. Uitslag in Caches/toets1000/uit-journaal.json.
  static var alleenJournaal: Bool { CommandLine.arguments.contains("-alleenJournaal") }
  @MainActor static func ruimAlleenJournaalOp() async {
    var uit: [String: Any] = [:]
    if var o = Proefjournaal.lees(journaalURL) {
      o.meldingenVooraf = nil
      let t = await o.ruimOp(ProefWereld(opruimer: gedeeld))
      o.schrijf(journaalURL)
      uit = ["gemaakt": t.gemaakt, "weg": t.weg, "nogEr": t.nogEr, "klopt": t.klopt]
      if t.klopt { try? FileManager.default.removeItem(at: journaalURL) }
    } else { uit = ["journaal": "geen"] }
    try? FileManager.default.removeItem(at: momentopnameMap)
    uit["momentopnameWeg"] = !FileManager.default.fileExists(atPath: momentopnameMap.path)
    if let d = try? JSONSerialization.data(withJSONObject: uit, options: [.sortedKeys]) { try? d.write(to: map.appending(path: "uit-journaal.json")) }
    print("[Opruimen] alleen journaal: \(uit)")
    exit(0)
  }

  /// Bij de start van een deel: eerst een achtergebleven journaal opruimen, dan de momentopname en de meldingen van nu.
  func begin(run: String) async -> Proefjournaal.Telling? {
    var oud: Proefjournaal.Telling?
    if var o = Proefjournaal.lees(Self.journaalURL), !(o.dingen.isEmpty && o.terugzetten.isEmpty) {
      Meteen.journaal = Meteen.Opname()
      oud = await o.ruimOp(ProefWereld(opruimer: self))
      o.schrijf(Self.journaalURL)
    }
    try? Proefjournaal.momentopname(Self.terugzetPaden, naar: Self.momentopnameMap)
    var n = Proefjournaal(run: run)
    n.meldingenVooraf = await ProefWereld(opruimer: self).meldingen()
    slot.withLock { j = n }
    bewaar()
    Meteen.journaal = Meteen.Opname()
    Droog.journaal = { [weak self] s, id in self?.noteer(s, id) }
    Droog.inJournaalHaak = { [weak self] s, id in self?.bevat(s, id) ?? false }
    Droog.origineelHaak = { [weak self] pad in self?.origineel(pad) }
    Droog.echtePaden = [Self.gesprekkenMap.path]
    return oud
  }

  func noteer(_ s: Droog.Soort, _ id: String) {
    guard let soort = Proefjournaal.Soort(rawValue: s.rawValue) else { return }
    slot.lock(); j.noteer(soort, id); slot.unlock(); bewaar()
  }
  func bevat(_ s: Droog.Soort, _ id: String) -> Bool {
    guard let soort = Proefjournaal.Soort(rawValue: s.rawValue) else { return false }
    slot.lock(); defer { slot.unlock() }; return j.bevat(soort, id)
  }
  func origineel(_ pad: String) {
    slot.lock(); j.bewaarOrigineel(pad, in: Self.map.appending(path: "originelen")); slot.unlock(); bewaar()
  }
  func gelukt(_ id: String) { slot.lock(); wegGelukt.insert(id); slot.unlock() }
  func wasGelukt(_ id: String) -> Bool { slot.lock(); defer { slot.unlock() }; return wegGelukt.contains(id) }
  private func bewaar() { slot.lock(); let k = j; slot.unlock(); k.schrijf(Self.journaalURL) }

  // MARK: na elk gesprek en aan het eind

  /// Alles uit het journaal weghalen en nakijken. Meldingen: alles wat er nu is en niet al vóór de proef was.
  func naGesprek() async -> Proefjournaal.Telling {
    var k = slot.withLock { j }
    let t = await k.ruimOp(ProefWereld(opruimer: self))
    slot.withLock { j.dingen = k.dingen; j.terugzetten = k.terugzetten }
    bewaar()
    return t
  }

  /// Aan het eind van een deel: nog één keer opruimen, dan Over jou en Gesprekken terug uit de momentopname. Daarna moet de
  /// app meteen stoppen (anders schrijft hij wat hij nog in zijn geheugen heeft er weer overheen).
  func eindeDeel() async -> (Proefjournaal.Telling, [String]) {
    let t = await naGesprek()
    let mis = Proefjournaal.zetTerug(Self.terugzetPaden, van: Self.momentopnameMap)
    if mis.isEmpty, t.klopt { try? FileManager.default.removeItem(at: Self.momentopnameMap); try? FileManager.default.removeItem(at: Self.journaalURL) }
    return (t, mis)
  }

  // MARK: maskeren

  /// Namen, nummers, mailadressen en adressen uit Contacten, en titels uit Agenda en Herinneringen (die de proef niet zelf
  /// maakte): die gaan niet naar de Mac. Woorden die in de set zelf staan, blijven (anders kan de keuring niets nakijken).
  struct Masker { var woorden: [String] = []; var nummers: [String] = [] }
  static func maakMasker(setTekst: String) async -> Masker {
    var m = Masker()
    let set = setTekst.lowercased()
    func neem(_ w: String) {
      let t = w.trimmingCharacters(in: .whitespacesAndNewlines)
      guard t.count >= 3, !set.contains(t.lowercased()) else { return }
      m.woorden.append(t)
    }
    if CNContactStore.authorizationStatus(for: .contacts) == .authorized || CNContactStore.authorizationStatus(for: .contacts) == .limited {
      let k: [CNKeyDescriptor] = [CNContactGivenNameKey, CNContactFamilyNameKey, CNContactNicknameKey, CNContactOrganizationNameKey,
                                  CNContactPhoneNumbersKey, CNContactEmailAddressesKey, CNContactPostalAddressesKey].map { $0 as CNKeyDescriptor }
      try? CNContactStore().enumerateContacts(with: CNContactFetchRequest(keysToFetch: k)) { c, _ in
        for w in [c.givenName + " " + c.familyName, c.givenName, c.familyName, c.nickname, c.organizationName] { neem(w) }
        for e in c.emailAddresses { neem(String(e.value)) }
        for a in c.postalAddresses { neem(a.value.street); neem(a.value.city == "" ? "" : a.value.street) }
        for t in c.phoneNumbers { let d = t.value.stringValue.filter(\.isNumber); if d.count >= 7 { m.nummers.append(String(d.suffix(9))) } }
      }
    }
    let w = EKEventStore()
    if EKEventStore.authorizationStatus(for: .event) == .fullAccess {
      let p = w.predicateForEvents(withStart: Date().addingTimeInterval(-30 * 86400), end: Date().addingTimeInterval(120 * 86400), calendars: nil)
      for e in w.events(matching: p) { neem(e.title ?? ""); neem(e.location ?? "") }
    }
    if EKEventStore.authorizationStatus(for: .reminder) == .fullAccess {
      let r: [String] = await withCheckedContinuation { c in
        w.fetchReminders(matching: w.predicateForReminders(in: nil)) { l in c.resume(returning: (l ?? []).compactMap(\.title)) }
      }
      r.forEach(neem)
    }
    m.woorden = Array(Set(m.woorden)).sorted { $0.count > $1.count }   // langste eerst: "Sanne de Vries" vóór "Sanne"
    return m
  }
  static func maskeer(_ t: String, _ m: Masker) -> String {
    var u = t
    // Alleen hele woorden (14 nov, proef5: "Tom" maakte van "Automatiseringen" "Au[privé]atiseringen").
    for w in m.woorden {
      let p = "(?<![\\p{L}\\p{N}])" + NSRegularExpression.escapedPattern(for: w) + "(?![\\p{L}\\p{N}])"
      u = u.replacingOccurrences(of: p, with: "[privé]", options: [.regularExpression, .caseInsensitive])
    }
    // Telefoonnummers: elke reeks cijfers (met spaties of streepjes ertussen) waarvan de laatste 9 bij een contact horen.
    if !m.nummers.isEmpty, let rx = try? NSRegularExpression(pattern: #"\+?\d[\d \-]{6,}\d"#) {
      for r in rx.matches(in: u, range: NSRange(u.startIndex..., in: u)).reversed() {
        guard let b = Range(r.range, in: u) else { continue }
        let d = u[b].filter(\.isNumber)
        if m.nummers.contains(String(d.suffix(9))) { u.replaceSubrange(b, with: "[nummer]") }
      }
    }
    return u
  }
}

/// De echte wereld voor Proefjournaal.ruimOp.
struct ProefWereld: Proefjournaal.Wereld {
  let opruimer: ProefOpruimen

  func haalWeg(_ d: Proefjournaal.Ding) async -> Bool {
    switch d.soort {
    case .afspraak:
      // Eerst de afspraak die de app nog vasthoudt (lukt ook met alleen schrijftoegang), anders terugzoeken.
      if let v = Meteen.journaal?.terug.vast.first(where: { ($0.item as? EKEvent)?.eventIdentifier == d.id }), let e = v.item as? EKEvent {
        if (try? v.winkel.remove(e, span: .thisEvent, commit: true)) != nil { opruimer.gelukt(d.id); return true }
      }
      guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return false }
      let w = EKEventStore()
      guard let e = w.event(withIdentifier: d.id) else { opruimer.gelukt(d.id); return true }
      let ok = (try? w.remove(e, span: .thisEvent, commit: true)) != nil
      if ok { opruimer.gelukt(d.id) }
      return ok
    case .herinnering:
      if let v = Meteen.journaal?.terug.vast.first(where: { $0.item.calendarItemIdentifier == d.id }), let r = v.item as? EKReminder,
         (try? v.winkel.remove(r, commit: true)) != nil { opruimer.gelukt(d.id); return true }
      let w = EKEventStore()
      guard EKEventStore.authorizationStatus(for: .reminder) == .fullAccess else { return false }
      guard let r = w.calendarItem(withIdentifier: d.id) as? EKReminder else { opruimer.gelukt(d.id); return true }
      return (try? w.remove(r, commit: true)) != nil
    case .wekker:
      guard let id = UUID(uuidString: d.id) else { return false }
      try? AlarmManager.shared.cancel(id: id)
      await MainActor.run { Wekkers.gedeeld.ververs() }
      return true
    case .bestand:
      try? FileManager.default.removeItem(atPath: d.id)
      return !FileManager.default.fileExists(atPath: d.id)
    case .gesprek:
      guard let id = UUID(uuidString: d.id) else { return false }
      await MainActor.run { Bewaard.gedeeld.wis(id) }
      return true
    case .melding:
      let c = UNUserNotificationCenter.current()
      c.removePendingNotificationRequests(withIdentifiers: [d.id]); c.removeDeliveredNotifications(withIdentifiers: [d.id])
      return true
    }
  }

  func bestaat(_ d: Proefjournaal.Ding) async -> Bool {
    switch d.soort {
    case .afspraak:
      // Met alleen schrijftoegang is niet na te kijken of hij weg is: dan telt of het weghalen lukte.
      guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return !opruimer.wasGelukt(d.id) }
      return EKEventStore().event(withIdentifier: d.id) != nil
    case .herinnering:
      guard EKEventStore.authorizationStatus(for: .reminder) == .fullAccess else { return !opruimer.wasGelukt(d.id) }
      return EKEventStore().calendarItem(withIdentifier: d.id) != nil
    case .wekker:
      guard let id = UUID(uuidString: d.id) else { return false }
      return ((try? AlarmManager.shared.alarms) ?? []).contains { $0.id == id }
    case .bestand:
      return FileManager.default.fileExists(atPath: d.id)
    case .gesprek:
      guard let id = UUID(uuidString: d.id) else { return false }
      return await MainActor.run { Bewaard.gedeeld.lijst.contains { $0.id == id } }
    case .melding:
      return await meldingen().contains(d.id)
    }
  }

  func meldingen() async -> [String] {
    let c = UNUserNotificationCenter.current()
    return await c.pendingNotificationRequests().map(\.identifier) + c.deliveredNotifications().map(\.request.identifier)
  }
}
#endif
