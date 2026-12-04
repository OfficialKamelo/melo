// Koppelingen met de apps van Apple op dit apparaat (27 okt 2026: "voeg allemaal toe"; koers "dots, maar lokaal").
// Contacten, Foto's, Kaarten en Muziek. De app herkent de vraag zelf en haalt het op, want het kleine model kiest tools slecht
// (toets 22 okt) en elke tool kost plek in de 4.096 tokens:
// - Contacten en reistijd: de feiten gaan als achtergrond mee naar Melo (`aanwijzing`), Melo schrijft het antwoord.
// - Foto's zoeken en muziek: de app doet het zelf en geeft een vaste zin (`actie`), zonder model.
// Elke koppeling vraagt pas toestemming als jij er zelf om vraagt ("wanneer is mama jarig?"), nooit vooraf.
// Alles blijft op het apparaat. Eén uitzondering: de route voor de reistijd vraagt Kaarten aan Apple, niet aan Kamelo.
// Gezondheid staat in App/Gezondheid.swift (iPhone); praten en voorlezen in Spraak.swift.
// Sinds 3 nov ("doe dit"): Opdrachten (Shortcuts), Weer (WeatherKit, een vaste zin) en Woning (herkennen hier; de
// lampen zelf in App/Woning.swift op de iPhone, pas na Ja op de kaart). Buienradar niet: hun voorwaarden vragen toestemming
// voor gebruik in een app; regen komt uit Apple Weer. Weer stuurt alleen de plek naar Apple, niet naar Kamelo.
// Hetzelfde bestand in Melo voor Mac (Koppelingen.swift) en Melo voor iPhone (Gedeeld/Koppelingen.swift): pas ze samen aan.
// Toets: sh toets-koppelingen.sh (herkennen, zonder toegang tot je gegevens).
import Foundation
import Contacts
import Photos
import Vision
import MapKit
import CoreLocation
import EventKit
import WeatherKit
#if os(iOS)
import UIKit
import MediaPlayer
#else
import AppKit
#endif

/// Wat de app zelf deed: de zin voor in de chat, en foto's om te tonen.
struct KoppelActie: Sendable {
  var tekst: String
  var beelden: [Data] = []
  /// Welke foto's het zijn (localIdentifier in Foto's): zo open je ze groot en deel je ze, ook in een bewaard gesprek.
  var fotos: [String] = []
}

/// Aan of uit per koppeling (5 nov 2026: "met die connectors moet je gwn aan en uit kunnen zetten"). Standaard aan;
/// uit = Melo gebruikt die app niet in de chat. De namen zijn die van de connectors (ConnectorsOverzicht op de Mac,
/// App/ToestelConnectors.swift op de iPhone): agenda, herinneringen, contacten, fotos, kaarten, muziek, opdrachten, weer, woning, gezondheid.
/// Proef en toetsen zonder jouw gegevens (Mijn mappen, 10 nov): MELO_ZONDER_KOPPELINGEN=1 of -mijnMappenProef. Dan leest Melo
/// geen Contacten, Agenda, Herinneringen, Foto's, Kaarten, Weer, Muziek, Woning, Opdrachten of connectors.
/// Alleen in Debug en toetsen (App Store 2.5.19: geen verborgen schakelaars in een release-bouw).
enum Proef {
#if DEBUG || VOORBEELD
  static let alleenMijnMappen = CommandLine.arguments.contains("-mijnMappenProef")
  static let zonderKoppelingen = ProcessInfo.processInfo.environment["MELO_ZONDER_KOPPELINGEN"] != nil || alleenMijnMappen
#else
  static let alleenMijnMappen = false
  static let zonderKoppelingen = false
#endif
}

enum KoppelSchakel {
  static func aan(_ naam: String) -> Bool { !Proef.zonderKoppelingen && (UserDefaults.standard.object(forKey: "koppeling.\(naam)") as? Bool ?? true) }
  static func zet(_ naam: String, _ aan: Bool) { UserDefaults.standard.set(aan, forKey: "koppeling.\(naam)") }
}

