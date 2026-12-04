// De weg van een vraag in de chat, zonder scherm (16 nov 2026, coördinator: "haal de routebeslissing uit Chat.swift, zodat de
// toets de echte volgorde toetst en geen kopie"). Chat.stuur (App/Chat.swift) roept deze twee functies aan op precies de
// plekken waar de beslissing eerst inline stond; volgorde en gedrag zijn gelijk gebleven. De wegen ertussen (takenmotor,
// wekker, typkaart, plankaart, bestand maken, Over jou, NS …) hangen aan App-typen en staan nog in Chat.stuur.
// Alleen Gedeeld-code: de toets (toets-scenarios.sh) draait dit zonder venster. Hetzelfde idee op de Mac (Melo.swift).
import Foundation
import EventKit
import Contacts
import Photos

@MainActor enum ChatRoute {
  /// De vroege wegen: vóór de takenmotor en alles daarna.
  enum Vroeg: Equatable, Sendable {
    /// "Zet terug", "maak ongedaan" (TerugVraag): de laatste actie met een terugzetknop.
    case terug
    /// Een vraag over je eigen mail (MailRoute.kies): ordenen, lezen of niet verbonden.
    case mail(MailRoute.Keuze)
    /// Een mailvraag zonder verbonden mailbox (17 nov): de kaart "Koppel …" in plaats van een vaste zin.
    case koppelEerst(ConnectorDoel, oorspronkelijkeVraag: String)
  }
  /// `bestandOfToets`: de vraag vraagt om een bestand of een oefentoets (App: Bestanden.vraag, Interactief.vraag); die blijven
  /// daar, ook als het over mail gaat.
  static func vroeg(_ t: String, vorige: String?, bestandOfToets: Bool, nu: Date = Date()) -> Vroeg? {
    if TerugVraag.is(t) { return .terug }
    if !MeloRegels.zorgNodig(t), !bestandOfToets, let k = MailRoute.kies(t, vorige: vorige, nu: nu) {
      // Geen mailbox: koppelen (de connector die je noemt, of "een mailbox"). Gmail zonder registratie houdt zijn eerlijke zin.
      if case .nietVerbonden = k, case .koppelEerst(let d, let q)? = connector(t, vorige: vorige, nu: nu) { return .koppelEerst(d, oorspronkelijkeVraag: q) }
      return .mail(k)
    }
    return nil
  }

  /// De ordenwegen van agenda, taken, GitHub en bestanden (na Over jou, NS, vertalen …, vóór Bestaand): de code kiest, jij
  /// vinkt af op de kaart.
  enum Ordenen: Equatable, Sendable {
    case uitnodiging(AgendaActies.Uitnodiging)
    case vrij(DateInterval, minuten: Int)
    case taken(TakenActies.Opdracht)
    case github(GitHubActies.Opdracht)
    case bestanden(BestandActies.Opdracht)
  }
  static func ordenen(_ t: String, nu: Date = Date()) -> Ordenen? {
    guard !MeloRegels.zorgNodig(t) else { return nil }
    if let u = AgendaActies.herkenUitnodiging(t, nu: nu) { return .uitnodiging(u) }
    // "Wanneer heb ik tijd in mijn Google Agenda?" (17 nov): de connector, niet Apple Agenda.
    if !Google.noemtAgenda(t), let v = AgendaActies.herkenVrij(t, nu: nu) { return .vrij(v.dagen, minuten: v.minuten) }
    if let o = TakenActies.herken(t, nu: nu) { return .taken(o) }
    if ConnectorDienst.github.aan, let o = GitHubActies.herken(t, nu: nu) { return .github(o) }
    if ConnectorDienst.onedrive.aan || ConnectorDienst.dropbox.aan, let o = BestandActies.herken(t, nu: nu) { return .bestanden(o) }
    return nil
  }
}

// MARK: - het model als terugval (16 nov 2026: "de code beslist, het model is alleen een terugval")

/// Wat een model mag voorstellen. Alleen gevraagd als de code "niet van mij" zei (Chat.stuur: na alle codewegen, vlak vóór
/// het gewone gesprek). Het model kiest de soort gegevens en of je iets wilt LEZEN of iets wilt VERANDEREN; meer niet.
enum ModelVoorstel: Equatable, Sendable {
  case lees(Intentie.Soort)
  case verander(Intentie.Soort)
  case onduidelijk
}

/// Een model achter de terugval: Apple FM op de iPhone (AppleRouteModel), Gemma op de Mac, een nagebootste in de toets.
protocol RouteModel: Sendable {
  var naam: String { get }
  func stel(_ vraag: String, vorige: String?) async -> ModelVoorstel?
}

/// Wat de code met het voorstel doet. Er is bewust geen kaart en geen actie: lezen (zonder effect) of één vraag.
enum Terugval: Equatable, Sendable {
  /// Lezen via de gewone leesweg van de code, met een vraag die de code zelf opstelt (nooit de tekst van het model).
  case lees(Intentie.Soort, vraag: String)
  /// Eén verduidelijkende vraag van de code. Wie daarop antwoordt, komt weer langs de code.
  case vraag(String)
}

