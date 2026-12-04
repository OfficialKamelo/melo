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
  /// Eén persoon uit Contacten bij "wat is het nummer van X": een kaart met Bel, WhatsApp en Kopieer (5 nov).
  var contact: ContactKaartGegevens? = nil
  /// De route bij "hoe lang fiets ik naar X": een kaart met Route en Kopieer adres (5 nov: "vaker met deze dingen werken").
  var route: RouteKaartGegevens? = nil
  /// Een brief gevonden (13 nov): bij de foto's de knop "Lees deze brief" (App/FotoBekijken.swift).
  var brief = false
  /// Beperkte toegang tot Foto's en niets gevonden (13 nov): de knop "Kies meer foto's" onder het antwoord.
  var meerFotos = false
  /// Kaarten met een link, zoals de pakketten met Volg (App/Pakketten.swift, 13 nov).
  var links: [LinkKaartGegevens] = []
}

/// Aan of uit per koppeling (5 nov 2026: "met die connectors moet je gwn aan en uit kunnen zetten"). Standaard aan;
/// uit = Melo gebruikt die app niet in de chat. De namen zijn die van de connectors (ConnectorsOverzicht op de Mac,
/// App/ToestelConnectors.swift op de iPhone): agenda, herinneringen, contacten, fotos, kaarten, muziek, opdrachten, weer, woning, gezondheid.
enum KoppelSchakel {
  static func aan(_ naam: String) -> Bool { UserDefaults.standard.object(forKey: "koppeling.\(naam)") as? Bool ?? true }
  static func zet(_ naam: String, _ aan: Bool) { UserDefaults.standard.set(aan, forKey: "koppeling.\(naam)") }
}