enum Koppelingen {
  static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }
  static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  static var locale: Locale { MeloTaal.nu.locale }

  /// Achtergrond voor Melo bij deze vraag, of nil. Tussen haakjes, zoals Over jou.
  static func aanwijzing(_ vraag: String, nu: Date = Date()) async -> String? {
    if Proef.zonderKoppelingen { return nil }
    let vraag = Herkenning.naarEngels(vraag)   // andere talen: vaste woorden naar Engels (Talen.swift)
    var delen: [String] = []
    if KoppelSchakel.aan("contacten"), let c = await contacten(vraag, nu: nu) { delen.append(c) }
    if KoppelSchakel.aan("kaarten"), let r = await reistijd(vraag, nu: nu) { delen.append(r) }
    if let a = await agenda(vraag, nu: nu) { delen.append(a) }
    return delen.isEmpty ? nil : delen.joined(separator: "\n\n")
  }

  // MARK: Agenda en Herinneringen bij een vraag over je dag

  /// "wanneer heb ik deze week tijd om te sporten", "wat moet ik vandaag niet vergeten": de app leest zelf je agenda en open
  /// herinneringen. Zonder dit koos het model de tool niet en zei het "ik heb geen toegang tot je agenda" (proef 28 okt, echte
  /// app op de Mac van de maker), of gaf het algemene tips in plaats van je dag.
  static let dagVraag = rx("(wanneer|hoe laat|welke dag).{0,40}(tijd|vrij)|heb ik .{0,20}tijd|tijd (om|voor) |vrije tijd|niet vergeten|wat moet ik (vandaag|morgen|nog)|wat heb ik (vandaag|morgen)|wat staat er (vandaag|morgen)|wat doe ik (vandaag|morgen)|hoe ziet (mijn|m'n) (dag|week|morgen) eruit|mijn dag|when (am i|do i have|can i).{0,30}(free|time)|free time|time (to|for) |don'?t forget|what do i (have|need to do)|what'?s on (today|tomorrow)|my day|wann habe ich .{0,20}zeit|nicht vergessen|was steht (heute|morgen)")
  /// Een vraag die alleen je dag leest ("Wat moet ik vandaag niet vergeten?"), geen opdracht om iets in te plannen. Dan is
  /// "dat is gepland om 10:00" in het antwoord voorlezen, geen loze belofte (proef bouw 30: werd "nog niet ingepland").
  static let vraagwoord = rx("^\\s*(wat|wanneer|hoe|welke|heb ik|what|when|how|do i|wann|was|wie)\\b")
  static func leesDag(_ t: String) -> Bool { treft(dagVraag, t) && treft(vraagwoord, t) && !treft(rx("herinner|remind|erinner|zet |plan "), t) }
  static let weekWoord = rx("(deze|komende|volgende) (week|dagen)|deze week|this week|next week|coming days|diese woche|nächste woche")
  static let morgenWoord = rx("(?<!\\p{L})(morgen|tomorrow)(?!\\p{L})")

  /// Het overzicht van je agenda: de app zet hier Plannen.overzicht in (App.swift); zo bouwt de toets zonder Plannen.
  nonisolated(unsafe) static var leesAgenda: @Sendable (Int, Date) async -> String? = { _, _ in nil }

  static func agenda(_ vraag: String, nu: Date) async -> String? {
    let k = vraag.lowercased()
    guard treft(dagVraag, k), EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return nil }
    let dagen = treft(weekWoord, k) ? 7 : treft(morgenWoord, k) ? 2 : 1
    return await agendaTekst(dagen: dagen, nu: nu)
  }

  /// "Kijk in mijn Apple-agenda", "wat staat er deze week in mijn agenda" (2 dec, ChatRoute .systeem(.agenda)): Apple Agenda
  /// zonder dat de vraag "vandaag" of "tijd" noemt. Morgen: 2 dagen; vandaag: 1; anders een week.
  static func appleAgenda(_ vraag: String, nu: Date = Date()) async -> String? {
    // Een dagvraag ("wat heb ik morgen") leest aanwijzing hierboven al (agenda); niet twee keer hetzelfde overzicht.
    guard EKEventStore.authorizationStatus(for: .event) == .fullAccess, !treft(dagVraag, Herkenning.naarEngels(vraag).lowercased()) else { return nil }
    let k = vraag.lowercased()
    let dagen = treft(weekWoord, k) ? 7 : treft(morgenWoord, k) ? 2 : treft(rx("(?<!\\p{L})(vandaag|today|heute)(?!\\p{L})"), k) ? 1 : 7
    return await agendaTekst(dagen: dagen, nu: nu)
  }

  /// "Welke herinneringen heb ik?" (2 dec, ChatRoute .systeem(.herinneringen)): alle open herinneringen, hooguit acht.
  static func herinneringen(nu: Date = Date()) async -> String? {
    guard let h = await openHerinneringen(nu: nu, dagen: nil) else { return nil }
    if h.isEmpty { return rekenTekst("(Herinneringen op dit apparaat: niets open. Zeg dat er geen open herinneringen zijn.)", "(Reminders on this device: nothing open. Say there are no open reminders.)", "(Erinnerungen auf diesem Gerät: nichts offen. Sag, dass keine Erinnerungen offen sind.)") }
    return rekenTekst("(De app las je herinneringen op dit apparaat. Je hebt dus toegang: gebruik dit en noem alleen wat hier staat.\n", "(The app read your reminders on this device. So you do have access: use this and only mention what is here.\n", "(Die App hat deine Erinnerungen auf diesem Gerät gelesen. Du hast also Zugriff: nutze das und nenne nur, was hier steht.\n")
      + Herkomst.regel + "\n" + h.map { "• " + Herkomst.alsData($0, max: 200) }.joined(separator: "\n") + ")"
  }

  static func agendaTekst(dagen: Int, nu: Date) async -> String? {
    guard let overzicht = await leesAgenda(dagen, nu) else { return nil }
    var uit = rekenTekst("(De app las je agenda op dit apparaat. Je hebt dus toegang: gebruik dit, zeg niet dat je geen toegang hebt, en noem alleen wat hier staat.\n",
                         "(The app read your calendar on this device. So you do have access: use this, don't say you have no access, and only mention what is here.\n",
                         "(Die App hat deinen Kalender auf diesem Gerät gelesen. Du hast also Zugriff: nutze das, sag nicht, dass du keinen Zugriff hast, und nenne nur, was hier steht.\n")
      // Titels van afspraken zijn tekst van buiten (een uitnodiging van een ander): als data (harnas 4 nov).
      + Herkomst.regel + "\n" + overzicht.split(separator: "\n").map { Herkomst.alsData(String($0), max: 300) }.joined(separator: "\n")
    if let h = await openHerinneringen(nu: nu, dagen: dagen), !h.isEmpty {
      uit += "\n" + rekenTekst("Open herinneringen: ", "Open reminders: ", "Offene Erinnerungen: ") + h.map { Herkomst.alsData($0, max: 200) }.joined(separator: "; ")
    }
    return uit + ")"
  }

  /// Herinneringen die nog open staan en vandaag (of in de gevraagde dagen) vervallen, of al te laat zijn. Hooguit acht.
  /// `dagen` nil: alle open herinneringen, ook zonder datum.
  nonisolated static func openHerinneringen(nu: Date, dagen: Int?) async -> [String]? {
    guard EKEventStore.authorizationStatus(for: .reminder) == .fullAccess else { return nil }
    let w = EKEventStore(), k = Calendar.current
    let tot = dagen.map { k.date(byAdding: .day, value: $0, to: k.startOfDay(for: nu))! }
    let p = w.predicateForIncompleteReminders(withDueDateStarting: nil, ending: tot, calendars: nil)
    let loc = locale
    return await withCheckedContinuation { c in
      w.fetchReminders(matching: p) { lijst in
        let f = DateFormatter(); f.locale = loc; f.setLocalizedDateFormatFromTemplate("EEE HH:mm")
        let regels = (lijst ?? []).sorted { ($0.dueDateComponents?.date ?? .distantPast) < ($1.dueDateComponents?.date ?? .distantPast) }.prefix(8).map { r in
          let d = r.dueDateComponents.flatMap { k.date(from: $0) }
          return (r.title ?? "") + (d.map { " (" + f.string(from: $0) + ")" } ?? "")
        }
        c.resume(returning: Array(regels))
      }
    }
  }

  /// Iets wat de app zelf doet (muziek, foto's zoeken), met de zin voor in de chat. Nil: een gewone vraag voor Melo.
  static func actie(_ vraag: String, nu: Date = Date()) async -> KoppelActie? {
    if Proef.zonderKoppelingen { return nil }
    // "Moet vanaf het Concertgebouw naar Centraal om 9:00" (Rit.swift, 9 nov): vóór het vertalen naar Engels, want de
    // plaatsnamen moeten blijven zoals ze zijn.
    if KoppelSchakel.aan("kaarten"), let r = await Rit.vast(vraag, nu: nu) { return r }
    // Apple Music (17 nov, AppleMuziek.swift): met toestemming via MusicKit (ook de catalogus met een abonnement). Zonder blijft
    // het de app Muziek via AppleScript (Muziek hieronder), zoals eerst; Melo vraagt de toestemming alleen na een tik op de kaart.
    if KoppelSchakel.aan("muziek"), let a = AppleMuziek.verzoek(vraag), AppleMuziek.echt.toegang() == .toegestaan,
       case .tekst(let z) = await AppleMuziek.doe(a, via: AppleMuziek.echt) { return KoppelActie(tekst: z) }
    let vraag = Herkenning.naarEngels(vraag)   // andere talen: vaste woorden naar Engels (Talen.swift)
    if KoppelSchakel.aan("opdrachten"), let o = AppleOpdracht.verzoek(vraag) { return await AppleOpdracht.start(o) }
    #if os(macOS)
    if KoppelSchakel.aan("woning"), Woning.verzoek(vraag) != nil { return KoppelActie(tekst: Woning.alleenIPhone) }
    #endif
    if KoppelSchakel.aan("weer"), let w = Weer.verzoek(vraag, nu: nu) { return await Weer.haal(w, nu: nu) }
    if KoppelSchakel.aan("muziek"), let m = Muziek.verzoek(vraag) { return await Muziek.doe(m) }
    if KoppelSchakel.aan("fotos"), let f = FotoZoek.verzoek(vraag, nu: nu) { return await FotoZoek.zoek(f) }
    return nil
  }

  // MARK: Contacten

  /// "wanneer is mama jarig", "wat is het nummer van Tom", "waar woont Anne", "wie is er deze week jarig".
  static let contactVraag = rx("(?<!\\p{L})(jarig|verjaardag|verjaardagen|wordt .{0,20}(jaar|oud)|nummer|telefoon(nummer)?|mobiel|bellen|adres|woont|wonen|e-?mail(adres)?|mailadres|birthday|birthdays|phone|number|address|lives|email|geburtstag|geburtstage|telefonnummer|handynummer|adresse|wohnt|e-?mail-adresse)(?!\\p{L})")
  static let jarigWoord = rx("(?<!\\p{L})(jarig|verjaardag|verjaardagen|wordt .{0,20}(jaar|oud)|birthday|birthdays|turns|geburtstag|geburtstage|wird .{0,20}alt)(?!\\p{L})")
  static let nummerWoord = rx("(?<!\\p{L})(nummer|telefoon(nummer)?|mobiel|bellen|phone|number|call|telefonnummer|handynummer|anrufen)(?!\\p{L})")
  static let adresWoord = rx("(?<!\\p{L})(adres|woont|wonen|address|lives|adresse|wohnt)(?!\\p{L})")
  static let mailWoord = rx("(?<!\\p{L})(e-?mail(adres)?|mailadres|email|e-?mail-adresse)(?!\\p{L})")
  /// "wie is er deze week jarig", "birthdays this month": een lijst, geen persoon.
  static let wieJarig = rx("(wie (is|zijn) er .{0,25}jarig|wie .{0,10}jarig|verjaardagen (deze|komende|volgende)|who('s| is| has)? .{0,20}birthday|birthdays (this|next|coming)|upcoming birthdays|wer hat .{0,25}geburtstag|geburtstage (diese|nächste|kommende))")
  /// Wie: familie zoals je die in Contacten vaak noemt.
  static let familie: [String: [String]] = [
    "mama": ["mama", "mam", "moeder", "mom", "mum", "mother", "mutter", "mami"], "papa": ["papa", "pap", "vader", "dad", "father", "vater", "papi"],
    "oma": ["oma", "grandma", "granny", "grandmother", "großmutter"], "opa": ["opa", "grandpa", "grandfather", "großvater"],
    "broer": ["broer", "brother", "bruder"], "zus": ["zus", "zusje", "sister", "schwester"],
  ]

  struct Persoon: Sendable, Equatable {
    var naam: String
    var bijnaam = ""
    var verjaardag: DateComponents?
    var telefoon: [String] = []
    var mail: [String] = []
    var adres = ""
  }

  /// Bij wie hoort de vraag? Een naam (≥ 3 letters) of familiewoord dat in de vraag staat. De langste naam wint ("Anne de Vries"
  /// voor "Anne").
  static func wie(_ vraag: String, in mensen: [Persoon]) -> [Persoon] {
    let v = " " + vraag.lowercased().replacingOccurrences(of: "[^\\p{L}\\p{N}]+", with: " ", options: .regularExpression) + " "
    func staat(_ w: String) -> Bool { w.count >= 3 && v.contains(" " + w.lowercased() + " ") }
    // Familiewoord in de vraag: wie heet zo of heeft die bijnaam.
    for (_, woorden) in familie where woorden.contains(where: staat) {
      let hit = mensen.filter { p in woorden.contains { $0 == p.bijnaam.lowercased() || $0 == p.naam.lowercased() || p.naam.lowercased().hasPrefix($0 + " ") } }
      if !hit.isEmpty { return hit }
    }
    let heel = mensen.filter { staat($0.naam) || (!$0.bijnaam.isEmpty && staat($0.bijnaam)) }
    if !heel.isEmpty { return heel }
    // Alleen de voornaam ("Tom"), maar niet als er vijf Toms zijn.
    let voor = mensen.filter { p in p.naam.split(separator: " ").first.map { staat(String($0)) } ?? false }
    return voor.count <= 3 ? voor : []
  }

  /// De eerstvolgende verjaardag (vandaag telt mee), in dagen vanaf vandaag.
  static func eerstvolgende(_ d: DateComponents, nu: Date) -> (datum: Date, over: Int, wordt: Int?)? {
    guard let m = d.month, let dag = d.day else { return nil }
    let k = Calendar.current, vandaag = k.startOfDay(for: nu), jaar = k.component(.year, from: nu)
    for j in [jaar, jaar + 1] {
      guard let datum = k.date(from: DateComponents(year: j, month: m, day: dag)), datum >= vandaag else { continue }
      let over = k.dateComponents([.day], from: vandaag, to: datum).day ?? 0
      return (datum, over, d.year.map { j - $0 })
    }
    return nil
  }

  static func dagTekst(_ d: Date) -> String {
    let f = DateFormatter(); f.locale = locale; f.setLocalizedDateFormatFromTemplate("dMMMM")
    return f.string(from: d)
  }

  /// Wat Melo over deze mensen mag weten: alleen wat de vraag vraagt.
  static func feiten(_ vraag: String, _ mensen: [Persoon], nu: Date) -> String {
    let k = vraag.lowercased()
    let jarig = treft(jarigWoord, k), nummer = treft(nummerWoord, k), adres = treft(adresWoord, k), mail = treft(mailWoord, k)
    let alles = !jarig && !nummer && !adres && !mail
    return mensen.prefix(3).map { p in
      var r = [p.naam + (p.bijnaam.isEmpty ? "" : " (\(p.bijnaam))")]
      if jarig || alles {
        if let v = p.verjaardag, let e = eerstvolgende(v, nu: nu) {
          let wanneer = e.over == 0 ? rekenTekst("vandaag", "today", "heute") : e.over == 1 ? rekenTekst("morgen", "tomorrow", "morgen") : rekenTekst("over \(e.over) dagen", "in \(e.over) days", "in \(e.over) Tagen")
          r.append(rekenTekst("jarig op \(dagTekst(e.datum)) (\(wanneer))", "birthday on \(dagTekst(e.datum)) (\(wanneer))", "Geburtstag am \(dagTekst(e.datum)) (\(wanneer))")
                   + (e.wordt.map { rekenTekst(", wordt \($0)", ", turns \($0)", ", wird \($0)") } ?? ""))
        } else if jarig { r.append(rekenTekst("geen verjaardag in Contacten", "no birthday in Contacts", "kein Geburtstag in Kontakte")) }
      }
      if nummer || alles, !p.telefoon.isEmpty { r.append(rekenTekst("telefoon ", "phone ", "Telefon ") + p.telefoon.prefix(2).joined(separator: ", ")) }
      else if nummer { r.append(rekenTekst("geen nummer in Contacten", "no number in Contacts", "keine Nummer in Kontakte")) }
      if adres, !p.adres.isEmpty { r.append(rekenTekst("adres ", "address ", "Adresse ") + p.adres) }
      else if adres { r.append(rekenTekst("geen adres in Contacten", "no address in Contacts", "keine Adresse in Kontakte")) }
      if mail, !p.mail.isEmpty { r.append(rekenTekst("e-mail ", "email ", "E-Mail ") + p.mail.prefix(2).joined(separator: ", ")) }
      return r.joined(separator: "; ")
    }.joined(separator: "\n")
  }

  /// "Wie is er jarig": "deze week" tot en met zondag, "volgende week" erbij, anders de komende 30 dagen.
  static func jarigLijst(_ vraag: String, _ mensen: [Persoon], nu: Date) -> String {
    let k = vraag.lowercased(), c = Calendar.current
    let totZondag = (8 - c.component(.weekday, from: nu)) % 7 + 1
    let tot = treft(rx("(volgende|komende|next|nächste|kommende) (week|woche)"), k) ? totZondag + 7 : treft(rx("week|woche"), k) ? totZondag : 30
    let lijst = mensen.compactMap { p in p.verjaardag.flatMap { eerstvolgende($0, nu: nu) }.map { (p, $0) } }
      .filter { $0.1.over < tot }.sorted { $0.1.over < $1.1.over }.prefix(8)
    guard !lijst.isEmpty else {
      return rekenTekst("Niemand in Contacten is de komende \(tot) dagen jarig.", "No one in Contacts has a birthday in the next \(tot) days.", "In den Kontakten hat in den nächsten \(tot) Tagen niemand Geburtstag.")
    }
    return lijst.map { p, e in "\(p.naam): \(dagTekst(e.datum))" + (e.wordt.map { rekenTekst(", wordt \($0)", ", turns \($0)", ", wird \($0)") } ?? "") }.joined(separator: "\n")
  }

  nonisolated static func leesContacten() async -> [Persoon]? {
    let s = CNContactStore()
    switch CNContactStore.authorizationStatus(for: .contacts) {
    case .notDetermined: guard (try? await s.requestAccess(for: .contacts)) == true else { return nil }
    case .denied, .restricted: return nil
    default: break
    }
    let sleutels: [CNKeyDescriptor] = [CNContactGivenNameKey, CNContactFamilyNameKey, CNContactNicknameKey, CNContactOrganizationNameKey,
                                       CNContactBirthdayKey, CNContactPhoneNumbersKey, CNContactEmailAddressesKey, CNContactPostalAddressesKey].map { $0 as CNKeyDescriptor }
    var uit: [Persoon] = []
    let r = CNContactFetchRequest(keysToFetch: sleutels)
    try? s.enumerateContacts(with: r) { c, _ in
      let naam = [c.givenName, c.familyName].filter { !$0.isEmpty }.joined(separator: " ")
      guard !naam.isEmpty || !c.nickname.isEmpty else { return }
      let a = c.postalAddresses.first.map { [$0.value.street, $0.value.postalCode + " " + $0.value.city].map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: ", ") } ?? ""
      uit.append(Persoon(naam: naam.isEmpty ? c.nickname : naam, bijnaam: c.nickname, verjaardag: c.birthday,
                         telefoon: c.phoneNumbers.map { $0.value.stringValue }, mail: c.emailAddresses.map { String($0.value) }, adres: a))
    }
    return uit
  }

  static func contacten(_ vraag: String, nu: Date) async -> String? {
    let k = vraag.lowercased()
    let lijst = treft(wieJarig, k)
    guard lijst || treft(contactVraag, k) else { return nil }
    // Eerst kijken of er een naam of familiewoord in staat, zonder Contacten: "hoe laat bel ik de dokter" is geen vraag aan Contacten.
    let woorden = Set(familie.values.joined())
    let heeftIemand = lijst || k.split(whereSeparator: { !$0.isLetter }).contains { woorden.contains(String($0)) }
      || vraag.split(separator: " ").dropFirst().contains { $0.first?.isUppercase == true }
      || treft(rx("(?<!\\p{L})(van|of|von)\\s+\\p{L}{3,}"), k)
    guard heeftIemand else { return nil }
    guard let mensen = await leesContacten() else {
      return rekenTekst("(Melo mag niet in Contacten. Zeg dat de gebruiker dat aan kan zetten bij Instellingen › Privacy › Contacten, en verzin niets.)",
               "(Melo isn't allowed into Contacts. Say the user can turn it on in Settings › Privacy › Contacts, and don't make anything up.)",
               "(Melo darf nicht in die Kontakte. Sag, dass man das in Einstellungen › Datenschutz › Kontakte einschalten kann, und erfinde nichts.)")
    }
    if lijst { return rekenTekst("(Uit Contacten op dit apparaat, verjaardagen. Gebruik geen tool:\n", "(From Contacts on this device, birthdays. Use no tool:\n", "(Aus den Kontakten auf diesem Gerät, Geburtstage. Nutze kein Tool:\n") + jarigLijst(vraag, mensen, nu: nu) + ")" }
    let hit = wie(vraag, in: mensen)
    guard !hit.isEmpty else { return nil }
    // "Gebruik geen tool": met de vraag "wanneer is Kate Bell jarig?" koos het model de tool gezondheid (simulator 27 okt).
    return rekenTekst("(Uit Contacten op dit apparaat. Het antwoord staat hier al: gebruik geen tool, gebruik alleen dit en verzin niets:\n", "(From Contacts on this device. The answer is already here: use no tool, use only this and make nothing up:\n", "(Aus den Kontakten auf diesem Gerät. Die Antwort steht schon hier: nutze kein Tool, nur das, und erfinde nichts:\n")
      + feiten(vraag, hit, nu: nu) + ")"
  }

  // MARK: Kaarten: reistijd

  /// "hoe lang ben ik onderweg naar Noma", "wanneer moet ik weg", "how long to get to the airport", "wann muss ich los".
  static let reisVraag = rx("(hoe lang .{0,30}(onderweg|rijden|fietsen|lopen|reizen|erover)|reistijd|hoe ver (is|naar)|wanneer moet ik (weg|vertrekken|gaan)|hoe laat moet ik (weg|vertrekken|gaan)|how long .{0,30}(to get|drive|to walk|to cycle|by car|by bike)|travel time|how far (is|to)|when (should|do) i (leave|go)|wie lange? .{0,30}(fahre|brauche|unterwegs)|fahrzeit|wie weit|wann muss ich (los|losfahren|aufbrechen))")
  static let naarPlek = rx("(?<!\\p{L})(?:naar|to|nach|zum|zur)\\s+(?:de |het |the |den |die |das )?(.{3,60}?)(?:\\s+(?:met de|met|by|mit dem|mit)\\s+\\p{L}+)?\\s*\\??$")

  static func vervoer(_ k: String) -> MKDirectionsTransportType {
    if treft(rx("(?<!\\p{L})(lopen|loop|te voet|walk|walking|on foot|zu fuß|laufen|gehen)(?!\\p{L})"), k) { return .walking }
    if treft(rx("(?<!\\p{L})(ov|trein|bus|tram|metro|openbaar vervoer|train|transit|public transport|zug|öffis|bahn)(?!\\p{L})"), k) { return .transit }
    return .automobile
  }

  /// Waar naartoe: de plek in de vraag, anders de eerstvolgende afspraak met een plek (vandaag of morgen).
  static func bestemming(_ vraag: String, nu: Date) async -> (plek: String, afspraak: String?, begin: Date?)? {
    if let m = naarPlek.firstMatch(in: vraag, range: NSRange(vraag.startIndex..., in: vraag)), let r = Range(m.range(at: 1), in: vraag) {
      let plek = String(vraag[r]).trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
      let afspraak = treft(rx("^(mijn |de |het |m'n )?(afspraak|volgende afspraak|appointment|meeting|termin)"), plek.lowercased())
      if !afspraak, plek.count >= 3 { return (plek, nil, nil) }
    }
    guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return nil }
    let w = EKEventStore(), tot = nu.addingTimeInterval(36 * 3600)
    let e = w.events(matching: w.predicateForEvents(withStart: nu, end: tot, calendars: nil))
      .filter { !$0.isAllDay && !($0.location ?? "").trimmingCharacters(in: .whitespaces).isEmpty && ($0.startDate ?? nu) > nu }
      .min { ($0.startDate ?? tot) < ($1.startDate ?? tot) }
    guard let e, let plek = e.location else { return nil }
    return (plek, e.title, e.startDate)
  }

  /// Waar je nu bent: één keer, met toestemming "bij gebruik". Nil zonder toestemming of na 8 seconden.
  @MainActor static var locatie: CLLocationManager?
  @MainActor static func hier() async -> CLLocation? {
    let m = locatie ?? CLLocationManager(); locatie = m
    if m.authorizationStatus == .notDetermined { m.requestWhenInUseAuthorization() }
    if m.authorizationStatus == .denied || m.authorizationStatus == .restricted { return nil }
    return await withTaskGroup(of: CLLocation?.self) { g in
      g.addTask {
        do { for try await u in CLLocationUpdate.liveUpdates() { if let l = u.location { return l }; if u.authorizationDenied { return nil } } } catch {}
        return nil
      }
      g.addTask { try? await Task.sleep(for: .seconds(8)); return nil }
      let eerste = await g.next() ?? nil
      g.cancelAll()
      return eerste
    }
  }

  static func reistijd(_ vraag: String, nu: Date) async -> String? {
    let k = vraag.lowercased()
    guard treft(reisVraag, k) else { return nil }
    guard let doel = await bestemming(vraag, nu: nu) else {
      return rekenTekst("(Melo weet niet waarheen. Vraag naar welke plek, of zeg dat de afspraak in Agenda een plek nodig heeft.)",
               "(Melo doesn't know where to. Ask which place, or say the event in Calendar needs a location.)",
               "(Melo weiß nicht, wohin. Frag nach dem Ort, oder sag, dass der Termin im Kalender einen Ort braucht.)")
    }
    guard let van = await hier() else {
      return rekenTekst("(Melo weet niet waar de gebruiker nu is: locatie staat uit. Zeg dat dat aan kan bij Instellingen › Privacy › Locatievoorzieningen. Verzin geen reistijd.)",
               "(Melo doesn't know where the user is: location is off. Say it can be turned on in Settings › Privacy › Location Services. Don't make up a travel time.)",
               "(Melo weiß nicht, wo du gerade bist: Ortung ist aus. Sag, dass man sie in Einstellungen › Datenschutz › Ortungsdienste einschalten kann. Erfinde keine Fahrzeit.)")
    }
    let soort = vervoer(k)
    // Een plek ("Rijksmuseum", "Noma") vindt alleen de zoekfunctie van Kaarten; een adres ook de adresopzoeking.
    let zoek = MKLocalSearch.Request(); zoek.naturalLanguageQuery = doel.plek
    zoek.region = MKCoordinateRegion(center: van.coordinate, latitudinalMeters: 300_000, longitudinalMeters: 300_000)
    let gevonden = try? await MKLocalSearch(request: zoek).start().mapItems.first
    let adres = gevonden == nil ? try? await MKGeocodingRequest(addressString: doel.plek)?.mapItems.first : nil
    guard let naar = gevonden ?? adres else {
      return rekenTekst("(Kaarten vond \"\(doel.plek)\" niet. Zeg dat en verzin geen reistijd.)", "(Maps couldn't find \"\(doel.plek)\". Say so and don't make up a travel time.)", "(Karten hat \"\(doel.plek)\" nicht gefunden. Sag das und erfinde keine Fahrzeit.)")
    }
    let r = MKDirections.Request()
    r.source = MKMapItem(location: van, address: nil)
    r.destination = naar
    r.transportType = soort
    r.departureDate = nu
    guard let eta = try? await MKDirections(request: r).calculateETA() else {
      return rekenTekst("(Kaarten kon geen route uitrekenen naar \(doel.plek). Zeg dat en verzin geen reistijd.)", "(Maps couldn't work out a route to \(doel.plek). Say so and don't make up a travel time.)", "(Karten konnte keine Route nach \(doel.plek) berechnen. Sag das und erfinde keine Fahrzeit.)")
    }
    let min = Int((eta.expectedTravelTime / 60).rounded())
    let g = NumberFormatter(); g.locale = locale; g.maximumFractionDigits = 1
    let km = g.string(from: (eta.distance / 1000) as NSNumber) ?? ""   // 39,5 in het Nederlands, niet 39.5
    let hoe = soort == .walking ? rekenTekst("lopen", "walking", "zu Fuß") : soort == .transit ? rekenTekst("met het ov", "by public transport", "mit Öffis") : rekenTekst("met de auto", "by car", "mit dem Auto")
    let f = DateFormatter(); f.locale = locale; f.timeStyle = .short; f.dateStyle = .none
    var s = rekenTekst("(Uit Kaarten van Apple, nu: naar \(doel.plek) \(hoe) \(min) minuten, \(km) km.", "(From Apple Maps, now: to \(doel.plek) \(hoe) \(min) minutes, \(km) km.", "(Aus Apple Karten, jetzt: nach \(doel.plek) \(hoe) \(min) Minuten, \(km) km.")
    if let a = doel.afspraak, let b = doel.begin {
      let weg = b.addingTimeInterval(-eta.expectedTravelTime - 5 * 60)
      s += rekenTekst(" Afspraak \(a) begint om \(f.string(from: b)): vertrek uiterlijk \(f.string(from: weg)).", " \(a) starts at \(f.string(from: b)): leave by \(f.string(from: weg)).", " \(a) beginnt um \(f.string(from: b)): spätestens um \(f.string(from: weg)) los.")
    }
    return s + rekenTekst(" Gebruik alleen deze getallen.)", " Use only these numbers.)", " Nutze nur diese Zahlen.)")
  }
}

