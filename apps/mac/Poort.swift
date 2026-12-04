// De poort (15 nov 2026, na Ritiks feedback; "sws dit doen"). Eén harde controle in de code vóór elke actie die iets
// buiten Melo verandert: versturen, verplaatsen (archiveren, naar spam), verwijderen, wijzigen, plannen en betalen.
// Aanleiding: op 15 nov archiveerde een proefrun op Robin's iPhone toch één echte mail, omdat -droog die weg niet afdekte.
// Wat de poort controleert, in deze volgorde, en altijd allemaal:
//   1. Betalen: nooit. Definitief wissen bestaat niet als handeling. Daarna de uitgang (Uitgang.swift, 28 nov).
//   2. Jouw regels (Gedeeld/JouwRegels.swift): botst de actie met een actieve regel, dan niet.
//   3. Jouw tik: wie iets verstuurt, verplaatst, verwijdert of wijzigt, heeft een Toestemming nodig die alleen ontstaat
//      wanneer jij op de kaart "Doe het" (of "Zet terug") tikt. Eén keer te gebruiken (bij een lijst: elke aangevinkte rij één keer), tien minuten geldig, en alleen voor
//      precies die dienst, die soort en de rijen die jij aangevinkt liet. Plannen (iets nieuws in je agenda) mag zonder tik,
//      maar nooit tegen een regel in, en nooit in een beurt met tekst van buiten (Startpoort, 21 nov).
//   4. Een proef (-droog, -opruimen, -connectorNep, -toets1000, een toets): dan zegt de poort .nep en doet de aanroeper alsof.
// De uitvoerders (MailActies.voerUit, BestandActies.doe, GitHubActies.doe, AgendaActies, TaakWereld, MeloMap, WhatsApp)
// vragen het de poort zelf, binnen de functie die het echte verzoek doet. Een nieuwe weg die de poort overslaat, valt op in
// toets-poort-plekken.sh: Toestemmingen ontstaan alleen in de kaarten (Goedkeuring en de terugzetknoppen).
// Alleen Foundation: hetzelfde bestand in melo-ios (Gedeeld/) en melo-mac. Toets: sh toets-regels.sh.
import Foundation

/// Wat er gaat gebeuren, zo precies dat de poort en jouw regels het kunnen beoordelen.
struct Handeling: Equatable, Sendable {
  /// `jezelf`: Melo stuurt jou zelf een bericht (WhatsApp aan je eigen nummer, een melding): geen tik nodig, wel je regels
  /// en de proef. Een bericht aan iemand anders is altijd `versturen`.
  enum Soort: String, Sendable, Codable { case versturen, verplaatsen, verwijderen, wijzigen, plannen, betalen, jezelf, kaartInvullen }
  var soort: Soort
  /// "outlook", "icloud", "gmail", "mailApp", "onedrive", "dropbox", "github", "agenda", "todo", "whatsapp", "melomap".
  var dienst: String
  /// De rijen die het raakt (de id's van de kaart). Leeg bij één ding zonder lijst.
  var doelen: [String] = []
  /// Ontvangers bij versturen: naam en adres ("Sanne de Vries <sanne@voorbeeld.nl>").
  var aan: [String] = []
  /// Tijden bij plannen of verzetten.
  var wanneer: [DateInterval] = []
  /// De vingerafdruk (16 nov: "de uitgevoerde actie moet precies de kaart zijn"): de precieze actie ("archiveer",
  /// "naarOngewenst", "createReply", "afzeggen"), het account ("outlook", "icloud", een agenda-id), de inhoud (Poort.afdruk van
  /// de tekst: een aangepast concept is een nieuwe vraag) en de bijlagen. Wat de kaart toonde, moet de uitvoerder precies zo
  /// vragen; anders weigert de poort.
  var actie = ""
  var account = ""
  var inhoud = ""
  var bijlagen: [String] = []
  /// De tekst die naar buiten gaat (onderwerp en bericht, de argumenten van een tool), alleen voor de uitgang (Uitgang.swift,
  /// 28 nov; idee en naam uit de keurder van stabiel-mac). Leeg: niets te lezen. Nooit gelogd.
  var uitgaand = ""

  /// Hetzelfde verzoek met alleen de aangevinkte rijen.
  func alleen(_ ids: Set<String>) -> Handeling { var h = self; h.doelen = doelen.filter { ids.contains($0) }; return h }
}