enum Koppelingen {
  /// Wordt aangeroepen vlak voor Kaarten of Weer van Apple (die gaan niet via URLSession). De app zet hem (App/Verstuurd.swift)
  /// zodat de regel onder het invoerveld eerlijk zegt dat er iets via internet ging; in de toetsen blijft hij leeg.
  nonisolated(unsafe) static var opInternet: (@Sendable () -> Void)? = nil
  static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }
  static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  static var locale: Locale { MeloTaal.nu.locale }

  /// Achtergrond voor Melo bij deze vraag, of nil. Tussen haakjes, zoals Over jou.
  static func aanwijzing(_ vraag: String, nu: Date = Date()) async -> String? {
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
  static let dagVraag = rx("(wanneer|hoe laat|welke dag).{0,40}(tijd|vrij)|heb ik .{0,20}tijd|tijd (om|voor) |vrije tijd|niet vergeten|wat moet ik (vandaag|morgen|nog)|wat heb ik (vandaag|morgen|overmorgen|(?:op )?(?:maandag|dinsdag|woensdag|donderdag|vrijdag|zaterdag|zondag))|wat staat er (vandaag|morgen|overmorgen|(?:op )?(?:maandag|dinsdag|woensdag|donderdag|vrijdag|zaterdag|zondag))|wat doe ik (vandaag|morgen)|hoe ziet (mijn|m'n) (dag|week|morgen) eruit|mijn dag|when (am i|do i have|can i).{0,30}(free|time)|free time|time (to|for) |don'?t forget|what do i (have|need to do)|what'?s on (today|tomorrow|(?:on )?(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday))|my day|wann habe ich .{0,20}zeit|nicht vergessen|was steht (heute|morgen)")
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
    if Droog.nep { return [] }   // proef (-droog, 14 nov): geen echte afspraken of herinneringen in de uitslag op de Mac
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
    // "Moet vanaf het Concertgebouw naar Centraal om 9:00" (Rit.swift, 9 nov): vóór het vertalen naar Engels, want de
    // plaatsnamen moeten blijven zoals ze zijn.
    if KoppelSchakel.aan("kaarten"), let r = await Rit.vast(vraag, nu: nu) { return r }
    // Gratis open data (17 nov, Gedeeld/OpenData.swift): de APK bij een kenteken (RDW), de luchtkwaliteit (RIVM), een barcode
    // naast je allergieën (Open Food Facts) en waar je een film of serie kijkt (TMDB, alleen met sleutel). Vóór het weer:
    // "hoe is de lucht vanavond" gaat over luchtkwaliteit.
    if KoppelSchakel.aan("rdw"), let k = RDW.verzoek(vraag) { return await OpenDataHaal.rdw(k, nu: nu) }
    if KoppelSchakel.aan("lucht"), Luchtkwaliteit.verzoek(vraag) { return await OpenDataHaal.lucht(vraag, nu: nu) }
    if KoppelSchakel.aan("voeding"), let b = Voedingsfeiten.verzoek(vraag) { return await OpenDataHaal.product(b) }
    if KoppelSchakel.aan("kijken"), let t = Kijken.verzoek(vraag), let a = await OpenDataHaal.kijken(t) { return a }
    // Een opdracht die Melo kent, ook zonder het woord opdracht ("Ochtendroutine", "start AH-lijst met melk"), vóór het
    // vertalen: de naam moet blijven zoals jij hem schreef (13 nov, zes koppelingen).
    if KoppelSchakel.aan("opdrachten"), let o = AppleOpdracht.bekendVerzoek(vraag, bekend: AppleOpdracht.bekend) { return await AppleOpdracht.start(o.naam, invoer: o.invoer) }
    // Apple Music (17 nov, Gedeeld/AppleMuziek.swift): speel, playlist, wat luister ik. Nog geen toestemming gevraagd: nil, dan
    // toont de chat de kaart "Koppel Apple Music" (ChatRoute) en vraagt Melo niets vanzelf. Pauze, verder en volgende: Muziek.
    if KoppelSchakel.aan("muziek"), let a = AppleMuziek.verzoek(vraag) {
      #if os(iOS)
      switch await AppleMuziek.doe(a, via: AppleMuziek.echt) {
      case .tekst(let z): return KoppelActie(tekst: z)
      case .koppelEerst: return nil
      }
      #else
      // Mac: met toestemming MusicKit; zonder blijft het de app Muziek via AppleScript (hieronder), zoals voorheen.
      if AppleMuziek.echt.toegang() == .toegestaan, case .tekst(let z) = await AppleMuziek.doe(a, via: AppleMuziek.echt) { return KoppelActie(tekst: z) }
      #endif
    }
    let vraag = Herkenning.naarEngels(vraag)   // andere talen: vaste woorden naar Engels (Talen.swift)
    if KoppelSchakel.aan("opdrachten"), let o = AppleOpdracht.verzoek(vraag) {
      let d = AppleOpdracht.splits(o, bekend: AppleOpdracht.bekend)
      return await AppleOpdracht.start(d.naam, invoer: d.invoer)
    }
    #if os(macOS)
    if KoppelSchakel.aan("woning"), Woning.verzoek(vraag) != nil { return KoppelActie(tekst: Woning.alleenIPhone) }
    #endif
    if KoppelSchakel.aan("weer"), let w = Weer.verzoek(vraag, nu: nu) { return await Weer.haal(w, nu: nu) }
    if KoppelSchakel.aan("muziek"), let m = Muziek.verzoek(vraag) { return await Muziek.doe(m) }
    if KoppelSchakel.aan("fotos"), let f = FotoZoek.verzoek(vraag, nu: nu) { return await FotoZoek.zoek(f) }
    // "Wat is het nummer van Sanne?": de app antwoordt zelf uit Contacten, zonder model (grote proef 5 nov: het model verzon
    // nummers en koos zelf één van twee Jannen).
    if KoppelSchakel.aan("contacten"), let c = await contactVast(vraag, nu: nu) { return KoppelActie(tekst: c.tekst, contact: c.kaart) }
    // "Hoe lang fiets ik naar Utrecht Centraal?": de app rekent het uit in Kaarten en zegt het zelf, met een routekaart. Een
    // vraag met meer erin ("…en wat neem ik mee") gaat met de reistijd als achtergrond naar Melo (reistijd).
    if KoppelSchakel.aan("kaarten"), let r = await reisVast(vraag, nu: nu) { return r }
    // Een fotovraag over een onderwerp dat Melo niet herkent: eerlijk zeggen wat wel kan, nooit zoeken op internet (review
    // connectors 5 nov: het model gaf zoekresultaten van bloemisten).
    let k = vraag.lowercased()
    if KoppelSchakel.aan("fotos"), Koppelingen.treft(FotoZoek.fotoVraag, k), Koppelingen.treft(FotoZoek.zoekWoord, k), !FotoZoek.nietJouwFotos(k) {
      return KoppelActie(tekst: rekenTekst(
        "Op dat onderwerp kan ik je foto's nog niet doorzoeken. Wel op bijvoorbeeld honden, katten, eten, bloemen, strand, sneeuw, bonnetjes, je paspoort of screenshots, en op een dag (\"foto's van gisteren\").",
        "I can’t search your photos for that yet. I can for things like dogs, cats, food, flowers, beach, snow, receipts, your passport or screenshots, and by day (\"photos from yesterday\").",
        "Nach diesem Thema kann ich deine Fotos noch nicht durchsuchen. Wohl nach Hunden, Katzen, Essen, Blumen, Strand, Schnee, Kassenbons, deinem Reisepass oder Screenshots, und nach Tag (\"Fotos von gestern\")."))
    }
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
  /// De contacten in de proef (`-droog`, 14 nov): verzonnen, met twee Sannes voor "welke bedoel je?". Robin's echte contacten
  /// komen zo nooit in de uitslag op de Mac.
  enum NepContacten {
    static let personen: [Persoon] = [
      Persoon(naam: "Sanne de Vries", verjaardag: DateComponents(month: 3, day: 14), telefoon: ["06 12345678"], mail: ["sanne@voorbeeld.nl"], adres: "Prinsengracht 1, 1015 DK Amsterdam"),
      Persoon(naam: "Sanne Jansen", telefoon: ["06 23456789"], mail: ["sanne.jansen@voorbeeld.nl"], adres: "Oudegracht 10, 3511 AP Utrecht"),
      Persoon(naam: "Tom Bakker", bijnaam: "Tommie", verjaardag: DateComponents(month: 11, day: 20), telefoon: ["06 34567890"], mail: ["tom@voorbeeld.nl"]),
      Persoon(naam: "Mama", telefoon: ["06 45678901"], adres: "Dorpsstraat 5, 3481 AB Harmelen"),
      Persoon(naam: "Noor Visser", verjaardag: DateComponents(month: 6, day: 2), telefoon: ["06 56789012"], mail: ["noor@voorbeeld.nl"]),
      Persoon(naam: "Huisarts Dijkstra", telefoon: ["030 1234567"], adres: "Lange Nieuwstraat 3, 3512 PA Utrecht"),
      Persoon(naam: "Emma Smit", telefoon: ["06 67890123"], mail: ["emma.smit@voorbeeld.nl"]),
    ]
  }

  /// Een naam zoals de app hem vergelijkt: kleine letters, zonder accenten (Zoë = Zoe), leestekens en streepjes als spatie
  /// ("Sanne de Vries-Jansen" = "sanne de vries jansen", "K. Bell" = "k bell"). Vraag en Contacten gaan door dezelfde functie
  /// (grote proef 5 nov: de vraag werd ontdaan van leestekens, de naam in Contacten niet, dus "de Vries-Jansen" gaf Sanne de Vries).
  static func gewoon(_ s: String) -> String {
    s.folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: nil).lowercased()
      .replacingOccurrences(of: "[^\\p{L}\\p{N}]+", with: " ", options: .regularExpression)
      .trimmingCharacters(in: .whitespaces)
  }

  /// Wie de vraag bedoelt, en of dat dubbelzinnig is (meer mensen op dezelfde naam). `naam`: de naam zoals in de vraag.
  struct Treffer: Sendable, Equatable {
    var mensen: [Persoon]
    var dubbel = false
    var naam = ""
  }

  /// Bij wie hoort de vraag? Eerst familie ("mama"), dan een hele naam of bijnaam, dan alleen de voornaam of alleen de
  /// achternaam. Elke keer wint de langste naam: "Sanne de Vries-Jansen" nooit Sanne de Vries, "Bell-de Vries" nooit Kate Bell.
  /// Dubbel: twee of meer mensen op precies dezelfde naam ("Sanne", "Thomas", twee keer "Jan de Vries"): dan kiest Melo niet.
  static func vind(_ vraag: String, in mensen: [Persoon]) -> Treffer {
    let v = " " + gewoon(vraag) + " "
    func staat(_ w: String) -> Bool { w.count >= 3 && v.contains(" " + w + " ") }
    // Familiewoord in de vraag: wie heet zo of heeft die bijnaam.
    for (_, woorden) in familie where woorden.contains(where: staat) {
      let hit = mensen.filter { p in woorden.contains { $0 == gewoon(p.bijnaam) || $0 == gewoon(p.naam) || gewoon(p.naam).hasPrefix($0 + " ") } }
      if !hit.isEmpty { return Treffer(mensen: hit, dubbel: false, naam: woorden.first { staat($0) } ?? "") }
    }
    // Per persoon de sleutels die in de vraag staan; de langste telt. Een sleutel die binnen een langere getroffen sleutel
    // valt ("sanne de vries" in "sanne de vries jansen", "bell" in "bell de vries") valt af.
    func kies(_ paren: [(Persoon, String)]) -> Treffer? {
      guard !paren.isEmpty else { return nil }
      let sleutels = Set(paren.map(\.1))
      let over = paren.filter { _, s in !sleutels.contains { $0 != s && (" " + $0 + " ").contains(" " + s + " ") } }
      let groepen = Dictionary(grouping: over, by: \.1)
      // Twee of meer mensen op dezelfde sleutel: dubbelzinnig. Toon die groep (de grootste).
      if let d = groepen.values.filter({ $0.count > 1 }).max(by: { $0.count < $1.count }) {
        return Treffer(mensen: d.map(\.0), dubbel: true, naam: d[0].1)
      }
      return Treffer(mensen: over.map(\.0), dubbel: false, naam: over.first?.1 ?? "")
    }
    let heel = mensen.compactMap { p -> (Persoon, String)? in
      let s = [gewoon(p.naam), gewoon(p.bijnaam)].filter(staat).max { $0.count < $1.count }
      return s.map { (p, $0) }
    }
    if let t = kies(heel) { return t }
    // Alleen de voornaam ("Tom") of alleen de achternaam ("Bell", "de Vries", "Bell-de Vries"). Een achternaam telt alleen met
    // een hoofdletter in de vraag: "het nummer van de kok" is geen meneer Kok.
    let hoofd = Set(vraag.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).filter { $0.first?.isUppercase == true }.map { gewoon(String($0)) })
    let vw = gewoon(vraag).split(separator: " ").map(String.init)
    let tussen: Set<String> = ["de", "van", "der", "den", "het", "ter", "ten", "te", "el", "la", "le", "von", "du", "da", "di", "of"]
    // Staat er een andere naam (hoofdletter) direct naast? Dan is het iemand anders: "Femke Kok" is geen Thomas Kok, "Thomas
    // Jansen" geen Thomas Bos. Tussenvoegsels en "van"/"of" slaan we over.
    func buur(_ sleutel: String, voor: Bool) -> Bool {
      let s = sleutel.split(separator: " ").map(String.init)
      guard !s.isEmpty, s.count <= vw.count else { return false }
      for i in 0...(vw.count - s.count) where Array(vw[i..<(i + s.count)]) == s {
        var j = voor ? i + s.count : i - 1
        while j >= 0 && j < vw.count && tussen.contains(vw[j]) { j += voor ? 1 : -1 }
        if j >= 0 && j < vw.count && hoofd.contains(vw[j]) && (voor ? true : j > 0) { return true }
      }
      return false
    }
    let deel = mensen.compactMap { p -> (Persoon, String)? in
      let w = gewoon(p.naam).split(separator: " ").map(String.init)
      guard let voor = w.first else { return nil }
      var s: [String] = []
      if staat(voor), !buur(voor, voor: true) { s.append(voor) }
      if w.count > 1 {
        let achter = w.dropFirst().joined(separator: " ")
        if staat(achter), let laatste = w.last, hoofd.contains(laatste), !buur(achter, voor: false) { s.append(achter) }
      }
      return s.max { $0.count < $1.count }.map { (p, $0) }
    }
    return kies(deel) ?? Treffer(mensen: [])
  }

  /// Iedereen die bij de vraag past (ook als het er meer zijn dan één op dezelfde naam).
  static func wie(_ vraag: String, in mensen: [Persoon]) -> [Persoon] { vind(vraag, in: mensen).mensen }

  /// Een naam uit de vraag netjes voor in een zin: "de vries" → "de Vries", "sanne" → "Sanne".
  static func netjes(_ s: String) -> String {
    let klein: Set<String> = ["de", "van", "der", "den", "het", "ter", "ten", "te", "el", "la", "le", "von", "du", "da", "di"]
    return s.split(separator: " ").map { w in klein.contains(String(w)) ? String(w) : w.prefix(1).uppercased() + w.dropFirst() }.joined(separator: " ")
  }

  /// De naam waar de vraag om vraagt, als de app hem niet vindt: "Zoe Janssen" uit "wat is het nummer van Zoe Janssen?".
  static let gevraagdeNaam = rx("(?:nummer|telefoonnummer|mobiele nummer|mobiel|mailadres|e-?mailadres|e-?mail|adres|number|phone number|phone|email address|email|address|telefonnummer|handynummer|e-?mail-adresse|adresse)\\s+(?:van|of|von)\\s+(.{2,50}?)\\s*[?.!]*$")
  /// "What is Sarah's number?", "Wat is Toms nummer?" (alleen met apostrof).
  static let bezitNaam = try! NSRegularExpression(pattern: "(?<!\\p{L})(\\p{Lu}[\\p{L}.\\-]*(?:\\s+\\p{Lu}[\\p{L}.\\-]*)*)['’]s?\\s+(?:number|phone number|phone|email address|email|address|nummer|telefoonnummer|mailadres|adres)(?!\\p{L})")
  static func naamUit(_ vraag: String) -> String? {
    let t = vraag.trimmingCharacters(in: .whitespacesAndNewlines)
    for p in [gevraagdeNaam, bezitNaam] {
      if let m = p.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), let r = Range(m.range(at: 1), in: t) {
        return String(t[r]).trimmingCharacters(in: .whitespaces.union(.punctuationCharacters))
      }
    }
    return nil
  }

  /// "Wat is het nummer van X?": een opzoekvraag, geen opdracht ("stuur X een bericht en…"). Dan antwoordt de app zelf, zonder
  /// model: zo kan het model nooit een nummer verzinnen of zelf één van drie Sannes kiezen (grote proef 5 nov).
  static let opzoekWoord = rx("^\\s*(wat|wanneer|waar|welk|welke|hoe|wie|geef|zoek|heb je|heb ik|ken je|what|when|where|which|give|find|do you|do i|wann|was|wo|welche|gib)(?!\\p{L})")
  static let meerOpdracht = rx("(?<!\\p{L})(en|and|und|maar|but|aber)\\s+(stuur|schrijf|maak|zet|herinner|plan|bel|app|wat|hoe|waarom|kun|kan|zal|wil|send|write|make|remind|call|text|what|how|why|can|could|would|schick|schreib|mach|was|wie|kannst)(?!\\p{L})")

  /// Het vaste antwoord op een opzoekvraag over iemand in Contacten, of nil (dan gaat het als achtergrond naar Melo).
  static func contactAntwoord(_ vraag: String, _ mensen: [Persoon], nu: Date) -> String? {
    let k = vraag.lowercased()
    let nummer = treft(nummerWoord, k), mail = treft(mailWoord, k), adres = treft(adresWoord, k), jarig = treft(jarigWoord, k)
    guard nummer || mail || adres || jarig, treft(opzoekWoord, k), !treft(meerOpdracht, k), !treft(wieJarig, k) else { return nil }
    let t = vind(vraag, in: mensen)
    if t.mensen.isEmpty {
      // Niemand: alleen bij een nummer of mailadres eerlijk "niet in je Contacten" (dat kan het model nooit weten). Een adres of
      // verjaardag kan van iets bekends zijn ("het adres van het Rijksmuseum"): dat blijft bij Melo.
      guard nummer || mail, let n = naamUit(vraag), !n.isEmpty else { return nil }
      return rekenTekst("Ik vind niemand die \(n) heet in je Contacten. Staat die persoon er onder een andere naam in?",
                        "I can't find anyone called \(n) in your Contacts. Are they saved under another name?",
                        "Ich finde niemanden namens \(n) in deinen Kontakten. Ist die Person unter einem anderen Namen gespeichert?")
    }
    if t.dubbel {
      let namen = t.mensen.map(\.naam), toon = Array(namen.prefix(5))
      let lijst = toon.count == 1 ? toon[0] : toon.dropLast().joined(separator: ", ") + rekenTekst(" en ", " and ", " und ") + toon.last!
      let wie = netjes(t.naam)
      if namen.count > 5 {
        return rekenTekst("In je Contacten staan \(namen.count) mensen die \(wie) heten, bijvoorbeeld \(lijst). Welke bedoel je? Noem ook de achternaam.",
                          "There are \(namen.count) people called \(wie) in your Contacts, for example \(lijst). Which one do you mean? Add the last name.",
                          "In deinen Kontakten gibt es \(namen.count) Personen namens \(wie), zum Beispiel \(lijst). Welche meinst du? Nenn auch den Nachnamen.")
      }
      return rekenTekst("In je Contacten staan \(namen.count) mensen die \(wie) heten: \(lijst). Welke bedoel je?",
                        "There are \(namen.count) people called \(wie) in your Contacts: \(lijst). Which one do you mean?",
                        "In deinen Kontakten gibt es \(namen.count) Personen namens \(wie): \(lijst). Welche meinst du?")
    }
    let of = rekenTekst(" of ", " or ", " oder ")
    return t.mensen.prefix(3).map { p in
      let wie = p.naam + (p.bijnaam.isEmpty || gewoon(p.bijnaam) == gewoon(p.naam) ? "" : " (\(p.bijnaam))")
      var r: [String] = []
      if nummer {
        r.append(p.telefoon.isEmpty ? rekenTekst("Bij \(wie) staat geen telefoonnummer in Contacten.", "There's no phone number for \(wie) in Contacts.", "Für \(wie) ist keine Telefonnummer in den Kontakten.")
                 : rekenTekst("Het nummer van \(wie) is \(p.telefoon.prefix(2).joined(separator: of)).", "\(wie)'s number is \(p.telefoon.prefix(2).joined(separator: of)).", "Die Nummer von \(wie) ist \(p.telefoon.prefix(2).joined(separator: of))."))
      }
      if mail {
        r.append(p.mail.isEmpty ? rekenTekst("Bij \(wie) staat geen mailadres in Contacten.", "There's no email address for \(wie) in Contacts.", "Für \(wie) ist keine E-Mail-Adresse in den Kontakten.")
                 : rekenTekst("Het mailadres van \(wie) is \(p.mail.prefix(2).joined(separator: of)).", "\(wie)'s email address is \(p.mail.prefix(2).joined(separator: of)).", "Die E-Mail-Adresse von \(wie) ist \(p.mail.prefix(2).joined(separator: of))."))
      }
      if adres {
        r.append(p.adres.isEmpty ? rekenTekst("Bij \(wie) staat geen adres in Contacten.", "There's no address for \(wie) in Contacts.", "Für \(wie) ist keine Adresse in den Kontakten.")
                 : rekenTekst("\(wie) woont op \(p.adres).", "\(wie) lives at \(p.adres).", "\(wie) wohnt in \(p.adres)."))
      }
      if jarig {
        if let d = p.verjaardag, let e = eerstvolgende(d, nu: nu) {
          let wanneer = e.over == 0 ? rekenTekst("vandaag", "today", "heute") : e.over == 1 ? rekenTekst("morgen", "tomorrow", "morgen") : rekenTekst("over \(e.over) dagen", "in \(e.over) days", "in \(e.over) Tagen")
          r.append(rekenTekst("\(wie) is jarig op \(dagTekst(e.datum)) (\(wanneer))", "\(wie)'s birthday is on \(dagTekst(e.datum)) (\(wanneer))", "\(wie) hat am \(dagTekst(e.datum)) Geburtstag (\(wanneer))")
                   + (e.wordt.map { rekenTekst(" en wordt \($0).", " and turns \($0).", " und wird \($0).") } ?? "."))
        } else {
          r.append(rekenTekst("Bij \(wie) staat geen verjaardag in Contacten.", "There's no birthday for \(wie) in Contacts.", "Für \(wie) ist kein Geburtstag in den Kontakten."))
        }
      }
      return r.joined(separator: " ")
    }.joined(separator: "\n")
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
    if Droog.nep { return NepContacten.personen }   // proef (-droog, 14 nov): geen echte namen naar de Mac
    let s = CNContactStore()
    switch CNContactStore.authorizationStatus(for: .contacts) {
    case .notDetermined: guard await Voorvraag.mag(.contacten), (try? await s.requestAccess(for: .contacts)) == true else { return nil }
    case .denied, .restricted: return nil
    default: break
    }
    let sleutels: [CNKeyDescriptor] = [CNContactGivenNameKey, CNContactFamilyNameKey, CNContactNicknameKey, CNContactOrganizationNameKey,
                                       CNContactBirthdayKey, CNContactPhoneNumbersKey, CNContactEmailAddressesKey, CNContactPostalAddressesKey].map { $0 as CNKeyDescriptor }
    var uit: [Persoon] = []
    let r = CNContactFetchRequest(keysToFetch: sleutels)
    try? s.enumerateContacts(with: r) { c, _ in
      let naam = [c.givenName, c.familyName].filter { !$0.isEmpty }.joined(separator: " ")
      guard !naam.isEmpty || !c.nickname.isEmpty || !c.organizationName.isEmpty else { return }
      let a = c.postalAddresses.first.map { [$0.value.street, $0.value.postalCode + " " + $0.value.city].map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: ", ") } ?? ""
      uit.append(Persoon(naam: !naam.isEmpty ? naam : !c.nickname.isEmpty ? c.nickname : c.organizationName, bijnaam: c.nickname, verjaardag: c.birthday,
                         telefoon: c.phoneNumbers.map { $0.value.stringValue }, mail: c.emailAddresses.map { String($0.value) }, adres: a))
    }
    return uit
  }

  /// Of de vraag om iemand gaat: een familiewoord, een naam met een hoofdletter of "van Tom". Zonder Contacten te lezen.
  static func noemtIemand(_ vraag: String) -> Bool {
    let k = vraag.lowercased(), woorden = Set(familie.values.joined())
    return k.split(whereSeparator: { !$0.isLetter }).contains { woorden.contains(String($0)) }
      || vraag.split(separator: " ").dropFirst().contains { $0.first?.isUppercase == true }
      || treft(rx("(?<!\\p{L})(van|of|von)\\s+\\p{L}{3,}"), k)
  }

  /// Het vaste antwoord uit Contacten (contactAntwoord), of nil. Leest Contacten alleen bij een opzoekvraag over iemand.
  static func contactVast(_ vraag: String, nu: Date) async -> (tekst: String, kaart: ContactKaartGegevens?)? {
    let k = vraag.lowercased()
    guard treft(contactVraag, k), !treft(wieJarig, k), treft(opzoekWoord, k), !treft(meerOpdracht, k), noemtIemand(vraag) else { return nil }
    guard let mensen = await leesContacten() else { return nil }   // geen toegang: de achtergrond (contacten) zegt dat
    guard let t = contactAntwoord(vraag, mensen, nu: nu) else { return nil }
    return (t, contactKaart(vraag, mensen, nu: nu))
  }

  /// De contactkaart: alleen bij precies één treffer. Nummer of mail: Bel, WhatsApp, Kopieer. Adres (en het staat erin):
  /// Route en Kopieer adres. Verjaardag (en er is een nummer): Bel en WhatsApp om te feliciteren.
  static func contactKaart(_ vraag: String, _ mensen: [Persoon], nu: Date = Date()) -> ContactKaartGegevens? {
    let k = vraag.lowercased()
    let nummer = treft(nummerWoord, k) || treft(mailWoord, k), adres = treft(adresWoord, k), jarig = treft(jarigWoord, k)
    guard nummer || adres || jarig else { return nil }
    let t = vind(vraag, in: mensen)
    guard !t.dubbel, t.mensen.count == 1, let p = t.mensen.first else { return nil }
    var c = ContactKaartGegevens(naam: p.naam, telefoon: p.telefoon, mail: p.mail, adres: p.adres)
    if nummer { return p.telefoon.isEmpty && p.mail.isEmpty ? nil : c }
    if adres {
      guard !p.adres.isEmpty else { return nil }
      c.doel = .adres; c.regel = p.adres
      return c
    }
    guard !p.telefoon.isEmpty, let d = p.verjaardag, let e = eerstvolgende(d, nu: nu) else { return nil }
    c.doel = .jarig
    c.regel = rekenTekst("Jarig op \(dagTekst(e.datum))", "Birthday on \(dagTekst(e.datum))", "Geburtstag am \(dagTekst(e.datum))")
    return c
  }

  /// Een nummer voor wa.me: alleen cijfers, met landcode (06… en 0… worden 31…, 00… en + vallen weg).
  static func whatsAppNummer(_ n: String) -> String? {
    var c = n.filter { $0.isNumber || $0 == "+" }
    if c.hasPrefix("+") { c.removeFirst() } else if c.hasPrefix("00") { c.removeFirst(2) } else if c.hasPrefix("0") { c = "31" + c.dropFirst() }
    c = c.filter(\.isNumber)
    return c.count >= 8 ? c : nil
  }

  static func contacten(_ vraag: String, nu: Date) async -> String? {
    let k = vraag.lowercased()
    let lijst = treft(wieJarig, k)
    guard lijst || treft(contactVraag, k) else { return nil }
    // Eerst kijken of er een naam of familiewoord in staat, zonder Contacten: "hoe laat bel ik de dokter" is geen vraag aan Contacten.
    let heeftIemand = lijst || noemtIemand(vraag)
    guard heeftIemand else { return nil }
    guard let mensen = await leesContacten() else {
      return rekenTekst("(Melo mag niet in Contacten. Zeg dat de gebruiker dat aan kan zetten bij Instellingen › Privacy › Contacten, en verzin niets.)",
               "(Melo isn't allowed into Contacts. Say the user can turn it on in Settings › Privacy › Contacts, and don't make anything up.)",
               "(Melo darf nicht in die Kontakte. Sag, dass man das in Einstellungen › Datenschutz › Kontakte einschalten kann, und erfinde nichts.)")
    }
    if lijst { return rekenTekst("(Uit Contacten op dit apparaat, verjaardagen. Gebruik geen tool:\n", "(From Contacts on this device, birthdays. Use no tool:\n", "(Aus den Kontakten auf diesem Gerät, Geburtstage. Nutze kein Tool:\n") + jarigLijst(vraag, mensen, nu: nu) + ")" }
    let t = vind(vraag, in: mensen)
    if t.dubbel {
      // Meer mensen op dezelfde naam: niet zelf kiezen (grote proef 5 nov: bij "Jan" en "Lisa" koos het model er één).
      return rekenTekst("(Uit Contacten op dit apparaat: meer mensen heten zo: \(t.mensen.prefix(5).map(\.naam).joined(separator: ", ")). Kies er niet zelf één en noem geen nummers: vraag welke de gebruiker bedoelt.)",
                        "(From Contacts on this device: several people have this name: \(t.mensen.prefix(5).map(\.naam).joined(separator: ", ")). Don't pick one yourself and give no numbers: ask which one the user means.)",
                        "(Aus den Kontakten auf diesem Gerät: mehrere Personen heißen so: \(t.mensen.prefix(5).map(\.naam).joined(separator: ", ")). Wähl nicht selbst eine aus und nenne keine Nummern: frag, welche gemeint ist.)")
    }
    guard !t.mensen.isEmpty else {
      // Niemand gevonden: het model mag nooit een nummer of mailadres verzinnen (grote proef 5 nov: "Zoe Janssen" gaf 06-2547-0212).
      return rekenTekst("(De app zocht in Contacten op dit apparaat en vond niemand met deze naam. Gaat het om iemand die de gebruiker kent, zeg dan dat die niet in Contacten staat. Verzin nooit een telefoonnummer, mailadres of adres van een persoon.)",
                        "(The app searched Contacts on this device and found no one with this name. If it's someone the user knows, say they're not in Contacts. Never make up a person's phone number, email or address.)",
                        "(Die App hat in den Kontakten auf diesem Gerät gesucht und niemanden mit diesem Namen gefunden. Geht es um jemanden, den der Nutzer kennt, sag, dass die Person nicht in den Kontakten steht. Erfinde nie Telefonnummer, E-Mail oder Adresse einer Person.)")
    }
    let hit = t.mensen
    // "Gebruik geen tool": met de vraag "wanneer is Kate Bell jarig?" koos het model de tool gezondheid (simulator 27 okt).
    return rekenTekst("(Uit Contacten op dit apparaat. Het antwoord staat hier al: gebruik geen tool, gebruik alleen dit en verzin niets:\n", "(From Contacts on this device. The answer is already here: use no tool, use only this and make nothing up:\n", "(Aus den Kontakten auf diesem Gerät. Die Antwort steht schon hier: nutze kein Tool, nur das, und erfinde nichts:\n")
      + feiten(vraag, hit, nu: nu) + ")"
  }

  // MARK: Kaarten: reistijd

  /// "hoe lang ben ik onderweg naar Noma", "wanneer moet ik weg", "how long to get to the airport", "wann muss ich los".
  // "hoe lang fiets ik naar…", "hoe lang loop ik…", "hoe lang rij ik…" (review connectors 5 nov: ging naar het model, dat
  // "10 minuten lopen" verzon).
  // Grote toets 5 nov: te los ("hoe ver is de maan", "wanneer moet ik gaan slapen", "hoe lang loopt mijn abonnement nog") en te
  // krap ("met de trein naar", "how long to bike to", "hoelang", "wandel", "laufe"). Nu: een vraag naar tijd of afstand, plus
  // hoe je gaat (fiets ik, lopen, met de trein, by bike), plus een plek waarheen. Of los: "wanneer moet ik weg", "wann muss ich los".
  static let reisVraag = rx(
    "(?:wanneer|hoe laat) moet ik (?:weg|vertrekken)(?!\\p{L})|when (?:should|do|must) i leave(?:\\s+(?:for|to)(?!\\p{L})|\\s*\\??$)|wann muss ich (?:los|losfahren|aufbrechen)(?!\\p{L})"
    + "|^(?!.*(?<!\\p{L})(?:maan|moon|mond|mars|zon|sun|sonne|aarde|earth|erde|planeet|planet)(?!\\p{L}))"
    + "(?=.*(?<!\\p{L})(?:hoe ?(?:lang|lnag|lagn)|hoelang|hoeveel minuten|hoe ver|reistijd|how long|how far|travel time|wie lange?|wie weit|fahrzeit)(?!\\p{L}))"
    + "(?=.*(?<!\\p{L})(?:fiets ik|fietds ik|fiest ik|fietsen|op de fiets|met de fiets|loop ik|lopen|wandel ik|wandelen|te voet|rij ik|rijden|met de auto|reis ik|onderweg|doe ik (?:er )?over"
    + "|(?:met )?(?:de|het) (?:trein|bus|tram|metro|ov)|met het ov|by (?:bike|car|train|bus|tram|metro|subway|foot)|to (?:bike|walk|drive|cycle)|the (?:walk|drive|ride)|on foot"
    + "|fahre ich|laufe ich|gehe ich|brauche ich|zu fuß|mit dem (?:rad|fahrrad|auto|zug|bus)|mit der bahn)(?!\\p{L}))"
    + "(?=.*(?:(?<!\\p{L})(?:naar|nach|zum|zur|to)\\s+(?!(?:get|drive|walk|bike|cycle|go|lose|learn|be|do|make|bed|take)(?!\\p{L}))\\p{L}|how far is .{1,40} by (?:bike|car|train|bus|foot)))")
  static let naarPlek = rx("(?<!\\p{L})(?:naar|to|nach|zum|zur)\\s+(?:de |het |the |den |die |das )?(.{3,60}?)(?:\\s+(?:met de|met|by|mit dem|mit)\\s+\\p{L}+)?\\s*\\??$")

  /// De plek achter naar/to, zonder "to bike" of "to get" mee te pakken en met "by car" of "met de fiets" erachter erbuiten.
  static let plekAchteraan = rx("(?<!\\p{L})(?:naar|to|nach|zum|zur)\\s+(?!(?:get|drive|walk|bike|cycle|go)(?!\\p{L}))(.+?)(?:\\s+(?:met de|met het|met|by|mit dem|mit der|mit)\\s+\\p{L}+)?\\s*\\??$")
  static func vervoer(_ k: String) -> MKDirectionsTransportType {
    // Alleen wat vóór de plek staat: "naar café De Tram" of "naar Station Bus" is geen ov (grote toets 5 nov).
    var k = k
    if let m = plekAchteraan.firstMatch(in: k, range: NSRange(k.startIndex..., in: k)), let r = Range(m.range(at: 1), in: k) { k.removeSubrange(r) }
    if treft(rx("(?<!\\p{L})(lopen|loop|te voet|wandel|wandelen|walk|walking|on foot|zu fuß|laufen|laufe|gehen|gehe)(?!\\p{L})"), k) { return .walking }
    // Fietsen, in Nederland het gewoonste vervoer (review connectors 5 nov). Vóór ov: "met de ov-fiets" is fietsen (grote toets 5 nov).
    if treft(rx("(?<!\\p{L})(fiets\\w*|fietds|op de fiets|ov-fiets|bike|biking|cycle|cycling|rad|fahrrad|radfahren|mit dem rad)(?!\\p{L})"), k) { return .cycling }
    if treft(rx("(?<!\\p{L})(ov|trein|bus|tram|metro|openbaar vervoer|train|transit|public transport|zug|öffis|bahn)(?![\\p{L}-])"), k) { return .transit }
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
    let e = (Droog.nep ? [] : w.events(matching: w.predicateForEvents(withStart: nu, end: tot, calendars: nil)))
      .filter { !$0.isAllDay && !($0.location ?? "").trimmingCharacters(in: .whitespaces).isEmpty && ($0.startDate ?? nu) > nu }
      .min { ($0.startDate ?? tot) < ($1.startDate ?? tot) }
    guard let e, let plek = e.location else { return nil }
    return (plek, e.title, e.startDate)
  }

  /// Waar je nu bent: één keer, met toestemming "bij gebruik". Nil zonder toestemming of na 8 seconden.
  @MainActor static var locatie: CLLocationManager?
  @MainActor static func hier() async -> CLLocation? {
    let m = locatie ?? CLLocationManager(); locatie = m
    if m.authorizationStatus == .notDetermined {
      // Eerst Melo's eigen blad (9 nov, Gedeeld/Voorvraag.swift); daarna altijd de vraag van iOS.
      guard await Voorvraag.mag(.locatie) else { return nil }
      m.requestWhenInUseAuthorization()
    }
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

  /// Wat Kaarten vond voor een reisvraag. Gedeeld door de achtergrond voor Melo (reistijd) en het vaste antwoord (reisVast).
  enum Reis {
    case geenDoel, geenLocatie, nietGevonden(String), geenRoute(String)
    case gevonden(plek: String, naar: MKMapItem, minuten: Int, meters: Double, soort: MKDirectionsTransportType, afspraak: String?, begin: Date?, weg: Date?)
  }

  static func reis(_ vraag: String, nu: Date) async -> Reis? {
    let k = vraag.lowercased()
    guard treft(reisVraag, k) else { return nil }
    guard let doel = await bestemming(vraag, nu: nu) else { return .geenDoel }
    guard let van = await hier() else { return .geenLocatie }
    let soort = vervoer(k)
    // Een plek ("Rijksmuseum", "Noma") vindt alleen de zoekfunctie van Kaarten; een adres ook de adresopzoeking.
    Koppelingen.opInternet?()   // Kaarten of Weer van Apple: telt als "via internet" (App/Verstuurd.swift)
    let zoek = MKLocalSearch.Request(); zoek.naturalLanguageQuery = doel.plek
    zoek.region = MKCoordinateRegion(center: van.coordinate, latitudinalMeters: 300_000, longitudinalMeters: 300_000)
    let gevonden = try? await MKLocalSearch(request: zoek).start().mapItems.first
    let adres = gevonden == nil ? try? await MKGeocodingRequest(addressString: doel.plek)?.mapItems.first : nil
    guard let naar = gevonden ?? adres else { return .nietGevonden(doel.plek) }
    let r = MKDirections.Request()
    r.source = MKMapItem(location: van, address: nil)
    r.destination = naar
    r.transportType = soort
    r.departureDate = nu
    guard let eta = try? await MKDirections(request: r).calculateETA() else { return .geenRoute(doel.plek) }
    let weg = doel.begin.map { $0.addingTimeInterval(-eta.expectedTravelTime - 5 * 60) }
    return .gevonden(plek: doel.plek, naar: naar, minuten: max(1, Int((eta.expectedTravelTime / 60).rounded())), meters: eta.distance, soort: soort,
                     afspraak: doel.afspraak, begin: doel.begin, weg: weg)
  }

  static func km(_ meters: Double) -> String {
    let g = NumberFormatter(); g.locale = locale; g.maximumFractionDigits = 1
    return g.string(from: (meters / 1000) as NSNumber) ?? ""   // 39,5 in het Nederlands, niet 39.5
  }

  static func reistijd(_ vraag: String, nu: Date) async -> String? {
    guard let uit = await reis(vraag, nu: nu) else { return nil }
    switch uit {
    case .geenDoel:
      return rekenTekst("(Melo weet niet waarheen. Vraag naar welke plek, of zeg dat de afspraak in Agenda een plek nodig heeft.)",
               "(Melo doesn't know where to. Ask which place, or say the event in Calendar needs a location.)",
               "(Melo weiß nicht, wohin. Frag nach dem Ort, oder sag, dass der Termin im Kalender einen Ort braucht.)")
    case .geenLocatie:
      return rekenTekst("(Melo weet niet waar de gebruiker nu is: locatie staat uit. Zeg dat dat aan kan bij Instellingen › Privacy › Locatievoorzieningen. Verzin geen reistijd.)",
               "(Melo doesn't know where the user is: location is off. Say it can be turned on in Settings › Privacy › Location Services. Don't make up a travel time.)",
               "(Melo weiß nicht, wo du gerade bist: Ortung ist aus. Sag, dass man sie in Einstellungen › Datenschutz › Ortungsdienste einschalten kann. Erfinde keine Fahrzeit.)")
    case .nietGevonden(let plek):
      return rekenTekst("(Kaarten vond \"\(plek)\" niet. Zeg dat en verzin geen reistijd.)", "(Maps couldn't find \"\(plek)\". Say so and don't make up a travel time.)", "(Karten hat \"\(plek)\" nicht gefunden. Sag das und erfinde keine Fahrzeit.)")
    case .geenRoute(let plek):
      return rekenTekst("(Kaarten kon geen route uitrekenen naar \(plek). Zeg dat en verzin geen reistijd.)", "(Maps couldn't work out a route to \(plek). Say so and don't make up a travel time.)", "(Karten konnte keine Route nach \(plek) berechnen. Sag das und erfinde keine Fahrzeit.)")
    case let .gevonden(plek, _, min, meters, soort, afspraak, begin, weg):
      let km = km(meters)
      let hoe = soort == .walking ? rekenTekst("lopen", "walking", "zu Fuß") : soort == .cycling ? rekenTekst("fietsen", "by bike", "mit dem Rad") : soort == .transit ? rekenTekst("met het ov", "by public transport", "mit Öffis") : rekenTekst("met de auto", "by car", "mit dem Auto")
      let f = DateFormatter(); f.locale = locale; f.timeStyle = .short; f.dateStyle = .none
      var s = rekenTekst("(Uit Kaarten van Apple, nu: naar \(plek) \(hoe) \(min) minuten, \(km) km.", "(From Apple Maps, now: to \(plek) \(hoe) \(min) minutes, \(km) km.", "(Aus Apple Karten, jetzt: nach \(plek) \(hoe) \(min) Minuten, \(km) km.")
      if let a = afspraak, let b = begin, let weg {
        s += rekenTekst(" Afspraak \(a) begint om \(f.string(from: b)): vertrek uiterlijk \(f.string(from: weg)).", " \(a) starts at \(f.string(from: b)): leave by \(f.string(from: weg)).", " \(a) beginnt um \(f.string(from: b)): spätestens um \(f.string(from: weg)) los.")
      }
      return s + rekenTekst(" Gebruik alleen deze getallen.)", " Use only these numbers.)", " Nutze nur diese Zahlen.)")
    }
  }

  /// Hoe lang, in woorden: "15 minuten", "1 uur en 5 minuten".
  static func duur(_ min: Int) -> String {
    let u = min / 60, m = min % 60
    if u == 0 { return rekenTekst("\(m) \(m == 1 ? "minuut" : "minuten")", "\(m) \(m == 1 ? "minute" : "minutes")", "\(m) \(m == 1 ? "Minute" : "Minuten")") }
    let uur = rekenTekst("\(u) uur", "\(u) \(u == 1 ? "hour" : "hours")", "\(u) \(u == 1 ? "Stunde" : "Stunden")")
    return m == 0 ? uur : uur + rekenTekst(" en ", " and ", " und ") + rekenTekst("\(m) \(m == 1 ? "minuut" : "minuten")", "\(m) \(m == 1 ? "minute" : "minutes")", "\(m) \(m == 1 ? "Minute" : "Minuten")")
  }

  static func vervoerKaart(_ s: MKDirectionsTransportType) -> RouteKaartGegevens.Vervoer {
    s == .walking ? .lopen : s == .cycling ? .fiets : s == .transit ? .ov : .auto
  }

  /// De tweede regel van de routekaart: "15 min fietsen · 3,2 km".
  static func routeRegel(_ r: RouteKaartGegevens) -> String {
    let hoe: String
    switch r.vervoer {
    case .lopen: hoe = rekenTekst("lopen", "walking", "zu Fuß")
    case .fiets: hoe = rekenTekst("fietsen", "by bike", "mit dem Rad")
    case .ov: hoe = rekenTekst("met het ov", "by transit", "mit Öffis")
    case .auto: hoe = rekenTekst("met de auto", "by car", "mit dem Auto")
    }
    let tijd = r.minuten < 60 ? "\(r.minuten) min" : "\(r.minuten / 60) " + rekenTekst("uur", "h", "Std.") + (r.minuten % 60 == 0 ? "" : " \(r.minuten % 60) min")
    return "\(tijd) \(hoe)" + (r.km.isEmpty ? "" : " · \(r.km) km")
  }

  /// Het vaste antwoord op een losse reisvraag, met de routekaart. Nil: geen reisvraag, of er zit meer in de vraag.
  static func reisVast(_ vraag: String, nu: Date) async -> KoppelActie? {
    let k = vraag.lowercased()
    guard treft(reisVraag, k), !treft(meerOpdracht, k) else { return nil }
    guard let uit = await reis(vraag, nu: nu) else { return nil }
    switch uit {
    case .geenDoel:
      return KoppelActie(tekst: rekenTekst("Waar wil je naartoe? Noem de plek, of zet een plek bij je afspraak in Agenda.",
                                           "Where do you want to go? Name the place, or add a location to your event in Calendar.",
                                           "Wohin möchtest du? Nenn den Ort, oder trag beim Termin im Kalender einen Ort ein."))
    case .geenLocatie:
      return KoppelActie(tekst: rekenTekst("Ik weet niet waar je nu bent: Locatie staat uit voor Melo. Zet het aan bij Instellingen › Privacy › Locatievoorzieningen.",
                                           "I don’t know where you are: Location is off for Melo. Turn it on in Settings › Privacy › Location Services.",
                                           "Ich weiß nicht, wo du bist: Ortung ist für Melo aus. Schalte sie unter Einstellungen › Datenschutz › Ortungsdienste ein."))
    case .nietGevonden(let plek):
      return KoppelActie(tekst: rekenTekst("Kaarten vindt \"\(plek)\" niet. Probeer een adres of een andere naam.", "Maps can’t find \"\(plek)\". Try an address or another name.", "Karten findet \"\(plek)\" nicht. Versuch eine Adresse oder einen anderen Namen."))
    case .geenRoute(let plek):
      return KoppelActie(tekst: rekenTekst("Kaarten kan nu geen route naar \(plek) uitrekenen. Probeer het zo nog eens, of met ander vervoer.", "Maps can’t work out a route to \(plek) right now. Try again in a moment, or another way of travelling.", "Karten kann gerade keine Route nach \(plek) berechnen. Versuch es gleich noch einmal oder mit einem anderen Verkehrsmittel."))
    case let .gevonden(plek, naar, min, meters, soort, afspraak, begin, weg):
      let naam = (naar.name ?? "").isEmpty ? plek : naar.name!
      let km = km(meters)
      let hoe = soort == .walking ? rekenTekst("lopend", "on foot", "zu Fuß") : soort == .cycling ? rekenTekst("op de fiets", "by bike", "mit dem Rad") : soort == .transit ? rekenTekst("met het ov", "by public transport", "mit Öffis") : rekenTekst("met de auto", "by car", "mit dem Auto")
      var tekst = rekenTekst("Naar \(naam) ben je \(hoe) ongeveer \(duur(min)) onderweg (\(km) km).", "To \(naam) it’s about \(duur(min)) \(hoe) (\(km) km).", "Nach \(naam) bist du \(hoe) etwa \(duur(min)) unterwegs (\(km) km).")
      if let a = afspraak, let b = begin, let weg {
        let f = DateFormatter(); f.locale = locale; f.timeStyle = .short; f.dateStyle = .none
        tekst += rekenTekst(" \(a) begint om \(f.string(from: b)): vertrek uiterlijk om \(f.string(from: weg)).", " \(a) starts at \(f.string(from: b)): leave by \(f.string(from: weg)).", " \(a) beginnt um \(f.string(from: b)): spätestens um \(f.string(from: weg)) los.")
      }
      let c = naar.location.coordinate
      let kaart = RouteKaartGegevens(naam: naam, adres: naar.address?.shortAddress ?? naar.address?.fullAddress ?? "", minuten: min, km: km,
                                     vervoer: vervoerKaart(soort), breedte: c.latitude, lengte: c.longitude,
                                     afspraak: afspraak, begin: begin, weg: weg)
      return KoppelActie(tekst: tekst, route: kaart)
    }
  }
}