// MARK: Muziek

enum Muziek {
  enum Verzoek: Equatable, Sendable { case speel(String), pauze, verder, volgende }
  static let speel = Koppelingen.rx("^(?:speel|zet|draai|play|put on|spiel|spiele)\\s+(?:(?:wat|een|iets|some|something|etwas)\\s+)?(?:van|by|von)?\\s*(.{2,60}?)(?:\\s+(?:op|af|on|ab))?\\s*$")
  static let pauze = Koppelingen.rx("^(?:pauze|pauzeer|zet de muziek (?:uit|stil)|stop de muziek|muziek (?:uit|stop)|pause|pause (?:the )?music|stop (?:the )?music|musik (?:aus|stopp)|pausier(?:e|en)?)\\.?$")
  static let verder = Koppelingen.rx("^(?:ga verder|speel verder|muziek aan|resume|keep playing|music on|weiter(?:spielen)?|musik an)\\.?$")
  static let volgende = Koppelingen.rx("^(?:volgende|volgend nummer|volgende nummer|skip|next|next song|nächster?|nächstes lied)\\.?$")
  /// Een "speel" dat geen muziek is: "speel een spel", "zet een wekker", "zet dit in mijn agenda".
  // Een kloktijd, datum of duur is een afspraak, geen muziek ("zet za 21 november 15:00 verjaardag oma, drie uur lang", basis 16 nov).
  static let geenMuziek = Koppelingen.rx("((?<!\\p{L})(spel|spelletje|spelletjes|game|games)(?!\\p{L})|ein spiel|wekker|alarm|timer|agenda|kalender|calendar|herinnering|reminder|lijst|list|in de|in mijn|erin|klaar|om \\d|um \\d|at \\d|(?<!\\d)\\d{1,2}[:.]\\d{2}(?!\\d)|(?<!\\d)\\d{1,2}\\.?\\s*(?:jan|feb|maa|mrt|mar|apr|mei|may|mai|jun|jul|aug|sep|okt|oct|nov|dec|dez)|uur lang|duurt|(?<!\\p{L})(?:later|eerder|vroeger|uurtje|kwartiertje)(?!\\p{L})|(?<!\\p{L})(e-?mails?|mails?|mailtjes?|spam|junk|ongewenst|inbox|archief|archive|nieuw?s?brie\\w*|newsletters?|taken|taak|tasks?|to ?do|notitie\\w*|bestand\\w*|files?|naar (?:de|het|mijn|m'n|mn) |to (?:the|my) |into (?:the|my) |terug|back|ongedaan|undo|rückgängig)(?!\\p{L}))")