/// Bewijs van jouw tik. Alleen de poort maakt er een (Poort.naTik); de aanroeper kan hem niet zelf in elkaar zetten.
struct Toestemming: Equatable, Sendable {
  let id: UUID
  fileprivate init(id: UUID) { self.id = id }
}

enum Poort {
  enum Oordeel: Equatable, Sendable {
    /// Echt doen.
    case ja
    /// Een proef: doen alsof, niets echts aanraken.
    case nep
    /// Niet doen; de zin zegt waarom (code, geen model).
    case nee(String)
    var mag: Bool { !isNee }
    var isNee: Bool { if case .nee = self { true } else { false } }
  }

  /// Hoe lang een tik geldt.
  static let geldig: TimeInterval = 600

  private struct Uitgifte { var handeling: Handeling; var gemaakt: Date; var gebruikt = false }
  nonisolated(unsafe) private static var uitgegeven: [UUID: Uitgifte] = [:]
  private static let slot = NSLock()
  /// De regels die de poort leest (de toets zet hier een eigen lijst).
  nonisolated(unsafe) static var regels: () -> JouwRegels = { JouwRegels.gedeeld }
  /// Een proef? De toets kan dit omzetten om de echte weg te toetsen met nagebootste diensten.
  nonisolated(unsafe) static var inProef: Bool = JouwRegels.inProef
  /// Elk oordeel, voor het logboek in Instellingen > Regels ("Tegengehouden"). Nooit inhoud, alleen soort, dienst en reden.
  nonisolated(unsafe) static var gezien: ((Handeling, Oordeel) -> Void)?

  /// Alleen aanroepen vanuit de knop van een kaart, op het moment dat jij tikt (Goedkeuring.antwoord, Zet terug).
  /// Gekeurd door toets-poort-plekken.sh: deze naam mag nergens anders staan.
  static func naTik(_ h: Handeling, nu: Date = Date()) -> Toestemming {
    let t = Toestemming(id: UUID())
    slot.withLock {
      uitgegeven = uitgegeven.filter { nu.timeIntervalSince($0.value.gemaakt) < geldig && !$0.value.gebruikt }
      uitgegeven[t.id] = Uitgifte(handeling: h, gemaakt: nu)
    }
    return t
  }

  /// "Netjes houden" (18 nov 2026: "die rare dingen moeten gwn naar spam fzo worden gebracht en de melding is dan
  /// 20 mails naar spam gebracht"; op de kaart koos hij Archief, want Outlook wist Ongewenst na 10 dagen zelf).
  /// De schakelaar "Netjes houden" is de tik, vooraf gegeven. Alleen voor precies dit: mail die de code uitkoos (nieuwsbrief,
  /// reclame, afgehandeld; opruimen), alleen verplaatsen naar het archief (Outlook op de iPhone, Mail op de Mac), 1 tot 50
  /// mails per keer, zonder ontvangers, inhoud of bijlagen. Nooit verwijderen, nooit Ongewenst. Een eigen actienaam, zodat
  /// deze toestemming nooit voor iets anders telt. Jouw regels en de proef gelden gewoon (Poort.mag). De melding erna heeft
  /// altijd Zet terug. Gekeurd door toets-poort-plekken.sh: alleen MailVoorstellen.swift (iPhone) en Voorstellen.swift (Mac).
  static let netjesActie = "netjesArchief"
  static func netjesHouden(_ h: Handeling, aan: Bool, nu: Date = Date()) -> Toestemming? {
    guard aan, h.soort == .verplaatsen, h.dienst == "mail", h.actie == netjesActie, ["outlook", "mailApp"].contains(h.account),
          (1...50).contains(h.doelen.count), h.aan.isEmpty, h.wanneer.isEmpty, h.inhoud.isEmpty, h.bijlagen.isEmpty else { return nil }
    return naTik(h, nu: nu)
  }