// MARK: Muziek

enum Muziek {
  enum Verzoek: Equatable, Sendable { case speel(String), pauze, verder, volgende }
  static let speel = Koppelingen.rx("^(?:speel|zet|draai|play|put on|spiel|spiele)\\s+(?:(?:wat|een|iets|some|something|etwas)\\s+)?(?:van|by|von)?\\s*(.{2,60}?)(?:\\s+(?:op|af|on|ab))?\\s*$")
  static let pauze = Koppelingen.rx("^(?:pauze|pauzeer|zet de muziek (?:uit|stil)|stop de muziek|muziek (?:uit|stop)|pause|pause (?:the )?music|stop (?:the )?music|musik (?:aus|stopp)|pausier(?:e|en)?)\\.?$")
  static let verder = Koppelingen.rx("^(?:ga verder|speel verder|muziek aan|resume|keep playing|music on|weiter(?:spielen)?|musik an)\\.?$")
  static let volgende = Koppelingen.rx("^(?:volgende|volgend nummer|volgende nummer|skip|next|next song|nächster?|nächstes lied)\\.?$")
  /// Een "speel" dat geen muziek is: "speel een spel", "zet een wekker", "zet dit in mijn agenda". Ook nooit bij mail, taken of
  /// bestanden (15 nov: "Zet de mails die niet belangrijk zijn naar mijn spam" gaf "staat niet in je muziekbibliotheek").
  // Een kloktijd, datum of duur is een afspraak, geen muziek ("zet za 21 november 15:00 verjaardag oma, drie uur lang", basis 16 nov).
  static let geenMuziek = Koppelingen.rx("((?<!\\p{L})(spel|spelletje|spelletjes|game|games)(?!\\p{L})|ein spiel|wekker|alarm|timer|agenda|kalender|calendar|herinnering|reminder|lijst|list|in de|in mijn|erin|klaar|om \\d|um \\d|at \\d|(?<!\\d)\\d{1,2}[:.]\\d{2}(?!\\d)|(?<!\\d)\\d{1,2}\\.?\\s*(?:jan|feb|maa|mrt|mar|apr|mei|may|mai|jun|jul|aug|sep|okt|oct|nov|dec|dez)|uur lang|duurt|(?<!\\p{L})(?:later|eerder|vroeger|uurtje|kwartiertje)(?!\\p{L})|(?<!\\p{L})(e-?mails?|mails?|mailtjes?|spam|junk|ongewenst|inbox|archief|archive|nieuw?s?brie\\w*|newsletters?|taken|taak|tasks?|to ?do|notitie\\w*|bestand\\w*|files?|naar (?:de|het|mijn|m'n|mn) |to (?:the|my) |into (?:the|my) |terug|back|ongedaan|undo|rückgängig)(?!\\p{L}))")