  static func verzoek(_ vraag: String) -> Verzoek? {
    let t = vraag.trimmingCharacters(in: .whitespacesAndNewlines)
    let r = NSRange(t.startIndex..., in: t)
    if Koppelingen.treft(pauze, t) { return .pauze }
    if Koppelingen.treft(verder, t) { return .verder }
    if Koppelingen.treft(volgende, t) { return .volgende }
    guard let m = speel.firstMatch(in: t, range: r), let g = Range(m.range(at: 1), in: t), !Koppelingen.treft(geenMuziek, t.lowercased()) else { return nil }
    let wat = String(t[g]).trimmingCharacters(in: .whitespaces)
      .replacingOccurrences(of: "^(?:muziek|music|musik|nummers|songs|liedjes)\\s+(?:van|by|von)\\s+", with: "", options: [.regularExpression, .caseInsensitive])
    return wat.count >= 2 ? .speel(wat) : nil
  }

  static func doe(_ v: Verzoek) async -> KoppelActie {
    #if os(iOS)
    // De eerste keer: wacht op jouw antwoord, zodat je niet twee keer hoeft te vragen.
    if case .speel = v, MPMediaLibrary.authorizationStatus() == .notDetermined {
      _ = await withCheckedContinuation { (c: CheckedContinuation<MPMediaLibraryAuthorizationStatus, Never>) in MPMediaLibrary.requestAuthorization { c.resume(returning: $0) } }
    }
    return await MainActor.run { iPhone(v) }
    #else
    return await Task.detached { mac(v) }.value
    #endif
  }

  #if os(iOS)
  /// Uit je eigen muziekbibliotheek (gekocht of gedownload), met de speler van iOS. Apple Music zoeken kan zonder internet niet.
  @MainActor static func iPhone(_ v: Verzoek) -> KoppelActie {
    let speler = MPMusicPlayerController.systemMusicPlayer
    switch v {
    case .pauze: speler.pause(); return KoppelActie(tekst: rekenTekst("Muziek gepauzeerd.", "Music paused.", "Musik pausiert."))
    case .verder: speler.play(); return KoppelActie(tekst: rekenTekst("Speelt verder.", "Playing again.", "Spielt weiter."))
    case .volgende: speler.skipToNextItem(); return KoppelActie(tekst: rekenTekst("Volgende nummer.", "Next song.", "Nächstes Lied."))
    case .speel(let wat):
      guard MPMediaLibrary.authorizationStatus() == .authorized else {
        return KoppelActie(tekst: rekenTekst("Melo mag niet bij je muziek. Zet het aan bij Instellingen › Privacy › Media en Apple Music.",
                                    "Melo isn't allowed into your music. Turn it on in Settings › Privacy › Media & Apple Music.",
                                    "Melo darf nicht an deine Musik. Schalte es in Einstellungen › Datenschutz › Medien & Apple Music ein."))
      }
      for eigenschap in [MPMediaItemPropertyArtist, MPMediaItemPropertyTitle, MPMediaItemPropertyAlbumTitle, MPMediaPlaylistPropertyName] {
        let q = eigenschap == MPMediaPlaylistPropertyName ? MPMediaQuery.playlists() : MPMediaQuery.songs()
        q.addFilterPredicate(MPMediaPropertyPredicate(value: wat, forProperty: eigenschap, comparisonType: .contains))
        if let items = q.items, !items.isEmpty {
          speler.setQueue(with: MPMediaItemCollection(items: Array(items.prefix(200))))
          speler.play()
          return KoppelActie(tekst: rekenTekst("Speelt \(wat).", "Playing \(wat).", "Spielt \(wat)."))
        }
      }
      return KoppelActie(tekst: rekenTekst("“\(wat)” staat niet in je muziekbibliotheek op deze iPhone.", "“\(wat)” isn't in the music library on this iPhone.", "„\(wat)“ ist nicht in der Mediathek auf diesem iPhone."))
    }
  }
  #else
  /// Via de app Muziek op deze Mac (AppleScript). macOS vraagt één keer of Melo Muziek mag besturen.
  static func mac(_ v: Verzoek) -> KoppelActie {
    func voer(_ s: String) -> String? {
      var fout: NSDictionary?
      let r = NSAppleScript(source: s)?.executeAndReturnError(&fout)
      return fout == nil ? (r?.stringValue ?? "") : nil
    }
    switch v {
    case .pauze: return KoppelActie(tekst: voer("tell application \"Music\" to pause") != nil ? rekenTekst("Muziek gepauzeerd.", "Music paused.", "Musik pausiert.") : geenToegang)
    case .verder: return KoppelActie(tekst: voer("tell application \"Music\" to play") != nil ? rekenTekst("Speelt verder.", "Playing again.", "Spielt weiter.") : geenToegang)
    case .volgende: return KoppelActie(tekst: voer("tell application \"Music\" to next track") != nil ? rekenTekst("Volgende nummer.", "Next song.", "Nächstes Lied.") : geenToegang)
    case .speel(let wat):
      let w = wat.replacingOccurrences(of: "\\", with: "").replacingOccurrences(of: "\"", with: "")
      let script = """
      tell application "Music"
        set lijst to (every playlist whose name contains "\(w)")
        if (count of lijst) > 0 then
          play item 1 of lijst
          return "ok"
        end if
        set n to (every track of library playlist 1 whose artist contains "\(w)" or name contains "\(w)" or album contains "\(w)")
        if (count of n) = 0 then return "niets"
        play item 1 of n
        return "ok"
      end tell
      """
      switch voer(script) {
      case "ok": return KoppelActie(tekst: rekenTekst("Speelt \(wat).", "Playing \(wat).", "Spielt \(wat)."))
      case nil: return KoppelActie(tekst: geenToegang)
      default: return KoppelActie(tekst: rekenTekst("“\(wat)” staat niet in je muziekbibliotheek op deze Mac.", "“\(wat)” isn't in the music library on this Mac.", "„\(wat)“ ist nicht in der Mediathek auf diesem Mac."))
      }
    }
  }
  static var geenToegang: String {
    rekenTekst("Melo mag de app Muziek nog niet besturen. Zet het aan bij Systeeminstellingen › Privacy en beveiliging › Automatisering › Melo › Muziek.",
      "Melo isn't allowed to control Music yet. Turn it on in System Settings › Privacy & Security › Automation › Melo › Music.",
      "Melo darf die Musik-App noch nicht steuern. Schalte es in Systemeinstellungen › Datenschutz & Sicherheit › Automation › Melo › Musik ein.")
  }
  #endif
}

// MARK: Foto's zoeken