  /// Vóór de kaart: botst dit met een regel of met wat Melo nooit doet? Dan hoeft de kaart er niet eens te komen.
  static func vooraf(_ h: Handeling, kalender: Calendar = .current) -> Oordeel {
    // Betalen: nooit (B28). Ook niet met een tik: geen overboeking, iDEAL, PayPal of druk op Betaal.
    if h.soort == .betalen { return .nee(nooitBetalen) }
    // Je kaart invullen bij de kassa van een winkel (29 nov, Gedeeld/Kaartbetalen.swift): geen betaling. Altijd met een tik op de
    // betaalkaart (hieronder: zonder tik nee), daarna Face ID of Touch ID; op Betalen druk jij zelf. Langs de uitgang: het domein
    // van je tik en de beurt (verdacht gesprek, winkel alleen van buiten, rekening of pakketmail, namaakdomein).
    if h.soort == .kaartInvullen, h.dienst != "kaart" { return .nee(nooitBetalen) }
    if h.soort == .kaartInvullen, case .nee(let z) = Uitgang.betaal(h) { return .nee(z) }
    // Rechten per koppeling (28 nov, Muse stap 10): staat "maken" of "versturen na ja" uit voor deze dienst, dan niet, ook
    // niet met een tik. De kaart komt dan niet eens (Goedkeuring.weigering).
    if let z = Rechten.weigering(h) { return .nee(z) }
    // De uitgang (28 nov, Uitgang.swift): geen geheim, rekeningnummer of stuk inbox naar buiten, geen ontvanger die alleen uit
    // tekst van buiten komt, niet meer dan 10 ontvangers. Vóór je regels en je tik: een tik maakt dit nooit goed, en de kaart
    // komt er niet eens.
    // Doorsturen telt bij elke soort (29 nov): ook een "verplaats"- of "wijzig"-handeling die een mail doorstuurt.
    if h.soort == .versturen || !h.uitgaand.isEmpty || Uitgang.verzoek(h).doorsturen, case .nee(let z) = Uitgang.mag(Uitgang.verzoek(h)) { return .nee(z) }
    // Na een verdachte mail in dit gesprek geen massaal wissen, verplaatsen of archiveren (Uitgang.massaal, 28 nov).
    if let z = Uitgang.massaal(h) { Tegengehouden.noteer(soort: h.soort.rawValue, dienst: h.dienst, reden: z); return .nee(z) }
    if let r = regels().botst(h, kalender: kalender) { return .nee(botstZin(r)) }
    return .ja
  }

  /// De harde controle, in de uitvoerder zelf, vlak voor het echte verzoek. Gebruikt de toestemming op (één keer).
  static func mag(_ h: Handeling, _ t: Toestemming?, nu: Date = Date(), kalender: Calendar = .current) -> Oordeel {
    let o = oordeel(h, t, nu: nu, kalender: kalender)
    gezien?(h, o)
    return o
  }

  private static func oordeel(_ h: Handeling, _ t: Toestemming?, nu: Date, kalender: Calendar) -> Oordeel {
    let v = vooraf(h, kalender: kalender)
    if v.isNee { return v }
    // De startpoort (17 nov, Startpoort.swift): zonder tik alleen op jouw eigen woorden. Kwam de beurt uit tekst die
    // je plakte, deelde of doorstuurde, en vroegen jouw woorden niet zelf om een handeling, dan niet.
    if t == nil, !Startpoort.zonderTikToegestaan() { return .nee(Startpoort.nietVanBuiten) }
    // Staat er tekst van buiten in de beurt (21 nov), dan gebeurt niets zonder jouw tik, ook plannen en een bericht aan jezelf
    // niet: ook als jouw woorden er zelf om vroegen, komt er eerst een kaart. Na de tik loopt de handeling in een beurt
    // `.kaartTik` (Planner.zetErin, TaakWereld), zonder tekst van buiten.
    if t == nil, Startpoort.beurt?.heeftBuiten == true { return .nee(Startpoort.tikNodig) }
    // Plannen (iets nieuws maken) en een bericht aan jezelf mogen zonder tik; al het andere niet.
    if (h.soort != .plannen && h.soort != .jezelf) || t != nil {
      guard let t else { return .nee(geenTik) }
      let goed: Bool = slot.withLock {
        guard var u = uitgegeven[t.id], !u.gebruikt, nu.timeIntervalSince(u.gemaakt) < geldig, nu >= u.gemaakt else { return false }
        let a = u.handeling
        // Precies wat de kaart toonde: dezelfde soort, dienst, actie, account, inhoud en bijlagen; dezelfde ontvangers; alleen
        // rijen die jij aangevinkt liet en tijden die op de kaart stonden (16 nov: vingerafdruk, gelijk met melo-ios).
        guard a.soort == h.soort, a.dienst == h.dienst, a.actie == h.actie, a.account == h.account, a.inhoud == h.inhoud,
              Set(a.bijlagen) == Set(h.bijlagen), Set(h.doelen).isSubset(of: Set(a.doelen)),
              Set(h.aan) == Set(a.aan), Set(h.wanneer).isSubset(of: Set(a.wanneer)) else { return false }
        // Een tik op een lijst geldt per rij één keer (de uitvoerders van bestanden en agenda gaan rij voor rij): wat nu
        // gebeurt, valt van de lijst; is hij leeg, dan is de tik op. Een lijst zonder rijen in het verzoek: niet.
        if a.doelen.isEmpty { u.gebruikt = true } else {
          guard !h.doelen.isEmpty else { return false }
          u.handeling.doelen.removeAll { h.doelen.contains($0) }
          if u.handeling.doelen.isEmpty { u.gebruikt = true }
        }
        uitgegeven[t.id] = u
        return true
      }
      guard goed else { return .nee(geenTik) }
    }
    return inProef ? .nep : .ja
  }