  /// Een woord dat zegt dat het over muziek gaat (15 nov): zonder zo'n woord is "zet …" of "draai …" alleen muziek met "op"/"af"
  /// erachter ("zet Coldplay op", "draai Bløf af"). "Zet terug" gaf "terug staat niet in je muziekbibliotheek".
  static let muziekWoord = Koppelingen.rx("(?<!\\p{L})(muziek|music|musik|nummer|nummers|nummertje|song|songs|liedje|liedjes|lied|lieder|album|albums|playlist|playlists|afspeellijst|artiest|artist|afspelen|radio)(?!\\p{L})")
  static let opAf = Koppelingen.rx("\\s(op|af|on|ab)\\s*$")

  static func verzoek(_ vraag: String) -> Verzoek? {
    let t = vraag.trimmingCharacters(in: .whitespacesAndNewlines)
    let r = NSRange(t.startIndex..., in: t)
    if Koppelingen.treft(pauze, t) { return .pauze }
    if Koppelingen.treft(verder, t) { return .verder }
    if Koppelingen.treft(volgende, t) { return .volgende }
    // "Zet terug", "maak ongedaan", "undo": nooit muziek (Chat zet het terug of zegt dat er niets gedaan is).
    if Ongedaan.vraag(t) { return nil }
    // "Zet Coldplay terug op": "terug op" aan het eind is weer opzetten, geen terugzetten (geenMuziek kent "terug").
    let zonderTerugOp = t.lowercased().replacingOccurrences(of: "\\s+(?:terug|weer)\\s+op\\s*$", with: " op", options: .regularExpression)
    guard let m = speel.firstMatch(in: t, range: r), let g = Range(m.range(at: 1), in: t), !Koppelingen.treft(geenMuziek, zonderTerugOp) else { return nil }
    // Zet en draai betekenen ook iets anders: alleen muziek met "op"/"af" erachter of een muziekwoord.
    let l = t.lowercased()
    if l.hasPrefix("zet ") || l.hasPrefix("draai ") || l.hasPrefix("put on ") {
      guard Koppelingen.treft(muziekWoord, l) || Koppelingen.treft(opAf, l) || l.hasPrefix("put on ") else { return nil }
    }
    let wat = String(t[g]).trimmingCharacters(in: .whitespaces)
      .replacingOccurrences(of: "^(?:muziek|music|musik|nummers|songs|liedjes)\\s+(?:van|by|von)\\s+", with: "", options: [.regularExpression, .caseInsensitive])
      // "Zet Coldplay terug op", "zet Bløf weer op": de naam zonder terug/weer.
      .replacingOccurrences(of: "\\s+(?:terug|weer|again)$", with: "", options: [.regularExpression, .caseInsensitive])
    // "Zet ze/het/dat terug op" gaat over iets anders dan een artiest: geen muziek.
    return wat.count >= 2 && !["terug", "weer", "ze", "het", "dat", "dit", "die", "alles", "hem", "haar", "it", "them", "that", "es", "sie"].contains(wat.lowercased()) ? .speel(wat) : nil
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
    /// "zoek de foto met de tekst huurcontract" (13 nov): de tekst die op de foto moet staan.
    var zoekTekst: String? = nil
    /// "zoek de foto van mijn brief van de Belastingdienst" (13 nov): een brief, en van wie als je dat zegt.
    var brief = false
    var afzender: String? = nil
    /// Tekst lezen op elke foto kost tijd: deze zoektochten stoppen na zoveel seconden en zeggen hoeveel foto's ze bekeken.
    var tijd: TimeInterval? { zoekTekst != nil || brief ? 25 : nil }
  }
  static let fotoVraag = Koppelingen.rx("(?<!\\p{L})(foto|foto's|fotos|photo|photos|pic|pics|picture|pictures|plaatje|plaatjes|afbeelding|screenshot|screenshots|screenshotje|schermafbeelding|schermafbeeldingen|bild|bilder|bildschirmfoto|bildschirmfotos)(?!\\p{L})")
  /// Wat Melo meteen laat zien terwijl het je foto's doorzoekt (review connectors 5 nov: tot een minuut niets in beeld).
  static var bezig: String { rekenTekst("Ik zoek in je foto's…", "Searching your photos…", "Ich durchsuche deine Fotos…") }
  static func isVraag(_ t: String) -> Bool {
    let k = t.lowercased()
    if Koppelingen.treft(fotoVraag, k), zoekTekst(k) != nil, zoektTekst(k) { return true }
    return Koppelingen.treft(fotoVraag, k) && Koppelingen.treft(zoekWoord, k) && !nietJouwFotos(k)
  }