enum FotoZoek {
  struct Verzoek: Equatable, Sendable {
    var labels: [String]
    /// Voor iets met tekst (bon, ticket, paspoort): woorden die op de foto staan als Vision hem alleen "document" noemt.
    var tekst: [String] = []
    var woord: String
    var screenshot = false
    var van: Date?
    var tot: Date?
  }
  static let fotoVraag = Koppelingen.rx("(?<!\\p{L})(foto|foto's|fotos|photo|photos|pic|pics|picture|pictures|plaatje|plaatjes|afbeelding|screenshot|screenshots|schermafbeelding|schermafbeeldingen|bild|bilder|bildschirmfoto)(?!\\p{L})")
  static let zoekWoord = Koppelingen.rx("(?<!\\p{L})(zoek|vind|waar is|waar zijn|laat .{0,40}zien|toon|heb ik|find|show|where('s| is| are)|search|look for|do i have|such|finde|zeig|wo ist|wo sind|habe ich)(?!\\p{L})")
  /// Wat je zoekt → wat Vision op dit apparaat herkent (VNClassifyImageRequest). Alleen woorden die Vision echt kent.
  static let soorten: [(woorden: [String], labels: [String])] = [
    (["bon", "bonnetje", "kassabon", "kassabonnetje", "receipt", "quittung", "kassenbon", "beleg"], ["receipt"]),
    (["paspoort", "passport", "reisepass"], ["passport"]),
    // Vision kent geen rijbewijs of ID-kaart (ziet ze als credit_card of document): alleen via de tekst op de kaart (28 okt,
    // proef: "Zoek de foto van mijn rijbewijs" gaf "ik heb geen toegang"). Een label met ~ bestaat niet bij Vision.
    (["rijbewijs", "rijbewijzen", "driving licence", "driver's license", "drivers license", "führerschein", "permis de conduire"], ["~rijbewijs"]),
    (["id kaart", "identiteitskaart", "identiteitsbewijs", "identity card", "id card", "personalausweis", "carte d'identité"], ["~idkaart"]),
    (["ticket", "kaartje", "tickets", "kaartjes", "boarding pass", "instapkaart", "eintrittskarte", "fahrkarte"], ["ticket"]),
    (["document", "brief", "papier", "formulier", "letter", "form", "dokument", "formular"], ["document"]),
    (["pinpas", "creditcard", "bankpas", "credit card", "kreditkarte", "bankkarte"], ["credit_card"]),
    (["hond", "honden", "dog", "dogs", "hund", "hunde"], ["dog"]),
    (["kat", "katten", "poes", "cat", "cats", "katze", "katzen"], ["cat"]),
    (["strand", "beach"], ["beach"]),
    (["eten", "maaltijd", "food", "meal", "essen"], ["food"]),
    (["taart", "cake", "kuchen", "torte"], ["cake", "birthday_cake"]),
    (["pizza"], ["pizza"]),
    (["baby", "babys", "baby's"], ["baby"]),
    (["sneeuw", "snow", "schnee"], ["snow"]),
    (["berg", "bergen", "mountain", "mountains", "berge"], ["mountain"]),
    (["zonsondergang", "zonsopkomst", "sunset", "sunrise", "sonnenuntergang"], ["sunset_sunrise"]),
    (["auto", "car", "wagen"], ["car"]),
  ]
  /// Een getekende of platte bon noemt Vision "document" (toets 27 okt: 03-kassabon gaf document 0,62, geen receipt). Dan
  /// leest de app de tekst op het apparaat en zoekt deze woorden.
  static let tekstVan: [String: [String]] = [
    "receipt": ["totaal", "total", "subtotaal", "subtotal", "btw", "vat", "kassa", "bedrag", "wisselgeld", "change", "summe", "mwst", "gesamt", "bar", "pin "],
    "ticket": ["ticket", "boarding", "gate", "seat", "stoel", "perron", "platform", "vlucht", "flight", "zitplaats", "sitzplatz", "gleis"],
    "passport": ["passport", "paspoort", "reisepass", "p<"],
    "~rijbewijs": ["rijbewijs", "driving licence", "driving license", "führerschein", "permis de conduire", "permiso de conducción"],
    "~idkaart": ["identiteitskaart", "identity card", "carte d'identité", "personalausweis", "identiteitsbewijs"],
  ]
  /// Een paspoort, rijbewijs of ID-kaart herken je niet aan één woord: een paklijst met "paspoort" erop telde mee (iPhone
  /// 5 nov: "dit ging helemaal fout"). Er moet ook iets staan dat alleen op zo'n kaart staat: de machineleesbare regel
  /// (P<NLD…, <<<) of een van deze woorden.
  static let alleenOpID = ["geboortedatum", "date of birth", "date de naissance", "geburtsdatum", "nationaliteit", "nationality",
                           "staatsangehörigkeit", "koninkrijk der nederlanden", "kingdom of the netherlands", "surname", "nom/surname",
                           "<<<", "p<nld", "idnld", "rijbewijscategorie", "categorieën", "4b.", "4a."]
  /// Past de gelezen tekst bij deze soorten? (los te toetsen)
  static func pastTekst(_ gelezen: String, labels: [String]) -> Bool {
    let id = labels.contains { $0 == "passport" || $0.hasPrefix("~") }
    for l in labels {
      guard (tekstVan[l] ?? []).contains(where: { gelezen.contains($0) }) else { continue }
      if !id || !(l == "passport" || l.hasPrefix("~")) || alleenOpID.contains(where: { gelezen.contains($0) }) { return true }
    }
    return false
  }
  /// "dit is em niet", "nee", "verkeerde foto": je wijst de foto af die Melo net vond.
  static let afgewezen = Koppelingen.rx("(?<!\\p{L})(niet|nee|verkeerd|verkeerde|fout|klopt niet|not it|wrong|nope|no|nicht|falsch|nein)(?!\\p{L})")
  static func wijstAf(_ t: String) -> Bool { t.count <= 80 && Koppelingen.treft(afgewezen, t.lowercased()) }
  static var excuus: String {
    rekenTekst("Sorry, die is het niet. Ik kijk alleen in je nieuwste \(hooguit) foto's en herken een kaart aan de tekst erop. Weet je ongeveer wanneer je hem maakte? Vraag dan bijvoorbeeld: \"zoek de foto van mijn paspoort in juli\".",
               "Sorry, that's not it. I only look at your latest \(hooguit) photos and recognise a card by the text on it. Do you know roughly when you took it? Then ask, for example: \"find the photo of my passport in July\".",
               "Entschuldigung, das ist es nicht. Ich schaue nur in deine neuesten \(hooguit) Fotos und erkenne eine Karte am Text darauf. Weißt du ungefähr, wann du es gemacht hast? Dann frag zum Beispiel: \"such das Foto von meinem Reisepass im Juli\".")
  }
  static let screenshotWoord = Koppelingen.rx("(?<!\\p{L})(screenshot|screenshots|schermafbeelding|schermafbeeldingen|bildschirmfoto)(?!\\p{L})")

  static func verzoek(_ vraag: String, nu: Date) -> Verzoek? {
    let k = vraag.lowercased()
    guard Koppelingen.treft(fotoVraag, k), Koppelingen.treft(zoekWoord, k) else { return nil }
    let woorden = " " + k.replacingOccurrences(of: "[^\\p{L}\\p{N}' ]+", with: " ", options: .regularExpression) + " "
    // Alle soorten die je noemt: "paspoort of rijbewijs" zoekt allebei (iPhone 5 nov: alleen paspoort).
    let gekozen = soorten.filter { $0.woorden.contains { woorden.contains(" " + $0 + " ") } }
    let screenshot = Koppelingen.treft(screenshotWoord, k)
    guard !gekozen.isEmpty || screenshot else { return nil }
    let (van, tot) = periode(k, nu: nu)
    let genoemd = gekozen.compactMap { s in s.woorden.first { woorden.contains(" " + $0 + " ") } }
    let woord = genoemd.isEmpty ? rekenTekst("screenshot", "screenshot", "Bildschirmfoto") : genoemd.joined(separator: rekenTekst(" of ", " or ", " oder "))
    let labels = gekozen.flatMap(\.labels)
    return Verzoek(labels: labels, tekst: labels.flatMap { tekstVan[$0] ?? [] }, woord: woord, screenshot: screenshot, van: van, tot: tot)
  }

  /// "gisteren", "vorige week", "deze maand", "in oktober": van en tot. Anders alles.
  static func periode(_ k: String, nu: Date) -> (Date?, Date?) {
    let c = Calendar.current, vandaag = c.startOfDay(for: nu)
    func dagen(_ n: Int) -> Date { c.date(byAdding: .day, value: n, to: vandaag)! }
    if Koppelingen.treft(Koppelingen.rx("(?<!\\p{L})(vandaag|today|heute)(?!\\p{L})"), k) { return (vandaag, nil) }
    if Koppelingen.treft(Koppelingen.rx("(?<!\\p{L})(gisteren|yesterday|gestern)(?!\\p{L})"), k) { return (dagen(-1), vandaag) }
    if Koppelingen.treft(Koppelingen.rx("(vorige|afgelopen) week|last week|letzte woche"), k) { return (dagen(-7), nil) }
    if Koppelingen.treft(Koppelingen.rx("(vorige|afgelopen) maand|last month|letzten monat"), k) { return (c.date(byAdding: .month, value: -1, to: vandaag), nil) }
    let maanden = [["januari", "january", "januar"], ["februari", "february", "februar"], ["maart", "march", "märz"], ["april"], ["mei", "may", "mai"],
                   ["juni", "june"], ["juli", "july"], ["augustus", "august"], ["september"], ["oktober", "october"], ["november"], ["december", "dezember"]]
    for (i, namen) in maanden.enumerated() where namen.contains(where: { Koppelingen.treft(Koppelingen.rx("(?<!\\p{L})" + $0 + "(?!\\p{L})"), k) }) {
      var jaar = c.component(.year, from: nu)
      if i + 1 > c.component(.month, from: nu) { jaar -= 1 }
      let van = c.date(from: DateComponents(year: jaar, month: i + 1, day: 1))!
      return (van, c.date(byAdding: .month, value: 1, to: van))
    }
    return (nil, nil)
  }

  /// Hoeveel foto's Melo hooguit bekijkt: de nieuwste eerst. Vision op een klein plaatje is ~10 ms; 800 is een paar seconden.
  static let hooguit = 800

  nonisolated static func zoek(_ v: Verzoek) async -> KoppelActie {
    var stand = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    if stand == .notDetermined { stand = await PHPhotoLibrary.requestAuthorization(for: .readWrite) }
    guard stand == .authorized || stand == .limited else {
      return KoppelActie(tekst: rekenTekst("Melo mag nog niet in Foto's. Zet het aan bij Instellingen › Privacy › Foto's, en vraag het opnieuw.",
                                  "Melo isn't allowed into Photos yet. Turn it on in Settings › Privacy › Photos, and ask again.",
                                  "Melo darf noch nicht in Fotos. Schalte es in Einstellungen › Datenschutz › Fotos ein, und frag noch einmal."))
    }
    return await Task.detached(priority: .userInitiated) { zoekNu(v) }.value
  }

  nonisolated static func zoekNu(_ v: Verzoek) -> KoppelActie {
    let opties = PHFetchOptions()
    opties.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
    opties.fetchLimit = hooguit
    var regels: [NSPredicate] = [NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)]
    if let van = v.van { regels.append(NSPredicate(format: "creationDate >= %@", van as NSDate)) }
    if let tot = v.tot { regels.append(NSPredicate(format: "creationDate < %@", tot as NSDate)) }
    if v.screenshot && v.labels.isEmpty { regels.append(NSPredicate(format: "(mediaSubtypes & %d) != 0", PHAssetMediaSubtype.photoScreenshot.rawValue)) }
    opties.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: regels)
    let lijst = PHAsset.fetchAssets(with: opties)
    let beheer = PHImageManager.default()
    // .fastFormat geeft bij nieuwe foto's niets terug (simulator 27 okt: "no resource found"); highQuality met resizeMode .fast is één plaatje op maat.
    let klein = PHImageRequestOptions(); klein.isSynchronous = true; klein.deliveryMode = .highQualityFormat; klein.resizeMode = .fast; klein.isNetworkAccessAllowed = false
    let groot = PHImageRequestOptions(); groot.isSynchronous = true; groot.deliveryMode = .highQualityFormat; groot.resizeMode = .fast; groot.isNetworkAccessAllowed = false
    var gevonden: [(Date?, Data, String)] = []
    lijst.enumerateObjects { a, _, stop in
      var past = v.labels.isEmpty
      if !past, let cg = plaatje(beheer, a, 299, klein) {
        let r = VNClassifyImageRequest()
        // Lukt herkennen niet (de simulator kan het niet: "Failed to create espresso context"), dan alleen de tekst.
        let herkend = (try? VNImageRequestHandler(cgImage: cg).perform([r])) != nil && r.results != nil
        let uit = r.results ?? []
        past = uit.contains { v.labels.contains($0.identifier) && $0.confidence >= 0.3 }
        // Alleen "document": lees de tekst en zoek de woorden van deze soort.
        if !past, !v.tekst.isEmpty, !herkend || uit.contains(where: { ["document", "printed_page", "screenshot", "credit_card", "gift_card", "play_card"].contains($0.identifier) && $0.confidence >= 0.2 }),
           let hoog = plaatje(beheer, a, 1400, groot) {
          let t = VNRecognizeTextRequest(); t.recognitionLevel = .fast; t.usesLanguageCorrection = false
          try? VNImageRequestHandler(cgImage: hoog).perform([t])
          let gelezen = " " + (t.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: " ").lowercased() + " "
          past = pastTekst(gelezen, labels: v.labels)
        }
      }
      if past, let cg = plaatje(beheer, a, 900, groot), let d = jpeg(cg) { gevonden.append((a.creationDate, d, a.localIdentifier)) }
      if gevonden.count >= 6 { stop.pointee = true }
    }
    let f = DateFormatter(); f.locale = Koppelingen.locale; f.setLocalizedDateFormatFromTemplate("dMMM")
    guard !gevonden.isEmpty else {
      return KoppelActie(tekst: rekenTekst("Geen foto met \(v.woord) gevonden in je nieuwste \(min(lijst.count, hooguit)) foto's.", "No photo with \(v.woord) found in your latest \(min(lijst.count, hooguit)) photos.", "Kein Foto mit \(v.woord) in deinen neuesten \(min(lijst.count, hooguit)) Fotos gefunden."))
    }
    let wanneer = gevonden.compactMap { $0.0.map(f.string) }.joined(separator: ", ")
    let n = gevonden.count
    return KoppelActie(tekst: rekenTekst(n == 1 ? "Eén foto met \(v.woord) gevonden: \(wanneer)." : "\(n) foto's met \(v.woord) gevonden: \(wanneer).",
                                n == 1 ? "Found one photo with \(v.woord): \(wanneer)." : "Found \(n) photos with \(v.woord): \(wanneer).",
                                n == 1 ? "Ein Foto mit \(v.woord) gefunden: \(wanneer)." : "\(n) Fotos mit \(v.woord) gefunden: \(wanneer)."),
                       beelden: gevonden.map(\.1), fotos: gevonden.map(\.2))
  }

  nonisolated static func plaatje(_ m: PHImageManager, _ a: PHAsset, _ zijde: CGFloat, _ o: PHImageRequestOptions) -> CGImage? {
    var uit: CGImage?
    m.requestImage(for: a, targetSize: CGSize(width: zijde, height: zijde), contentMode: .aspectFit, options: o) { b, _ in
      #if os(iOS)
      uit = b?.cgImage
      #else
      uit = b?.cgImage(forProposedRect: nil, context: nil, hints: nil)
      #endif
    }
    return uit
  }

  nonisolated static func jpeg(_ cg: CGImage) -> Data? {
    #if os(iOS)
    return UIImage(cgImage: cg).jpegData(compressionQuality: 0.8)
    #else
    return NSBitmapImageRep(cgImage: cg).representation(using: .jpeg, properties: [.compressionFactor: 0.8])
    #endif
  }
}