  /// De afdruk van een tekst (FNV-1a, 64 bits, hex): voor Handeling.inhoud. Geen tekst in de poort, alleen de afdruk.
  static func afdruk(_ t: String) -> String {
    var h: UInt64 = 0xcbf29ce484222325
    for b in t.utf8 { h ^= UInt64(b); h = h &* 0x100000001b3 }
    return String(h, radix: 16)
  }
  /// De naam van een actie zonder de waarden erin (`label("bug")` wordt "label"), voor Handeling.actie bij GitHub, bestanden en
  /// taken: een tik voor "label" geldt nooit voor "sluit"; terugzetten met verschillende oude namen blijft één actie.
  static func naam(_ a: Any) -> String { String(String(describing: a).prefix { $0 != "(" }) }

  /// Voor de toets: alles vergeten.
  static func leeg() { slot.withLock { uitgegeven = [:] } }
#if TOETS
  /// Alleen in de swiftc-toetsen (-D TOETS), die de echte weg met nagebootste diensten toetsen. Niet in de app;
  /// toets-poort-plekken.sh keurt dat deze naam alleen in toets-*.swift staat.
  static func toetsTik(_ h: Handeling, nu: Date = Date()) -> Toestemming { naTik(h, nu: nu) }
#endif

  // MARK: de zinnen (code, geen model)

  static func botstZin(_ r: Regel) -> String {
    L("Dat doe ik niet: je regel is \"\(r.tekst)\". Je kunt hem aanpassen in Instellingen > Regels.",
      "I won't do that: your rule is \"\(r.tekst)\". You can change it in Settings > Rules.",
      "Das mache ich nicht: Deine Regel ist \"\(r.tekst)\". Du kannst sie unter Einstellungen > Regeln ändern.")
  }
  static var geenTik: String {
    L("Niet gedaan: dit kan alleen na jouw tik op Ja.", "Not done: this only happens after you tap Yes.", "Nicht gemacht: Das geht nur, nachdem du auf Ja tippst.")
  }
  static var nooitBetalen: String {
    L("Betalen doe ik nooit. Ik zet wel klaar wat je moet betalen, en jij betaalt zelf.",
      "I never pay. I can prepare what you need to pay, and you pay yourself.",
      "Ich bezahle nie. Ich bereite vor, was du zahlen musst, und du bezahlst selbst.")
  }
}

// MARK: - geheimen (wachtwoorden, codes)

/// Een wachtwoord of code in het geheugen van de app. Het model krijgt dit nooit: in een prompt, log of tekst staat "•••".
/// Alleen de code die invult (KluisInvullen) haalt de waarde eruit, met `onthul`.
struct Geheim: Sendable, CustomStringConvertible, CustomDebugStringConvertible, Equatable {
  private let waarde: String
  init(_ w: String) { waarde = w }
  var description: String { "•••" }
  var debugDescription: String { "•••" }
  /// Alleen voor het invullen in het veld zelf; nooit naar het model, een log of een melding.
  func onthul() -> String { waarde }
  var isLeeg: Bool { waarde.isEmpty }
  var tekens: Int { waarde.count }
  /// Haalt dit geheim uit tekst die ergens heen gaat (een paginalabel, een bestandsnaam), zonder het te onthullen.
  func poets(_ tekst: String) -> String { waarde.isEmpty ? tekst : tekst.replacingOccurrences(of: waarde, with: "•••") }
}