  // MARK: Brieven en tekst (13 nov: "Foto's: bonnetjes, brieven, paspoort-foto's vinden")

  /// Een brief als ding, niet "a brief summary" of "brief me": met een lidwoord of bezittelijk woord ervoor, "brief van", of
  /// het meervoud. Engels alleen "letter" ("the letter from…"), niet "the letter a".
  static let briefWoord = Koppelingen.rx("(?<!\\p{L})(?:(?:de|die|mijn|m'n|een|deze|dat|onze|zijn|haar|den|dem|der|meinen|meine|einen|ein|diesen|diese)\\s+brief|brief(?:je)?\\s+(?:van|von|vom)|brieven|briefe|briefjes|(?:the|my|a|that|this|our)\\s+letter(?!\\s+[a-z0-9](?!\\p{L}))|letters?\\s+from)(?!\\p{L})")
  static func isBriefVraag(_ k: String) -> Bool { Koppelingen.treft(briefWoord, k) }
  static let fotootje = Koppelingen.rx("(?<!\\p{L})(fotootje|fotootjes)(?!\\p{L})")

  /// Van wie: "brief van de Belastingdienst", "letter from the tax office", "Brief vom Finanzamt". Tot een tijdwoord.
  static let afzenderWoord = Koppelingen.rx("(?<!\\p{L})(?:brief|brieven|briefe|briefje|letter|letters)\\s+(?:van|von|vom|from)\\s+(?:(?:de|het|the|der|dem|die|den|mijn|my|m'n)\\s+)?(.+?)\\s*(?:(?<!\\p{L})(?:in|uit|van|from|vom|von|op|on|am|im|of|gisteren|vandaag|yesterday|today|gestern|heute|vorige|afgelopen|last|this|deze|letzte|letzten|diese|diesen)(?!\\p{L}).*)?[?.!]*$")
  static func afzender(_ k: String) -> String? {
    guard let m = afzenderWoord.firstMatch(in: k, range: NSRange(k.startIndex..., in: k)), let r = Range(m.range(at: 1), in: k) else { return nil }
    let a = String(k[r]).trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
    return a.count >= 2 ? a : nil
  }