// MARK: Opdrachten (Shortcuts)

/// "start mijn opdracht Naar huis", "run my shortcut Leaving work", "starte den Kurzbefehl Feierabend". Daarmee kan Melo elke
/// app die opdrachten heeft. Op de Mac via `shortcuts run` (eerst kijken of hij bestaat); op de iPhone opent Opdrachten hem.
enum AppleOpdracht {
  static let zin = Koppelingen.rx("^\\s*(?:(?:start|draai|voer|open|doe|run|launch|starte|führe|öffne)\\s+(?:mijn |m'n |de |het |my |the |meinen |den |meine |die )?(?:opdracht|shortcut|kurzbefehl)|(?:opdracht|shortcut|kurzbefehl))\\s+[\"“‘'„]?(.{1,60}?)[\"”’'“]?(?:\\s+(?:uit|aus|starten|uitvoeren))?\\s*[.!]?\\s*$")

  static func verzoek(_ vraag: String) -> String? {
    let t = vraag.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let m = zin.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), let r = Range(m.range(at: 1), in: t) else { return nil }
    let naam = String(t[r]).trimmingCharacters(in: .whitespaces)
    return naam.isEmpty ? nil : naam
  }

  static func start(_ naam: String) async -> KoppelActie {
    #if os(iOS)
    var c = URLComponents(string: "shortcuts://run-shortcut")!
    c.queryItems = [URLQueryItem(name: "name", value: naam)]
    let open = await openURL(c.url!)
    return KoppelActie(tekst: open ? rekenTekst("Ik start „\(naam)” in Opdrachten.", "Starting “\(naam)” in Shortcuts.", "Ich starte „\(naam)“ in Kurzbefehle.")
                                   : rekenTekst("Opdrachten ging niet open.", "Shortcuts didn’t open.", "Kurzbefehle ließ sich nicht öffnen."))
    #else
    return await Task.detached { mac(naam) }.value
    #endif
  }

  #if os(iOS)
  @MainActor static func openURL(_ u: URL) async -> Bool {
    await withCheckedContinuation { c in UIApplication.shared.open(u, options: [:]) { c.resume(returning: $0) } }
  }
  #endif

  #if os(macOS)
  /// Draait `/usr/bin/shortcuts` en geeft de uitvoer, of nil als dat niet kan (zandbak).
  static func shortcuts(_ args: [String], wacht: TimeInterval) -> (code: Int32, uit: String)? {
    let p = Process(), pijp = Pipe()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts"); p.arguments = args
    p.standardOutput = pijp; p.standardError = Pipe()
    guard (try? p.run()) != nil else { return nil }
    let tot = Date().addingTimeInterval(wacht)
    while p.isRunning && Date() < tot { Thread.sleep(forTimeInterval: 0.1) }
    if p.isRunning { return (0, "") }   // loopt nog (een lange opdracht): gestart is gestart
    let d = pijp.fileHandleForReading.readDataToEndOfFile()
    return (p.terminationStatus, String(decoding: d, as: UTF8.self))
  }

  static func mac(_ gevraagd: String) -> KoppelActie {
    guard let lijst = shortcuts(["list"], wacht: 10) else {
      // In de zandbak (App Store-versie): Opdrachten opent hem zelf.
      var c = URLComponents(string: "shortcuts://run-shortcut")!
      c.queryItems = [URLQueryItem(name: "name", value: gevraagd)]
      NSWorkspace.shared.open(c.url!)
      return KoppelActie(tekst: rekenTekst("Ik start „\(gevraagd)” in Opdrachten.", "Starting “\(gevraagd)” in Shortcuts.", "Ich starte „\(gevraagd)“ in Kurzbefehle."))
    }
    let namen = lijst.uit.split(separator: "\n").map(String.init)
    let g = gevraagd.lowercased()
    guard let naam = namen.first(where: { $0.lowercased() == g }) ?? namen.first(where: { $0.lowercased().contains(g) }) else {
      return KoppelActie(tekst: rekenTekst("Je hebt geen opdracht die „\(gevraagd)” heet.", "You don’t have a shortcut called “\(gevraagd)”.", "Du hast keinen Kurzbefehl namens „\(gevraagd)“."))
    }
    guard let r = shortcuts(["run", naam], wacht: 30), r.code == 0 else {
      return KoppelActie(tekst: rekenTekst("„\(naam)” liep vast. Open hem in Opdrachten om te zien waarom.", "“\(naam)” failed. Open it in Shortcuts to see why.", "„\(naam)“ ist fehlgeschlagen. Öffne ihn in Kurzbefehle, um zu sehen, warum."))
    }
    return KoppelActie(tekst: rekenTekst("„\(naam)” is gedaan.", "“\(naam)” ran.", "„\(naam)“ ist erledigt."))
  }
  #endif
}

// MARK: Weer (WeatherKit van Apple)

/// "moet ik een jas aan?", "wat voor weer is het morgen in Utrecht?", "regent het om 17 uur?". De app haalt het weer bij Apple
/// (alleen de plek gaat mee) en schrijft zelf de zin: getallen uit het weerbericht moeten kloppen, daar is het model niet voor.
enum Weer {
  enum Soort: Sendable, Equatable { case weer, jas, regen }
  struct Verzoek: Sendable, Equatable {
    var soort: Soort
    var plek: String?
    /// 0 = vandaag, 1 = morgen, …
    var dag = 0
    var uur: Int?
  }

  static let jasVraag = Koppelingen.rx("(moet|zal|kan|heb) ik .{0,12}(jas|regenjas|paraplu|trui|sjaal)|(jas|paraplu|regenjas) (aan|mee|nodig)|(need|bring|wear|take) (a |an |my )?(coat|jacket|umbrella|sweater)|(coat|jacket|umbrella) (today|tomorrow|weather)|brauche ich .{0,12}(jacke|schirm|regenschirm|mantel)|(jacke|regenschirm|schirm) (an|mit|mitnehmen)")
  static let regenVraag = Koppelingen.rx("regent het|gaat het .{0,20}regenen|wordt het .{0,12}(droog|nat)|blijft het .{0,12}droog|is het .{0,12}droog|kans op (regen|buien)|(regen|buien) (om|vanavond|vandaag|morgen|straks|vanmiddag)|is it (going to )?rain|will it rain|is it raining|chance of rain|(stay|be) dry|rain (at|tonight|today|tomorrow|later)|regnet es|wird es .{0,12}regnen|bleibt es .{0,12}trocken|regenwahrscheinlichkeit|regen (um|heute|morgen)")
  static let weerVraag = Koppelingen.rx("(hoe|wat) (is|wordt) het weer|wat voor weer|welk weer|het weer (vandaag|morgen|overmorgen|in (?!(mijn|m'n|de|het|je|een)(?!\\p{L}))|dit |deze |voor |op |van )|weerbericht|weersverwachting|weer (vandaag|morgen|overmorgen)|hoe (koud|warm) (is|wordt) het|hoeveel graden|temperatuur (buiten|vandaag|morgen)|the weather|weather (today|tomorrow|in |for |like)|forecast|how (cold|hot|warm) (is|will)|what'?s the temperature|das wetter|wie wird das wetter|wetter (heute|morgen|in )|wettervorhersage|wie (kalt|warm) (ist|wird) es")
  /// Een vraag die over iets anders gaat: "zet in mijn agenda dat het gaat regenen", "schrijf een gedicht over regen".
  static let geenWeer = Koppelingen.rx("agenda|herinner|remind|erinner|gedicht|poem|gedicht|verhaal|story|liedje|song|schrijf|write|schreib|waarom|why|warum|(?<!\\p{L})(wat|what|was) (is|ist) (een |a |ein )?(weerbericht|forecast)")

  static func verzoek(_ vraag: String, nu: Date) -> Verzoek? {
    let k = vraag.lowercased()
    let soort: Soort
    if Koppelingen.treft(jasVraag, k) { soort = .jas }
    else if Koppelingen.treft(regenVraag, k) { soort = .regen }
    else if Koppelingen.treft(weerVraag, k) { soort = .weer }
    else { return nil }
    guard !Koppelingen.treft(geenWeer, k) else { return nil }
    var v = Verzoek(soort: soort, plek: plek(vraag), dag: dag(k, nu: nu), uur: uur(k))
    // "regent het om 9 uur?" om 14:00: dan morgen om 9.
    if v.dag == 0, let u = v.uur, u < Calendar.current.component(.hour, from: nu), !Koppelingen.treft(Koppelingen.rx("vandaag|today|heute"), k) { v.dag = 1 }
    return v
  }

  /// "in Utrecht", "for London", "in Den Haag": de plek na in/te/for/für. "thuis", "hier" en dagdelen zijn geen plek.
  static let plekWoord = Koppelingen.rx("(?<!\\p{L})(?:in|te|for|für|at)\\s+(\\p{L}[\\p{L}'’.\\-]*(?:\\s+\\p{L}[\\p{L}'’.\\-]*){0,3})")
  static let geenPlek: Set<String> = ["de", "het", "een", "mijn", "m'n", "je", "the", "a", "my", "your", "der", "die", "das", "dem", "meinem", "meiner", "einem",
    "thuis", "huis", "hier", "buiten", "home", "here", "outside", "work", "werk", "kantoor", "office", "zuhause", "hause", "hier", "draußen",
    "vandaag", "morgen", "overmorgen", "vanavond", "vanmiddag", "vanochtend", "vannacht", "today", "tomorrow", "tonight", "heute", "übermorgen",
    "om", "at", "um", "dit", "deze", "this", "next", "volgende", "weekend", "week", "wochenende", "uur", "uhr", "the", "morning", "afternoon", "evening"]
  static func plek(_ vraag: String) -> String? {
    let t = vraag.replacingOccurrences(of: "[?!]", with: "", options: .regularExpression)
    for m in plekWoord.matches(in: t, range: NSRange(t.startIndex..., in: t)) {
      guard let r = Range(m.range(at: 1), in: t) else { continue }
      var woorden: [String] = []
      for w in t[r].split(separator: " ") {
        let s = String(w).trimmingCharacters(in: .punctuationCharacters.subtracting(.init(charactersIn: "'’-")))
        if geenPlek.contains(s.lowercased()) || s.first?.isNumber == true { break }
        woorden.append(s)
      }
      if let eerste = woorden.first, eerste.count >= 2 { return woorden.joined(separator: " ") }
    }
    return nil
  }

