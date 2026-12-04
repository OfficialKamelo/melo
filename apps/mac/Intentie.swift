// Intentie eerst (16 nov 2026: "ga alles langs … zorg dat het picco bello werkt"; ontwerp van de coördinator).
// Per beurt vult een klein lokaal model drie vakjes: ACTIE (zoeken, lezen, opstellen, wijzigen, versturen, onduidelijk),
// ONDERWERP (waar het over gaat, met de context: de open mail of kaart, het concept van de vorige beurt, mensen die eerder
// genoemd zijn, een tijdvak) en BESTEMMING (waar het resultaat moet landen; leeg = de chat). Pas daarna kiest de code de
// koppeling. "Schrijf een reactie" betekent overal hetzelfde.
// - Kiezers: Apple Foundation Models (@Generable, IntentieApple.swift) op de iPhone, Gemma op de Mac, en zonder model de
//   woordregels (WoordKiezer). De woordregels zijn ook de snelle weg voor wat onmiskenbaar is ("zet terug").
// - Veilig: versturen zonder een expliciet verstuurwerkwoord in jouw eigen woorden wordt opstellen. Tekst uit een mail telt
//   nooit mee: de kiezer krijgt alleen jouw zin en de kenmerken van het open item (soort, afzender), nooit de inhoud.
// - Elke koppeling verklaart wat ze kan, wat ze daarvoor nodig heeft en welke EFFECTEN het heeft (Verklaring). De poort
//   (Poort.swift) beoordeelt alle effecten van een stap, niet alleen het eerste. Ontbreekt er iets (een tijd), dan stelt de
//   code één gerichte vraag.
// Alleen Foundation: hetzelfde bestand in melo-ios (Gedeeld/) en melo-mac. Toets: sh toets-intentie.sh.
import Foundation

// MARK: - de drie vakjes

struct Intentie: Equatable, Sendable, Codable {
  enum Actie: String, Sendable, Codable, CaseIterable { case zoeken, lezen, opstellen, wijzigen, versturen, onduidelijk }
  /// Waar de vraag over gaat (de soort gegevens), niet de koppeling.
  enum Soort: String, Sendable, Codable, CaseIterable { case mail, agenda, taak, bestand, bericht, code, algemeen }
  /// Waar het resultaat moet landen. `chat`: alleen in het gesprek, geen effect buiten Melo.
  enum Bestemming: String, Sendable, Codable, CaseIterable { case chat, mail, whatsapp, slack, agenda, todo, bestand }
  /// Waar "dit", "dat", "het", "die" naar wijst.
  enum Verwijzing: String, Sendable, Codable { case geen, vorigConcept, openItem, vorigeVraag }

  var actie: Actie
  var soort: Soort
  var bestemming: Bestemming = .chat
  /// Mensen in de vraag of uit de context ("Eva").
  var wie: [String] = []
  var verwijzing: Verwijzing = .geen
  /// Een dag of tijd in jouw woorden ("donderdag", "om 15:00"), voor de code om uit te rekenen.
  var wanneer: String? = nil
  /// Ook eerst iets nakijken ("check mijn agenda en …"): de soort die gelezen moet worden.
  var eerstLezen: Soort? = nil
}

/// Wat de kiezer mag zien: jouw zin en een beetje context, nooit de inhoud van een mail of bericht.
struct IntentieContext: Equatable, Sendable {
  /// De intentie van de vorige beurt.
  var vorige: Intentie? = nil
  /// Er staat een concept uit de vorige beurt (in de chat).
  var heeftConcept = false
  /// Het open item: alleen de soort en van wie, geen tekst.
  var openSoort: Intentie.Soort? = nil
  var openVan: String? = nil
  /// Mensen die eerder in het gesprek genoemd zijn, nieuwste eerst.
  var genoemd: [String] = []
}

protocol IntentieKiezer: Sendable {
  /// Een naam voor de meting ("woordregels", "Apple", "Gemma", "nep").
  var naam: String { get }
  func kies(_ vraag: String, context: IntentieContext) async -> Intentie?
}

// MARK: - veilig maken (altijd, wat de kiezer ook zei)