/// Wat het model (en het gesprek) na een login met de kluis te zien krijgt: een handle en een status, nooit het wachtwoord.
struct KluisUitkomst: Equatable, Sendable, Codable {
  enum Stand: String, Codable, Sendable { case gelukt, mislukt, gestopt }
  /// De naam van de login in de kluis ("Vattenfall"), geen gebruikersnaam of wachtwoord.
  var handle: String
  var stand: Stand
  /// Een korte reden bij mislukt ("andere site"), door de code gekozen uit een vaste lijst.
  var reden: String? = nil
  /// Wat het model ziet.
  var voorModel: String {
    switch stand {
    case .gelukt: "kluis:\(handle) gelukt"
    case .mislukt: "kluis:\(handle) mislukt" + (reden.map { " (\($0))" } ?? "")
    case .gestopt: "kluis:\(handle) gestopt"
    }
  }
}


// MARK: - Rechten per koppeling (28 nov 2026, Muse-functies stap 10)
// Per dienst wat Melo mag: lezen (de schakelaar "Melo gebruikt …" of gekoppeld zijn), maken (iets nieuws: een afspraak, een
// herinnering, een concept) en versturen na ja (versturen, verplaatsen, verwijderen, wijzigen; altijd met jouw tik). Standaard
// alles aan, zoals het was. Uit = de poort zegt nee, in de uitvoerder zelf. Betalen staat er niet bij: dat kan nooit.
// De keuzes staan in de voorkeuren (geen inhoud, alleen aan/uit per dienst).
enum Recht: String, CaseIterable, Sendable { case maken, veranderen }

enum Rechten {
  nonisolated(unsafe) static var lees: (String) -> Bool? = { UserDefaults.standard.object(forKey: $0) as? Bool }
  nonisolated(unsafe) static var schrijf: (String, Bool) -> Void = { UserDefaults.standard.set($1, forKey: $0) }

  /// Eén sleutel per koppeling: Mail van Apple, iCloud en Gmail via Mail zijn samen "mail".
  static func koppeling(_ dienst: String) -> String {
    switch dienst.lowercased() {
    case "mailapp", "icloud", "gmail", "mail": "mail"
    default: dienst.lowercased()
    }
  }
  static func sleutel(_ r: Recht, _ dienst: String) -> String { "recht." + koppeling(dienst) + "." + r.rawValue }
  static func mag(_ r: Recht, _ dienst: String) -> Bool { lees(sleutel(r, dienst)) ?? true }
  static func zet(_ r: Recht, _ dienst: String, _ aan: Bool) { schrijf(sleutel(r, dienst), aan) }

  /// Welk recht een handeling nodig heeft. Een bericht aan jezelf en betalen: geen (betalen weigert de poort altijd).
  static func nodig(_ s: Handeling.Soort) -> Recht? {
    switch s {
    case .plannen: .maken
    case .versturen, .verplaatsen, .verwijderen, .wijzigen: .veranderen
    case .jezelf, .betalen, .kaartInvullen: nil
    }
  }

  static func weigering(_ h: Handeling) -> String? {
    guard let r = nodig(h.soort), !mag(r, h.dienst) else { return nil }
    let wat = r == .maken ? L("iets nieuws maken", "make something new", "etwas Neues anlegen") : L("versturen of wijzigen", "send or change", "senden oder ändern")
    return L("Dat mag Melo niet: \(wat) staat uit voor deze koppeling (Koppelingen › Rechten).",
             "Melo may not do that: \(wat) is off for this connection (Connections › Permissions).",
             "Das darf Melo nicht: \(wat) ist für diese Verbindung aus (Verbindungen › Rechte).")
  }

  static func naam(_ r: Recht) -> String {
    switch r {
    case .maken: L("Maken", "Create", "Anlegen")
    case .veranderen: L("Versturen of wijzigen, na je ja", "Send or change, after your yes", "Senden oder ändern, nach deinem Ja")
    }
  }
  static func uitleg(_ r: Recht) -> String {
    switch r {
    case .maken: L("Een afspraak, herinnering of concept zetten.", "Add an appointment, reminder or draft.", "Einen Termin, eine Erinnerung oder einen Entwurf anlegen.")
    case .veranderen: L("Altijd eerst een kaart met jouw ja.", "Always a card with your yes first.", "Immer zuerst eine Karte mit deinem Ja.")
    }
  }
}