  static func dag(_ k: String, nu: Date) -> Int {
    if Koppelingen.treft(Koppelingen.rx("overmorgen|day after tomorrow|übermorgen"), k) { return 2 }
    if Koppelingen.treft(Koppelingen.rx("(?<!\\p{L})(morgen|tomorrow)(?!\\p{L})"), k), !Koppelingen.treft(Koppelingen.rx("(?<!\\p{L})(guten morgen|heute morgen|morgen früh am)(?!\\p{L})"), k) || k.contains("tomorrow") { return 1 }
    if Koppelingen.treft(Koppelingen.rx("dit weekend|this weekend|am wochenende|dieses wochenende|(?<!\\p{L})(zaterdag|saturday|samstag)(?!\\p{L})"), k) { return dagen(tot: 7, nu: nu) }
    let namen = [["zondag", "sunday", "sonntag"], ["maandag", "monday", "montag"], ["dinsdag", "tuesday", "dienstag"], ["woensdag", "wednesday", "mittwoch"],
                 ["donderdag", "thursday", "donnerstag"], ["vrijdag", "friday", "freitag"]]
    for (i, n) in namen.enumerated() where n.contains(where: { Koppelingen.treft(Koppelingen.rx("(?<!\\p{L})" + $0 + "(?!\\p{L})"), k) }) { return dagen(tot: i + 1, nu: nu) }
    return 0
  }
  /// Over hoeveel dagen het weer die weekdag is (1 = zondag); vandaag telt mee.
  static func dagen(tot weekdag: Int, nu: Date) -> Int { (weekdag - Calendar.current.component(.weekday, from: nu) + 7) % 7 }

  // Twee patronen: samen in één (met |) weigert ICU ze.
  static let uurWoord = Koppelingen.rx("(?<!\\p{L})(?:om|at|um|rond|around|gegen|tegen)\\s+(\\d{1,2})(?:[:.](\\d{2}))?\\s*(uur|uhr|u|h|am|pm|a\\.m\\.|p\\.m\\.)?(?!\\d)")
  static let uurLos = Koppelingen.rx("(?<![\\d:])(\\d{1,2})\\s*(uur|uhr|am|pm)(?!\\p{L})")
  static func uur(_ k: String) -> Int? {
    let r = NSRange(k.startIndex..., in: k)
    if let m = uurWoord.firstMatch(in: k, range: r) ?? uurLos.firstMatch(in: k, range: r) {
      func groep(_ i: Int) -> String? { i < m.numberOfRanges ? Range(m.range(at: i), in: k).map { String(k[$0]) } : nil }
      let los = m.numberOfRanges == 3
      guard var u = Int(groep(1) ?? ""), u <= 24 else { return nil }
      let achter = (groep(los ? 2 : 3) ?? "").lowercased()
      if achter.hasPrefix("p") && u < 12 { u += 12 }
      else if achter.hasPrefix("a") { if u == 12 { u = 0 } }
      else if u >= 1 && u <= 6 { u += 12 }   // "om 5 uur" is vijf uur 's middags
      return u % 24
    }
    if Koppelingen.treft(Koppelingen.rx("vanavond|tonight|heute abend|morgenavond|tomorrow evening|morgen abend|(?<!\\p{L})(in the evening|'s avonds)"), k) { return 20 }
    if Koppelingen.treft(Koppelingen.rx("vanmiddag|this afternoon|heute nachmittag|morgenmiddag|tomorrow afternoon|morgen nachmittag"), k) { return 15 }
    if Koppelingen.treft(Koppelingen.rx("vanochtend|vanmorgen|this morning|heute morgen|morgenochtend|morgenvroeg|tomorrow morning|morgen früh"), k) { return 8 }
    return nil
  }

  /// Hoe het weer heet, in de taal van Melo. De beschrijving van WeatherKit volgt de taal van het toestel, niet die van de vraag.
  static func soort(_ c: WeatherCondition) -> String {
    switch c {
    case .clear, .mostlyClear, .hot: rekenTekst("zonnig", "sunny", "sonnig")
    case .partlyCloudy: rekenTekst("half bewolkt", "partly cloudy", "teils bewölkt")
    case .mostlyCloudy, .cloudy: rekenTekst("bewolkt", "cloudy", "bewölkt")
    case .drizzle: rekenTekst("motregen", "drizzle", "Nieselregen")
    case .rain, .sunShowers, .scatteredThunderstorms: rekenTekst("buien", "showers", "Schauer")
    case .heavyRain: rekenTekst("zware regen", "heavy rain", "starker Regen")
    case .isolatedThunderstorms, .thunderstorms, .strongStorms: rekenTekst("onweer", "thunderstorms", "Gewitter")
    case .snow, .flurries, .heavySnow, .sunFlurries, .blizzard, .blowingSnow: rekenTekst("sneeuw", "snow", "Schnee")
    case .sleet, .wintryMix, .freezingRain, .freezingDrizzle, .hail: rekenTekst("natte sneeuw", "sleet", "Schneeregen")
    case .foggy, .haze, .smoky: rekenTekst("mistig", "foggy", "neblig")
    case .windy, .breezy, .blowingDust: rekenTekst("winderig", "windy", "windig")
    default: c.description.lowercased()
    }
  }

  static func graden(_ m: Measurement<UnitTemperature>) -> String { "\(Int(m.converted(to: .celsius).value.rounded()))°" }
  static func procent(_ p: Double) -> Int { Int((p * 100 / 10).rounded()) * 10 }

  /// Jas of niet, uit de gevoelstemperatuur en de kans op regen. Vaste grenzen, zodat het antwoord elke keer hetzelfde is.
  static func jasAdvies(gevoel: Double, regen: Double) -> String {
    if regen >= 0.5 { return rekenTekst("Neem een regenjas of paraplu mee.", "Take a raincoat or umbrella.", "Nimm eine Regenjacke oder einen Schirm mit.") }
    if gevoel < 8 { return rekenTekst("Ja, een warme jas.", "Yes, a warm coat.", "Ja, eine warme Jacke.") }
    if gevoel < 16 { return rekenTekst("Ja, een jas is fijn.", "Yes, a jacket is a good idea.", "Ja, eine Jacke ist gut.") }
    if regen >= 0.3 { return rekenTekst("Geen jas nodig, maar er kan een bui vallen.", "No coat needed, but a shower is possible.", "Keine Jacke nötig, aber ein Schauer ist möglich.") }
    return rekenTekst("Een jas is niet nodig.", "No coat needed.", "Eine Jacke brauchst du nicht.")
  }

  static func wanneer(_ v: Verzoek, nu: Date) -> String {
    switch v.dag {
    case 0: return rekenTekst("vandaag", "today", "heute")
    case 1: return rekenTekst("morgen", "tomorrow", "morgen")
    case 2: return rekenTekst("overmorgen", "the day after tomorrow", "übermorgen")
    default:
      let f = DateFormatter(); f.locale = Koppelingen.locale; f.setLocalizedDateFormatFromTemplate("EEEE")
      return f.string(from: Calendar.current.date(byAdding: .day, value: v.dag, to: nu)!)
    }
  }

  static func haal(_ v: Verzoek, nu: Date) async -> KoppelActie {
    // Waar: de plek in de vraag (Kaarten van Apple zoekt hem), anders waar je nu bent.
    let loc: CLLocation, naam: String?
    if let p = v.plek {
      let gevonden = try? await MKGeocodingRequest(addressString: p)?.mapItems.first
      guard let g = gevonden else {
        return KoppelActie(tekst: rekenTekst("Ik kon „\(p)” niet vinden op de kaart.", "I couldn’t find “\(p)” on the map.", "Ich konnte „\(p)“ nicht auf der Karte finden."))
      }
      loc = g.location; naam = g.name ?? p
    } else {
      guard let h = await Koppelingen.hier() else {
        return KoppelActie(tekst: rekenTekst("Ik weet niet waar je bent: locatie staat uit. Zet het aan bij Instellingen › Privacy › Locatievoorzieningen, of noem de plaats.",
                                    "I don’t know where you are: location is off. Turn it on in Settings › Privacy › Location Services, or name the place.",
                                    "Ich weiß nicht, wo du bist: Ortung ist aus. Schalte sie in Einstellungen › Datenschutz › Ortungsdienste ein, oder nenne den Ort."))
      }
      loc = h; naam = nil
    }
    let s = WeatherService.shared
    let w: (CurrentWeather, Forecast<MinuteWeather>?, Forecast<HourWeather>, Forecast<DayWeather>)
    do { w = try await s.weather(for: loc, including: .current, .minute, .hourly, .daily) }
    catch {
      print("Weer: \(error)")
      return KoppelActie(tekst: rekenTekst("Apple Weer gaf geen antwoord. Probeer het zo nog eens.", "Apple Weather didn’t answer. Try again in a moment.", "Apple Wetter hat nicht geantwortet. Versuch es gleich noch einmal."))
    }
    let bron = (try? await s.attribution.legalPageURL) ?? URL(string: "https://weatherkit.apple.com/legal-attribution.html")!
    let tekst = zin(v, naam: naam, nu: nu, huidig: w.0, minuten: w.1, uren: w.2, dagen: w.3)
    return KoppelActie(tekst: tekst + "\n\n[\u{F8FF} Weather](\(bron.absoluteString))")
  }

  /// De zin, los van WeatherKit-typen die je niet zelf kunt maken: zo kan de toets hem nakijken met verzonnen getallen.
  struct Uur: Sendable { var tijd: Date; var temp: Double; var gevoel: Double; var regen: Double; var soort: String }
  struct Dag: Sendable { var datum: Date; var laag: Double; var hoog: Double; var regen: Double; var mm: Double; var soort: String }
  struct Minuut: Sendable { var tijd: Date; var mmPerUur: Double; var kans: Double }

  static func zin(_ v: Verzoek, naam: String?, nu: Date, huidig: CurrentWeather, minuten: Forecast<MinuteWeather>?, uren: Forecast<HourWeather>, dagen: Forecast<DayWeather>) -> String {
    let u = uren.forecast.map { Uur(tijd: $0.date, temp: $0.temperature.converted(to: .celsius).value, gevoel: $0.apparentTemperature.converted(to: .celsius).value, regen: $0.precipitationChance, soort: soort($0.condition)) }
    let d = dagen.forecast.map { Dag(datum: $0.date, laag: $0.lowTemperature.converted(to: .celsius).value, hoog: $0.highTemperature.converted(to: .celsius).value, regen: $0.precipitationChance, mm: $0.precipitationAmountByType.precipitation.converted(to: .millimeters).value, soort: soort($0.condition)) }
    let m = minuten?.forecast.map { Minuut(tijd: $0.date, mmPerUur: $0.precipitationIntensity.converted(to: .metersPerSecond).value * 3_600_000, kans: $0.precipitationChance) }
    let nuUur = Uur(tijd: huidig.date, temp: huidig.temperature.converted(to: .celsius).value, gevoel: huidig.apparentTemperature.converted(to: .celsius).value, regen: u.first?.regen ?? 0, soort: soort(huidig.condition))
    return zin(v, naam: naam, nu: nu, huidig: nuUur, minuten: m, uren: u, dagen: d)
  }

  static func g(_ c: Double) -> String { "\(Int(c.rounded()))°" }
  static func p(_ k: Double) -> String { "\(procent(k))%" }