extension ChatRoute {
  /// Alleen zinnen die een koppeling noemen gaan naar het model (een praatje of een algemene vraag blijft het gesprek).
  nonisolated static let koppelWoord = AgendaGraph.rx(#"\b(mail\w*|e-?mails?|inbox|postvak|spam|agenda|kalender|calendar|afspra\w+|meeting\w*|termin\w*|uitnodiging\w*|invit\w*|einladung\w*|taak|taken|to ?do'?s?|herinnering\w*|reminder\w*|aufgabe\w*|bestand\w*|document\w*|map|mappen|folder\w*|file|files|datei\w*|ordner|onedrive|dropbox|github|issue\w*|pull ?request\w*|prs?)\b"#)
  nonisolated static let uitlegWoord = AgendaGraph.rx(#"^\s*(hoe|how|waarom|why|wat is|what is|wat betekent|what does|what's the meaning|was bedeutet|was ist|wie|warum|kun je uitleggen|explain)\b"#)
  nonisolated static let tijdWoord = AgendaGraph.rx(#"\b(vandaag|gisteren|morgen|overmorgen|deze week|vorige week|volgende week|dit weekend|vanochtend|vanmiddag|vanavond|today|yesterday|tomorrow|this week|last week|next week|heute|gestern|diese woche|letzte woche|nächste woche|maandag|dinsdag|woensdag|donderdag|vrijdag|zaterdag|zondag|monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b"#)

  /// De terugval. Nil: geen model, geen koppelwoord, een uitleg- of zorgvraag, of het model zegt "onduidelijk" → het gewone
  /// gesprek, zoals altijd. `model` wordt alleen aangeroepen als de code (ChatRoute.vroeg en .ordenen) niets koos.
  static func terugval(_ t: String, vorige: String?, model: RouteModel?, nu: Date = Date()) async -> Terugval? {
    guard let model, t.count < 200, !MeloRegels.zorgNodig(t), !AgendaGraph.treft(uitlegWoord, t), AgendaGraph.treft(koppelWoord, t) else { return nil }
    // De code eerst: koos die iets, dan nooit het model.
    guard vroeg(t, vorige: vorige, bestandOfToets: false, nu: nu) == nil, ordenen(t, nu: nu) == nil else { return nil }
    guard let v = await model.stel(t, vorige: vorige) else { return nil }
    switch v {
    case .onduidelijk, .lees(.algemeen), .verander(.algemeen):
      return nil
    case .verander(let s):
      // Een actie van het model wordt nooit een kaart: één vraag, zodat jij het zelf in duidelijke woorden zegt.
      return .vraag(vraagZin(s))
    case .lees(let s):
      // Lezen kan alleen waar de code een leesweg heeft; anders ook één vraag.
      guard let q = leesVraag(s, t) else { return .vraag(vraagZin(s)) }
      return .lees(s, vraag: q)
    }
  }

  /// De leesvraag die de code zelf opstelt (de gewone leeswegen kennen hem), met het tijdvak uit jouw zin.
  static func leesVraag(_ s: Intentie.Soort, _ t: String) -> String? {
    let tijd = AgendaGraph.groep(tijdWoord, t).map { " " + $0.lowercased() } ?? ""
    switch s {
    case .mail: return L("Wat staat er in mijn mail", "What's in my email", "Was ist in meiner Mail") + tijd + "?"
    case .agenda:
      // De dag eerst ("Wat staat er morgen in mijn agenda?"): zo kent de dagweg (Koppelingen.leesDag) hem.
      let dag = tijd.isEmpty ? L(" vandaag", " today", " heute") : tijd
      return L("Wat staat er\(dag) in mijn agenda?", "What's on\(dag) in my calendar?", "Was steht\(dag) in meinem Kalender?")
    case .taak: return L("Welke taken heb ik", "Which tasks do I have", "Welche Aufgaben habe ich") + tijd + "?"
    case .code: return L("Welke issues en pull requests wachten op mij?", "Which issues and pull requests are waiting for me?", "Welche Issues und Pull Requests warten auf mich?")
    case .bestand, .bericht, .algemeen: return nil
    }
  }

  static func vraagZin(_ s: Intentie.Soort) -> String {
    switch s {
    case .mail: L("Wat wil je met je mail doen? Zeg het zo precies mogelijk, bijvoorbeeld \"zet de mails van Zalando naar spam\".", "What do you want to do with your email? Be as specific as you can, for example \"move the emails from Zalando to spam\".", "Was möchtest du mit deiner Mail tun? Sag es möglichst genau, zum Beispiel \"verschiebe die Mails von Zalando in den Spam\".")
    case .agenda: L("Wat wil je in je agenda veranderen? Noem de afspraak en de tijd, bijvoorbeeld \"verzet de tandarts naar vrijdag 10:00\".", "What do you want to change in your calendar? Name the event and the time, for example \"move the dentist to Friday 10:00\".", "Was möchtest du im Kalender ändern? Nenne den Termin und die Zeit, zum Beispiel \"verschiebe den Zahnarzt auf Freitag 10:00\".")
    case .taak: L("Wat wil je met je taken doen? Bijvoorbeeld \"vink boodschappen af\".", "What do you want to do with your tasks? For example \"check off groceries\".", "Was möchtest du mit deinen Aufgaben tun? Zum Beispiel \"hake Einkaufen ab\".")
    case .bestand: L("Wat wil je met welk bestand doen? Bijvoorbeeld \"verplaats offerte.pdf naar de map Klanten\".", "What do you want to do with which file? For example \"move offer.pdf to the Clients folder\".", "Was möchtest du mit welcher Datei tun? Zum Beispiel \"verschiebe Angebot.pdf in den Ordner Kunden\".")
    case .code: L("Wat wil je op GitHub doen, en bij welk nummer? Bijvoorbeeld \"sluit issue 12\".", "What do you want to do on GitHub, and on which number? For example \"close issue 12\".", "Was möchtest du auf GitHub tun, und bei welcher Nummer? Zum Beispiel \"schließe Issue 12\".")
    case .bericht, .algemeen: L("Wat wil je precies dat ik doe?", "What exactly do you want me to do?", "Was genau soll ich tun?")
    }
  }
}

// MARK: - een vraag voor een connector herkennen (17 nov 2026)
// De maker: "stel iemand zegt iets wat melo niet kan maar waar we een connector voor hebben, dan moet melo het herkennen en het
// in die connector zetten." De code herkent het (naam van de dienst, of het domein: "PR's", "trein naar", "pakketje"):
// verbonden = de connector leest; niet verbonden = .koppelEerst, met je vraag erbij. Koppelen gebeurt alleen na jouw tik
// (de bestaande OAuth of de schakelaar), nooit vanzelf. Daarna gaat je vraag één keer opnieuw (KoppelWacht).
// Nooit "dat kan ik niet", nooit internet of het model als er een connector voor is. Een vraag OVER een dienst ("wat is
// Dropbox?", "is OneDrive veilig?", "hoe deel ik een map in Dropbox?") is geen vraag voor de connector: die gaat gewoon door.
// Kaart: Toetsen/connector-kaart.md. Toets: sh toets-scenarios.sh (deel 4).

/// Waar een vraag heen kan: een connector met inlog, "een mailbox" (Outlook, Gmail of iCloud Mail: jij kiest), een
/// schakelaar op je iPhone (Notities, Pakketten), of Apple Music (17 nov: koppelen = toestemming Media en Apple Music).
enum ConnectorDoel: Hashable, Sendable {
  case dienst(ConnectorDienst)
  case eenMailbox
  case notities
  case pakketten
  case muziek
  /// Toestemming van iOS zelf (2 dec): Apple Agenda, Herinneringen, Contacten, Foto's.
  case systeem(Systeemtoegang)

  var naam: String {
    switch self {
    case .dienst(let d): d.naam
    case .eenMailbox: L("je mail", "your email", "deine Mail")
    case .notities: L("Notities", "Notes", "Notizen")
    case .pakketten: L("Pakketten", "Packages", "Pakete")
    case .muziek: AppleMuziek.naam
    case .systeem(let s): s.naam
    }
  }
}

/// Wat Melo alleen met toestemming van iOS mag lezen (2 dec 2026: "hij moet dan gwn om permissie vragen. dat moet zo
/// bij elke koppeling"). Nog niet gevraagd: de kaart "Toegang tot …", die na jouw tik de vraag van iOS toont. Eerder nee
/// gezegd: dezelfde kaart met de knop naar Instellingen. Gelijk aan melo-mac ChatRoute.swift.
enum Systeemtoegang: String, CaseIterable, Hashable, Sendable {
  case agenda, herinneringen, contacten, fotos
  enum Stand: Equatable, Sendable { case toegestaan, nietGevraagd, geweigerd }

  var naam: String {
    switch self {
    case .agenda: L("Apple Agenda", "Apple Calendar", "Apple Kalender")
    case .herinneringen: L("Herinneringen", "Reminders", "Erinnerungen")
    case .contacten: L("Contacten", "Contacts", "Kontakte")
    case .fotos: L("Foto's", "Photos", "Fotos")
    }
  }
  var icoon: String {
    switch self {
    case .agenda: "calendar"
    case .herinneringen: "checklist"
    case .contacten: "person.crop.circle"
    case .fotos: "photo.on.rectangle"
    }
  }

  var stand: Stand {
    switch self {
    case .agenda: return Self.ek(EKEventStore.authorizationStatus(for: .event))
    case .herinneringen: return Self.ek(EKEventStore.authorizationStatus(for: .reminder))
    case .contacten:
      let c = CNContactStore.authorizationStatus(for: .contacts)
      if c == .authorized { return .toegestaan }
#if os(iOS)
      if c == .limited { return .toegestaan }
#endif
      return c == .notDetermined ? .nietGevraagd : .geweigerd
    case .fotos:
      switch PHPhotoLibrary.authorizationStatus(for: .readWrite) {
      case .authorized, .limited: return .toegestaan
      case .notDetermined: return .nietGevraagd
      default: return .geweigerd
      }
    }
  }
  /// Alleen schrijven (writeOnly) telt als nog niet gevraagd: de vraag om alles te lezen komt dan nog.
  static func ek(_ s: EKAuthorizationStatus) -> Stand {
    switch s {
    case .fullAccess: .toegestaan
    case .notDetermined, .writeOnly: .nietGevraagd
    default: .geweigerd
    }
  }

  /// Na jouw tik op de kaart: de vraag van iOS zelf. True = toegestaan.
  func vraag() async -> Bool {
    switch self {
    case .agenda: return (try? await EKEventStore().requestFullAccessToEvents()) == true
    case .herinneringen: return (try? await EKEventStore().requestFullAccessToReminders()) == true
    case .contacten: return (try? await CNContactStore().requestAccess(for: .contacts)) == true
    case .fotos:
      let s = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
      return s == .authorized || s == .limited
    }
  }
}

/// Hoe een connector erbij staat. `nietBeschikbaar`: deze bouw kan hem nog niet verbinden (geen registratie, zoals Gmail
/// zolang Google Melo niet goedkeurde); dan blijft de bestaande eerlijke zin ("Gmail komt eraan").
enum KoppelStaat: Equatable, Sendable { case aan, uit, nietBeschikbaar }

enum ConnectorRoute: Equatable, Sendable {
  /// Verbonden: de connector leest. `vraag` is jouw zin, of een zin die de connector zeker herkent als jouw zin hem ontglipt.
  case connector(ConnectorDoel, vraag: String)
  /// Niet verbonden: de kaart "Koppel <naam>". Na geslaagd koppelen gaat `oorspronkelijkeVraag` één keer opnieuw.
  case koppelEerst(ConnectorDoel, oorspronkelijkeVraag: String)
}

extension ChatRoute {
  private static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  private static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }

  // Namen, ook met een tikfout.
  static let naamDropbox = rx(#"\b(drop ?box|dropbx|dorpbox|dropbix|drobox|dropboks)\b"#)
  static let naamOneDrive = rx(#"\b(one ?drive|onedirve|ondrive|onedrve|onedrive)\b"#)
  static let naamGitHub = rx(#"\b(git ?hub|githbu|gihub|guthub|githib|gitub)\b"#)
  static let naamGmail = rx(#"\b(g-?mail|gmial|gmal|gmaill|gamil)\b"#)
  static let naamICloud = rx(#"\bi-?cloud(?:[- ]?mail)?\b"#)
  static let naamOutlook = rx(#"\b(outlook|outlok|outloook|outlookk|otlook|hotmail)\b"#)
  static let naamToDo = rx(#"\b(?:microsoft|ms)\s*to[- ]?do\b|\bto-do\b|\btodo\b|\bto do[- ]?(?:lijst\w*|list\w*|liste\w*|app)\b|\b(?:mijn|m'n|my|meine?r?|in|op|on|from|uit|aus)\s+to[- ]?do\b"#)
  static let naamNS = rx(#"\bns\b"#)

  // Domeinen zonder naam.
  static let mailWoord = rx(#"\b(e-?mails?|mails?|mailtjes?|inbox|postvak\w*|posteingang|mailbox|mial\w*|emial\w*|e-?mial\w*|maills?)\b"#)
  static let nieuweMail = rx(#"\b(schrijf|stuur|verstuur|write|send|compose|schreib\w*|schick\w*|sende)\b.{0,25}\b(een|a|an|eine?)\s+(\w+\s+){0,2}(e-?)?mail(tje)?\b|\b(een|a|an|eine?)\s+(\w+\s+){0,2}(e-?)?mail(tje)?\b.{0,30}\b(schrijven|sturen|versturen|opstellen|maken|write|draft|compose|schreiben|verfassen|schicken)\b"#)
  /// "Schrijf een klacht aan de NS", "write a letter to my landlord": iets schrijven, geen vraag aan een connector. Een
  /// antwoord op een mail die er al is ("beantwoord de mail van Priya") is dat wel en begint niet zo.
  static let schrijfOpdracht = rx(#"^\s*(schrijf|write|schreib\w*|draft|compose|stel\s.{0,30}\sop|maak een (brief|mail|klacht|bericht)|formuleer)\b"#)
  static let mailLees = rx(#"\b(nieuw\w*|ongelezen|unread|gelezen|belangrijk\w*|wichtig\w*|important|gemist|missed|verpasst|staat|stond|staan|kwam|kreeg|got|received|bekommen|erhalten|check\w*|bekijk|lees|read|lies|zeig\w*|show|welke|which|welche|wat|what|was|wie|who|hoeveel|how many|wie ?viele|van|from|von|heb ik|do i have|habe ich|beantwoord\w*|reply|antworte\w*|samenvat\w*|summar\w*|zusammenfass\w*)\b"#)
  static let codeWoord = rx(#"\b(pr'?s|prs|pull[- ]?requests?|merge[- ]?requests?|code[- ]?reviews?|review[- ]?requests?)\b|\b(mijn|m'n|my|meine?)\s+(\w+\s+)?(repo'?s?|repos|repositor\w*|issues?|commits?)\b|\b(open|openstaande)\s+issues?\b|\bissues?\b.{0,25}\b(toegewezen|assigned|zugewiesen|heb ik|do i have|habe ich|open|offen)\b"#)
  static let werkAgenda = rx(#"\b(werk-?agenda|werkkalender|work calendar|arbeitskalender|teams[- ]?(meeting|vergadering|call)s?|outlook[- ]?(agenda|calendar|kalender))\b"#)
  static let agendaWoord = rx(#"\b(agenda|kalender|calendar|afspra\w*|meetings?|vergader\w*|termin\w*|events?)\b"#)
  static let lijstWoord = rx(#"\b(lijst\w*|list\w*|liste\w*|taken|taak|tasks?|aufgaben?|staat|staan|steht|open|offen|nog|left|still|noch|wat|what|was|welke|which|welche)\b"#)
  static let treinWoord = rx(#"\b(trein\w*|zug|züge|zuege|zugs?|intercity|sprinter|ice)\b|\btrains?\s+(from|to|naar)\b|\b(the|my|next|a|first|last)\s+train\b|\btrains\b"#)
  static let treinVraag = rx(#"\b(naar|to|nach|van|from|von|vertrek\w*|depart\w*|abfahrt\w*|abfahren|gaat|leaves?|fährt|faehrt|storing\w*|disruption\w*|störung\w*|stoerung\w*|vertraag\w*|vertraging\w*|delay\w*|verspät\w*|spoor|platform|gleis|hoe laat|what time|when|wann|rijdt|rijden|running|reis|journey|verbindung)\b"#)
  /// "Waar is die pdf van de huur?", "welke bestanden heb ik over de warmtepomp": alleen als OneDrive of Dropbox verbonden is.
  static let bestandVraag = rx(#"\b(bestand\w*|pdf'?s?|documenten|document|files?|dateien|datei|dokument\w*)\b"#)
  static let bestandZoek = rx(#"\b(waar is|waar staat|waar zijn|welke|zoek|vind|heb ik|where is|where'?s|which|find|search|do i have|wo ist|wo sind|welche|such\w*|finde|habe ich)\b"#)
  static let ditBestand = rx(#"\b(die|de|het|dat|the|that|diese[nm]?|die)\s+(pdf|bestand|document|file|datei)\b"#)
  static let notitieWoord = rx(#"\b(mijn|m'n|my|meine?n?)\s+(notities|notes|notizen|notitie-?app)\b"#)

  // Een vraag OVER een dienst, of hoe iets werkt: geen connectorvraag.
  static let uitlegKort = rx(#"^\s*(wat|what|was)\s+(is|are|ist|sind|betekent|means|bedeutet)\s+(een |de |het |a |an |the |ein |eine |der |die |das )?\S+(\s+\S+){0,2}\s*\??\s*$"#)
  static let uitleg = rx(#"\b(hoe werkt|how does|how do\w* .{0,20}work|wie funktioniert|wat kost\w*|how much|was kostet|kosten|price|prijs|preis|veilig\w*|safe|safety|secure|sicher\w*|verschil|difference|unterschied|versus|vs\.?|alternatie\w*|beter|better|besser|opgericht|founded|gegründet|eigenaar|owner|aandel\w*|stock|aktie\w*|beurs|vacature\w*|geschiedenis|history|geschichte|uitleg\w*|explain|erklär\w*|leg uit|wie heeft|who (made|owns|founded|created|invented)|wer hat)\b"#)
  static let howTo = rx(#"\b(hoe (?!laat\b)\w+ ik|how (do|can|should|would) i|how to|wie (?!spät\b)\w+ ich)\b"#)
  static let account = rx(#"\b(vol|full|voll|opzeggen|cancel\w*|kündig\w*|wachtwoord|password|passwort|inloggen|log ?in|login|abonnement|subscription|abo|upgrade|werkt niet|doet het niet|doesn'?t work|not working|funktioniert nicht|storing bij|account (verwijderen|aanmaken)|delete (my )?account|create an account)\b"#)
  static let persoonlijk = rx(#"\b(mijn|m'n|mn|mij|me|ik|my|i|mein\w*|ich|mir|mich|onze|ons|our|unser\w*)\b"#)

  /// Wat de code in de zin ziet, los van wat er verbonden is.
  enum Kandidaat: Equatable { case doel(ConnectorDoel), bestandZonderNaam, takenZonderNaam, agendaZonderNaam }

  // Toestemming van het systeem (2 dec). "Kijk in mijn Apple-agenda" las alleen Outlook: WerkAgenda (Connectors.swift) ving
  // "agenda" en het dagoverzicht van Apple Agenda kwam alleen bij "vandaag/morgen/tijd". Nu herkent de code het hier.
  /// Iets in de agenda of de herinneringen zetten of veranderen: dat doen Vormen en AgendaActies zelf, geen leesvraag.
  static let agendaWijzig = rx(#"\b(zet|plan|inplannen|voeg|toevoeg\w*|maak|verzet|verplaats|annuleer|schrap|wis|verwijder|herinner|stel|add|put|set|book|create|schedule|move|cancel|delete|remind|trag\w*|eintragen|plane|erstelle|verschieb\w*|lösch\w*|erinner\w*)\b"#)
  static let agendaLees = rx(#"\b(kijk|bekijk|check\w*|lees|wat|welke|wanneer|staat|staan|heb ik|ben ik|hoe ziet|show|what|what's|which|when|look|read|do i have|am i|was|welche|wann|schau\w*|zeig\w*|habe ich|bin ich|steht)\b"#)
  static let agendaSterk = rx(#"\b(agenda|kalender|calendar)\b"#)
  static let afspraakWoord = rx(#"\b(afspraken|afspraak|vergaderingen|meetings|appointments?|termine)\b"#)
  static let herinneringWoord = rx(#"\b(herinneringen|reminders|erinnerungen)\b"#)
  static let familieWoord = #"(?:mama|papa|moeder|vader|oma|opa|broer|zus|zusje|broertje|vriendin|vriend|mom|mum|dad|mother|father|grandma|grandpa|brother|sister|wife|husband|mutter|vater|bruder|schwester)"#
  /// "Wat is het nummer van Sanne?", "wanneer is mama jarig", "wie is er deze week jarig". Een naam met een hoofdletter aan
  /// het eind, of een familiewoord; "het nummer van de huisarts" niet (dat zoekt Melo op internet).
  static let contactVraag = rx(#"\b(telefoonnummer|nummer|adres|mailadres|e-?mailadres|verjaardag|phone number|number|address|email address|birthday|telefonnummer|handynummer|adresse|geburtstag)\s+(van|of|von)\s+(?:mijn |m'n |my |meine[mr]? )?(?:(?-i:\p{Lu})\p{L}+(?:\s+(?-i:\p{Lu})\p{L}+)?|"# + familieWoord + #")\s*[?.!]?\s*$|\b(wanneer|when|wann)\s+(is|ist)\s+(?:mijn |m'n |my |meine?r? )?(?:(?-i:\p{Lu})\p{L}+|"# + familieWoord + #")('s)?\s+(jarig|birthday|geburtstag)\b|\bwie (is|zijn) er .{0,25}jarig\b|\bwho('s| is| has)? .{0,20}birthday\b|\bwer hat .{0,25}geburtstag\b"#)
  /// Een zaak, geen mens uit je contacten ("het nummer van Kapsalon Knipwerk"): dat zoekt Melo op internet.
  static let zaakWoord = rx(#"\b(kapsalon|kapper|restaurant|bakkerij|bakker|tandarts\w*|huisarts\w*|praktijk|apotheek|winkel|sportschool|fietsenmaker|garage|hotel|café|cafe|gemeente|bedrijf|ziekenhuis|school|bank|kantoor|salon|studio|museum|bibliotheek|shop|store|company|clinic|dentist|doctor|pharmacy|firma|praxis|apotheke|geschäft|laden)\b"#)
  static let fotoZoek = rx(#"\b(zoek|vind|toon|laat|find|show|search|look for|such\w*|finde|zeig\w*|waar is|waar zijn|where is|where are|wo ist|wo sind)\b.{0,50}\b(foto|foto's|fotos|photos?|screenshots?|schermafbeelding\w*|bild|bilder|bildschirmfoto\w*)\b"#)
  /// "De foto van mijn paspoort", "mijn foto's", "in Foto's": jouw foto's. "Een foto voor mijn presentatie" niet.
  static let fotoVanMij = rx(#"\b(mijn|m'n|my|meine?[mnr]?)\s+(?:\S+\s+){0,2}?(foto|foto's|fotos|photos?|screenshots?|schermafbeelding\w*|bilder|bildschirmfoto\w*)\b|\b(foto|foto's|fotos|photos?|screenshots?|schermafbeelding\w*|bild|bilder|bildschirmfoto\w*)\s+(van|of|von)\s+(mijn|m'n|my|meine?[mnr]?)\b|\b(in|uit|from|aus)\s+(mijn |m'n |my |meinen )?(foto's|fotos|photos|fotobibliotheek|photo library|fotomediathek)\b"#)
  static let webWoord = rx(#"\b(internet|web|online|google|op het net)\b"#)

  /// Noemt de vraag Apple Agenda bij naam? Dan leest Melo alleen die (niet de Outlook-agenda, Connectors.aanwijzing).
  nonisolated static func noemtAppleAgenda(_ t: String) -> Bool { WerkAgenda.noemtApple(t) }

  /// Gaat de vraag over iets waar een connector voor is? Pure herkenning, zonder te kijken wat er aanstaat.
  static func kandidaat(_ t: String, vorige: String? = nil, nu: Date = Date()) -> Kandidaat? {
    guard !t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, t.count < 400 else { return nil }
    // "Notitie: het wifi-wachtwoord is veranderd" is een notitie, ook met "wachtwoord" erin.
    if NotitieOpdracht.verzoek(t) != nil { return .doel(.notities) }
    // "Schrijf een antwoord aan Sanne", "reply to Tom": een antwoord op een mail die er al is, dus wel de mail.
    let antwoord = Outlook.antwoordAan(t) != nil
    if treft(howTo, t) || treft(account, t) || treft(schrijfOpdracht, t) && !antwoord { return nil }
    let mij = treft(persoonlijk, t)
    // "Wat is het nummer van Sanne?" lijkt op een uitlegvraag ("wat is X"), maar is een vraag aan Contacten (2 dec).
    if treft(contactVraag, t), !treft(zaakWoord, t) { return .doel(.systeem(.contacten)) }
    if !mij, treft(uitlegKort, t) || treft(uitleg, t) { return nil }
    // Genoemd bij naam: die dienst. Agenda en To Do voor de mail, want "Outlook-agenda" noemt ook Outlook.
    // Google Agenda en Google Drive (17 nov): alleen bij naam, en alleen lezen.
    if Google.noemtAgenda(t) || Google.noemtDrive(t) {
      if treft(Google.schrijft, t) { return nil }
      return .doel(.dienst(Google.noemtAgenda(t) ? .googleAgenda : .googleDrive))
    }
    // Apple Agenda bij naam (2 dec): alleen lezen; iets erin zetten doen Vormen en Taken zelf.
    if noemtAppleAgenda(t) { return treft(agendaWijzig, t) ? nil : .doel(.systeem(.agenda)) }
    if treft(naamOutlook, t), treft(werkAgenda, t) || treft(agendaWoord, t) { return .doel(.dienst(.agenda)) }
    if treft(werkAgenda, t) { return .doel(.dienst(.agenda)) }
    if treft(naamToDo, t), treft(lijstWoord, t) || Lijstjes.herken(t) { return .doel(.dienst(.todo)) }
    if treft(naamDropbox, t) { return .doel(.dienst(.dropbox)) }
    if treft(naamOneDrive, t) { return .doel(.dienst(.onedrive)) }
    if treft(naamGitHub, t) { return .doel(.dienst(.github)) }
    let mail = antwoord || MailRoute.kies(t, vorige: vorige, nu: nu) != nil || Outlook.herken(t, nu: nu) != nil || MailActies.herken(t, nu: nu) != nil
      || (treft(mailWoord, t) && !treft(nieuweMail, t) && (mij || treft(mailLees, t)))
    if treft(naamGmail, t), mail || mij { return .doel(.dienst(.gmail)) }
    if treft(naamICloud, t), mail { return .doel(.dienst(.icloud)) }
    if treft(naamOutlook, t), mail || mij { return .doel(.dienst(.outlook)) }
    if mail { return .doel(.eenMailbox) }
    if CodeWerk.herken(t) || treft(codeWoord, t) { return .doel(.dienst(.github)) }
    if NS.herken(t) != nil || treft(naamNS, t) || (treft(treinWoord, t) && treft(treinVraag, t)) { return .doel(.dienst(.ns)) }
    if PakketCodes.isVraag(t) { return .doel(.pakketten) }
    // "Speel Bløf", "wat luister ik", "zet mijn playlist Hardlopen op" (17 nov, Gedeeld/AppleMuziek.swift). Na de rest, zodat
    // "zet de mails naar spam" of "draai dat terug" nooit muziek worden.
    if AppleMuziek.verzoek(t) != nil { return .doel(.muziek) }
    if ConnectorBestanden.herken(t) != nil || treft(bestandVraag, t) && treft(bestandZoek, t) && (mij || treft(ditBestand, t)) { return .bestandZonderNaam }
    if Lijstjes.herken(t) { return .takenZonderNaam }
    return systeemKandidaat(t, mij: mij)
  }

  /// Agenda, Herinneringen en Foto's (2 dec): wat alleen met toestemming van iOS kan. Na alle diensten.
  static func systeemKandidaat(_ t: String, mij: Bool) -> Kandidaat? {
    let wijzig = treft(agendaWijzig, t)
    if treft(herinneringWoord, t), !wijzig, mij || treft(agendaLees, t) { return .doel(.systeem(.herinneringen)) }
    if !wijzig, treft(agendaSterk, t) && (mij || treft(agendaLees, t)) || treft(afspraakWoord, t) && mij && treft(agendaLees, t) { return .agendaZonderNaam }
    if treft(fotoZoek, t), treft(fotoVanMij, t), !treft(webWoord, t) { return .doel(.systeem(.fotos)) }
    return nil
  }

  /// Hoe het er echt bij staat (in de app). De toets geeft zijn eigen staat mee.
  static func echteStaat(_ d: ConnectorDoel) -> KoppelStaat {
    switch d {
    case .dienst(let c): c.aan ? .aan : c.klaar ? .uit : .nietBeschikbaar
    case .eenMailbox: MailBron.ergensAan ? .aan : .uit
    case .notities: KoppelSchakel.aan("notities") ? .aan : .uit
    case .pakketten: KoppelSchakel.aan("pakketten") ? .aan : .uit
    // Aan: de schakelaar Muziek staat aan en je gaf antwoord op de vraag van iOS (ja of nee; nee geeft de zin naar Instellingen).
    case .muziek: KoppelSchakel.aan("muziek") && AppleMuziek.echt.toegang() != .nietGevraagd ? .aan : .uit
    case .systeem(let s): s.stand == .toegestaan ? .aan : .uit
    }
  }
  /// Eerder nee gezegd tegen iOS: de kaart wijst naar Instellingen (iOS vraagt het geen tweede keer).
  static func geweigerd(_ d: ConnectorDoel) -> Bool {
    if case .systeem(let s) = d { return s.stand == .geweigerd }
    return false
  }

  /// De weg voor een vraag waar een connector voor is, of nil (geen connectorvraag, of een die deze bouw nog niet kan
  /// verbinden). Nooit vanzelf koppelen: .koppelEerst is alleen de vraag om te koppelen.
  static func connector(_ t: String, vorige: String? = nil, nu: Date = Date(), staat: ((ConnectorDoel) -> KoppelStaat)? = nil) -> ConnectorRoute? {
    let staat = staat ?? { echteStaat($0) }
    guard !MeloRegels.zorgNodig(t), let k = kandidaat(t, vorige: vorige, nu: nu) else { return nil }
    let d: ConnectorDoel
    switch k {
    case .doel(let x): d = x
    // "Zoek mijn huurcontract": alleen als OneDrive of Dropbox verbonden is. Anders kan het ook op je iPhone of in Mijn
    // papieren staan; dan geen kaart om iets te koppelen.
    case .bestandZonderNaam:
      guard let x = [ConnectorDoel.dienst(.onedrive), .dienst(.dropbox), .dienst(.googleDrive)].first(where: { staat($0) == .aan }) else { return nil }
      d = x
    // "Welke taken heb ik vandaag?": To Do als die verbonden is; anders Herinneringen van Apple (Koppelingen), geen kaart.
    case .takenZonderNaam:
      guard staat(.dienst(.todo)) == .aan else { return nil }
      d = .dienst(.todo)
    // "Wat staat er deze week in mijn agenda?" (2 dec): Apple Agenda als Melo daar mag lezen. Mag dat niet en staat er een
    // andere agenda aan: die, zoals eerst. Anders de kaart voor Apple Agenda.
    case .agendaZonderNaam:
      if staat(.systeem(.agenda)) != .aan, staat(.dienst(.agenda)) == .aan || staat(.dienst(.googleAgenda)) == .aan { return nil }
      d = .systeem(.agenda)
    }
    // Contacten en Foto's: met toestemming leest de gewone weg (Koppelingen) al; alleen zonder toestemming de kaart.
    if d == .systeem(.contacten) || d == .systeem(.fotos), staat(d) == .aan { return nil }
    switch staat(d) {
    case .aan: return .connector(d, vraag: leesVraag(d, t, nu: nu))
    case .uit: return .koppelEerst(d, oorspronkelijkeVraag: t)
    case .nietBeschikbaar: return nil
    }
  }

  static let vulwoorden: Set<String> = ["mijn", "m'n", "mn", "my", "mein", "meine", "meinen", "meinem", "meiner", "in", "op", "de", "het", "een", "the", "a", "an",
    "der", "die", "das", "zoek", "vind", "find", "search", "such", "suche", "finde", "open", "waar", "where", "wo", "is", "ist", "staat", "zit", "van", "from",
    "von", "on", "me", "mij", "ik", "i", "ich", "kun", "kan", "can", "kannst", "je", "you", "du", "even", "please", "bitte", "graag", "dropbox", "onedrive",
    "drop", "box", "one", "drive", "bestand", "file", "datei", "document", "dokument", "het", "er", "there", "da", "voor", "for", "für", "naar", "to", "nach", "s", "t"]

  static let driveVulwoorden: Set<String> = ["pdf", "pdfs", "welke", "which", "welche", "heb", "habe", "have", "do", "dat", "that", "zijn", "sind", "are", "documenten", "documents", "dateien", "bestanden", "files"]

  /// De zin voor de connector. Herkent de connector jouw zin zelf, dan die; anders een zin die hij zeker herkent.
  static func leesVraag(_ d: ConnectorDoel, _ t: String, nu: Date = Date()) -> String {
    switch d {
    case .dienst(.outlook), .dienst(.gmail), .dienst(.icloud):
      if Outlook.herken(t, nu: nu) != nil || MailActies.herken(t, nu: nu) != nil { return t }
      return L("Wat staat er nieuw in mijn \(d.naam)?", "What's new in my \(d.naam)?", "Was ist neu in meinem \(d.naam)?")
    case .eenMailbox:
      if Outlook.herken(t, nu: nu) != nil || MailActies.herken(t, nu: nu) != nil { return t }
      return L("Wat staat er nieuw in mijn inbox?", "What's new in my inbox?", "Was ist neu in meinem Posteingang?")
    case .dienst(.agenda):
      if WerkAgenda.herken(t, nu: nu) != nil { return t }
      return L("Wat heb ik deze week in mijn Outlook-agenda?", "What do I have this week in my Outlook calendar?", "Was habe ich diese Woche in meinem Outlook-Kalender?")
    case .dienst(.todo):
      return Lijstjes.herken(t) ? t : ConnectorDienst.todo.voorbeeld
    case .dienst(.github):
      if CodeWerk.herken(t) { return t }
      if treft(rx(#"\bissues?\b"#), t) { return L("Welke issues zijn aan mij toegewezen?", "Which issues are assigned to me?", "Welche Issues sind mir zugewiesen?") }
      return ConnectorDienst.github.voorbeeld
    case .dienst(.onedrive), .dienst(.dropbox):
      if ConnectorBestanden.herken(t) != nil, treft(d == .dienst(.dropbox) ? naamDropbox : naamOneDrive, t) || !treft(naamDropbox, t) && !treft(naamOneDrive, t) { return t }
      let n = d == .dienst(.dropbox) ? "Dropbox" : "OneDrive"
      let woorden = t.lowercased().components(separatedBy: CharacterSet.letters.union(.decimalDigits).union(CharacterSet(charactersIn: "-")).inverted)
        .filter { $0.count > 1 && !vulwoorden.contains($0) && !treft(naamDropbox, $0) && !treft(naamOneDrive, $0) }
      if woorden.isEmpty { return L("Wat staat er in mijn \(n)?", "What's in my \(n)?", "Was ist in meiner \(n)?") }
      let term = woorden.prefix(3).joined(separator: " ")
      return L("Zoek het bestand \(term) in mijn \(n)", "Find the file \(term) in my \(n)", "Such die Datei \(term) in meiner \(n)")
    case .dienst(.googleAgenda):
      if GoogleAgenda.herken(t, nu: nu) != nil { return t }
      return ConnectorDienst.googleAgenda.voorbeeld
    case .dienst(.googleDrive):
      if GoogleDrive.herken(t) != nil { return t }
      let woorden = t.lowercased().components(separatedBy: CharacterSet.letters.union(.decimalDigits).union(CharacterSet(charactersIn: "-")).inverted)
        .filter { $0.count > 1 && !vulwoorden.contains($0) && !driveVulwoorden.contains($0) && !Herken.tijdwoord($0) }
      if woorden.isEmpty { return L("Wat staat er in mijn Google Drive?", "What's in my Google Drive?", "Was ist in meinem Google Drive?") }
      let term = woorden.prefix(3).joined(separator: " ")
      return L("Zoek \(term) in mijn Google Drive", "Find \(term) in my Google Drive", "Such \(term) in meinem Google Drive")
    case .dienst(.ns), .notities, .pakketten, .muziek, .systeem:
      return t
    }
  }

  /// Wat Melo zegt als de connector verbonden is maar de vraag niet kon lezen: één vraag terug, nooit "dat kan ik niet".
  static func doorvraag(_ d: ConnectorDoel) -> String {
    switch d {
    case .dienst(.ns): L("Van welk station naar welk station wil je? Bijvoorbeeld \"trein van Utrecht naar Amsterdam om 9 uur\".", "From which station to which station? For example \"train from Utrecht to Amsterdam at 9\".", "Von welchem Bahnhof zu welchem? Zum Beispiel \"Zug von Utrecht nach Amsterdam um 9 Uhr\".")
    case .pakketten: L("Plak de trackcode van je pakket, dan houd ik hem bij.", "Paste your package's tracking code and I'll keep track of it.", "Füg die Sendungsnummer deines Pakets ein, dann behalte ich es im Blick.")
    case .notities: L("Wat wil je in je notities zetten? Bijvoorbeeld \"notitie: sleutels liggen bij de buren\".", "What do you want in your notes? For example \"note: keys are with the neighbours\".", "Was soll in deine Notizen? Zum Beispiel \"Notiz: Schlüssel sind bei den Nachbarn\".")
    case .muziek: AppleMuziek.doorvraag
    case .systeem(.agenda): L("Welke dag wil je zien? Bijvoorbeeld \"wat staat er morgen in mijn agenda?\"", "Which day do you want to see? For example \"what's in my calendar tomorrow?\"", "Welchen Tag willst du sehen? Zum Beispiel \"was steht morgen in meinem Kalender?\"")
    case .systeem(let s): L("Wat wil je weten uit \(s.naam)?", "What do you want to know from \(s.naam)?", "Was willst du aus \(s.naam) wissen?")
    case .dienst(let c): L("Wat wil je precies weten uit \(c.naam)? Bijvoorbeeld: \"\(c.voorbeeld)\"", "What exactly do you want to know from \(c.naam)? For example: \"\(c.voorbeeld)\"", "Was genau willst du aus \(c.naam) wissen? Zum Beispiel: \"\(c.voorbeeld)\"")
    case .eenMailbox: L("Wat wil je weten uit je mail? Bijvoorbeeld \"wat is er belangrijk van deze week?\"", "What do you want to know from your email? For example \"what's important this week?\"", "Was willst du aus deiner Mail wissen? Zum Beispiel \"was ist diese Woche wichtig?\"")
    }
  }

  /// De zin bij .koppelEerst, tot de kaart "Koppel <naam>" er is (UI wacht op akkoord van de maker). Geen "dat kan ik niet".
  static func koppelZin(_ d: ConnectorDoel) -> String {
    switch d {
    case .eenMailbox:
      return L("Dat haal ik uit je mail. Koppel Outlook, Gmail of iCloud Mail bij Koppelingen; Melo leest dan rechtstreeks, er gaat niets naar Kamelo.",
               "I'll get that from your email. Connect Outlook, Gmail or iCloud Mail in Connections; Melo then reads it directly, nothing goes to Kamelo.",
               "Das hole ich aus deiner Mail. Verbinde Outlook, Gmail oder iCloud Mail unter Verbindungen; Melo liest dann direkt, nichts geht an Kamelo.")
    case .notities, .pakketten:
      return L("Dat doe ik met \(d.naam). Zet \(d.naam) aan bij Koppelingen, dan pak ik het op.",
               "I do that with \(d.naam). Turn on \(d.naam) in Connections and I'll pick it up.",
               "Das mache ich mit \(d.naam). Schalte \(d.naam) unter Verbindungen ein, dann kümmere ich mich darum.")
    case .systeem(let s):
      if s.stand == .geweigerd {
        return L("Daarvoor kijk ik in \(s.naam). Melo mag daar nu niet in: zet \(s.naam) aan bij Instellingen › Melo, dan kijk ik meteen.",
                 "I'll look in \(s.naam) for that. Melo isn't allowed in right now: turn on \(s.naam) in Settings › Melo and I'll look right away.",
                 "Dafür schaue ich in \(s.naam). Melo darf dort gerade nicht hinein: schalte \(s.naam) unter Einstellungen › Melo ein, dann schaue ich sofort.")
      }
      return L("Daarvoor kijk ik in \(s.naam). Geef Melo toegang, dan kijk ik meteen. Het blijft op je iPhone.",
               "I'll look in \(s.naam) for that. Give Melo access and I'll look right away. It stays on your iPhone.",
               "Dafür schaue ich in \(s.naam). Gib Melo Zugriff, dann schaue ich sofort. Es bleibt auf deinem iPhone.")
    case .muziek:
      return L("Dat zet ik op met Apple Music. Geef Melo toegang tot Apple Music, dan begin ik meteen.",
               "I'll play that with Apple Music. Give Melo access to Apple Music and I'll start right away.",
               "Das spiele ich mit Apple Music. Gib Melo Zugriff auf Apple Music, dann lege ich sofort los.")
    case .dienst:
      return L("Dat haal ik uit \(d.naam). Koppel \(d.naam) bij Koppelingen; Melo haalt het dan rechtstreeks bij \(d.naam) op, er gaat niets naar Kamelo.",
               "I'll get that from \(d.naam). Connect \(d.naam) in Connections; Melo then fetches it straight from \(d.naam), nothing goes to Kamelo.",
               "Das hole ich aus \(d.naam). Verbinde \(d.naam) unter Verbindungen; Melo holt es dann direkt bei \(d.naam), nichts geht an Kamelo.")
    }
  }
}

/// De vraag die wacht op koppelen (17 nov): .koppelEerst zet hem, een geslaagde koppeling van precies die connector neemt
/// hem één keer terug. Hooguit 10 minuten, één vraag tegelijk; daarna is hij weg. Koppelen zelf start nooit vanuit hier.
@MainActor enum KoppelWacht {
  private static var wacht: (doel: ConnectorDoel, vraag: String, tot: Date)?
  static func zet(_ d: ConnectorDoel, _ vraag: String, nu: Date = Date()) { wacht = (d, vraag, nu.addingTimeInterval(600)) }
  /// Na een geslaagde koppeling van `d` (voor "een mailbox": elke mailbox). Eén keer; daarna nil.
  static func neem(na d: ConnectorDoel, nu: Date = Date()) -> String? {
    guard let w = wacht else { return nil }
    let past = w.doel == d || w.doel == .eenMailbox && [.dienst(.outlook), .dienst(.gmail), .dienst(.icloud)].contains(d)
    guard past else { return nil }
    wacht = nil
    return nu <= w.tot ? w.vraag : nil
  }
  static func wis() { wacht = nil }
  /// Alleen als de wachtende vraag bij `d` hoort (Niet nu op de kaart van Dropbox wist geen vraag die op Outlook wacht).
  static func wis(alleen d: ConnectorDoel) { if wacht?.doel == d { wacht = nil } }
  /// Wacht er een vraag op `d` (voor de toets en de kaart).
  static func wachtOp(_ d: ConnectorDoel) -> Bool { wacht?.doel == d }
}