  /// "met de tekst X", "waar X op staat", "that says X", "auf dem X steht". De tekst zoals je hem typte.
  static let tekstPatronen = [
    Koppelingen.rx("(?<!\\p{L})(?:met|with|mit)\\s+(?:(?:de|het|the|dem|den)\\s+)?(?:tekst|text|woord|woorden|word|words|wort|wörter|wörtern)\\s*:?\\s*[\"“”'‘’„]?(.+?)[\"“”'‘’]?\\s*[?.!]*$"),
    Koppelingen.rx("(?<!\\p{L})(?:waar|waarop)\\s+[\"“'‘„]?(.+?)[\"”'’]?\\s+op\\s+staat(?!\\p{L})"),
    Koppelingen.rx("(?<!\\p{L})(?:that|which|where it)\\s+says\\s+[\"“'‘]?(.+?)[\"”'’]?\\s*[?.!]*$"),
    Koppelingen.rx("(?<!\\p{L})(?:auf dem|worauf)\\s+[\"„“]?(.+?)[\"“”]?\\s+steht(?!\\p{L})"),
  ]
  static func zoekTekst(_ t: String) -> String? {
    for r in tekstPatronen {
      if let m = r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), let b = Range(m.range(at: 1), in: t) {
        let x = String(t[b]).trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"“”'‘’„")))
        if normaal(x).count >= 2 { return x }
      }
    }
    return nil
  }

  /// Een zoekvraag naar tekst: met een zoekwoord ("zoek", "find", "such"), of "waar X op staat" / "worauf X steht". Niet
  /// "schrijf een onderschrift voor mijn foto met de tekst zomer" (review 13 nov: dat zocht 25 s in je foto's).
  static func zoektTekst(_ k: String) -> Bool {
    Koppelingen.treft(zoekWoord, k) || Koppelingen.treft(Koppelingen.rx("(?<!\\p{L})(waar|waarop)\\s+.+\\s+op\\s+staat|(auf dem|worauf)\\s+.+\\s+steht"), k)
  }

  /// Om te vergelijken: kleine letters, zonder accenten, alleen letters en cijfers (OCR breekt regels en spaties anders).
  static func normaal(_ s: String) -> String {
    s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
      .unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }.map(String.init).joined()
  }
  static func bevatTekst(_ gelezen: String, _ x: String) -> Bool { let n = normaal(x); return !n.isEmpty && normaal(gelezen).contains(n) }

  /// Lijkt de tekst op een brief? Minstens drie kenmerken: postcode, aanhef, datum, kenmerk, betreft, groet, postbus. Een
  /// kassabon heeft er hooguit twee (datum en het adres van de winkel) en telt nooit.
  static let postcode = FotoZoek.rxKlein(#"(?<![\d\p{L}])[1-9]\d{3} ?(?!SA|SD|SS)[A-Z]{2}(?!\p{L})"#)
  static let briefKenmerken: [NSRegularExpression] = [
    #"geachte|beste heer|beste mevrouw|dear (?:sir|madam|mr|mrs|ms)|sehr geehrte"#,
    #"(?<!\p{L})(?:datum|date|dagtekening)(?!\p{L})"#,
    #"(?:ons|uw) kenmerk|kenmerk:|our ref|your ref|reference:|aktenzeichen|ihr zeichen|unser zeichen"#,
    #"(?<!\p{L})(?:betreft|onderwerp|subject|re:|betreff)(?!\p{L})"#,
    #"met vriendelijke groet|hoogachtend|kind regards|yours (?:sincerely|faithfully)|sincerely|mit freundlichen grüßen|mit freundlichen gruessen"#,
    #"(?<!\p{L})(?:postbus|antwoordnummer|p\.?o\.? box|postfach)(?!\p{L})"#,
  ].map { FotoZoek.rxKlein("(?i)" + $0) }
  static func briefPunten(_ gelezen: String) -> Int {
    let t = gelezen.lowercased()
    return briefKenmerken.filter { treftKlein($0, t) }.count + (treftKlein(postcode, gelezen) ? 1 : 0)
  }
  static func lijktBrief(_ gelezen: String) -> Bool { !isBon(gelezen) && briefPunten(gelezen) >= 3 }

  /// Andere woorden voor dezelfde afzender, voor wie het in een andere taal vraagt dan de brief is.
  static func afzenderVormen(_ a: String) -> [String] {
    let n = normaal(a)
    if ["taxoffice", "taxauthority", "taxauthorities", "finanzamt", "belasting", "belastingen", "belastingdienst"].contains(n) { return ["belastingdienst", "finanzamt", "taxoffice"] }
    if ["municipality", "citycouncil", "gemeinde", "council"].contains(n) { return ["gemeente", "gemeinde", "council"] }
    return [a]
  }
  /// Een brief, en als je een afzender noemt, staat die erop (alle woorden, spaties maken niet uit).
  static func briefPast(_ gelezen: String, afzender: String?) -> Bool {
    guard lijktBrief(gelezen) else { return false }
    guard let afzender else { return true }
    let tekst = normaal(gelezen)
    return afzenderVormen(afzender).contains { vorm in
      let woorden = vorm.split(separator: " ").map { normaal(String($0)) }.filter { $0.count >= 2 }
      return !woorden.isEmpty && woorden.allSatisfy { tekst.contains($0) }
    }
  }

  /// De tekst op een plaatje, zoals hij erop staat (hoofdletters blijven: de postcode heeft ze nodig).
  nonisolated static func ocr(_ cg: CGImage, _ niveau: VNRequestTextRecognitionLevel) -> String {
    let t = VNRecognizeTextRequest(); t.recognitionLevel = niveau; t.usesLanguageCorrection = false
    try? VNImageRequestHandler(cgImage: cg).perform([t])
    return " " + (t.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: " ") + " "
  }

  static var beperkt: String {
    rekenTekst("Je gaf Melo maar een deel van je foto's, dus misschien zit hij er niet bij. Kies meer foto's, of geef Melo alle foto's bij Instellingen › Privacy › Foto's.",
               "You gave Melo only some of your photos, so it may not be among them. Choose more photos, or give Melo all photos in Settings › Privacy › Photos.",
               "Du hast Melo nur einen Teil deiner Fotos gegeben, vielleicht ist es nicht dabei. Wähl mehr Fotos aus, oder gib Melo alle Fotos unter Einstellungen › Datenschutz › Fotos.")
  }
  // "laat .{0,40}zien" was te kort voor "laat foto's van de zonsondergang van vorige week zien" (grote toets 5 nov).
  static let zoekWoord = Koppelingen.rx("(?<!\\p{L})(zoek|vind|waar is|waar zijn|laat .{0,80}zien|toon|heb ik|find|show|where('s| is| are)|search|look for|do i have|such|finde|zeig|wo ist|wo sind|habe ich)(?!\\p{L})")
  /// Geen zoekvraag in jouw foto's: hoe iets moet, of je iets nodig hebt, iets van internet, een foto van "een hond" (grote toets 5 nov:
  /// "heb ik een foto van mijn paspoort nodig voor de aanvraag?", "laat zien hoe ik een screenshot maak", "find a photo of a dog
  /// online" en "can you show me a picture of a cat?" doorzochten je foto's).
  static let nietJouwAlgemeen = Koppelingen.rx("(?<!\\p{L})(hoe|how|wie man|wie mache|wie macht|nodig|need|have to|moet ik|must|bring|meenemen|genoeg|enough|mag ik|toestemming|online|internet|web|stock|free|gratis|spreekbeurt|presentation|presentatie|beste|best|spot|plek|booth|wat vind je|what do you think|deze foto|this photo)(?!\\p{L})")
  static let nietJouw = Koppelingen.rx("(?<!\\p{L})(hoe|how|wie man|wie mache|wie macht|nodig|need|have to|moet ik|must|bring|meenemen|genoeg|enough|mag ik|toestemming|online|internet|web|stock|free|gratis|spreekbeurt|presentation|presentatie|beste|best|spot|plek|booth|wat vind je|what do you think|deze foto|this photo)(?!\\p{L})|(?<!\\p{L})(a|an|een|ein|eine)\\s+(photo|picture|pic|foto|plaatje|afbeelding|bild)\\s+(of|van|von)\\s+(a|an|een|ein|eine)(?!\\p{L})")
  /// "een foto van een hond" is niet jouw foto, maar "heb ik een foto van een kassabon?" wel (grote proef 5 nov).
  static let lidwoordFoto = Koppelingen.rx("(?<!\\p{L})(a|an|een|ein|eine)\\s+(photo|picture|pic|foto|plaatje|afbeelding|bild)\\s+(of|van|von)\\s+(a|an|een|ein|eine)(?!\\p{L})")
  static let eigen = Koppelingen.rx("(?<!\\p{L})(heb ik|do i have|habe ich|in mijn foto|in my photos|in meinen fotos)(?!\\p{L})")
  static func nietJouwFotos(_ k: String) -> Bool {
    Koppelingen.treft(nietJouw, k) && !(Koppelingen.treft(eigen, k) && !Koppelingen.treft(nietJouwAlgemeen, k) && Koppelingen.treft(lidwoordFoto, k))
  }
  /// Wat je zoekt → wat Vision op dit apparaat herkent (VNClassifyImageRequest). Alleen woorden die Vision echt kent.
  static let soorten: [(woorden: [String], labels: [String])] = [
    // Meervoud en verkleinwoord: bonnetjes, hondje, bloemetjes, treinkaartje, receipts (grote toets 5 nov).
    (["bon", "bonnetje", "bonnetjes", "bonnen", "kassabon", "kassabonnen", "kassabonnetje", "kassabonnetjes", "receipt", "receipts", "quittung", "quittungen", "kassenbon", "kassenbons", "beleg"], ["receipt"]),
    (["paspoort", "passport", "reisepass"], ["passport"]),
    // Vision kent geen rijbewijs of ID-kaart (ziet ze als credit_card of document): alleen via de tekst op de kaart (28 okt,
    // proef: "Zoek de foto van mijn rijbewijs" gaf "ik heb geen toegang"). Een label met ~ bestaat niet bij Vision.
    (["rijbewijs", "rijbewijzen", "driving licence", "driver's license", "drivers license", "führerschein", "permis de conduire"], ["~rijbewijs"]),
    (["id kaart", "identiteitskaart", "identity card", "id card", "personalausweis", "carte d'identité"], ["~idkaart"]),
    // Een identiteitsbewijs is een paspoort, ID-kaart of rijbewijs (grote proef 5 nov: alleen ID-kaarten getoond).
    (["identiteitsbewijs", "identiteitsbewijzen", "legitimatie", "identification", "ausweis", "ausweisdokument"], ["~idkaart", "passport", "~rijbewijs"]),
    (["ticket", "kaartje", "tickets", "kaartjes", "treinkaartje", "treinkaartjes", "treinkaart", "boarding pass", "instapkaart", "eintrittskarte", "fahrkarte"], ["ticket"]),
    (["document", "brief", "papier", "formulier", "letter", "form", "dokument", "formular"], ["document"]),
    (["pinpas", "creditcard", "bankpas", "credit card", "kreditkarte", "bankkarte"], ["credit_card"]),
    (["hond", "honden", "hondje", "hondjes", "puppy", "dog", "dogs", "hund", "hunde"], ["dog"]),
    (["kat", "katten", "katje", "katjes", "poes", "poesje", "poezen", "cat", "cats", "katze", "katzen"], ["cat"]),
    (["strand", "beach"], ["beach"]),
    (["eten", "maaltijd", "food", "meal", "essen"], ["food"]),
    (["taart", "cake", "kuchen", "torte"], ["cake", "birthday_cake"]),
    (["pizza"], ["pizza"]),
    (["baby", "babys", "baby's"], ["baby"]),
    (["sneeuw", "snow", "schnee"], ["snow"]),
    (["berg", "bergen", "mountain", "mountains", "berge"], ["mountain"]),
    (["zonsondergang", "zonsopkomst", "sunset", "sunrise", "sonnenuntergang"], ["sunset_sunrise"]),
    (["auto", "car", "wagen"], ["car"]),
    // Review connectors 5 nov: "Laat foto's van bloemen zien" ging naar zoeken op internet (bloemisten).
    (["bloem", "bloemen", "bloemetje", "bloemetjes", "flower", "flowers", "blume", "blumen"], ["flower"]),
    (["boom", "bomen", "tree", "trees", "baum", "bäume"], ["tree"]),
    (["vogel", "vogels", "bird", "birds", "vögel"], ["bird"]),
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
  /// "dit is em niet", "nee", "verkeerde foto": je wijst de foto af die Melo net vond.
  static let afgewezen = Koppelingen.rx("(?<!\\p{L})(niet|nee|verkeerd|verkeerde|fout|klopt niet|not it|wrong|nope|no|nicht|falsch|nein)(?!\\p{L})")
  static func wijstAf(_ t: String) -> Bool { t.count <= 80 && Koppelingen.treft(afgewezen, t.lowercased()) }
  static var excuus: String {
    rekenTekst("Sorry, die is het niet. Ik kijk alleen in je nieuwste \(hooguit) foto's en herken een kaart aan de tekst erop. Weet je ongeveer wanneer je hem maakte? Vraag dan bijvoorbeeld: \"zoek de foto van mijn paspoort in juli\".",
               "Sorry, that's not it. I only look at your latest \(hooguit) photos and recognise a card by the text on it. Do you know roughly when you took it? Then ask, for example: \"find the photo of my passport in July\".",
               "Entschuldigung, das ist es nicht. Ich schaue nur in deine neuesten \(hooguit) Fotos und erkenne eine Karte am Text darauf. Weißt du ungefähr, wann du es gemacht hast? Dann frag zum Beispiel: \"such das Foto von meinem Reisepass im Juli\".")
  }
  static let screenshotWoord = Koppelingen.rx("(?<!\\p{L})(screenshot|screenshots|screenshotje|schermafbeelding|schermafbeeldingen|bildschirmfoto|bildschirmfotos)(?!\\p{L})")
  /// Woorden die naast een dag geen onderwerp zijn: "laat mijn foto's van gisteren zien" zoekt dan alle foto's van die dag.
  static let geenOnderwerp: Set<String> = Set("""
  laat toon zoek vind zien mijn m'n me mij de het een van alle uit in op heb ik waar is zijn show find search look for me my the all from of in on where are is do i have \
  zeig such finde mir meine die der das von alle wo ist sind habe ich foto foto's fotos photo photos pic pics picture pictures plaatje plaatjes afbeelding afbeeldingen bild bilder \
  vandaag gisteren eergisteren vorige afgelopen deze week maand today yesterday day before last this week month heute gestern vorgestern letzte letzten diese woche monat
  """.split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init))

  static func verzoek(_ vraag: String, nu: Date) -> Verzoek? {
    let k = vraag.lowercased()
    // Tekst op de foto (13 nov): vóór de onderwerpen, "foto met de tekst hond" zoekt geen honden. "hoe" of "nodig" in de
    // gezochte tekst maakt hem niet tot een algemene vraag: alleen wat ervoor staat telt.
    if Koppelingen.treft(fotoVraag, k), let x = zoekTekst(vraag), zoektTekst(k) {
      let voor = k.components(separatedBy: x.lowercased()).first ?? k
      guard !nietJouwFotos(voor) else { return nil }
      let (van, tot) = periode(voor, nu: nu)
      return Verzoek(labels: [], woord: rekenTekst("de tekst “\(x)”", "the text “\(x)”", "dem Text „\(x)“"), van: van, tot: tot, zoekTekst: x)
    }
    // Een brief (13 nov), alleen met het woord foto erbij: "zoek de foto van de brief van de gemeente". Zonder foto ("waar is
    // die brief van de gemeente") hoort hij bij het dossier, Mijn mappen of Mail, niet bij je foto's.
    if isBriefVraag(k), Koppelingen.treft(fotoVraag, k) || Koppelingen.treft(fotootje, k), Koppelingen.treft(zoekWoord, k), !nietJouwFotos(k) {
      let a = afzender(vraag)   // zoals je hem typte ("CJIB", "Belastingdienst"); vergelijken gebeurt zonder hoofdletters
      let (van, tot) = periode(k, nu: nu)
      let woord = a.map { rekenTekst("een brief van \($0)", "a letter from \($0)", "einem Brief von \($0)") } ?? rekenTekst("een brief", "a letter", "einem Brief")
      return Verzoek(labels: ["document"], woord: woord, van: van, tot: tot, brief: true, afzender: a)
    }
    // "Waar is mijn paspoort?" zonder het woord foto: bij paspoort, rijbewijs en ID-kaart toch in je foto's zoeken (5 nov:
    // gaf "Paspoort niet gevonden"). Alleen met een zoekvraag ("waar is", "zoek", "heb ik"), niet "mijn paspoort verloopt".
    let document = Koppelingen.treft(Koppelingen.rx("(?<!\\p{L})(paspoort|passport|reisepass|rijbewijs|driving licence|driver's license|führerschein|id[- ]?kaart|identiteitskaart|identity card|personalausweis)(?!\\p{L})"), k)
    guard Koppelingen.treft(fotoVraag, k) || document, Koppelingen.treft(zoekWoord, k), !nietJouwFotos(k) else { return nil }
    let woorden = " " + k.replacingOccurrences(of: "[^\\p{L}\\p{N}' ]+", with: " ", options: .regularExpression) + " "
    // Alle soorten die je noemt: "paspoort of rijbewijs" zoekt allebei (iPhone 5 nov: alleen paspoort).
    let gekozen = soorten.filter { $0.woorden.contains { woorden.contains(" " + $0 + " ") } }
    let screenshot = Koppelingen.treft(screenshotWoord, k)
    let (van, tot) = periode(k, nu: nu)
    // Alleen een dag, geen onderwerp ("laat mijn foto's van gisteren zien"): alle foto's van die tijd. De terugvaltekst in actie
    // belooft dat, maar dit gaf nil (grote toets 5 nov). Alleen als er naast de dag echt niets anders gevraagd wordt.
    if gekozen.isEmpty, !screenshot, van != nil || tot != nil, Koppelingen.treft(fotoVraag, k),
       woorden.split(separator: " ").allSatisfy({ geenOnderwerp.contains(String($0)) }) {
      return Verzoek(labels: [], woord: rekenTekst("die datum", "that date", "diesem Datum"), van: van, tot: tot)
    }
    guard !gekozen.isEmpty || screenshot else { return nil }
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
    // Eergisteren vóór gisteren: "day before yesterday" bevat "yesterday" (grote toets 5 nov).
    if Koppelingen.treft(Koppelingen.rx("(?<!\\p{L})(eergisteren|day before yesterday|vorgestern)(?!\\p{L})"), k) { return (dagen(-2), dagen(-1)) }
    if Koppelingen.treft(Koppelingen.rx("(?<!\\p{L})(gisteren|yesterday|gestern)(?!\\p{L})"), k) { return (dagen(-1), vandaag) }
    if Koppelingen.treft(Koppelingen.rx("(vorige|afgelopen) week|last week|letzte woche"), k) { return (dagen(-7), nil) }
    if Koppelingen.treft(Koppelingen.rx("(vorige|afgelopen) maand|last month|letzten monat"), k) { return (c.date(byAdding: .month, value: -1, to: vandaag), nil) }
    // "Deze maand" stond in de uitleg maar werkte niet (grote toets 5 nov).
    if Koppelingen.treft(Koppelingen.rx("deze maand|this month|diesen monat"), k) { return (c.dateInterval(of: .month, for: nu)?.start, nil) }
    if Koppelingen.treft(Koppelingen.rx("deze week|this week|diese woche"), k) { return (c.dateInterval(of: .weekOfYear, for: nu)?.start, nil) }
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
    var a = await Task.detached(priority: .userInitiated) { zoekNu(v) }.value
    // Beperkte toegang en niets gevonden: zeg dat, met de knop om meer foto's te kiezen (13 nov).
    if stand == .limited, a.fotos.isEmpty { a.tekst += " " + beperkt; a.meerFotos = true }
    return a
  }

  /// Paspoort, rijbewijs en ID-kaart: alleen met bewijs in de tekst op de foto (5 nov: "mijn paspoort herkennen ging niet
  /// goed, hij pakte gwn een random foto"). Grote proef 5 nov (506 foto's): "paspoort" + "Nederland" stond ook op instapkaarten
  /// ("Passport control", "SCHIPHOL (NETHERLANDS)"), reisblogs, brieven van de gemeente en het CBR en folders van de drogist.
  /// Bewijs is nu alleen wat op het document zelf staat: de machineleesbare zone (MRZ), of de vaste velden van de kaart.
  static let streng: Set<String> = ["passport", "~rijbewijs", "~idkaart"]
  static func rxKlein(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p) }
  /// MRZ van een paspoort (TD3): regel 1 "P<NLDDE<VRIES<<SANNE<<<<", regel 2 nummer + land + geboortedatum + geslacht + einddatum.
  static let mrzPaspoort = [rxKlein(#"(?<![a-z0-9<])p[a-z<][a-z<]{3} ?[a-z]+(?:<[a-z]+)*<<[a-z]+"#),
                            rxKlein(#"(?<![a-z0-9<])[a-z0-9<]{9}[0-9<][a-z]{3}[0-9]{6}[0-9][mfx<][0-9]{6}[0-9<]"#)]
  /// MRZ van een ID-kaart (TD1): "I<NLDIR1234567<8<<<<<<<<<<<<<<<" of "IDNLD…", of de naamregel "DE<VRIES<<SANNE<<<<<<".
  static let mrzId = [rxKlein(#"(?<![a-z0-9<])[ica][a-z<][a-z]{3}[a-z0-9<]{9}[0-9<][a-z0-9<]*<<"#)]
  /// MRZ van een rijbewijs (één regel op nieuwe kaarten): "D1NLD…".
  static let mrzRijbewijs = [rxKlein(#"(?<![a-z0-9<])d[1<]nld[a-z0-9<]{20,}"#)]
  /// Velden op de voorkant van een paspoort of ID-kaart: "Naam / Surname", "Geboortedatum", "Documentnummer"…
  static let veldWoorden = ["naam", "surname", "voornamen", "given names", "nationaliteit", "nationality", "geboortedatum", "date of birth",
                            "documentnummer", "document no", "geldig tot", "date of expiry", "geslacht", "persoonsnummer", "personal no", "plaats van afgifte"]
  /// De genummerde velden van een rijbewijs (EU-model): "1. Achternaam 2. Voornaam 3. Geboortedatum 4a. 4b. 4c. 5. 9."
  static let rijbewijsVeld = rxKlein(#"(?<![a-z0-9])(1|2|3|4a|4b|4c|4d|5|8|9)\.\s"#)

  static func treftKlein(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }

  /// Tekst van de foto zoals de app hem vergelijkt: kleine letters, « en ‹ (zo leest OCR de MRZ soms) als <, geen spaties in de MRZ.
  static func mrzTekst(_ t: String) -> String {
    t.lowercased().replacingOccurrences(of: "[«‹〈]", with: "<", options: .regularExpression)
      .replacingOccurrences(of: "\\s*<\\s*", with: "<", options: .regularExpression)
  }

  static func echtDocument(_ gelezen: String, labels: [String]) -> Bool {
    if labels.count > 1 { return labels.contains { echtDocument(gelezen, labels: [$0]) } }
    let t = mrzTekst(gelezen)
    // Voorkant met minstens drie vaste velden én de kop van het document: een brief of folder heeft die velden niet.
    func velden(_ kop: [String]) -> Bool { kop.contains { t.contains($0) } && veldWoorden.filter { t.contains($0) }.count >= 3 }
    if labels.contains("passport") {
      return mrzPaspoort.contains { treftKlein($0, t) } || velden(["paspoort", "passport", "reisepass", "passeport"]) && t.contains("documentnummer") || velden(["passport"]) && t.contains("document no")
    }
    if labels.contains("~rijbewijs") {
      if mrzRijbewijs.contains(where: { treftKlein($0, t) }) { return true }
      let kop = ["rijbewijs", "driving licence", "driving license", "führerschein", "permis de conduire"].contains { t.contains($0) }
      let land = treftKlein(rxKlein(#"(?<![a-z])(nld|nl)(?![a-z])|koninkrijk der nederlanden|kingdom of the netherlands"#), t)
      let nummers = Set(rijbewijsVeld.matches(in: t, range: NSRange(t.startIndex..., in: t)).compactMap { Range($0.range(at: 1), in: t).map { String(t[$0]) } })
      // Minstens vier genummerde velden, waarvan één van 4a/4b/4c (afgifte, geldig tot, instantie): dat staat in geen brief.
      return kop && land && nummers.count >= 4 && !nummers.isDisjoint(with: ["4a", "4b", "4c"])
    }
    if labels.contains("~idkaart") {
      return mrzId.contains { treftKlein($0, t) } || velden(["identiteitskaart", "identity card", "carte d'identité", "personalausweis"]) && (t.contains("documentnummer") || t.contains("geldig tot") || t.contains("date of expiry"))
    }
    return true
  }

  /// Een kassabon: het woord totaal (of "te betalen", "total") en minstens drie bedragen, of twee bedragen met btw én pin.
  /// OCR houdt een regel niet bij elkaar ("totaal | btw 9% | pin | 53,66": eerst de woorden, dan de bedragen), dus bedragen
  /// tellen, niet "totaal 53,66" naast elkaar eisen. Grote proef 5 nov: losse stukjes zonder woordgrens ("change" in "Be the
  /// change", "vat" in "Vattenfall", "bedrag" in "termijnbedrag") lieten een notitie als bon zien. Een factuur is geen kassabon.
  static let totaalWoord = rxKlein(#"(?<!\p{L})(totaal|total|te betalen|totaalbedrag|summe|gesamt|gesamtbetrag|zu zahlen|amount due|grand total)(?!\p{L})"#)
  static let btwWoord = rxKlein(#"(?<!\p{L})(btw|vat|mwst|ust|tva|iva)(?!\p{L})"#)
  static let betaalWoord = rxKlein(#"(?<!\p{L})(pin|pinnen|contant|cash|wisselgeld|change due|maestro|v pay|visa|mastercard|bankkaart|kaart|card|betaald|paid|bar|ec-karte)(?!\p{L})"#)
  static let bedrag = rxKlein(#"(?<![\d.,])\d{1,5}[.,] ?\d{2}(?![\d]|[.,]\d)"#)
  static let geenBon = rxKlein(#"(?<!\p{L})(factuur|factuurnummer|invoice|rechnung|facture|offerte|jaarafrekening|aanslag)(?!\p{L})"#)
  static func isBon(_ gelezen: String) -> Bool {
    let t = gelezen.lowercased()
    guard treftKlein(totaalWoord, t), !treftKlein(geenBon, t) else { return false }
    let n = bedrag.numberOfMatches(in: t, range: NSRange(t.startIndex..., in: t))
    return n >= 3 || n >= 2 && treftKlein(btwWoord, t) && treftKlein(betaalWoord, t)
  }

  /// Past de gelezen tekst bij wat je zoekt? Woorden met een woordgrens; bon en documenten met hun eigen bewijs.
  static func tekstPast(_ gelezen: String, _ v: Verzoek) -> Bool {
    if v.labels.contains("receipt") { return isBon(gelezen) }
    if !streng.isDisjoint(with: v.labels) { return echtDocument(gelezen, labels: v.labels) }
    let t = gelezen.lowercased()
    return v.tekst.contains { w in t.range(of: "(?<![\\p{L}\\p{N}])" + NSRegularExpression.escapedPattern(for: w) + "(?![\\p{L}\\p{N}])", options: .regularExpression) != nil }
  }

  /// Zou dit een document van deze soort kunnen zijn? Snel gelezen (OCR 'fast'): pas dan de nauwkeurige lezing. Niet op het
  /// woord paspoort of rijbewijs (dat staat op elke instapkaart en brief: 113 nauwkeurige lezingen op 506 foto's), maar op
  /// wat alleen op het document staat: een < uit de MRZ, een veld als "Nationaliteit" of de velden 4a/4b/4c van een rijbewijs.
  static func kanDocument(_ snel: String, labels: [String]) -> Bool {
    if labels.count > 1 { return labels.contains { kanDocument(snel, labels: [$0]) } }
    let t = mrzTekst(snel)
    if t.contains("<") { return true }
    if labels.contains("~rijbewijs") { return t.range(of: #"(?<![a-z0-9])4[abc][.,]"#, options: .regularExpression) != nil }
    // "naam" en "geldig tot" staan ook in brieven ("uw paspoort is nog geldig tot…"): die tellen hier niet.
    return veldWoorden.contains { !["naam", "geldig tot"].contains($0) && t.contains($0) }
  }

  /// Een foto van de bibliotheek nakijken: past hij bij wat je zoekt?
  nonisolated static func past(_ a: PHAsset, _ v: Verzoek, _ beheer: PHImageManager) -> Bool {
    let opties = PHImageRequestOptions(); opties.isSynchronous = true; opties.deliveryMode = .highQualityFormat; opties.resizeMode = .fast; opties.isNetworkAccessAllowed = false
    // Tekst op de foto: elke foto snel lezen (een bord, een scherm, een brief: Vision noemt ze niet allemaal document).
    if let x = v.zoekTekst {
      guard let cg = plaatje(beheer, a, 1400, opties) else { return false }
      return bevatTekst(ocr(cg, .fast), x)
    }
    if v.brief { return briefOpFoto(a, v, beheer, opties) }
    if v.labels.isEmpty { return true }
    let strengNodig = !streng.isDisjoint(with: v.labels)
    guard let cg = plaatje(beheer, a, 299, opties) else { return false }
    let r = VNClassifyImageRequest()
    // Lukt herkennen niet (de simulator kan het niet: "Failed to create espresso context"), dan alleen de tekst.
    let herkend = (try? VNImageRequestHandler(cgImage: cg).perform([r])) != nil && r.results != nil
    let uit = r.results ?? []
    // 40% zeker. Bij een bon, paspoort, rijbewijs of ID-kaart telt Vision alleen als aanleiding om de tekst te lezen, nooit
    // als bewijs.
    let doorVision = uit.contains { v.labels.contains($0.identifier) && $0.confidence >= 0.4 }
    if doorVision && !strengNodig && !v.labels.contains("receipt") { return true }
    guard !v.tekst.isEmpty || strengNodig || v.labels.contains("receipt") else { return false }
    let documentAchtig = uit.contains { ["document", "printed_page", "screenshot", "credit_card", "gift_card", "play_card", "id_card", "receipt"].contains($0.identifier) && $0.confidence >= 0.2 }
    guard !herkend || doorVision || documentAchtig, let hoog = plaatje(beheer, a, 1400, opties) else { return false }
    func lees(_ niveau: VNRequestTextRecognitionLevel) -> String {
      let t = VNRecognizeTextRequest(); t.recognitionLevel = niveau; t.usesLanguageCorrection = false
      try? VNImageRequestHandler(cgImage: hoog).perform([t])
      return " " + (t.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: " ").lowercased() + " "
    }
    let snel = lees(.fast)
    if !strengNodig { return tekstPast(snel, v) }
    // Documenten: eerst snel, alleen bij een kans nauwkeurig (de MRZ leest 'fast' slecht). Scheelt het meeste van de tijd.
    if echtDocument(snel, labels: v.labels) { return true }
    guard kanDocument(snel, labels: v.labels) else { return false }
    teller.tel()
    return echtDocument(lees(.accurate), labels: v.labels)
  }

  /// Een brief: alleen een papier volgens Vision (als Vision werkt), dan de tekst. Snel lezen; nauwkeurig alleen als het
  /// snelle lezen al bijna een brief zag of de afzender vond (brieven zijn vol tekst, 'fast' leest ze meestal goed).
  nonisolated static func briefOpFoto(_ a: PHAsset, _ v: Verzoek, _ beheer: PHImageManager, _ opties: PHImageRequestOptions) -> Bool {
    guard let klein = plaatje(beheer, a, 299, opties) else { return false }
    let r = VNClassifyImageRequest()
    let herkend = (try? VNImageRequestHandler(cgImage: klein).perform([r])) != nil && r.results != nil
    let papier = (r.results ?? []).contains { ["document", "printed_page", "receipt"].contains($0.identifier) && $0.confidence >= 0.2 }
    guard !herkend || papier, let hoog = plaatje(beheer, a, 1600, opties) else { return false }
    let snel = ocr(hoog, .fast)
    if briefPast(snel, afzender: v.afzender) { return true }
    guard briefPunten(snel) >= 2 || v.afzender.map({ bevatTekst(snel, $0) }) == true else { return false }
    teller.tel()
    return briefPast(ocr(hoog, .accurate), afzender: v.afzender)
  }

  /// Hoeveel foto's Melo hooguit laat zien.
  static let toon = 6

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
    let groot = PHImageRequestOptions(); groot.isSynchronous = true; groot.deliveryMode = .highQualityFormat; groot.resizeMode = .fast; groot.isNetworkAccessAllowed = false
    let begin = Date()
    // Nieuwste eerst, in blokken die tegelijk worden nagekeken. Niet stoppen bij de eerste zes "misschien": alleen bewezen
    // treffers tellen, dus een paspoort van een jaar geleden komt ook boven (grote proef 5 nov: zes lokazen vulden de plekken).
    let blok = v.labels.isEmpty && v.zoekTekst == nil ? toon : max(8, ProcessInfo.processInfo.activeProcessorCount * 2)
    var treffers: [PHAsset] = [], bekeken = 0
    while bekeken < lijst.count && treffers.count < toon && v.tijd.map({ Date().timeIntervalSince(begin) < $0 }) ?? true {
      let deel = lijst.objects(at: IndexSet(integersIn: bekeken..<min(bekeken + blok, lijst.count)))
      let uitslag = Uitslag(deel.count)
      nonisolated(unsafe) let fotos = deel
      DispatchQueue.concurrentPerform(iterations: fotos.count) { i in uitslag.zet(i, past(fotos[i], v, beheer)) }
      treffers += deel.enumerated().filter { uitslag.waarde($0.offset) }.map(\.element)
      bekeken += deel.count
    }
    treffers = Array(treffers.prefix(toon))
    print("[FotoZoek] \(v.woord): \(treffers.count) gevonden, \(bekeken) van \(lijst.count) bekeken (\(teller.nul()) nauwkeurig gelezen, blok \(blok)) in \(String(format: "%.1f", Date().timeIntervalSince(begin))) s")
    let gevonden: [(Date?, Data, String)] = treffers.compactMap { a in plaatje(beheer, a, 900, groot).flatMap(jpeg).map { (a.creationDate, $0, a.localIdentifier) } }
    let f = DateFormatter(); f.locale = Koppelingen.locale; f.setLocalizedDateFormatFromTemplate("dMMM")
    guard !gevonden.isEmpty else {
      // Met een periode ("vorige week") zegt het aantal foto's niets: "in je nieuwste 0 foto's" (grote proef 5 nov).
      if v.van != nil || v.tot != nil || lijst.count == 0 {
        return KoppelActie(tekst: rekenTekst("Geen foto met \(v.woord) gevonden" + (v.van != nil || v.tot != nil ? " in die periode." : "."),
                                             "No photo with \(v.woord) found" + (v.van != nil || v.tot != nil ? " in that period." : "."),
                                             "Kein Foto mit \(v.woord) gefunden" + (v.van != nil || v.tot != nil ? " in diesem Zeitraum." : ".")))
      }
      // Tekst en brieven stoppen na een tijd: dan het echte aantal dat Melo bekeek, niet de hele lijst.
      let n = v.tijd == nil ? lijst.count : bekeken
      return KoppelActie(tekst: rekenTekst("Geen foto met \(v.woord) gevonden in je nieuwste \(n) foto's.", "No photo with \(v.woord) found in your latest \(n) photos.", "Kein Foto mit \(v.woord) in deinen neuesten \(n) Fotos gefunden."))
    }
    let wanneer = gevonden.compactMap { $0.0.map(f.string) }.joined(separator: ", ")
    let n = gevonden.count
    return KoppelActie(tekst: rekenTekst(n == 1 ? "Eén foto met \(v.woord) gevonden: \(wanneer)." : "\(n) foto's met \(v.woord) gevonden: \(wanneer).",
                                n == 1 ? "Found one photo with \(v.woord): \(wanneer)." : "Found \(n) photos with \(v.woord): \(wanneer).",
                                n == 1 ? "Ein Foto mit \(v.woord) gefunden: \(wanneer)." : "\(n) Fotos mit \(v.woord) gefunden: \(wanneer)."),
                       beelden: gevonden.map(\.1), fotos: gevonden.map(\.2), brief: v.brief)
  }

  /// Hoe vaak de nauwkeurige (trage) lezing nodig was: voor de log.
  final class Teller: @unchecked Sendable {
    private var n = 0; private let slot = NSLock()
    func tel() { slot.lock(); n += 1; slot.unlock() }
    func nul() -> Int { slot.lock(); defer { n = 0; slot.unlock() }; return n }
  }
  static let teller = Teller()

  /// Uitslagen van een blok foto's dat tegelijk wordt nagekeken.
  final class Uitslag: @unchecked Sendable {
    private var w: [Bool]; private let slot = NSLock()
    init(_ n: Int) { w = Array(repeating: false, count: n) }
    func zet(_ i: Int, _ b: Bool) { slot.lock(); w[i] = b; slot.unlock() }
    func waarde(_ i: Int) -> Bool { slot.lock(); defer { slot.unlock() }; return w[i] }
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

  // MARK: Opdrachten die Melo kent (13 nov 2026, zes koppelingen: "Eén koppeling die honderden apps opent")
  // iOS geeft geen lijst van je opdrachten. Melo kent de namen die jij in Instellingen › Opdrachten zette of die Melo eerder
  // voor je startte. Dezelfde lijst gebruikt de takenmotor (TaakmotorIPhone.opdrachten): daar kiest het model er één uit.

  static let bekendSleutel = "takenmotorOpdrachten"
  static var bekend: [String] { UserDefaults.standard.stringArray(forKey: bekendSleutel) ?? [] }
  static func onthoud(_ naam: String) {
    let n = naam.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !n.isEmpty, n.count <= 60 else { return }
    var l = bekend
    if !l.contains(where: { $0.lowercased() == n.lowercased() }) { l.append(n); UserDefaults.standard.set(Array(l.suffix(30)), forKey: bekendSleutel) }
  }
  static func vergeet(_ naam: String) {
    UserDefaults.standard.set(bekend.filter { $0.lowercased() != naam.lowercased() }, forKey: bekendSleutel)
  }

  static let metWoord = Koppelingen.rx("^\\s+(?:met|with|mit)\\s*:?\\s+(.+)$")
  /// "AH-lijst met melk en eieren" → ("AH-lijst", "melk en eieren"), alleen als het deel vóór "met" een opdracht is die Melo
  /// kent. Anders hoort "met" bij de naam ("Bellen met mama").
  static func splits(_ gevraagd: String, bekend: [String]) -> (naam: String, invoer: String?) {
    let t = gevraagd.trimmingCharacters(in: .whitespacesAndNewlines)
    if bekend.contains(where: { $0.lowercased() == t.lowercased() }) { return (t, nil) }
    for b in bekend.sorted(by: { $0.count > $1.count }) where t.lowercased().hasPrefix(b.lowercased()) {
      let rest = String(t.dropFirst(b.count))
      guard let m = metWoord.firstMatch(in: rest, range: NSRange(rest.startIndex..., in: rest)), let r = Range(m.range(at: 1), in: rest) else { continue }
      let invoer = String(rest[r]).trimmingCharacters(in: .whitespacesAndNewlines.union(.init(charactersIn: ".!")))
      return (b, invoer.isEmpty ? nil : invoer)
    }
    return (t, nil)
  }

  static let werkwoord = Koppelingen.rx("^\\s*(?:start|draai|doe|run|launch|starte|führe)\\s+")
  /// Een opdracht die Melo kent, zonder het woord opdracht: "Ochtendroutine", "start Naar huis", "doe AH-lijst met brood".
  /// Alleen de hele naam telt (hoofdletters maken niet uit), zodat een gewone vraag nooit per ongeluk een opdracht start.
  static func bekendVerzoek(_ vraag: String, bekend: [String]) -> (naam: String, invoer: String?)? {
    guard !bekend.isEmpty else { return nil }
    var t = vraag.trimmingCharacters(in: .whitespacesAndNewlines.union(.init(charactersIn: ".!")))
    if let m = werkwoord.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), let r = Range(m.range, in: t) { t = String(t[r.upperBound...]) }
    guard !t.isEmpty, t.count <= 200 else { return nil }
    let d = splits(t, bekend: bekend)
    guard let echt = bekend.first(where: { $0.lowercased() == d.naam.lowercased() }) else { return nil }
    return (echt, d.invoer)
  }

  static func start(_ naam: String, invoer: String? = nil) async -> KoppelActie {
    if Droog.aan { return KoppelActie(tekst: "(proef) opdracht „\(naam)” niet gestart") }   // proef (-droog, 14 nov): geen echte Opdrachten
    #if os(iOS)
    // Via x-callback-url: na de opdracht komt iOS terug in Melo, met wat de opdracht teruggaf (OpdrachtTerug, App.swift).
    let open = await openURL(OpdrachtTerug.adres(naam, invoer: invoer))
    // Onthouden pas als Opdrachten hem echt draaide (OpdrachtTerug.ontvang): Opdrachten opent ook bij een naam die niet
    // bestaat, en een verkeerd verstane naam ("weer") nam anders gewone vragen over (review 13 nov).
    let met = invoer.map { _ in rekenTekst(" met jouw tekst erbij", " with your text", " mit deinem Text") } ?? ""
    return KoppelActie(tekst: open ? rekenTekst("Ik start „\(naam)”\(met) in Opdrachten. Daarna kom je hier terug.", "Starting “\(naam)”\(met) in Shortcuts. You’ll come back here after.", "Ich starte „\(naam)“\(met) in Kurzbefehle. Danach kommst du hierher zurück.")
                                   : rekenTekst("Opdrachten ging niet open.", "Shortcuts didn’t open.", "Kurzbefehle ließ sich nicht öffnen."))
    #else
    return await Task.detached { mac(naam, invoer: invoer) }.value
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

  static func mac(_ gevraagd: String, invoer: String? = nil) -> KoppelActie {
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
    // Tekst erbij (13 nov): via een tijdelijk bestand (--input-path), en wat de opdracht teruggeeft (--output-path) komt in de chat.
    let map = FileManager.default.temporaryDirectory.appending(path: "melo-opdracht-\(UUID().uuidString)", directoryHint: .isDirectory)
    try? FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: map) }
    var args = ["run", naam, "--output-path", map.appending(path: "uit.txt").path, "--output-type", "public.plain-text"]
    if let i = invoer, !i.isEmpty, (try? Data(i.utf8).write(to: map.appending(path: "in.txt"))) != nil { args += ["--input-path", map.appending(path: "in.txt").path] }
    guard let r = shortcuts(args, wacht: 30), r.code == 0 else {
      return KoppelActie(tekst: rekenTekst("„\(naam)” liep vast. Open hem in Opdrachten om te zien waarom.", "“\(naam)” failed. Open it in Shortcuts to see why.", "„\(naam)“ ist fehlgeschlagen. Öffne ihn in Kurzbefehle, um zu sehen, warum."))
    }
    onthoud(naam)
    let uit = OpdrachtTerug.netjes((try? String(contentsOf: map.appending(path: "uit.txt"), encoding: .utf8)) ?? "")
    if !uit.isEmpty {
      return KoppelActie(tekst: rekenTekst("„\(naam)” is gedaan. Dit gaf hij terug:\n\n\(uit)", "“\(naam)” ran. It returned:\n\n\(uit)", "„\(naam)“ ist erledigt. Ergebnis:\n\n\(uit)"))
    }
    return KoppelActie(tekst: rekenTekst("„\(naam)” is gedaan.", "“\(naam)” ran.", "„\(naam)“ ist erledigt."))
  }
  #endif
}

/// Terug uit Opdrachten (13 nov 2026). Melo start een opdracht via x-callback-url; iOS opent daarna melo://opdracht met wat
/// de opdracht teruggaf (`result`) of de fout. Elke site of app kan een melo://-link openen, dus Melo neemt alleen een
/// antwoord aan op een opdracht die Melo zelf startte, met de eenmalige sleutel van die keer, binnen 30 minuten. De tekst
/// is alleen informatie: hij komt in beeld, nooit als jouw vraag en nooit als opdracht (net als tekst uit een brief).
enum OpdrachtTerug {
  struct Uitslag: Identifiable, Equatable, Sendable {
    let id = UUID()
    let naam: String
    let gelukt: Bool
    /// Wat de opdracht teruggaf, of bij een fout de melding van Opdrachten. Leeg: niets.
    let tekst: String
  }
  static let wachtSleutel = "opdrachtWacht"
  static let geldig: TimeInterval = 30 * 60

  /// Alleen letters, cijfers en -._~ blijven zoals ze zijn; zo kan een & of = in je tekst de link niet breken.
  static func codeer(_ s: String) -> String {
    s.addingPercentEncoding(withAllowedCharacters: CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")) ?? ""
  }
  static func adres(_ naam: String, invoer: String?, sleutel: String = UUID().uuidString, nu: Date = Date()) -> URL {
    var w = (UserDefaults.standard.dictionary(forKey: wachtSleutel) as? [String: [String: Any]]) ?? [:]
    w = w.filter { (($0.value["tijd"] as? Double) ?? 0) > nu.timeIntervalSince1970 - geldig }
    w[sleutel] = ["naam": naam, "tijd": nu.timeIntervalSince1970]
    UserDefaults.standard.set(w, forKey: wachtSleutel)
    var q = ["name=" + codeer(naam)]
    if let i = invoer, !i.isEmpty { q += ["input=text", "text=" + codeer(i)] }
    q += ["x-success=" + codeer("melo://opdracht?klaar=1&s=\(sleutel)"),
          "x-error=" + codeer("melo://opdracht?klaar=0&s=\(sleutel)"),
          "x-cancel=" + codeer("melo://opdracht?klaar=0&stop=1&s=\(sleutel)")]
    return URL(string: "shortcuts://x-callback-url/run-shortcut?" + q.joined(separator: "&"))!
  }

  /// melo://opdracht?klaar=1&s=…&result=… → de uitslag, één keer. Onbekende of verlopen sleutel: nil (dan doet Melo niets).
  static func ontvang(_ url: URL, nu: Date = Date()) -> Uitslag? {
    guard url.scheme == "melo", url.host == "opdracht" else { return nil }
    let q = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
    func v(_ n: String) -> String? { q.first { $0.name == n }?.value }
    guard let s = v("s") else { return nil }
    var w = (UserDefaults.standard.dictionary(forKey: wachtSleutel) as? [String: [String: Any]]) ?? [:]
    guard let e = w[s], let naam = e["naam"] as? String, let tijd = e["tijd"] as? Double, tijd > nu.timeIntervalSince1970 - geldig else { return nil }
    w[s] = nil
    UserDefaults.standard.set(w, forKey: wachtSleutel)
    if v("stop") != nil { return Uitslag(naam: naam, gelukt: false, tekst: "") }
    let gelukt = v("klaar") == "1"
    if gelukt { AppleOpdracht.onthoud(naam) }
    return Uitslag(naam: naam, gelukt: gelukt, tekst: netjes(gelukt ? v("result") ?? "" : v("errorMessage") ?? ""))
  }

  /// Hooguit 4.000 tekens, zonder stuurtekens.
  static func netjes(_ s: String) -> String {
    let t = String(s.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) || $0 == "\n" || $0 == "\t" })
    return String(t.trimmingCharacters(in: .whitespacesAndNewlines).prefix(4000))
  }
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
      Koppelingen.opInternet?()   // Kaarten of Weer van Apple: telt als "via internet" (App/Verstuurd.swift)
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
    Koppelingen.opInternet?()   // Kaarten of Weer van Apple: telt als "via internet" (App/Verstuurd.swift)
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