enum IntentieRegels {
  private static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }

  /// Een expliciet verstuurwerkwoord in jouw eigen woorden. "Schrijf", "beantwoord" en "reply" horen er niet bij.
  static let verstuurWoord = rx(#"\b(verstuur\w*|stuur\w*|verzend\w*|send|sent|sende|senden|schick\w*|versend\w*|deel (?:het |dit |dat )?(?:via|in|met)|share (?:it |this )?(?:via|on|with)|post (?:het|dit|it|this)? ?(?:in|op|on|to))\b"#)

  /// De veilige vorm: versturen zonder verstuurwerkwoord wordt opstellen; een uitnodiging naar iemand blijft een effect
  /// dat de poort ziet (zie Verklaring). Wie en wanneer uit de context aanvullen als de vraag ernaar wijst.
  static func veilig(_ i: Intentie, vraag: String, context c: IntentieContext) -> Intentie {
    var i = i
    // Versturen zonder verstuurwoord wordt een concept in de chat: geen effect bij een dienst (ook geen concept in Outlook).
    if i.actie == .versturen && !treft(verstuurWoord, vraag) { i.actie = .opstellen; i.bestemming = .chat }
    // "Stuur dat", "zet het", "nodig haar uit": het concept en de mensen van de vorige beurt.
    if i.verwijzing == .geen, treft(verwijsWoord, vraag) { i.verwijzing = c.heeftConcept ? .vorigConcept : (c.openSoort != nil ? .openItem : .vorigeVraag) }
    if i.wie.isEmpty, i.verwijzing != .geen || treft(persoonVerwijzing, vraag) {
      if let w = c.vorige?.wie, !w.isEmpty { i.wie = w } else if let o = c.openVan { i.wie = [o] } else if let g = c.genoemd.first { i.wie = [g] }
    }
    if i.wanneer == nil, i.verwijzing != .geen { i.wanneer = c.vorige?.wanneer }
    return i
  }
  static let verwijsWoord = rx(#"\b(dat|dit|het|die|deze|dat antwoord|dit antwoord|dat bericht|it|that|this|those|them|das|dies|es|diese)\b"#)
  static let persoonVerwijzing = rx(#"\b(haar|hem|hen|ze|her|him|them|sie|ihn|ihr|ihm)\b"#)
}

// MARK: - wat elke koppeling kan, nodig heeft en doet

/// Een effect buiten Melo, zoals de poort het beoordeelt (Handeling.Soort), met de dienst.
struct Effect: Equatable, Hashable, Sendable {
  var soort: Handeling.Soort
  var dienst: String
}

/// Iets wat een stap nodig heeft voordat hij kan.
enum Benodigd: String, Sendable, Equatable { case ontvanger, tekst, tijd, adresOfNummer, item }

struct Verklaring: Sendable {
  var dienst: String
  var bestemming: Intentie.Bestemming
  /// Wat deze koppeling kan, en wat elke actie nodig heeft.
  var acties: [Intentie.Actie: [Benodigd]]
  /// De effecten van een actie hier. Opstellen in de chat heeft er geen; versturen verstuurt; een afspraak met genodigden
  /// wijzigt de agenda én verstuurt uitnodigingen.
  var effecten: @Sendable (_ actie: Intentie.Actie, _ metGenodigden: Bool) -> [Effect]

  static let chat = Verklaring(dienst: "chat", bestemming: .chat, acties: [.opstellen: [.tekst], .lezen: [], .zoeken: []], effecten: { _, _ in [] })
  static let mail = Verklaring(dienst: "mail", bestemming: .mail,
    acties: [.lezen: [], .zoeken: [], .opstellen: [.ontvanger, .tekst], .versturen: [.ontvanger, .tekst, .adresOfNummer], .wijzigen: [.item]],
    effecten: { a, _ in
      switch a {
      case .opstellen: [Effect(soort: .wijzigen, dienst: "mail")]   // een concept in Outlook/iCloud wijzigt de mailbox
      case .versturen: [Effect(soort: .versturen, dienst: "mail")]
      case .wijzigen: [Effect(soort: .verplaatsen, dienst: "mail")]
      default: []
      }
    })
  static let whatsapp = Verklaring(dienst: "whatsapp", bestemming: .whatsapp,
    acties: [.opstellen: [.ontvanger, .tekst], .versturen: [.ontvanger, .tekst, .adresOfNummer]],
    effecten: { a, _ in a == .versturen ? [Effect(soort: .versturen, dienst: "whatsapp")] : [] })
  static let agenda = Verklaring(dienst: "agenda", bestemming: .agenda,
    acties: [.lezen: [], .zoeken: [], .wijzigen: [.tijd], .opstellen: [.tijd]],
    effecten: { a, genodigden in
      guard a == .wijzigen || a == .opstellen || a == .versturen else { return [] }
      return [Effect(soort: .plannen, dienst: "agenda")] + (genodigden ? [Effect(soort: .versturen, dienst: "agenda")] : [])
    })
  static let todo = Verklaring(dienst: "todo", bestemming: .todo, acties: [.lezen: [], .wijzigen: [.tekst], .opstellen: [.tekst]],
    effecten: { a, _ in a == .wijzigen || a == .opstellen ? [Effect(soort: .wijzigen, dienst: "todo")] : [] })

  /// Slack is geen koppeling van Melo (16 nov): daarvoor bestaat geen verklaring.
  static func voor(_ b: Intentie.Bestemming) -> Verklaring? {
    switch b {
    case .chat: chat
    case .mail: mail
    case .whatsapp: whatsapp
    case .agenda: agenda
    case .todo: todo
    case .slack, .bestand: nil
    }
  }
}

// MARK: - van intentie naar stappen (de code kiest)

/// Wat de code doet met een intentie: eerst lezen wat nodig is, dan de stap op de bestemming, met alle effecten.
struct Plan: Equatable, Sendable {
  enum Stap: Equatable, Sendable {
    /// Lezen (agenda, mail …): nooit een effect.
    case lees(Intentie.Soort, wanneer: String?)
    /// Een concept in de chat: geen effect.
    case conceptInChat(aan: [String])
    /// Iets op een bestemming, met alle effecten die de poort moet zien.
    case doe(Intentie.Actie, Intentie.Bestemming, aan: [String], effecten: [Effect])
  }
  var stappen: [Stap] = []
  /// Wat ontbreekt: één vraag van de code.
  var vraag: String? = nil
  /// Kan niet (geen koppeling, of onduidelijk): een zin van de code.
  var kanNiet: String? = nil

  var effecten: [Effect] {
    stappen.flatMap { s -> [Effect] in
      if case .doe(_, _, _, let e) = s { return e }
      return []
    }
  }
}

enum IntentiePlanner {
  /// `heeftTijd`: de code vond een tijd in jouw woorden. `heeftNummer`: de ontvanger is te bereiken op die bestemming.
  static func plan(_ i: Intentie, heeftTijd: Bool = false, heeftNummer: Bool = true, heeftConcept: Bool = false) -> Plan {
    var p = Plan()
    if let s = i.eerstLezen { p.stappen.append(.lees(s, wanneer: i.wanneer)) }
    switch i.actie {
    case .onduidelijk:
      p.vraag = onduidelijkZin
      return p
    case .lezen, .zoeken:
      p.stappen.append(.lees(i.soort, wanneer: i.wanneer))
      return p
    case .opstellen where i.bestemming == .chat:
      p.stappen.append(.conceptInChat(aan: i.wie))
      return p
    default: break
    }
    guard let v = Verklaring.voor(i.bestemming) else {
      p.kanNiet = geenKoppeling(i.bestemming)
      return p
    }
    let actie: Intentie.Actie = v.acties[i.actie] != nil ? i.actie : (i.bestemming == .agenda ? .wijzigen : i.actie)
    guard let nodig = v.acties[actie] else { p.kanNiet = kanNietHier(i.bestemming); return p }
    if nodig.contains(.tijd), !heeftTijd { p.vraag = tijdVraag(i.wanneer); return p }
    if nodig.contains(.ontvanger), i.wie.isEmpty { p.vraag = wieVraag; return p }
    if nodig.contains(.tekst), !heeftConcept, i.verwijzing == .vorigConcept { p.vraag = welkeTekstVraag; return p }
    if nodig.contains(.adresOfNummer), !heeftNummer { p.kanNiet = geenNummer(i.wie.first ?? "", i.bestemming); return p }
    let genodigden = i.bestemming == .agenda && !i.wie.isEmpty
    p.stappen.append(.doe(actie, i.bestemming, aan: i.wie, effecten: v.effecten(actie, genodigden)))
    return p
  }

  static var onduidelijkZin: String {
    L("Wat wil je dat ik doe: iets opzoeken, een concept schrijven of iets versturen?", "What should I do: look something up, write a draft, or send something?", "Was soll ich tun: etwas nachsehen, einen Entwurf schreiben oder etwas senden?")
  }
  static func tijdVraag(_ dag: String?) -> String {
    dag.map { L("Hoe laat op \($0)?", "What time on \($0)?", "Um wie viel Uhr am \($0)?") } ?? L("Wanneer?", "When?", "Wann?")
  }
  static var wieVraag: String { L("Aan wie?", "To whom?", "An wen?") }
  static var welkeTekstVraag: String { L("Welke tekst bedoel je?", "Which text do you mean?", "Welchen Text meinst du?") }
  static func geenKoppeling(_ b: Intentie.Bestemming) -> String {
    b == .slack ? L("Slack is nog geen koppeling van Melo. Via WhatsApp of mail kan het wel.", "Slack isn't connected to Melo yet. WhatsApp or email works.", "Slack ist noch nicht mit Melo verbunden. Über WhatsApp oder Mail geht es.")
      : L("Daar kan ik nog niets neerzetten.", "I can't put anything there yet.", "Dorthin kann ich noch nichts legen.")
  }
  static func kanNietHier(_ b: Intentie.Bestemming) -> String { L("Dat kan ik daar nog niet.", "I can't do that there yet.", "Das kann ich dort noch nicht.") }
  static func geenNummer(_ wie: String, _ b: Intentie.Bestemming) -> String {
    b == .whatsapp ? L("Ik vind geen nummer van \(wie) in Contacten.", "I can't find a number for \(wie) in Contacts.", "Ich finde keine Nummer von \(wie) in den Kontakten.")
      : L("Ik vind geen adres van \(wie) in Contacten.", "I can't find an address for \(wie) in Contacts.", "Ich finde keine Adresse von \(wie) in den Kontakten.")
  }
}

// MARK: - versturen aan of uit (pilot)

/// Mag Melo versturen (een bericht, een uitnodiging)? Uit: alleen de stap die verstuurt wordt tegengehouden, met een zin van
/// de code; lezen, een concept in de chat en iets in je eigen agenda zetten gaan gewoon door.
enum Verstuurrecht {
  nonisolated(unsafe) static var aan = false
  /// Het oordeel per effect: alles wat niet verstuurt laat dit door; versturen alleen als het aan staat en de poort het goed vindt.
  static func oordeel(_ e: [Effect], aan: Bool = Verstuurrecht.aan, poort: (Effect) -> Poort.Oordeel = { _ in .ja }) -> [(Effect, Poort.Oordeel)] {
    e.map { x in
      if x.soort == .versturen && !aan { return (x, .nee(uitZin(x))) }
      return (x, poort(x))
    }
  }
  static func uitZin(_ e: Effect) -> String {
    switch e.dienst {
    case "agenda": L("Uitnodigen kan niet: versturen staat uit. Ik heb niets in je agenda gezet. Zeg \"zonder uitnodiging\" als ik alleen de afspraak moet zetten.", "I can't invite anyone: sending is off. I haven't added anything to your calendar. Say \"without invite\" if I should only add the event.", "Einladen geht nicht: Senden ist aus. Ich habe nichts eingetragen. Sag \"ohne Einladung\", wenn ich nur den Termin eintragen soll.")
    default: L("Versturen staat uit. Het concept staat hierboven; je kunt het kopiëren of versturen aanzetten in Instellingen > Regels.", "Sending is off. The draft is above; you can copy it or turn on sending in Settings > Rules.", "Senden ist aus. Der Entwurf steht oben; du kannst ihn kopieren oder Senden unter Einstellungen > Regeln einschalten.")
    }
  }
}