  static func zin(_ v: Verzoek, naam: String?, nu: Date, huidig: Uur, minuten: [Minuut]?, uren: [Uur], dagen: [Dag]) -> String {
    let c = Calendar.current
    let doelDag = c.date(byAdding: .day, value: v.dag, to: c.startOfDay(for: nu))!
    let f = DateFormatter(); f.locale = Koppelingen.locale; f.timeStyle = .short; f.dateStyle = .none
    let wanneer = wanneer(v, nu: nu)
    let waar = naam.map { rekenTekst(" in \($0)", " in \($0)", " in \($0)") } ?? ""
    let dag = dagen.first { c.isDate($0.datum, inSameDayAs: doelDag) }
    // Een uur: dat uur uit de uurverwachting (240 uur vooruit).
    if let uur = v.uur, let doel = c.date(bySettingHour: uur, minute: 0, second: 0, of: doelDag),
       let h = uren.first(where: { abs($0.tijd.timeIntervalSince(doel)) < 1800 }) {
      let tijd = (v.dag == 0 ? "" : wanneer + " ") + rekenTekst("om ", "at ", "um ") + f.string(from: h.tijd)
      let feit = rekenTekst("\(g(h.temp)), \(h.soort), \(p(h.regen)) kans op regen", "\(g(h.temp)), \(h.soort), \(p(h.regen)) chance of rain", "\(g(h.temp)), \(h.soort), \(p(h.regen)) Regenwahrscheinlichkeit")
      switch v.soort {
      case .regen:
        let oordeel = h.regen >= 0.5 ? rekenTekst("Waarschijnlijk wel", "Probably yes", "Wahrscheinlich ja") : h.regen >= 0.25 ? rekenTekst("Misschien", "Maybe", "Vielleicht") : rekenTekst("Waarschijnlijk niet", "Probably not", "Wahrscheinlich nicht")
        return oordeel + rekenTekst(": \(tijd)\(waar) \(p(h.regen)) kans op regen, \(g(h.temp)).", ": \(tijd)\(waar) \(p(h.regen)) chance of rain, \(g(h.temp)).", ": \(tijd)\(waar) \(p(h.regen)) Regenwahrscheinlichkeit, \(g(h.temp)).")
      case .jas:
        return jasAdvies(gevoel: h.gevoel, regen: h.regen) + rekenTekst(" \(hoofd(tijd))\(waar): \(feit), voelt als \(g(h.gevoel)).", " \(hoofd(tijd))\(waar): \(feit), feels like \(g(h.gevoel)).", " \(hoofd(tijd))\(waar): \(feit), gefühlt \(g(h.gevoel)).")
      case .weer:
        return hoofd(tijd) + waar + ": " + feit + "."
      }
    }
    // Regen vandaag zonder uur: de komende minuten (waar Apple dat heeft), anders de komende uren.
    if v.soort == .regen, v.dag == 0 {
      if let m = minuten, !m.isEmpty {
        let nat = { (x: Minuut) in x.mmPerUur >= 0.1 && x.kans >= 0.3 }
        if nat(m[0]) {
          if let droog = m.first(where: { !nat($0) }) { return rekenTekst("Het regent nu\(waar). Rond \(f.string(from: droog.tijd)) wordt het droog.", "It’s raining now\(waar). It should be dry around \(f.string(from: droog.tijd)).", "Es regnet gerade\(waar). Gegen \(f.string(from: droog.tijd)) wird es trocken.") }
          return rekenTekst("Het regent nu\(waar), en het komende uur blijft het nat.", "It’s raining now\(waar), and it stays wet for the next hour.", "Es regnet gerade\(waar), und die nächste Stunde bleibt es nass.")
        }
        if let begin = m.first(where: nat) { return rekenTekst("Rond \(f.string(from: begin.tijd)) begint het te regenen\(waar).", "Rain starts around \(f.string(from: begin.tijd))\(waar).", "Gegen \(f.string(from: begin.tijd)) fängt es an zu regnen\(waar).") }
      }
      let rest = uren.filter { $0.tijd > nu && c.isDate($0.tijd, inSameDayAs: nu) }
      if let bui = rest.first(where: { $0.regen >= 0.5 }) {
        return rekenTekst("Nu droog\(waar). Rond \(f.string(from: bui.tijd)) wordt het waarschijnlijk nat (\(p(bui.regen)) kans).", "Dry now\(waar). Around \(f.string(from: bui.tijd)) it will probably rain (\(p(bui.regen)) chance).", "Jetzt trocken\(waar). Gegen \(f.string(from: bui.tijd)) regnet es wahrscheinlich (\(p(bui.regen))).")
      }
      let max = rest.map(\.regen).max() ?? huidig.regen
      return rekenTekst("Het blijft vandaag waarschijnlijk droog\(waar): hooguit \(p(max)) kans op regen.", "It should stay dry today\(waar): at most a \(p(max)) chance of rain.", "Heute bleibt es wahrscheinlich trocken\(waar): höchstens \(p(max)) Regenwahrscheinlichkeit.")
    }
    guard let dag else { return rekenTekst("Zo ver vooruit heeft Apple Weer nog geen verwachting.", "Apple Weather has no forecast that far ahead yet.", "So weit im Voraus hat Apple Wetter noch keine Vorhersage.") }
    let mm = dag.mm >= 0.5 ? " (\(Int(dag.mm.rounded())) mm)" : ""
    let dagFeit = rekenTekst("\(g(dag.laag)) tot \(g(dag.hoog)), \(dag.soort), \(p(dag.regen)) kans op regen\(mm)", "\(g(dag.laag)) to \(g(dag.hoog)), \(dag.soort), \(p(dag.regen)) chance of rain\(mm)", "\(g(dag.laag)) bis \(g(dag.hoog)), \(dag.soort), \(p(dag.regen)) Regenwahrscheinlichkeit\(mm)")
    switch v.soort {
    case .regen:
      let oordeel = dag.regen >= 0.5 ? rekenTekst("Waarschijnlijk wel", "Probably yes", "Wahrscheinlich ja") : dag.regen >= 0.25 ? rekenTekst("Misschien", "Maybe", "Vielleicht") : rekenTekst("Waarschijnlijk niet", "Probably not", "Wahrscheinlich nicht")
      return oordeel + ". " + hoofd(wanneer) + waar + ": " + dagFeit + "."
    case .jas:
      // Vandaag: het gevoel van nu en de kans op regen in de komende uren; een andere dag: het koudste deel van de dag (laag).
      let gevoel = v.dag == 0 ? huidig.gevoel : (uren.filter { c.isDate($0.tijd, inSameDayAs: doelDag) && (8...20).contains(c.component(.hour, from: $0.tijd)) }.map(\.gevoel).min() ?? dag.laag)
      let regen = v.dag == 0 ? (uren.filter { $0.tijd > nu && $0.tijd < nu.addingTimeInterval(10 * 3600) }.map(\.regen).max() ?? dag.regen) : dag.regen
      let nu1 = v.dag == 0 ? rekenTekst(" Nu \(g(huidig.temp)), voelt als \(g(huidig.gevoel)).", " Now \(g(huidig.temp)), feels like \(g(huidig.gevoel)).", " Jetzt \(g(huidig.temp)), gefühlt \(g(huidig.gevoel)).") : ""
      return jasAdvies(gevoel: gevoel, regen: regen) + nu1 + " " + hoofd(wanneer) + waar + ": " + dagFeit + "."
    case .weer:
      let nu1 = v.dag == 0 ? rekenTekst("Nu \(g(huidig.temp)) en \(huidig.soort)\(waar). ", "Now \(g(huidig.temp)) and \(huidig.soort)\(waar). ", "Jetzt \(g(huidig.temp)) und \(huidig.soort)\(waar). ") : ""
      return nu1 + hoofd(wanneer) + (v.dag == 0 ? "" : waar) + ": " + dagFeit + "."
    }
  }
  static func hoofd(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }
}

// MARK: Woning (herkennen)

/// "doe de lampen in de woonkamer uit", "turn off the kitchen lights", "mach das Licht im Wohnzimmer aus". De app herkent het
/// hier; op de iPhone zet App/Woning.swift een kaart neer en schakelt pas na Ja. De Mac zegt dat het op de iPhone kan.
enum Woning {
  struct Verzoek: Sendable, Equatable {
    var aan: Bool
    /// De ruimte of de naam van de lamp ("woonkamer", "bureaulamp"); nil = alle lampen.
    var ruimte: String?
  }
  static let begin = Koppelingen.rx("^\\s*(doe|zet|draai|schakel|maak|knip|turn|switch|put|mach|schalte|schalt|dreh|lampen|lamp|licht|lichten|lights?|das licht|die lampen)(?!\\p{L})")
  static let lampWoord = Koppelingen.rx("(lampjes|lampje|lampen|lamp|lichten|licht|verlichting|lights|light|lamps|lampe|beleuchtung)(?!\\p{L})")
  static let uitWoord = Koppelingen.rx("(?<!\\p{L})(uit|off|aus)(?!\\p{L})")
  static let aanWoord = Koppelingen.rx("(?<!\\p{L})(aan|on|an|ein)(?!\\p{L})")
  static let vulWoorden: Set<String> = ["doe", "zet", "draai", "schakel", "maak", "knip", "turn", "switch", "put", "mach", "schalte", "schalt", "dreh",
    "de", "het", "alle", "al", "in", "op", "van", "mijn", "m'n", "the", "all", "my", "das", "die", "der", "dem", "im", "alle", "meine", "bitte", "please", "even", "eens", "graag",
    "uit", "aan", "off", "on", "aus", "an", "ein", "overal", "everywhere", "überall", "alles", "everything"]
  static let ruimteVertaling: [String: String] = ["living room": "woonkamer", "wohnzimmer": "woonkamer", "kitchen": "keuken", "küche": "keuken",
    "bedroom": "slaapkamer", "schlafzimmer": "slaapkamer", "bathroom": "badkamer", "badezimmer": "badkamer", "hallway": "gang", "hall": "gang", "flur": "gang",
    "garden": "tuin", "garten": "tuin", "office": "kantoor", "study": "werkkamer", "büro": "kantoor", "arbeitszimmer": "werkkamer",
    "dining room": "eetkamer", "esszimmer": "eetkamer", "attic": "zolder", "dachboden": "zolder"]

  static func verzoek(_ vraag: String) -> Verzoek? {
    let k = vraag.lowercased().replacingOccurrences(of: "[?!.,]", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
    guard Koppelingen.treft(begin, k), Koppelingen.treft(lampWoord, k) else { return nil }
    let uit = Koppelingen.treft(uitWoord, k), aan = Koppelingen.treft(aanWoord, k)
    guard uit != aan else { return nil }
    var rest: [String] = []
    for w in k.split(separator: " ").map(String.init) where !vulWoorden.contains(w) {
      // "woonkamerlampen", "keukenlicht": de ruimte zit aan de lamp vast.
      if let m = lampWoord.firstMatch(in: w, range: NSRange(w.startIndex..., in: w)), let r = Range(m.range, in: w) {
        if r.lowerBound > w.startIndex, r.upperBound == w.endIndex { rest.append(String(w[..<r.lowerBound])) }
        if r.lowerBound == w.startIndex, r.upperBound == w.endIndex { continue }
        if r.upperBound != w.endIndex { rest.append(w) }   // "bureaulampje"
        continue
      }
      rest.append(w)
    }
    let ruimte = rest.joined(separator: " ").trimmingCharacters(in: .whitespaces)
    return Verzoek(aan: aan, ruimte: ruimte.isEmpty ? nil : ruimte)
  }

  #if os(macOS)
  static var alleenIPhone: String {
    rekenTekst("Lampen bedienen doet Melo op je iPhone, via Woning. Vraag het daar.", "Melo controls lights on your iPhone, through Home. Ask there.", "Lampen steuert Melo auf deinem iPhone, über Home. Frag dort.")
  }
  #endif
}
