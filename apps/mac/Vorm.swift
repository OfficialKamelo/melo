// Een invoer die al tijdens het typen laat zien wat het wordt (27 okt 2026: Shapeshift, "would love to add this for
// melo as well"; idee van github.com/anishfn/shapeshift, MIT, hier opnieuw gebouwd in SwiftUI, geen code overgenomen).
// "etentje met priya vrijdag 20:00 bij noma" wordt al tijdens het typen een kaart Afspraak met dag, tijd, plek en persoon.
// Het herkennen doen regels in deze code, zonder model en zonder netwerk: dag en tijd rekent Plannen uit (dag, tijd), een
// som Rekenen. Wat geen kaart wordt, gaat gewoon naar Melo.
// Vier soorten die Melo nu kan afmaken: afspraak (Agenda), herinnering en lijst (Herinneringen), som (Rekenen).
// VormHerhaling (27 okt): "elke maandag 9:00 sport" wordt een afspraak die terugkomt; "elke ochtend vat mijn mail samen" blijft
// een taak voor Melo. Botsing: staat er op die tijd al iets in je agenda, dan zegt de kaart dat. Alleen als Melo je agenda al
// mag lezen; tijdens het typen vraagt de app nooit om toegang.
// Toetsen: ↩ zet een zekere kaart erin, Esc maakt leeg, Tab zet een vage kaart vast, "/" toont de soorten.
// Sinds 27 okt avond gewoon in de app, ook voor wat het model inplant (PlanKaart) en als klaar-kaart in het gesprek
// (KlaarKaart), zoals Sana ("dit is hoe dit ook op personal scale moet werken").
// Hetzelfde bestand in Melo voor iPhone (App/Vorm.swift) en Melo voor Mac (Vorm.swift): pas ze samen aan.
// Toets: sh toets-vorm.sh (in beide repo's).
import SwiftUI
import EventKit

enum VormSoort: String, CaseIterable, Sendable {
  case afspraak, herinnering, lijst, som

  var naam: String {
    switch self {
    case .afspraak: rekenTekst("Afspraak", "Event", "Termin")
    case .herinnering: rekenTekst("Herinnering", "Reminder", "Erinnerung")
    case .lijst: rekenTekst("Lijst", "List", "Liste")
    case .som: rekenTekst("Som", "Sum", "Rechnung")
    }
  }
  var icoon: String {
    switch self {
    case .afspraak: "calendar"
    case .herinnering: "bell"
    case .lijst: "checklist"
    case .som: "plus.forwardslash.minus"
    }
  }
  /// Waar het heen gaat, naast de soort: "Afspraak · Agenda".
  var waar: String {
    switch self {
    case .afspraak: rekenTekst("Agenda", "Calendar", "Kalender")
    case .herinnering, .lijst: rekenTekst("Herinneringen", "Reminders", "Erinnerungen")
    case .som: rekenTekst("de chat", "the chat", "den Chat")
    }
  }
  /// De knop: kort, zoals "Zet erin" op de plankaart.
  var knop: String {
    self == .som ? rekenTekst("In de chat", "Add to chat", "In den Chat") : rekenTekst("Zet erin", "Add", "Eintragen")
  }
  /// Een voorbeeld per soort, voor "/".
  var voorbeeld: String {
    switch self {
    case .afspraak: rekenTekst("etentje met Priya vrijdag 20:00 bij Noma", "dinner with Priya friday 8pm at Noma", "Abendessen mit Priya Freitag 20 Uhr im Noma")
    case .herinnering: rekenTekst("herinner me morgen om 9 de huur te betalen", "remind me to pay rent tomorrow at 9", "erinnere mich morgen um 9 an die Miete")
    case .lijst: rekenTekst("boodschappen: melk, eieren, brood en koffie", "groceries: milk, eggs, bread and coffee", "Einkaufen: Milch, Eier, Brot und Kaffee")
    case .som: rekenTekst("18% van 3450", "18% of 3450", "18% von 3450")
    }
  }
}

/// Wat de invoer wordt. Alleen wat de gebruiker zelf typte; niets verzonnen.
struct Vorm: Equatable {
  var soort: VormSoort
  /// Afspraak en herinnering: wat het is ("Etentje"). Lijst: de naam ("Boodschappen"). Som: de som zoals getypt.
  var titel = ""
  /// De dag (begin van de dag), als die genoemd is of uit de tijd volgt.
  var dag: Date?
  /// Dag en tijd. Nil: geen tijd (een herinnering voor de hele dag).
  var begin: Date?
  /// De tijd is niet genoemd maar volgt uit de soort ("lunch" 12:30); de kaart laat dat zien.
  var tijdGeraden = false
  var minuten = 60
  var plek = ""
  var personen: [String] = []
  /// "met", "with" of "mit", zoals getypt: de afspraak heet "Etentje met Priya".
  var verbinder = ""
  var items: [String] = []
  /// Som: de uitkomst ("621"); bij een vergelijking de oplossing ("x = 5").
  var uitkomst = ""
  /// Vaag: de kaart is een voorbeeld; ↩ vraagt het dan gewoon aan Melo. Tab of een tik zet hem vast.
  var zeker = true
  /// Komt terug ("elke maandag"). `dag` is dan de eerste keer.
  var herhaling: VormHerhaling?
  /// Wat er op die tijd al in je agenda staat ("Padel, 19:30–21:00"); leeg als er niets botst of Melo niet mag kijken.
  var botsing = ""
  /// De agenda waar een afspraak in komt (AgendaKiezer, 5 nov). Nil: de standaard, of Melo mag je agenda's niet lezen.
  var agenda: AgendaKiezer.Agenda? = nil

  /// Zo komt het in Agenda of Herinneringen.
  var opslagTitel: String {
    guard !personen.isEmpty else { return titel }
    return titel + " " + verbinder + " " + Vormen.namen(personen)
  }
}

/// Hoe vaak het terugkomt. Weekdagen zoals Calendar en EventKit: 1 = zondag, 2 = maandag … 7 = zaterdag.
struct VormHerhaling: Equatable, Sendable {
  enum Elke: Sendable { case dag, week, maand, jaar }
  var elke: Elke
  /// 2: om de week.
  var om = 1
  /// Leeg: op de dag van de eerste keer.
  var weekdagen: [Int] = []
  /// "elke maand op de 1e".
  var dagVanMaand: Int?

  static let werkdagen = [2, 3, 4, 5, 6]

  /// Voor op de kaart: "Elke maandag", "Om de week op vrijdag", "Elke maand op de 3e".
  func tekst(_ eerste: Date) -> String {
    let k = Calendar.current
    let f = DateFormatter(); f.locale = Vormen.locale
    let namen = (weekdagen.isEmpty ? [k.component(.weekday, from: eerste)] : weekdagen).map { f.weekdaySymbols[$0 - 1] }
    let dagen = Vormen.namen(namen)
    switch elke {
    case .dag:
      return om == 1 ? rekenTekst("Elke dag", "Every day", "Jeden Tag") : rekenTekst("Om de dag", "Every other day", "Jeden zweiten Tag")
    case .week where weekdagen == Self.werkdagen:
      return rekenTekst("Elke werkdag", "Every weekday", "Jeden Werktag")
    case .week:
      return om == 1 ? rekenTekst("Elke \(dagen)", "Every \(dagen)", "Jeden \(dagen)")
                     : rekenTekst("Om de week op \(dagen)", "Every other \(dagen)", "Jeden zweiten \(dagen)")
    case .maand:
      let d = dagVanMaand ?? k.component(.day, from: eerste)
      let st = d % 10 == 1 && d != 11 ? "st" : d % 10 == 2 && d != 12 ? "nd" : d % 10 == 3 && d != 13 ? "rd" : "th"
      if MeloTaal.nu == .en { return "Monthly on the \(d)\(st)" }
      return rekenTekst("Elke maand op de \(d)e", "Monthly on day \(d)", "Monatlich am \(d).")
    case .jaar:
      f.setLocalizedDateFormatFromTemplate("dMMM")
      return rekenTekst("Elk jaar op ", "Every year on ", "Jährlich am ") + f.string(from: eerste)
    }
  }
}

/// Een afspraak die al in je agenda staat.
struct BezetBlok: Equatable, Sendable {
  let titel: String
  let begin: Date
  let eind: Date
}

enum Vormen {
  // MARK: herkennen

  /// De kaart bij deze invoer, of nil (dan is het een gewone vraag aan Melo).
  static func herken(_ invoer: String, nu: Date = Date()) -> Vorm? {
    let invoer = datumSpatie(invoer)   // "28november" → "28 november" (TestFlight 58, 18 nov)
    // In de taal van wat je typt, zoals Chat.send (16 nov, hele markt): een Franse afspraak op een Nederlandse Mac. Niet voor
    // nl, en en de: die kent de kaart zonder omzetten, en de uitkomst blijft dan in de taal van het apparaat (toets-vorm).
    if MeloTaal.vraag == nil, let taal = MeloTaal.van(invoer), taal != MeloTaal.toestel, ![.nl, .en, .de].contains(taal) {
      return MeloTaal.$vraag.withValue(taal) { herken(invoer, nu: nu) }
    }
    guard var v = herkenZin(invoer, nu: nu) else { return nil }
    if v.soort != .som { v.titel = Herkenning.terug(v.titel); v.verbinder = Herkenning.terug(v.verbinder) }
    return v
  }

  static func herkenZin(_ invoer: String, nu: Date) -> Vorm? {
    // In een taal naast nl, en, de: eerst de vaste woorden naar Engels (Herkenning in Talen.swift, 27 okt).
    let t = Herkenning.naarEngels(invoer.trimmingCharacters(in: .whitespacesAndNewlines))
    guard t.count >= 3, t.count <= 160, !t.contains("\n"), !t.hasPrefix("/") else { return nil }
    if let s = som(t) { return s }
    let k = t.lowercased()
    if treft(verwijzing, k) || treft(meerDagen, k) { return nil }
    // Een mededeling ("Noor is op 14 maart jarig") is geen opdracht: dat werd een zekere afspraak "Noor is jarig" om 9:00
    // (dagtoets 29 okt, R30). Zonder opdrachtwoord is dat voor Melo.
    if treft(mededeling, k) && !treft(opdrachtWoord, k) && !treft(herinnerVoor, k) { return nil }
    // Een vraag ("wanneer heb ik tijd?") is voor Melo.
    // "kun je tandarts morgen om 10 in mijn agenda zetten?" is geen vraag maar een opdracht (27 okt: "hz doet die het
    // niet als ik gwn iets typ van zet het in mijn agenda"). Het beleefde begin eraf, dan verder als opdracht.
    if let m = beleefd.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), let r = Range(m.range, in: t) {
      let rest = String(t[r.upperBound...]).trimmingCharacters(in: CharacterSet(charactersIn: " ?"))
      if treft(opdrachtWoord, rest.lowercased()) { return herkenZin(rest, nu: nu) }
    }
    // "ik moet de rekening van de tandarts van 89 euro voor 15 november betalen": met een dag is dat een herinnering (proef
    // 28 okt: Melo bood een afspraak aan). Zonder dag ("ik moet nadenken") blijft het een gewone zin voor Melo.
    if let m = ikMoet.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), let r = Range(m.range, in: t) {
      let rest = String(t[r.upperBound...]).trimmingCharacters(in: .whitespaces)
      if dagEnTijd(rest, nu: nu).dag != nil, let v = plan("herinner me " + rest, nu: nu, maxWoorden: 10) { return v }
    }
    if k.hasSuffix("?") || treft(vraagWoord, k) { return nil }
    // Iets veranderen wat er al staat ("maak het 21:00", "nee, maak er 14:00 van", "verzet de tandarts naar 15:00") is geen
    // nieuwe afspraak: dat werd een afspraak "Maak" of "Verzet de tandarts van naar" (praktijktoets 29 okt). Dat is voor Melo.
    if treft(wijzig, k) { return nil }
    // Iets wat terugkomt: een afspraak of herinnering met een herhaling ("elke maandag 9:00 sport"). Wat Melo dan zelf moet
    // doen ("elke ochtend vat mijn mail samen") is een taak (Taken), en wat geen herhaling wordt ook.
    if treft(terugkerend, k) || treft(meervoudDag, k) {
      if treft(meloDoet, k) { return nil }
      guard let v = plan(t, nu: nu), v.herhaling != nil else { return nil }
      return v
    }
    if let l = lijst(t, nu: nu) { return l }
    return plan(t, nu: nu)
  }

  static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }
  static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }

  /// "kun je", "wil je", "can you", "kannst du" (met "even", "please", "bitte"): beleefd begin van een opdracht.
  static let beleefd = rx("^(?:kun je|kan je|kun jij|kan jij|kunt u|wil je|wil jij|wilt u|zou je|zou jij|zou u|can you|could you|would you|will you|please|kannst du|könntest du|würdest du|kannst du mir|bitte)(?:\\s+(?:even|eens|alsjeblieft|graag|please|bitte|mal|mir))*\\s+")
  /// Alleen een opdracht voor de kaart: iets met de agenda, een afspraak, plannen of herinneren.
  static let opdrachtWoord = rx("(agenda|kalender|calendar|afspraak|appointment|termin|inplannen|plan|herinner|remind|erinner|^zet|^add|^put|^trag|^maak|^make|^schedule|^book)")
  static let wijzig = rx("^(?:(?:nee|nope|no|nein|toch|liever|oh|oké|ok|okay)[,.!]?\\s+)*(?:maak (?:het|er|dat|die|m|hem|'m|ze)|doe (?:maar|het|dan)|verzet|verplaats|verschuif|schuif|verander|wijzig|pas (?:het|dat|die|de|hem)\\b|zet (?:het|dat|die|hem|ze) (?:op|naar|om)|het moet|het wordt|niet om|change|move|reschedule|make it|push|mach (?:es|das|ihn)|verschieb|verleg|änder)(?!\\p{L})")
  static let vraagWoord = rx("^(wat|wie|waar|wanneer|waarom|hoe|welke?|kun|kan|kunt|mag|moet ik|is|zijn|heb|hebben|what|who|where|when|why|how|which|can|could|should|would|is|are|do|does|did|will|was|wer|wo|wann|warum|wie|welche[rs]?|kannst|kann|soll|ist|hast|habe|gibt)(?!\\p{L})")
  static let terugkerend = rx("(?<!\\p{L})(elke|iedere|elk|ieder|every|each|jeden|jede|jedes|dagelijks|wekelijks|maandelijks|jaarlijks|daily|weekly|monthly|yearly|annually|täglich|wöchentlich|monatlich|jährlich|doordeweeks|werktags)(?!\\p{L})")
  /// Werk voor Melo zelf, geen afspraak: samenvatten, zoeken, je dag klaarzetten.
  static let meloDoet = rx("(?<!\\p{L})(vat|samenvat|samenvatting|klaarzetten|klaar zetten|zet .{0,20}klaar|zoek|opzoeken|kijk|controleer|check|stuur me|laat me weten|houd bij|hou bij|bijhouden|overzicht|mijn dag|mijn mail|mijn inbox|summari[sz]e|summary|search|look up|find|tell me|send me|keep track|brief me|prepare my|my day|my email|my inbox|fass|zusammenfass|such|prüf|schau|sag mir|schick mir|überblick|meinen tag|meine mails)")

  // MARK: som

  static let somVoor = rx("^(hoeveel is|hoeveel bedraagt|wat is|wat's|reken uit:?|bereken|what is|what's|whats|how much is|calculate|was ist|wie ?viel ist|wie ?viel sind|rechne|berechne)\\s+")
  /// "15% fooi op € 84,60", "15 % Trinkgeld auf 64,20 €", "21% btw over 100": een percentage van een bedrag. Ging naar het
  /// model, dat de vraag herhaalde of "1269" gaf (dagtoets 29 okt, K18 en R27).
  static let procent = rx("^(\\d{1,3}(?:[.,]\\d{1,2})?)\\s*%\\s*(?:(fooi|tip|trinkgeld)\\s+|(?:korting|btw|discount|vat|rabatt|mwst)\\s+)?(?:op|van|over|of|on|auf|von)\\s+[€$£]?\\s*([\\d.,]+)\\s*(?:euro|eur|€)?$")
  // "eerlijk", "drie", "tot op de cent" (dagtoets 29 okt, R09: "Verdeel € 66,50 eerlijk over drie personen, tot op de cent"
  // ging naar het model, dat 3 × € 22,17 gaf: samen € 66,51).
  static let verdeel = rx("^(?:verdeel|deel|split|divide|teile?|verteile?)\\s+[€$£]?\\s*([\\d.,]+)\\s*(?:euro|eur|€)?\\s+(?:(?:eerlijk|gelijk|evenly|equally|fairly|gerecht|gleichmäßig)\\s+)?(?:over|tussen|door|between|among|by|in|durch|unter|auf)\\s+(\\d{1,3}|twee|drie|vier|vijf|zes|zeven|acht|negen|tien|two|three|four|five|six|seven|eight|nine|ten|zwei|drei|fünf|sechs|sieben|neun|zehn)(?:\\s+\\p{L}+)?(?:,?\\s+(?:tot op de cent|precies|to the cent|exactly|auf den cent( genau)?))?$")
  static let telwoord: [String: Double] = ["twee": 2, "drie": 3, "vier": 4, "vijf": 5, "zes": 6, "zeven": 7, "acht": 8, "negen": 9, "tien": 10,
    "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10,
    "zwei": 2, "drei": 3, "fünf": 5, "sechs": 6, "sieben": 7, "neun": 9, "zehn": 10]
  /// Geld eerlijk in centen: "€ 14,10 per persoon", of bij een rest "2 × € 22,17 en 1 × € 22,16" (samen weer het bedrag).
  static func verdeeldGeld(_ bedrag: Double, over n: Int) -> String {
    let c = Int((bedrag * 100).rounded()), q = c / n, r = c % n
    if r == 0 { return euro(Double(q) / 100) + rekenTekst(" per persoon", " each", " pro Person") }
    return "\(r) × " + euro(Double(q + 1) / 100) + rekenTekst(" en ", " and ", " und ") + "\(n - r) × " + euro(Double(q) / 100)
  }
  static let alleenDatum = rx("^\\d{1,2}[-/.]\\d{1,2}(?:[-/.]\\d{2,4})?$")
  static let alleenTijd = rx("^\\d{1,2}[:.]\\d{2}$")
  /// Een telefoonnummer of iets met alleen streepjes ("06-12345678"): geen som.
  static let nummer = rx("^\\+?[\\d\\s-]{7,}$")
  /// Een bedrag op de cent: "€ 14,10" (Engels "€14.10").
  static func euro(_ v: Double) -> String {
    let c = Int((v * 100).rounded()), en = MeloTaal.nu == .en
    return (c < 0 ? "−" : "") + (en ? "€" : "€ ") + String(abs(c) / 100) + (en ? "." : ",") + String(format: "%02d", abs(c) % 100)
  }

  static func som(_ t: String) -> Vorm? {
    var s = t.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: " ?="))
    let metVraag = treft(somVoor, s)
    s = somVoor.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: "")
    // "verdeel 84 over 3": 28 per persoon.
    if let m = verdeel.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)),
       let a = Range(m.range(at: 1), in: s), let b = Range(m.range(at: 2), in: s),
       let bedrag = Rekenen.Ontleder.leesGetal(String(s[a])), let n = Double(s[b]) ?? telwoord[String(s[b])], n > 0 {
      // Geld in centen: "€ 14,10 per persoon", niet "14,1" (review 29 okt).
      let geld = s.contains("€") || s.range(of: #"\beur(o|o's|os)?\b"#, options: .regularExpression) != nil
      return Vorm(soort: .som, titel: t, uitkomst: geld ? verdeeldGeld(bedrag, over: Int(n)) : Rekenen.getal(bedrag / n) + rekenTekst(" per persoon", " each", " pro Person"))
    }
    if let m = procent.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)),
       let a = Range(m.range(at: 1), in: s), let b = Range(m.range(at: 3), in: s),
       let p = Rekenen.Ontleder.leesGetal(String(s[a])), let bedrag = Rekenen.Ontleder.leesGetal(String(s[b])) {
      let geld = s.contains("€") || s.range(of: #"\beur(o|o's|os)?\b"#, options: .regularExpression) != nil
      let deel = (bedrag * p / 100 * 100).rounded() / 100
      var uit = geld ? euro(deel) : Rekenen.getal(deel)
      if m.range(at: 2).location != NSNotFound, geld { uit += rekenTekst(" fooi, samen ", " tip, total ", " Trinkgeld, zusammen ") + euro(bedrag + deel) }
      return Vorm(soort: .som, titel: t, uitkomst: uit)
    }
    guard Rekenen.heeftGetal(s), !s.contains("\n") else { return nil }
    if !metVraag && (treft(alleenDatum, s) || treft(alleenTijd, s) || treft(nummer, s)) { return nil }
    let n = Rekenen.normaal(" " + s + " ")
    // Alleen rekentekens, getallen en rekenwoorden; één onbekende mag alleen met "=".
    let woorden = ["sqrt", "sin", "cos", "tan", "log", "ln", "abs", "pi"]
    var rest = n
    for w in woorden { rest = rest.replacingOccurrences(of: w, with: " ") }
    let tekens = CharacterSet(charactersIn: "0123456789 +-*/^().,%!=²³⁴√π")
    let metX = rest.contains("x") && rest.contains("=")
    if metX { rest = rest.replacingOccurrences(of: "x", with: " ") }
    guard rest.unicodeScalars.allSatisfy(tekens.contains) else { return nil }
    // Er moet iets te rekenen zijn: een teken tussen getallen. "-" alleen met spaties eromheen (geen datum of nummer).
    let kaal = rest.replacingOccurrences(of: " - ", with: " + ")
    guard kaal.contains(where: { "+*/^%!²³⁴√=".contains($0) }) || woorden.contains(where: n.contains) else { return nil }
    if metX {
      let uit = Rekenen.reken(s)
      guard uit.contains("x ="), let laatste = uit.split(separator: "\n").last else { return nil }
      return Vorm(soort: .som, titel: t, uitkomst: String(laatste).replacingOccurrences(of: "*", with: ""))
    }
    guard let e = try? Rekenen.Ontleder.ontleed(n), e.namen.isEmpty else { return nil }
    let v = e.f(0)
    guard v.isFinite else { return nil }
    return Vorm(soort: .som, titel: t, uitkomst: Rekenen.getal(v, breuk: s.contains("/")))
  }

  // MARK: lijst

  static let lijstKop = rx("^(boodschappen(?:lijst(?:je)?)?|lijst(?:je)?|to ?do(?:'s)?|groceries|grocery list|shopping(?: list)?|list|einkaufen|einkaufsliste|liste|packliste|paklijst(?:je)?|packing list)\\s*[:\\-]\\s*(.+)$")
  static let koopWerkwoord = rx("^(koop|kopen|haal|halen|buy|get|pick up|kauf|kaufe|kaufen|hol|hole|besorg|besorge|besorgen)\\s+(.+)$")
  static let metIemand = rx("(?<!\\p{L})(met|with|mit)\\s")
  static let scheiding = rx("\\s*(?:,|;|&|\\+|(?<!\\p{L})(?:en|and|und|plus)(?!\\p{L}))\\s*")

  static func lijst(_ invoer: String, nu: Date) -> Vorm? {
    // Eerst de dag eruit ("boodschappen morgen: …"), dan de kop.
    let dt = dagEnTijd(invoer, nu: nu)
    let t = dt.rest.replacingOccurrences(of: "\\s+:", with: ":", options: .regularExpression)
    let r = NSRange(t.startIndex..., in: t)
    var titel = rekenTekst("Lijst", "List", "Liste"), rest = t, kop = false, koop = false
    if let m = lijstKop.firstMatch(in: t, range: r), let a = Range(m.range(at: 1), in: t), let b = Range(m.range(at: 2), in: t) {
      titel = hoofdletter(String(t[a])); rest = String(t[b]); kop = true
      // Andere talen (Herkenning): de kop is daar al naar Engels gezet; de titel in de taal van Melo.
      if Herkenning.lijsten[MeloTaal.nu] != nil {
        titel = t[a].lowercased().hasPrefix("list") ? rekenTekst("Lijst", "List", "Liste") : rekenTekst("Boodschappen", "Shopping", "Einkaufen")
      }
    } else if let m = koopWerkwoord.firstMatch(in: t, range: r), let a = Range(m.range(at: 1), in: t), let b = Range(m.range(at: 2), in: t) {
      let w = t[a].lowercased()
      titel = ["koop", "kopen", "haal", "halen"].contains(w) ? "Boodschappen" : ["buy", "get", "pick up"].contains(w) ? "Shopping" : "Einkaufen"
      if Herkenning.lijsten[MeloTaal.nu] != nil { titel = rekenTekst("Boodschappen", "Shopping", "Einkaufen") }
      rest = String(t[b]); koop = true
    }
    let items = scheiding.stringByReplacingMatches(in: rest, range: NSRange(rest.startIndex..., in: rest), withTemplate: "\u{1F}")
      .split(separator: "\u{1F}").map { $0.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)) }.filter { !$0.isEmpty }
    // Elk ding kort (hooguit 4 woorden): anders is het een zin met komma's, geen lijst.
    guard items.count >= 2, items.allSatisfy({ $0.split(separator: " ").count <= 4 && $0.count <= 32 }) else { return nil }
    let komma = t.contains(",") || t.contains(";")
    // Zonder kop: met een tijd of "met Anna, Tom en Noor" is het een afspraak, geen lijst.
    if !kop && !koop && (dt.uur != nil || treft(metIemand, t)) { return nil }
    guard kop || koop || (items.count >= 3 && komma) else { return nil }
    return Vorm(soort: .lijst, titel: titel, dag: dt.dag, items: items.map(hoofdletter), zeker: kop || items.count >= 3)
  }

  // MARK: afspraak en herinnering

  static let herinnerVoor = rx("^(herinner (?:me|mij|ons)(?: eraan)?(?: aan| om| dat| te)?|remind me(?: to| about| that| of)?|erinnere? (?:mich|uns)(?: daran)?(?: an| zu| dass)?|niet vergeten:?|vergeet niet(?: om| te)?|don'?t forget(?: to)?|nicht vergessen:?|to ?do:?|taak:?|task:?|aufgabe:?)\\s+")
  static let taakWerkwoord = rx("^(bel|bellen|betaal|betalen|stuur|sturen|regel|regelen|mail|mailen|app|appen|breng|brengen|zeg op|opzeggen|verleng|verlengen|call|pay|send|email|e-mail|text|renew|cancel|return|ruf|rufe|anrufen|zahl|zahle|bezahle?n?|schick|schicke|kündige?n?|verlängere?n?)(?!\\p{L})")
  static let planVoor = rx("^(?:zet|put|add|trag|trage)\\s+(?:in|op|to|into|in den|in meinen?)\\s+(?:mijn|m'n|de|my|the|meinen?|den)\\s+(?:agenda|kalender|calendar)\\s*:?\\s*|^(?:maak|make|set up|plan|plane|book)\\s+(?:een |an? |einen )?(?:afspraak|appointment|termin)\\s+(?:met|bij|voor|with|at|for|mit|bei|für)?\\s*|^(?:een |an? )?(?:afspraak|appointment)\\s+(?:maken|inplannen|plannen|make|book)\\s+(?:met|bij|voor|with|at|for)?\\s*|^(?:plan|schedule|book|zet|add|put|plane|trag|trage)\\s+(?:een |an? |ein(?:en)? )?(?:afspraak|appointment|termin)?\\s*(?:in\\s+)?|^(?:afspraak|appointment|termin|event)\\s*:\\s*")
  static let agendaAchter = rx("\\s*(?:(?:in|op|to|on|into|in den|in meinen?|zu)\\s+(?:mijn|m'n|de|my|the|meinen?|den|meine)\\s+(?:agenda|kalender|calendar|herinneringen|reminders|erinnerungen)(?:\\s+(?:zetten|plaatsen|toevoegen|zet|put|add|eintragen|ein))?|inplannen|plannen|eintragen|einplanen|einträgen)\\s*[?.!]?\\s*$")

  // MARK: herhaling

  static let dagNaam = "(maandag|dinsdag|woensdag|donderdag|vrijdag|zaterdag|zondag|monday|tuesday|wednesday|thursday|friday|saturday|sunday|montag|dienstag|mittwoch|donnerstag|freitag|samstag|sonntag)"
  static let weekdag: [String: Int] = ["zondag": 1, "maandag": 2, "dinsdag": 3, "woensdag": 4, "donderdag": 5, "vrijdag": 6, "zaterdag": 7,
                                       "sunday": 1, "monday": 2, "tuesday": 3, "wednesday": 4, "thursday": 5, "friday": 6, "saturday": 7,
                                       "sonntag": 1, "montag": 2, "dienstag": 3, "mittwoch": 4, "donnerstag": 5, "freitag": 6, "samstag": 7]
  static let elkeWoord = "(?:elke|iedere|elk|ieder|every|each|jeden|jede|jedes)"
  /// "maandags", "mondays", "montags", "om de week": ook herhaling, zonder "elke".
  static let meervoudDag = rx("(?<!\\p{L})(?:(?:maan|dins|woens|donder|vrij|zater|zon)dags|(?:mon|tues|wednes|thurs|fri|satur|sun)days|(?:mon|diens|donners|frei|sams|sonn)tags|mittwochs|om de (?:dag|week|2 weken|twee weken|" + String(dagNaam.dropFirst().dropLast()) + "))(?!\\p{L})")
  static let herhaalOm = rx("(?<!\\p{L})(?:om de|every other|every second|jeden zweiten|jede zweite|alle (?:2|zwei))\\s+" + dagNaam + "(?!\\p{L})")
  static let herhaalTweeWeken = rx("(?<!\\p{L})(?:om de (?:week|2 weken|twee weken)|elke (?:2|twee) weken|every (?:other|2|two|second) weeks?|alle (?:2|zwei) wochen|jede zweite woche)(?:\\s+(?:op|on|am)\\s+" + dagNaam + ")?(?!\\p{L})")
  static let herhaalDagen = rx("(?<!\\p{L})" + elkeWoord + "\\s+" + dagNaam + "((?:\\s*(?:,|en|and|und|&)\\s*" + dagNaam + ")*)(?!\\p{L})")
  static let herhaalMeervoud = rx("(?<!\\p{L})(?:op\\s+|on\\s+|am\\s+)?((?:maan|dins|woens|donder|vrij|zater|zon)dag|(?:mon|tues|wednes|thurs|fri|satur|sun)day|(?:mon|diens|donners|frei|sams|sonn)tag|mittwoch)s(?!\\p{L})")
  static let herhaalWerkdag = rx("(?<!\\p{L})(?:" + elkeWoord + "\\s+(?:werkdag|weekdag|doordeweekse dag|weekday|werktag)|doordeweeks|on weekdays|werktags)(?!\\p{L})")
  static let herhaalDagdeel = rx("(?<!\\p{L})" + elkeWoord + "\\s+(ochtend|morgen|middag|avond|nacht|morning|afternoon|evening|night|vormittag|nachmittag|abend)(?!\\p{L})")
  static let herhaalDag = rx("(?<!\\p{L})(?:" + elkeWoord + "\\s+(?:dag|day|tag)|dagelijks|daily|täglich)(?!\\p{L})|(?<!\\p{L})om de dag(?!\\p{L})")
  static let herhaalWeek = rx("(?<!\\p{L})(?:" + elkeWoord + "\\s+(?:week|woche)|wekelijks|weekly|wöchentlich)(?!\\p{L})")
  static let herhaalMaand = rx("(?<!\\p{L})(?:" + elkeWoord + "\\s+(?:maand|month|monat)|maandelijks|monthly|monatlich)(?:\\s+(?:op de|on the|am)\\s+(\\d{1,2})(?:e|ste|de|st|nd|rd|th|\\.)?)?(?!\\p{L})")
  static let herhaalJaar = rx("(?<!\\p{L})(?:" + elkeWoord + "\\s+(?:jaar|year|jahr)|jaarlijks|yearly|annually|jährlich)(?!\\p{L})")

  /// De herhaling uit de tekst, en de tekst zonder die woorden. "elke avond" laat "'s avonds" staan voor de tijd.
  static func herhaling(_ invoer: String) -> (VormHerhaling?, String) {
    var s = invoer
    func eerste(_ r: NSRegularExpression) -> NSTextCheckingResult? { r.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) }
    func groep(_ m: NSTextCheckingResult, _ i: Int) -> String? { Range(m.range(at: i), in: s).map { s[$0].lowercased() } }
    func vervang(_ m: NSTextCheckingResult, _ door: String = " ") { if let r = Range(m.range, in: s) { s.replaceSubrange(r, with: door) } }
    var h: VormHerhaling?
    if let m = eerste(herhaalOm), let d = groep(m, 1).flatMap({ weekdag[$0] }) {
      h = VormHerhaling(elke: .week, om: 2, weekdagen: [d]); vervang(m)
    } else if let m = eerste(herhaalTweeWeken) {
      h = VormHerhaling(elke: .week, om: 2, weekdagen: groep(m, 1).flatMap { weekdag[$0] }.map { [$0] } ?? []); vervang(m)
    } else if let m = eerste(herhaalWerkdag) {
      h = VormHerhaling(elke: .week, weekdagen: VormHerhaling.werkdagen); vervang(m)
    } else if let m = eerste(herhaalDagen), let d = groep(m, 1).flatMap({ weekdag[$0] }) {
      var dagen = [d]
      if let rest = groep(m, 2) {
        for w in rest.split(whereSeparator: { !$0.isLetter }) { if let n = weekdag[String(w)], !dagen.contains(n) { dagen.append(n) } }
      }
      h = VormHerhaling(elke: .week, weekdagen: dagen.sorted { ($0 + 5) % 7 < ($1 + 5) % 7 }); vervang(m)
    } else if let m = eerste(herhaalMeervoud), let d = groep(m, 1).flatMap({ weekdag[$0] }) {
      h = VormHerhaling(elke: .week, weekdagen: [d]); vervang(m)
    } else if let m = eerste(herhaalDagdeel), let w = groep(m, 1) {
      // De tijd van de dag blijft, als woord dat dagEnTijd begrijpt en daarna weghaalt.
      let ochtend = ["ochtend", "morgen", "morning", "vormittag"].contains(w)
      h = VormHerhaling(elke: .dag); vervang(m, ochtend ? " 's ochtends " : " 's avonds ")
    } else if let m = eerste(herhaalDag) {
      h = VormHerhaling(elke: .dag, om: s[Range(m.range, in: s)!].lowercased().hasPrefix("om de") ? 2 : 1); vervang(m)
    } else if let m = eerste(herhaalWeek) {
      h = VormHerhaling(elke: .week); vervang(m)
    } else if let m = eerste(herhaalMaand) {
      let d = groep(m, 1).flatMap(Int.init).flatMap { (1...31).contains($0) ? $0 : nil }
      h = VormHerhaling(elke: .maand, dagVanMaand: d); vervang(m)
    } else if let m = eerste(herhaalJaar) {
      h = VormHerhaling(elke: .jaar); vervang(m)
    }
    return (h, s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces))
  }

  /// De eerste keer bij vaste weekdagen of een dag van de maand: vandaag alleen als de tijd nog komt.
  static func eersteDag(_ h: VormHerhaling, uur: (Int, Int)?, nu: Date) -> Date? {
    let k = Calendar.current, vandaag = k.startOfDay(for: nu)
    guard !h.weekdagen.isEmpty || h.dagVanMaand != nil else { return nil }
    for i in 0..<400 {
      guard let d = k.date(byAdding: .day, value: i, to: vandaag) else { continue }
      if i == 0 {
        guard let (u, m) = uur, let b = k.date(bySettingHour: u, minute: m, second: 0, of: d), b > nu else { continue }
      }
      if h.weekdagen.isEmpty ? k.component(.day, from: d) == h.dagVanMaand : h.weekdagen.contains(k.component(.weekday, from: d)) { return d }
    }
    return nil
  }

  static let ikMoet = rx("^(?:ik moet|ik moet nog|i need to|i have to|i must|ich muss)\\s+")
  /// "… 89 euro voor betalen" na het weghalen van de datum: het losse "voor" eruit.
  static let losVoorWerkwoord = rx("\\s+(?:voor|vóór|uiterlijk|before|by|bis|spätestens)(?=\\s+\\p{L}+$)")
  /// Een titel die niets zegt: dan heet de afspraak naar de plek.
  static let algemeen = rx("^(?:een |an? |ein(?:en)? )?(?:afspraak|appointment|termin|meeting)$")
  static let ikZin = rx("^(ik|i|ich|we|wij|wir|je|jij|du|you)(?!\\p{L})")
  /// Een dag die naar iets eerder in het gesprek wijst ("de dag ervoor", "daarna", "die dag"). Die dag kent de kaart niet; dat
  /// is voor Melo, die de brief of afspraak wel kent (dagtoets 29 okt, K06: "herinner me de dag ervoor om 9 uur" na een
  /// rekening met termijn 1 december werd een zekere kaart voor morgen 9:00, en ↩ zette hem meteen in Herinneringen).
  static let verwijzing = rx("(?<!\\p{L})(?:(?:de|een|\\d+|twee|drie) (?:dag|dagen|week|weken|uur) (?:ervoor|erna|daarvoor|daarna|eerder|later|van tevoren)|daarvoor|daarna|ervoor|erna|die dag|diezelfde dag|dezelfde dag|the day before(?!\\s+yesterday)|the day after(?!\\s+tomorrow)|that day|the same day|before that|after that|am tag davor|am tag danach|an dem tag|am selben tag|davor|danach)(?!\\p{L})")
  static let mededeling = rx("(?<!\\p{L})(?:is|zijn|was|waren|ben|bent|heeft|hebben|had|hadden|wordt|are|were|has|have|ist|sind|hat|war|waren)(?!\\p{L})")
  /// Meer dagen of de hele dag ("vakantie 9 tot en met 16 april als hele dagen"). Dat kan de kaart niet: het werd een zekere
  /// afspraak van een uur, "Vakantie 9 tot met 2027 Als Hele Dagen" op 16 april 9:00 (dagtoets 29 okt, K10). Dat is voor Melo.
  static let meerDagen = rx("(?<![\\d:.])\\d{1,2}\\.?\\s*(?:tot en met|t/m|tm|tot|through|thru|until|to|bis zum|bis|-|–)\\s*\\d{1,2}\\.?\\s+(?:januari|februari|maart|april|mei|juni|juli|augustus|september|oktober|november|december|january|february|march|may|june|july|august|october|januar|februar|märz|dezember|jan|feb|mrt|mar|apr|jun|jul|aug|sept|sep|okt|oct|nov|dec|dez)(?!\\p{L})|(?<!\\p{L})(?:hele dag(?:en)?|all[- ]day|whole day|ganztägig|den ganzen tag)(?!\\p{L})")
  /// "Vanaf volgende week elke dinsdag …": de eerste keer valt in volgende week, niet vandaag (dagtoets 29 okt, K09: de reeks
  /// begon op donderdag 29 okt en heette "Vanaf voetbaltraining").
  static let vanafVolgendeWeek = rx("(?<!\\p{L})(?:vanaf|from|starting|beginning|ab)\\s+(?:volgende week|komende week|next week|nächster woche|nächste woche|der nächsten woche)(?!\\p{L})")
  /// Meer dan één dag in de tekst; een weekdag naast een datum ("vrijdag 13 november") telt als één.
  static func tweeDagen(_ s: String, nu: Date) -> Bool {
    let t = s.lowercased()
    var vorige: NSRange?, aantal = 0
    for m in dagUitdrukking.matches(in: t, range: NSRange(t.startIndex..., in: t)) {
      guard let r = Range(m.range, in: t), Plannen.dag(String(t[r]).replacingOccurrences(of: "^((op|on|am|deze|this|diesen|coming|komende|aanstaande|next|volgende|nächsten|nächste|kommenden)\\s+)+(?!week|woche)", with: "", options: .regularExpression), nu: nu) != nil else { continue }
      if let v = vorige, m.range.location <= v.location + v.length + 2 { vorige = m.range; continue }
      aantal += 1; vorige = m.range
    }
    return aantal > 1
  }
  /// Maandag van volgende week, 0:00.
  static func volgendeMaandag(_ nu: Date) -> Date {
    let k = Calendar.current, wd = k.component(.weekday, from: nu)
    let erbij = (9 - wd) % 7 == 0 ? 7 : (9 - wd) % 7
    return k.date(byAdding: .day, value: erbij, to: k.startOfDay(for: nu)) ?? nu
  }

  /// Een datum zonder spatie ("28november", "28.November", "november28"): eerst een spatie ertussen. Geen enkele datumherkenning
  /// zag daarin een maand, dus Melo zei "„28november” bestaat niet. Welke dag bedoel je?", ook met "28 November 2026" erachter
  /// (TestFlight 58, iPhone, 18 nov). Een getal vast aan een woord dat geen maand is ("covid19", "a28nov") blijft zoals het is.
  static let losMaand = "januari|februari|maart|april|mei|juni|juli|augustus|september|oktober|november|december|january|february|march|may|june|july|august|october|januar|februar|märz|maerz|dezember|jan|feb|mrt|mar|apr|jun|jul|aug|sept|sep|okt|oct|nov|dec|dez"
  static let cijferMaand = rx("(?<![\\p{L}\\d])(\\d{1,2}\\.?)(" + losMaand + ")(?!\\p{L})")
  static let maandCijfer = rx("(?<![\\p{L}\\d])(" + losMaand + ")(\\d{1,2})(?![\\d\\p{L}])")
  static func datumSpatie(_ t: String) -> String {
    var s = cijferMaand.stringByReplacingMatches(in: t, range: NSRange(t.startIndex..., in: t), withTemplate: "$1 $2")
    s = maandCijfer.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: "$1 $2")
    return s
  }

  /// Een weekdag die niet bij de datum past ("vrijdag 12 november 2026", dat is een donderdag): de vraag welke dag het is.
  /// De kaart was al niet zeker, maar het model zette dan stil donderdag 12 november op de kaart (dagtoets 29 okt, K12).
  static func weekdagVraag(_ invoer: String, nu: Date = Date()) -> String? {
    let s = datumSpatie(invoer).lowercased(), k = Calendar.current
    var gevonden: [(r: NSRange, dag: Date, datum: Bool)] = []
    for m in dagUitdrukking.matches(in: s, range: NSRange(s.startIndex..., in: s)) {
      guard let r = Range(m.range, in: s) else { continue }
      let woorden = String(s[r])
      let kaal = woorden.replacingOccurrences(of: "^((op|on|am|deze|this|diesen|coming|komende|aanstaande|next|volgende|nächsten|nächste|kommenden)\\s+)+(?!week|woche)", with: "", options: .regularExpression)
      if let d = Plannen.dag(kaal, nu: nu) { gevonden.append((m.range, d, woorden.contains(where: \.isNumber))) }
    }
    // Een datum die niet bestaat ("31 februari"): vraag welke dag (dagtoets 29 okt, R04).
    for m in dagUitdrukking.matches(in: s, range: NSRange(s.startIndex..., in: s)) {
      guard let r = Range(m.range, in: s), s[r].contains(where: \.isNumber), Plannen.dag(String(s[r]), nu: nu) == nil else { continue }
      let w = s[r].trimmingCharacters(in: .whitespaces)
      return rekenTekst("„\(w)” bestaat niet. Welke dag bedoel je?", "“\(w)” isn’t a real date. Which day do you mean?", "„\(w)“ gibt es nicht. Welchen Tag meinst du?")
    }
    guard let datum = gevonden.first(where: \.datum),
          let fout = gevonden.first(where: { !$0.datum && $0.r.location < datum.r.location + datum.r.length + 3 && datum.r.location < $0.r.location + $0.r.length + 3
                                             && k.component(.weekday, from: $0.dag) != k.component(.weekday, from: datum.dag) }) else { return nil }
    // De dichtstbijzijnde dag met de genoemde weekdag, rond de datum.
    let wil = k.component(.weekday, from: fout.dag)
    let andere = (-3...3).compactMap { k.date(byAdding: .day, value: $0, to: datum.dag) }.first { k.component(.weekday, from: $0) == wil }
    let f = DateFormatter(); f.locale = locale; f.setLocalizedDateFormatFromTemplate("EEEEdMMMMyyyy")
    let g = DateFormatter(); g.locale = locale; g.setLocalizedDateFormatFromTemplate("EEEEdMMMM")
    let d = f.string(from: datum.dag), w = g.string(from: datum.dag), a = andere.map { g.string(from: $0) } ?? ""
    let weekdagNaam = DateFormatter(); weekdagNaam.locale = locale; weekdagNaam.setLocalizedDateFormatFromTemplate("EEEE")
    let genoemd = weekdagNaam.string(from: fout.dag)
    return rekenTekst("Die dag klopt niet: \(d) is geen \(genoemd). Bedoel je \(w)\(a.isEmpty ? "" : " of \(a)")?",
                      "That date doesn’t match: \(d) isn’t a \(genoemd). Do you mean \(w)\(a.isEmpty ? "" : " or \(a)")?",
                      "Das passt nicht: \(d) ist kein \(genoemd). Meinst du \(w)\(a.isEmpty ? "" : " oder \(a)")?")
  }
  static func plan(_ t: String, nu: Date, maxWoorden: Int = 6) -> Vorm? {
    let (herhaling, zonder) = herhaling(t)
    var s = zonder
    var vanaf = nu
    if herhaling != nil, let m = vanafVolgendeWeek.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)), let r = Range(m.range, in: s) {
      s.replaceSubrange(r, with: " "); vanaf = volgendeMaandag(nu)
    }
    let herinner = treft(herinnerVoor, s.lowercased())
    s = herinnerVoor.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: "")
    s = planVoor.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: "")
    s = agendaAchter.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: "")
    let taak = treft(taakWerkwoord, s.lowercased())
    // Twee dingen op twee dagen ("morgen tandarts om 9 en vrijdag bioscoop om 20") zijn geen één afspraak: dat werd een zekere
    // kaart "Tandarts en vrijdag bioscoop om 20" om 21:00 (dagtoets 29 okt, R05). Dat is voor Melo.
    if herhaling == nil, tweeDagen(s, nu: nu) { return nil }
    var dt = dagEnTijd(s, nu: nu)
    if let h = herhaling, let d = eersteDag(h, uur: dt.uur, nu: max(nu, vanaf)) { dt.dag = d }
    let iets = dt.dag != nil || dt.uur != nil || herhaling != nil
    guard iets || herinner || taak else { return nil }
    let delen = ontleed(losVoorWerkwoord.stringByReplacingMatches(in: dt.rest, range: NSRange(dt.rest.startIndex..., in: dt.rest), withTemplate: ""))
    var titel = delen.titel, plek = delen.plek
    // "morgen om 9 bij de tandarts": dan is de plek ook wat het is. Zo ook "afspraak bij de huisarts" (die heette "Afspraak").
    if titel.isEmpty || treft(algemeen, titel), !plek.isEmpty { titel = hoofdletter(zonderLidwoord(plek)); plek = "" }
    titel = teWerkwoord(titel)
    // Een zin is geen afspraak: met een komma, langer dan zes woorden, of "ik …" ("ik voel me niet lekker vandaag").
    // In de andere talen staan er meer kleine woorden in een titel ("le professeur principal de Lotte"); Vietnamees schrijft
    // elke lettergreep los ("gửi chỉ số đồng hồ điện nước"). Daar mag de titel langer zijn (taaltoets 16 nov).
    let grens = MeloTaal.nu == .vi ? maxWoorden * 2 : [.nl, .en, .de].contains(MeloTaal.nu) ? maxWoorden : maxWoorden + 3
    guard titel.contains(where: \.isLetter), !titel.contains(","), titel.split(separator: " ").count <= grens,
          !treft(ikZin, titel) else { return nil }
    // "Zet huur betalen dinsdag in mijn agenda": je noemt de agenda, dus een afspraak (29 okt, zoals Melo voor iPhone).
    let soort: VormSoort = herinner || (taak && !delen.metPersoon && !Plannen.wilAgenda(t)) ? .herinnering : .afspraak
    var v = Vorm(soort: soort, titel: titel, plek: plek, personen: delen.personen, verbinder: delen.verbinder, herhaling: herhaling)
    let k = Calendar.current
    if let (u, m) = dt.uur {
      // Alleen een tijd: vandaag, of morgen als die tijd vandaag al voorbij is.
      var dag = dt.dag ?? k.startOfDay(for: nu)
      if dt.dag == nil, let b = k.date(bySettingHour: u, minute: m, second: 0, of: dag), b <= nu { dag = k.date(byAdding: .day, value: 1, to: dag) ?? dag }
      v.dag = dag; v.begin = k.date(bySettingHour: u, minute: m, second: 0, of: dag)
    } else if let dag = dt.dag {
      v.dag = dag
      // Een afspraak zonder tijd: de tijd van de maaltijd, anders 9:00 (zoals de tool plan). Een herinnering: de hele dag.
      if soort == .afspraak {
        let (u, m) = maaltijd(titel.lowercased()) ?? (9, 0)
        v.begin = k.date(bySettingHour: u, minute: m, second: 0, of: dag); v.tijdGeraden = true
      }
    } else {
      v.dag = k.startOfDay(for: nu)
    }
    if let d = dt.minuten { v.minuten = d }
    // Vaag: een taakwoord zonder dag of tijd ("bel mama"). Dan is het een voorbeeld; ↩ vraagt het gewoon aan Melo.
    // Ook als de weekdag niet bij de datum past: dan vraagt Melo welke dag het is.
    v.zeker = (herinner || iets) && !dt.twijfel
    // Een dag die al voorbij is ("zondag 29 maart 2026"): een voorbeeld, Melo vraagt het na.
    if let b = v.begin ?? v.dag, b < k.startOfDay(for: nu) { v.zeker = false }
    return v
  }

  /// Wat er overblijft na dag en tijd: wat het is, de plek ("bij Noma") en met wie ("met Priya en Tom").
  static let markering = rx("(?<!\\p{L})(samen met|together with|zusammen mit|met|with|mit|bij|at|@|in|im|bei|op)\\s+")
  static func ontleed(_ s: String) -> (titel: String, plek: String, personen: [String], verbinder: String, metPersoon: Bool) {
    let r = NSRange(s.startIndex..., in: s)
    let ms = markering.matches(in: s, range: r)
    guard let eerste = ms.first, let begin = Range(eerste.range, in: s) else { return (schoon(s), "", [], "", false) }
    var titel = schoon(String(s[..<begin.lowerBound])), plek = "", personen: [String] = [], verbinder = ""
    for (i, m) in ms.enumerated() {
      guard let w = Range(m.range(at: 1), in: s), let na = Range(m.range, in: s) else { continue }
      let eind = i + 1 < ms.count ? (Range(ms[i + 1].range, in: s)?.lowerBound ?? s.endIndex) : s.endIndex
      let rauw = String(s[na.upperBound..<eind]).trimmingCharacters(in: CharacterSet(charactersIn: " ,;:-"))
      let stuk = schoon(rauw)
      guard !stuk.isEmpty else { continue }
      let woord = s[w].lowercased()
      // "met de kinderen", "with my sister": geen namen, dat hoort bij wat het is.
      let lidwoord = treft(rx("^(de|het|een|mijn|m'n|onze|ons|the|my|our|a|an|die|der|das|den|meine[nm]?|unsere[nm]?|einen?|la|le|les|el|los|las|il|lo|gli|os|as)\\s"), rauw)
      if ["samen met", "together with", "zusammen mit", "met", "with", "mit"].contains(woord), !lidwoord {
        let namen = scheiding.stringByReplacingMatches(in: stuk, range: NSRange(stuk.startIndex..., in: stuk), withTemplate: "\u{1F}")
          .split(separator: "\u{1F}").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let voornaamwoord = ["me", "mij", "ons", "jou", "je", "hem", "haar", "hen", "hun", "you", "him", "her", "them", "us", "mir", "dir", "ihm", "ihr", "uns", "euch", "ihnen", "mich", "dich"]
        if !namen.isEmpty, namen.allSatisfy({ $0.split(separator: " ").count <= 4 && !voornaamwoord.contains($0.lowercased()) }) {
          personen += namen.map(naam); verbinder = s[w].lowercased() == "samen met" ? "met" : String(s[w]).lowercased()
        } else { titel = schoon(titel + " " + s[w] + " " + rauw) }
      } else if !["samen met", "together with", "zusammen mit", "met", "with", "mit"].contains(woord),
                stuk.split(separator: " ").count <= 5, !(stuk.first?.isNumber ?? true) {
        // Een eigennaam houdt zijn lidwoord ("bij De Kas"); een tweede plek komt erachter ("Coolblue, Rotterdam").
        let p = rauw.first?.isUppercase == true ? rauw : hoofdletter(stuk)
        plek = plek.isEmpty ? p : plek + ", " + p
      } else {
        titel = schoon(titel + " " + s[w] + " " + rauw)
      }
    }
    return (hoofdletter(titel), plek, personen, verbinder, !personen.isEmpty)
  }

  /// Losse verbindingswoorden aan het begin en eind weg, spaties gelijk.
  static let losVoor = rx("^(?:(?:een|de|het|the|a|an|ein|eine|einen|op|on|om|at|um|am|en|and|und|in|bij|bei|voor|for|für|van|from|,|-|:)\\s+)+")
  static let losAchter = rx("(?:\\s+(?:om|at|um|op|on|am|en|and|und|met|with|mit|in|bij|bei|voor|for|für|van|from|de|het|the|een|a|an))+$")
  static func schoon(_ s: String) -> String {
    var t = s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: CharacterSet(charactersIn: " ,;:-"))
    t = losVoor.stringByReplacingMatches(in: t, range: NSRange(t.startIndex..., in: t), withTemplate: "")
    t = losAchter.stringByReplacingMatches(in: t, range: NSRange(t.startIndex..., in: t), withTemplate: "")
    return t.trimmingCharacters(in: CharacterSet(charactersIn: " ,;:-"))
  }
  static func hoofdletter(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }
  static func zonderLidwoord(_ s: String) -> String {
    s.replacingOccurrences(of: "^(de|het|een|the|a|an|der|die|das|dem|den)\\s+", with: "", options: [.regularExpression, .caseInsensitive])
  }
  /// "de huur te betalen" → "Huur betalen"; "to water the plants" (na "remind me friday at 5") → "Water the plants".
  static func teWerkwoord(_ s: String) -> String {
    let t = s.replacingOccurrences(of: "^(?:to|zu)\\s+", with: "", options: [.regularExpression, .caseInsensitive])
    return hoofdletter(zonderLidwoord(t.replacingOccurrences(of: "\\s+te\\s+(\\p{L}+)$", with: " $1", options: .regularExpression)))
  }
  /// "priya" → "Priya", "anne van der berg" → "Anne van der Berg".
  static func naam(_ s: String) -> String {
    let klein: Set<String> = ["van", "de", "der", "den", "ter", "ten", "het", "von", "zu", "di", "da", "le", "la"]
    return s.split(separator: " ").enumerated().map { i, w in i > 0 && klein.contains(w.lowercased()) ? w.lowercased() : hoofdletter(String(w)) }.joined(separator: " ")
  }
  /// "Priya", "Priya en Tom", "Priya, Tom en Noor".
  static func namen(_ n: [String]) -> String {
    guard n.count > 1 else { return n.first ?? "" }
    return n.dropLast().joined(separator: ", ") + rekenTekst(" en ", " and ", " und ") + n.last!
  }
  /// Een tijd die bij de soort past, als die niet genoemd is.
  static func maaltijd(_ t: String) -> (Int, Int)? {
    if treft(rx("ontbijt|breakfast|brunch|frühstück"), t) { return (9, 0) }
    if treft(rx("lunch|mittagessen"), t) { return (12, 30) }
    if treft(rx("borrel|drinks|drankje|aperitief|apéro"), t) { return (17, 30) }
    if treft(rx("diner|dinner|etentje|eten|avondeten|abendessen|essen"), t) { return (19, 0) }
    return nil
  }

  // MARK: dag en tijd uit vrije tekst

  static let dagUitdrukking = rx("(?<!\\p{L})(?:(?:volgende week|komende week|next week|nächste woche|volgende|komende|aanstaande|deze|next|this|coming|nächsten|nächste|kommenden|diesen|op|on|am)\\s+)*(?:(?:maan|dins|woens|donder|vrij|zater|zon)dag(?:ochtend|middag|avond|morgen|nacht)?|(?:mon|tues|wednes|thurs|fri|satur|sun)day(?:\\s+(?:morning|afternoon|evening|night))?|(?:montag|dienstag|mittwoch|donnerstag|freitag|samstag|sonntag)(?:morgen|vormittag|mittag|nachmittag|abend)?(?:\\s+(?:morgen|vormittag|nachmittag|abend))?|morgen(?:ochtend|middag|avond|vroeg)?(?:\\s+(?:früh|abend|nachmittag|vormittag))?|overmorgen|vandaag|vanavond|vanmiddag|vanochtend|vanmorgen|vannacht|today|tonight|tomorrow(?:\\s+(?:morning|afternoon|evening|night))?|day after tomorrow|this (?:morning|afternoon|evening)|heute(?:\\s+(?:morgen|mittag|nachmittag|abend|nacht))?|übermorgen|volgende week|next week|nächste woche|\\d{1,2}\\.?\\s?(?:januari|februari|maart|april|mei|juni|juli|augustus|september|oktober|november|december|january|february|march|may|june|july|august|october|januar|februar|märz|dezember|jan|feb|mrt|mar|apr|jun|jul|aug|sept|sep|okt|oct|nov|dec|dez)\\.?(?:\\s+20\\d\\d)?|(?:january|february|march|april|may|june|july|august|september|october|november|december)\\s+\\d{1,2}(?:st|nd|rd|th)?(?:,?\\s+20\\d\\d)?|(?<!\\d)\\d{1,2}[/-]\\d{1,2}(?:[/-]\\d{2,4})?(?!\\d))(?!\\p{L})")
  /// Engelse afkortingen voor de dagen ("fri", "tmrw").
  static let afkorting: [(String, String)] = [("mon", "monday"), ("tue", "tuesday"), ("tues", "tuesday"), ("wed", "wednesday"), ("thu", "thursday"),
                                              ("thur", "thursday"), ("thurs", "thursday"), ("fri", "friday"), ("sat", "saturday"), ("sun", "sunday"),
                                              ("tmrw", "tomorrow"), ("tmr", "tomorrow"), ("2morrow", "tomorrow")]
  static let getalWoord: [String: Int] = ["een": 1, "één": 1, "twee": 2, "drie": 3, "vier": 4, "vijf": 5, "zes": 6, "zeven": 7, "acht": 8, "negen": 9, "tien": 10, "elf": 11, "twaalf": 12,
                                          "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10, "eleven": 11, "twelve": 12,
                                          "eins": 1, "zwei": 2, "drei": 3, "fünf": 5, "sechs": 6, "sieben": 7, "neun": 9, "zehn": 10, "zwölf": 12]
  static let tijdWoord = rx("(?<!\\p{L})((?:om|at|um|half|halb|kwart over|kwart voor|viertel nach|viertel vor)\\s+)(een|één|twee|drie|vier|vijf|zes|zeven|acht|negen|tien|elf|twaalf|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|eins|zwei|drei|fünf|sechs|sieben|neun|zehn|zwölf)(?!\\p{L})|(?<!\\p{L})(een|één|twee|drie|vier|vijf|zes|zeven|acht|negen|tien|elf|twaalf|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|eins|zwei|drei|fünf|sechs|sieben|neun|zehn|zwölf)(\\s+(?:uur|uhr|o'?clock))")
  // Volgorde: eerst de duidelijkste vorm. Elke groep: (uur, minuut, am/pm); "half 8" en "kwart" apart.
  static let tijdKlok = rx("(?<![\\p{L}\\d])(?:(?:om|at|um|vanaf|from|ab|@)\\s*)?(\\d{1,2})[:.uh](\\d{2})(?:\\s*(?:uur|uhr|u|h)(?!\\p{L}))?(?:\\s*(am|pm|a\\.m\\.|p\\.m\\.))?(?![\\d])")
  static let tijdWoordUur = rx("(?<![\\p{L}\\d:.])(?:(?:om|at|um|@)\\s*)?(\\d{1,2})\\s*(am|pm|a\\.m\\.|p\\.m\\.|uur|uhr|u|h|o'?clock)(?!\\p{L})")
  static let tijdHalf = rx("(?<!\\p{L})(?:(?:om|um|at)\\s+)?(half past|quarter past|quarter to|half|halb|kwart over|kwart voor|viertel nach|viertel vor)\\s+(\\d{1,2})(?!\\d)")
  static let tijdKaal = rx("(?<!\\p{L})(?:om|at|um|@)\\s*(\\d{1,2})(?![\\d:.]|\\s*(?:mensen|personen|people|persons|leute|keer|times|mal|dagen|days|tage|weken|weeks|wochen|euro|eur)(?!\\p{L}))")
  static let duur = rx("(?<!\\p{L})(?:voor|for|für)?\\s*(\\d{1,3})\\s*(?:min|mins|minuten|minutes|minute)(?!\\p{L})|(?<!\\p{L})(?:for|für)\\s+(\\d)\\s*(?:hours?|hrs?|stunden?)(?!\\p{L})")
  static let avond = rx("avond|evening|night|tonight|abend|nacht|middag|afternoon|nachmittag|diner|dinner|etentje|eten|borrel|drinks|bios|film|concert|feest|party|abendessen")
  static let ochtend = rx("ochtend|morning|früh|vormittag|vanmorgen|dag ?morgen|'s morgens|’s morgens|ontbijt|breakfast|frühstück")
  /// "'s avonds", "in the evening", "abends": alleen voor de tijd (avond of ochtend), niet voor de titel.
  static let dagdeel = rx("(?<!\\p{L})(?:['’]s\\s*(?:avonds|ochtends|middags|nachts|morgens)|in the (?:morning|afternoon|evening)|at night|abends|morgens|nachmittags|vormittags|nachts)(?!\\p{L})")
  /// "over een uur", "over twee weken", "in 10 minutes", "in einer Stunde" (praktijktoets 29 okt: "Herinner me over een uur"
  /// werd morgen 13:00, "over twee weken tandarts" werd morgen).
  static let vanafNu = rx("(?<!\\p{L})(?:over|binnen|in)\\s+(?:een\\s+|a\\s+|an\\s+|einer\\s+|einem\\s+|eine\\s+)?(\\d{1,3}|een|één|twee|drie|vier|vijf|zes|zeven|acht|negen|tien|elf|twaalf|anderhalf|half|halbe[nr]?|one|two|three|four|five|six|seven|eight|nine|ten|zwei|drei|fünf|sechs|sieben|neun|zehn|eineinhalb|a|an|einer|einem|eine)?\\s*(minuten|minuut|min|kwartier|uur|uren|dagen|dag|weken|week|maanden|maand|minutes?|mins?|quarter|hours?|days?|weeks?|months?|minute|stunden?|tagen?|wochen?|monaten?|monat|viertelstunde)(?!\\p{L})")
  static let vanafNuGetal: [String: Double] = ["half": 0.5, "halbe": 0.5, "halben": 0.5, "halber": 0.5, "anderhalf": 1.5, "eineinhalb": 1.5,
                                              "a": 1, "an": 1, "einer": 1, "einem": 1, "eine": 1]
  /// "van 14:00 tot 15:30", "18:00 - 19:15", "14u-15u30": begin en eind (praktijktoets 29 okt: het tijdvak werd één tijd en
  /// "tot 15:30" bleef in de titel staan).
  static let tijdvak = rx("(?<![\\p{L}\\d])(?:(?:van|from|von|vanaf)\\s+)?(\\d{1,2})(?:[:.uh](\\d{2}))?\\s*(?:uur|uhr|u|h)?\\s*(?:-|–|—|tot|to|until|till|bis)\\s*(\\d{1,2})(?:[:.uh](\\d{2}))?(?:\\s*(?:uur|uhr|u|h)(?!\\p{L}))?(?![\\d:.])")

  /// Dezelfde weekdag in de week (maandag tot en met zondag) van `basis`: "over twee weken op dinsdag".
  static func inWeekVan(_ basis: Date, zoalsDag dag: Date) -> Date {
    let k = Calendar.current
    let naarMaandag = (k.component(.weekday, from: basis) + 5) % 7, wd = (k.component(.weekday, from: dag) + 5) % 7
    return k.date(byAdding: .day, value: wd - naarMaandag, to: k.startOfDay(for: basis)) ?? basis
  }

  /// "op de laatste dag van de maand": de laatste dag van deze maand (toets van 20, 9 nov op de iPhone, d907db8; hier 11 nov).
  static let laatsteDagMaand = rx("(?<!\\p{L})(?:(?:op|on|am)\\s+)?(?:de\\s+|the\\s+)?(?:laatste dag van (?:de|deze) maand|last day of (?:the|this) month|letzten tag (?:des|dieses) monats)(?!\\p{L})")
  /// Dag en tijd uit de tekst, en de tekst zonder die woorden. `twijfel`: een weekdag en een datum die niet bij elkaar
  /// passen ("vrijdag 14 november" is een zaterdag); dan is de kaart niet zeker.
  static func dagEnTijd(_ invoer: String, nu: Date) -> (dag: Date?, uur: (Int, Int)?, minuten: Int?, rest: String, twijfel: Bool) {
    var s = " " + invoer + " "
    // "on Tuesday next week", "Tuesday of next week": zoals "next week tuesday" (16 nov; de andere talen komen hier via Engels).
    s = s.replacingOccurrences(of: "(?<!\\p{L})(?:on\\s+)?((?:mon|tues|wednes|thurs|fri|satur|sun)day)\\s+(?:of\\s+)?next week(?!\\p{L})", with: "next week $1",
                               options: [.regularExpression, .caseInsensitive])
    for (kort, lang) in afkorting {
      s = s.replacingOccurrences(of: "(?<!\\p{L})" + kort + "\\.?(?!\\p{L})", with: lang, options: [.regularExpression, .caseInsensitive])
    }
    // Vanaf nu, vóór "een uur" hieronder "1 uur" wordt: minuten en uren geven een tijd, dagen en langer een dag.
    let k0 = Calendar.current
    var vanaf: (dag: Date, uur: (Int, Int)?)?
    if let m = vanafNu.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)), let er = Range(m.range(at: 2), in: s) {
      let woord = Range(m.range(at: 1), in: s).map { s[$0].lowercased() }
      let n = woord.map { Double($0) ?? vanafNuGetal[$0] ?? getalWoord[$0].map(Double.init) ?? 1 } ?? 1
      let eenheid = s[er].lowercased()
      var moment: Date?, dag: Date?
      if eenheid.hasPrefix("min") { moment = nu.addingTimeInterval(n * 60) }
      else if ["kwartier", "quarter", "viertelstunde"].contains(eenheid) { moment = nu.addingTimeInterval(n * 900) }
      else if ["uur", "uren", "hour", "hours", "stunde", "stunden"].contains(eenheid) { moment = nu.addingTimeInterval(n * 3600) }
      else if eenheid.hasPrefix("da") || eenheid.hasPrefix("day") || eenheid.hasPrefix("tag") { dag = k0.date(byAdding: .day, value: Int(n), to: k0.startOfDay(for: nu)) }
      else if eenheid.hasPrefix("we") || eenheid.hasPrefix("wo") { dag = k0.date(byAdding: .day, value: Int(n * 7), to: k0.startOfDay(for: nu)) }
      else { dag = k0.date(byAdding: .month, value: max(1, Int(n)), to: k0.startOfDay(for: nu)) }
      if let moment { vanaf = (k0.startOfDay(for: moment), (k0.component(.hour, from: moment), k0.component(.minute, from: moment))) }
      else if let dag { vanaf = (dag, nil) }
      if vanaf != nil, let r = Range(m.range, in: s) { s.replaceSubrange(r, with: " ") }
    }
    // "om acht", "half acht", "acht uur": woorden naar cijfers (alleen daar).
    for m in tijdWoord.matches(in: s, range: NSRange(s.startIndex..., in: s)).reversed() {
      let groep = m.range(at: 2).location != NSNotFound ? 2 : 3
      guard let r = Range(m.range(at: groep), in: s), let n = getalWoord[s[r].lowercased()] else { continue }
      s.replaceSubrange(r, with: String(n))
    }
    let k = s.lowercased()
    let isAvond = treft(avond, k), isOchtend = treft(ochtend, k)
    var uur: (Int, Int)?
    func weg(_ m: NSTextCheckingResult) { if let r = Range(m.range, in: s) { s.replaceSubrange(r, with: " ") } }
    func groep(_ m: NSTextCheckingResult, _ i: Int) -> String? { Range(m.range(at: i), in: s).map { s[$0].lowercased() } }
    func zet(_ u: Int, _ min: Int, _ ampm: String?) -> (Int, Int)? {
      var u = u
      if let a = ampm, a.hasPrefix("a") || a.hasPrefix("p") {
        guard (1...12).contains(u) else { return nil }
        u = u % 12 + (a.hasPrefix("p") ? 12 : 0)
      } else if (1...11).contains(u), !isOchtend, isAvond || u <= 6 {
        // "dinner at 8" is 20:00; "om 3" is 15:00. "8 uur 's ochtends" blijft 8:00.
        u += 12
      }
      guard (0...23).contains(u), (0...59).contains(min) else { return nil }
      return (u, min)
    }
    let r0 = NSRange(s.startIndex..., in: s)
    var minuten: Int?
    if let v = vanaf, let u = v.uur {
      uur = u
    } else if let m = tijdvak.matches(in: s, range: r0).first(where: { m in
      // "18-11" en "05-11" zijn datums: een tijdvak heeft minuten, of "van … tot".
      let t = Range(m.range, in: s).map { s[$0].lowercased() } ?? ""
      return m.range(at: 2).location != NSNotFound || m.range(at: 4).location != NSNotFound || t.range(of: "(van|from|von|vanaf) |tot|until|till|bis", options: .regularExpression) != nil
    }), let u1 = groep(m, 1).flatMap(Int.init), let u2 = groep(m, 3).flatMap(Int.init),
              let b = zet(u1, groep(m, 2).flatMap(Int.init) ?? 0, nil), var e = zet(u2, groep(m, 4).flatMap(Int.init) ?? 0, nil) {
      // Het eind volgt het begin: "van 19 tot 1 uur" is 19:00–01:00, "14-15" is 14:00–15:00 (zet maakte er 15 al van).
      if e.0 * 60 + e.1 <= b.0 * 60 + b.1, e.0 < 12 { e.0 += 12 }
      var duur = (e.0 * 60 + e.1) - (b.0 * 60 + b.1)
      if duur <= 0 { duur += 24 * 60 }
      uur = b; minuten = max(5, min(duur, 600)); weg(m)
    } else if let m = tijdKlok.matches(in: s, range: r0).first(where: { m in
      guard let u = Int(Range(m.range(at: 1), in: s).map { String(s[$0]) } ?? ""), let mi = Int(Range(m.range(at: 2), in: s).map { String(s[$0]) } ?? "") else { return false }
      return u <= 23 && mi <= 59
    }), let u = groep(m, 1).flatMap(Int.init), let mi = groep(m, 2).flatMap(Int.init) {
      uur = zet(u, mi, groep(m, 3)); weg(m)
    } else if let m = tijdHalf.firstMatch(in: s, range: r0), let w = groep(m, 1), let u = groep(m, 2).flatMap(Int.init), (1...12).contains(u) {
      // "half 8" en "halb acht" zijn 7:30; "kwart over 3" 3:15; "kwart voor 8" 7:45.
      // Engels (16 nov, ook de pivot voor de andere talen): "half past 7" is 7:30, "quarter past 4" 4:15, "quarter to 8" 7:45.
      uur = w == "half past" ? zet(u, 30, nil) : ["half", "halb"].contains(w) ? zet(u - 1 == 0 ? 12 : u - 1, 30, nil)
        : ["kwart over", "viertel nach", "quarter past"].contains(w) ? zet(u, 15, nil) : zet(u - 1 == 0 ? 12 : u - 1, 45, nil); weg(m)
    } else if let m = tijdWoordUur.firstMatch(in: s, range: r0), let u = groep(m, 1).flatMap(Int.init) {
      uur = zet(u, 0, groep(m, 2)); weg(m)
    } else if let m = tijdKaal.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)), let u = groep(m, 1).flatMap(Int.init) {
      uur = zet(u, 0, nil); weg(m)
    }
    s = dagdeel.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: " ")
    if minuten == nil, let m = duur.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) {
      if let n = groep(m, 1).flatMap(Int.init), (5...600).contains(n) { minuten = n; weg(m) }
      else if let n = groep(m, 2).flatMap(Int.init), (1...9).contains(n) { minuten = n * 60; weg(m) }
    }
    // Alle dagwoorden. Een datum ("7 november", "18/11") gaat voor een weekdag ervoor of erna: "zaterdag 7 november" werd
    // eerst de eerstvolgende zaterdag, en "7 november" bleef in de titel (praktijktoets 29 okt). Een weekdag die niet bij de
    // datum past, maakt de kaart onzeker.
    var dag: Date?, twijfel = false
    var gevonden: [(r: NSRange, dag: Date, datum: Bool)] = []
    // "Woensdag volgende week" is "volgende week woensdag": eerst werd het de eerstvolgende woensdag, op maandag 16 nov dus
    // 18 in plaats van 25 nov (datumtoets 16 nov). Omdraaien, dan leest Plannen.dag het als één uitdrukking.
    s = s.replacingOccurrences(of: #"(?<!\p{L})((?:maan|dins|woens|donder|vrij|zater|zon)dag|(?:mon|tues|wednes|thurs|fri|satur|sun)day|montag|dienstag|mittwoch|donnerstag|freitag|samstag|sonntag)\s+(volgende week|next week|nächste woche|naechste woche)(?!\p{L})"#, with: "$2 $1", options: [.regularExpression, .caseInsensitive])
    for m in dagUitdrukking.matches(in: s, range: NSRange(s.startIndex..., in: s)) {
      guard let r = Range(m.range, in: s) else { continue }
      let woorden = s[r].lowercased()
      // "op", "on", "am" ervoor zijn geen dag; "volgende week vrijdag" kent Plannen.dag wel.
      let kaal = woorden.replacingOccurrences(of: "^((op|on|am|deze|this|diesen|coming|komende|aanstaande|next|volgende|nächsten|nächste|kommenden)\\s+)+(?!week|woche)", with: "", options: .regularExpression)
      if let d = Plannen.dag(kaal, nu: nu) { gevonden.append((m.range, d, woorden.contains(where: \.isNumber))) }
      else if woorden.contains(where: \.isNumber) { twijfel = true }   // "31 februari" bestaat niet
    }
    // "Herinner me op de laatste dag van de maand de meterstanden door te geven" werd geen kaart, en het model koos 3 van 3
    // keer een andere dag (toets van 20 op de iPhone, 9 nov). Nu de laatste dag van deze maand, als datum.
    if !gevonden.contains(where: \.datum), let m = laatsteDagMaand.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)),
       let begin = k0.date(from: k0.dateComponents([.year, .month], from: nu)),
       let d = k0.date(byAdding: DateComponents(month: 1, day: -1), to: begin) {
      gevonden.insert((m.range, d, true), at: 0)
    }
    if let datum = gevonden.first(where: \.datum) {
      dag = datum.dag
      let weekdagen = gevonden.filter { !$0.datum && $0.r.location < datum.r.location + datum.r.length + 3 && datum.r.location < $0.r.location + $0.r.length + 3 }
      twijfel = twijfel || weekdagen.contains { k0.component(.weekday, from: $0.dag) != k0.component(.weekday, from: datum.dag) }
      for g in ([datum] + weekdagen).sorted(by: { $0.r.location > $1.r.location }) { if let r = Range(g.r, in: s) { s.replaceSubrange(r, with: " ") } }
    } else if let eerste = gevonden.first {
      dag = eerste.dag
      if let r = Range(eerste.r, in: s) { s.replaceSubrange(r, with: " ") }
    }
    // "over twee weken op dinsdag": die dinsdag in de week van over twee weken. Zonder weekdag de dag zelf.
    if let v = vanaf, !gevonden.contains(where: \.datum) { dag = v.uur == nil ? dag.map { inWeekVan(v.dag, zoalsDag: $0) } ?? v.dag : v.dag }
    return (dag, uur, minuten, s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces), twijfel)
  }

  // MARK: weergave

  static var locale: Locale { MeloTaal.nu.locale }
  /// "Vandaag", "Morgen", of "Vrijdag 30 okt".
  static func dagTekst(_ d: Date, nu: Date = Date()) -> String {
    let k = Calendar.current
    if k.isDate(d, inSameDayAs: nu) { return rekenTekst("Vandaag", "Today", "Heute") }
    if let m = k.date(byAdding: .day, value: 1, to: nu), k.isDate(d, inSameDayAs: m) { return rekenTekst("Morgen", "Tomorrow", "Morgen") }
    let f = DateFormatter(); f.locale = locale; f.setLocalizedDateFormatFromTemplate("EEEEdMMM")
    return hoofdletter(f.string(from: d))
  }
  /// Midden in een zin: "vrijdag 30 okt", "morgen"; Engels en Duits houden hun hoofdletters, behalve today/heute. De
  /// andere talen schrijven dagen klein, zoals het Nederlands.
  static func dagInZin(_ d: Date) -> String {
    let t = dagTekst(d)
    if MeloTaal.nu != .en && MeloTaal.nu != .de { return t.lowercased() }
    return [rekenTekst("", "Today", "Heute"), rekenTekst("", "Tomorrow", "Morgen")].contains(t) ? t.lowercased() : t
  }
  static func tijdTekst(_ d: Date) -> String {
    let f = DateFormatter(); f.locale = locale; f.timeStyle = .short; f.dateStyle = .none
    return f.string(from: d)
  }

  // MARK: erin zetten

  /// Zet de kaart in Agenda of Herinneringen (op dit apparaat, EventKit) en geeft de zin voor in de chat.
  static func zetErin(_ v: Vorm) async throws -> String {
    switch v.soort {
    case .som:
      return v.titel + " = " + v.uitkomst
    case .afspraak, .herinnering:
      if let h = v.herhaling { try await zetHerhaling(v, h) } else {
        var p = PlanPunt(herinnering: v.soort == .herinnering, titel: v.opslagTitel, begin: v.begin ?? v.dag ?? Date(),
                         minuten: v.minuten, plek: v.plek, metTijd: v.begin != nil)
        // Geen agenda op de kaart (de kaart was er te snel): Melo kiest er nu een.
        if v.soort == .afspraak { p.agenda = v.agenda ?? Plannen.metAgenda([p]).first?.agenda }
        _ = try await Plannen.zetErin([p])
      }
      let dag = v.dag.map { d in v.herhaling.map { kleineLetter($0.tekst(d)) } ?? dagInZin(d) }
      let wanneer = dag.map { $0 + (v.begin.map { " " + rekenTekst("om \(tijdTekst($0))", "at \(tijdTekst($0))", "um \(tijdTekst($0))") } ?? "") } ?? ""
      return v.soort == .afspraak
        ? rekenTekst("Staat in Agenda: \(v.opslagTitel), \(wanneer).", "Added to Calendar: \(v.opslagTitel), \(wanneer).", "Im Kalender: \(v.opslagTitel), \(wanneer).")
        : rekenTekst("Staat in Herinneringen: \(v.opslagTitel), \(wanneer).", "Added to Reminders: \(v.opslagTitel), \(wanneer).", "In Erinnerungen: \(v.opslagTitel), \(wanneer).")
    case .lijst:
      let naam = try await zetLijst(v)
      let wat = v.items.joined(separator: ", ")
      return naam.map { rekenTekst("Staat in Herinneringen, lijst \($0): \(wat).", "Added to Reminders, list \($0): \(wat).", "In Erinnerungen, Liste \($0): \(wat).") }
        ?? rekenTekst("Staat in Herinneringen: \(wat).", "Added to Reminders: \(wat).", "In Erinnerungen: \(wat).")
    }
  }

  /// Elk ding een herinnering. Heet een lijst in Herinneringen zoals de kaart ("Boodschappen"), dan komt het daarin.
  /// Geeft de naam van die lijst, of nil (de standaardlijst).
  nonisolated static func zetLijst(_ v: Vorm) async throws -> String? {
    if Plannen.welkomProef { return nil }   // proef van de eerste start (-welkom): niets echt wegschrijven
    let w = EKEventStore()
    guard try await w.requestFullAccessToReminders() else { throw Plannen.Fout.geenToegang }
    let eigen = w.calendars(for: .reminder).first { $0.title.lowercased() == v.titel.lowercased() && $0.allowsContentModifications }
    var gezet: [EKReminder] = []
    for item in v.items {
      let r = EKReminder(eventStore: w)
      r.title = item
      r.calendar = eigen ?? w.defaultCalendarForNewReminders()
      if let d = v.dag { r.dueDateComponents = Calendar.current.dateComponents([.year, .month, .day], from: d) }
      try w.save(r, commit: false)
      gezet.append(r)
    }
    try w.commit()
    for r in gezet { Meteen.opname?.herinnering(r.calendarItemIdentifier) }   // om terug te draaien (Plannen.swift, Meteen)
    return eigen?.title
  }

  static func kleineLetter(_ s: String) -> String { s.prefix(1).lowercased() + s.dropFirst() }

  /// Een afspraak of herinnering die terugkomt. Zelfde velden als Plannen.zetErin, met een herhaalregel erbij.
  nonisolated static func zetHerhaling(_ v: Vorm, _ h: VormHerhaling) async throws {
    if Plannen.welkomProef { return }   // proef van de eerste start (-welkom): niets echt wegschrijven
    let w = EKEventStore(), k = Calendar.current
    let begin = v.begin ?? v.dag ?? Date()
    let soort: EKRecurrenceFrequency = switch h.elke { case .dag: .daily; case .week: .weekly; case .maand: .monthly; case .jaar: .yearly }
    let regel = EKRecurrenceRule(recurrenceWith: soort, interval: h.om,
                                 daysOfTheWeek: h.weekdagen.isEmpty ? nil : h.weekdagen.compactMap { EKWeekday(rawValue: $0).map(EKRecurrenceDayOfWeek.init) },
                                 daysOfTheMonth: h.dagVanMaand.map { [NSNumber(value: $0)] }, monthsOfTheYear: nil, weeksOfTheYear: nil,
                                 daysOfTheYear: nil, setPositions: nil, end: nil)
    if v.soort == .afspraak {
      guard try await w.requestWriteOnlyAccessToEvents() else { throw Plannen.Fout.geenToegang }
      let e = EKEvent(eventStore: w)
      e.title = v.opslagTitel
      e.startDate = begin
      e.endDate = begin.addingTimeInterval(TimeInterval(max(5, v.minuten) * 60))
      if !v.plek.isEmpty { e.location = v.plek }
      #if os(macOS)
      e.calendar = AgendaKiezer.kalender((v.agenda ?? AgendaKiezer.voor(titel: v.opslagTitel, plek: v.plek, winkel: w, anders: Plannen.agenda(w)))?.id,
                                        in: w, anders: Plannen.agenda(w))
      #else
      e.calendar = AgendaKiezer.kalender((v.agenda ?? AgendaKiezer.voor(titel: v.opslagTitel, plek: v.plek, winkel: w))?.id, in: w, anders: w.defaultCalendarForNewEvents)
      #endif
      e.addRecurrenceRule(regel)
      try w.save(e, span: .futureEvents, commit: true)
      Meteen.opname?.afspraak(e.eventIdentifier)
    } else {
      guard try await w.requestFullAccessToReminders() else { throw Plannen.Fout.geenToegang }
      let r = EKReminder(eventStore: w)
      r.title = v.opslagTitel
      r.calendar = w.defaultCalendarForNewReminders()
      if let b = v.begin {
        r.dueDateComponents = k.dateComponents([.year, .month, .day, .hour, .minute], from: b)
        r.addAlarm(EKAlarm(absoluteDate: b))
      } else {
        r.dueDateComponents = k.dateComponents([.year, .month, .day], from: begin)
      }
      r.addRecurrenceRule(regel)
      try w.save(r, commit: true)
      Meteen.opname?.herinnering(r.calendarItemIdentifier)
    }
  }

  // MARK: botsing

  /// Wat er al in je agenda staat tussen begin en eind. Alleen als Melo de agenda al mag lezen: hier vraagt de app niets.
  /// Hele dagen en lange blokken (vakantie, 8 uur of meer) tellen niet: daar zet je juist iets in (Meteen.telt, 11 nov).
  nonisolated static func bezet(_ begin: Date, minuten: Int) -> [BezetBlok] {
    guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return [] }
    let w = EKEventStore(), eind = begin.addingTimeInterval(TimeInterval(max(5, minuten) * 60))
    return w.events(matching: w.predicateForEvents(withStart: begin, end: eind, calendars: nil))
      .filter(Meteen.telt)
      .compactMap { e in e.startDate.flatMap { b in e.endDate.map { BezetBlok(titel: e.title ?? "", begin: b, eind: $0) } } }
  }

  /// De afspraak die het eerst botst met begin + minuten, of nil. Aansluiten (de ene eindigt als de andere begint) botst niet.
  static func botsing(_ begin: Date, minuten: Int, met blokken: [BezetBlok]) -> BezetBlok? {
    let eind = begin.addingTimeInterval(TimeInterval(max(5, minuten) * 60))
    return blokken.filter { $0.begin < eind && $0.eind > begin }.min { $0.begin < $1.begin }
  }

  /// "Je hebt dan al Padel, 19:30–21:00".
  static func botsingTekst(_ b: BezetBlok) -> String {
    let wat = b.titel.trimmingCharacters(in: .whitespaces).isEmpty ? rekenTekst("een afspraak", "an event", "einen Termin") : b.titel
    let tijd = tijdTekst(b.begin) + "–" + tijdTekst(b.eind)
    return rekenTekst("Je hebt dan al \(wat), \(tijd)", "You already have \(wat), \(tijd)", "Du hast dann schon \(wat), \(tijd)")
  }

  static var geenToegang: String {
    rekenTekst("Melo mag nog niet in Agenda of Herinneringen. Zet het aan bij Instellingen › Privacy.",
               "Melo isn’t allowed into Calendar or Reminders yet. Turn it on in Settings › Privacy.",
               "Melo darf noch nicht in Kalender oder Erinnerungen. Schalte es in Einstellungen › Datenschutz ein.")
  }
}

// MARK: rustig blijven tijdens het typen

/// Houdt de kaart rustig terwijl je typt (zoals Shapeshift: een andere soort wint pas als hij twee keer achter elkaar komt).
/// Midden in een woord ("…vrijdag 8p") blijft de vorige kaart staan.
struct VormVolger {
  private(set) var getoond: Vorm?
  private var bron = ""
  private var uitdager: VormSoort?
  private var vast = false

  mutating func zie(_ tekst: String, _ nieuw: Vorm?) -> Vorm? {
    let t = tekst.trimmingCharacters(in: .whitespaces)
    defer { if getoond == nil { vast = false } }
    guard !t.isEmpty else { getoond = nil; bron = ""; uitdager = nil; return nil }
    guard var nieuw else {
      // Nog aan het typen: alleen een paar letters erbij, geen spatie.
      if getoond != nil, t.hasPrefix(bron), t.count - bron.count <= 3, !(t.last?.isWhitespace ?? true) { return getoond }
      getoond = nil; uitdager = nil; return nil
    }
    if vast { nieuw.zeker = true }
    if let oud = getoond, oud.soort != nieuw.soort, t.count - bron.count == 1, uitdager != nieuw.soort {
      uitdager = nieuw.soort
      return getoond
    }
    uitdager = nil; getoond = nieuw; bron = t
    return getoond
  }
  /// Tab of een tik: de vage kaart wordt zeker.
  mutating func zetVast() { vast = true; getoond?.zeker = true }
}

/// De stand van de invoer: welke kaart, of het lijstje met soorten ("/").
@MainActor final class VormStand: ObservableObject {
  @Published private(set) var vorm: Vorm?
  @Published private(set) var palet = false
  private var volger = VormVolger()
  /// Eén keer: "Vraag Melo" op de kaart, dan gaat de tekst naar Melo en niet in Agenda.
  var naarMelo = false

  /// `uit`: geen kaart (een bijlage, Melo is bezig, of woorden waarbij Melo hulp biedt). `uitBij`: dezelfde vraag als controle
  /// op de tekst zelf (zorg). Sinds 2 dec (Invoerrust, plakken soepel): korte tekst meteen, zoals altijd; lange tekst 250 ms na
  /// de laatste toets en buiten de hoofddraad (per toets kostte dit eerst seconden bij 100.000 tekens).
  func tekst(_ t: String, uit: Bool = false, uitBij: (@Sendable (String) -> Bool)? = nil, nu: Date = Date()) {
    invoerrust.plan(t, werk: { t in
      let uit = uit || (uitBij?(t) ?? false)
      let p = !uit && t.trimmingCharacters(in: .whitespaces) == "/"
      return (p, uit || p ? nil : Vormen.herken(t, nu: nu), uit || p)
    }, klaar: { [weak self] (p: Bool, nieuw: Vorm?, geen: Bool) in
      guard let self else { return }
      let v = self.metAgenda(self.metBotsing(geen ? self.volger.zie("", nil) : self.volger.zie(t, nieuw)))
      if p != self.palet { self.palet = p }
      if v != self.vorm { self.vorm = v }
    })
  }
  /// Wacht tot de herkenning van een lange tekst klaar is; `herkend`: hoe vaak die echt draaide (toets-plakken).
  func rust() async { await invoerrust.rust() }
  var herkend: Int { invoerrust.keer }
  private let invoerrust = Invoerrust()
  func zetVast() { volger.zetVast(); vorm = metAgenda(metBotsing(volger.getoond)) }

  // De agenda per titel (AgendaKiezer): Melo kiest buiten de main actor, even na de laatste toets. Koos jij er zelf een op
  // de kaart, dan blijft die staan tot de kaart weg is.
  private var agendaVoor = ""
  private var agendaGekozen: AgendaKiezer.Agenda?
  private var agendaZelf: AgendaKiezer.Agenda?
  private var agendaZoek: Task<Void, Never>?
  private func metAgenda(_ v: Vorm?) -> Vorm? {
    guard var v, v.soort == .afspraak, v.zeker, AgendaKiezer.magLezen else { return v }
    if let a = agendaZelf { v.agenda = a; return v }
    let sleutel = v.titel + "\n" + v.plek
    if sleutel == agendaVoor { v.agenda = agendaGekozen; return v }
    agendaVoor = sleutel; agendaZoek?.cancel()
    v.agenda = agendaGekozen
    let titel = v.titel, plek = v.plek
    agendaZoek = Task { [weak self] in
      try? await Task.sleep(for: .milliseconds(250))
      guard !Task.isCancelled else { return }
      let a = await Task.detached { () -> AgendaKiezer.Agenda? in
        let w = EKEventStore(); return AgendaKiezer.voor(titel: titel, plek: plek, winkel: w, anders: Plannen.agenda(w))
      }.value
      guard let self, !Task.isCancelled, self.agendaVoor == sleutel else { return }
      self.agendaGekozen = a
      if var w = self.vorm, w.soort == .afspraak, self.agendaZelf == nil, w.agenda != a { w.agenda = a; self.vorm = w }
    }
    return v
  }

  /// Jij koos op de kaart een andere agenda: op de kaart en onthouden voor de volgende keer.
  func kiesAgenda(_ a: AgendaKiezer.Agenda) {
    agendaZelf = a
    if var w = vorm { w.agenda = a; vorm = w; AgendaKiezer.onthoud(titel: w.titel, agenda: a.id) }
  }

  // De botsing per begin en duur onthouden: tijdens het typen verandert de tijd zelden, en de agenda lezen gebeurt buiten
  // de main actor, even na de laatste toets.
  private var botsVoor: (Date, Int)?
  private var botsTekst = ""
  private var botsZoek: Task<Void, Never>?
  private func metBotsing(_ v: Vorm?) -> Vorm? {
    guard var v, v.soort == .afspraak, v.zeker, let b = v.begin else { return v }
    if let (ob, om) = botsVoor, ob == b, om == v.minuten { v.botsing = botsTekst; return v }
    botsVoor = (b, v.minuten); botsTekst = ""; botsZoek?.cancel()
    let m = v.minuten
    botsZoek = Task { [weak self] in
      try? await Task.sleep(for: .milliseconds(250))
      guard !Task.isCancelled else { return }
      let blok = await Task.detached { Vormen.botsing(b, minuten: m, met: Vormen.bezet(b, minuten: m)) }.value
      guard let self, !Task.isCancelled, let (ob, om) = self.botsVoor, ob == b, om == m else { return }
      self.botsTekst = blok.map(Vormen.botsingTekst) ?? ""
      if var w = self.vorm, w.begin == b, w.minuten == m, w.soort == .afspraak, w.botsing != self.botsTekst { w.botsing = self.botsTekst; self.vorm = w }
    }
    return v
  }
  func leeg() { invoerrust.stop(); _ = volger.zie("", nil); vorm = nil; palet = false; agendaZelf = nil; agendaVoor = ""; agendaGekozen = nil }
}

// MARK: de kaart

/// De kaart onder de tekst in de invoerbalk. Voor iPhone en Mac hetzelfde; `toetsen` zet de toetsen erbij (Mac).
struct VormKaart: View {
  let vorm: Vorm
  var toetsen = false
  var bezig = false
  let voegToe: () -> Void
  let vraagMelo: () -> Void
  let leeg: () -> Void
  let zetVast: () -> Void
  /// Een andere agenda gekozen op de kaart (nil: geen keuzeknop).
  var kiesAgenda: ((AgendaKiezer.Agenda) -> Void)? = nil
  @Environment(\.accessibilityReduceMotion) private var minderBeweging

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(vorm.soort.naam + (vorm.soort == .som ? "" : " · " + vorm.soort.waar)).font(.system(size: 13)).foregroundStyle(.secondary).lineLimit(1)
      VormInhoud(vorm: vorm, kiesAgenda: kiesAgenda)
      if vorm.zeker { onderkant }
      else {
        // Vaag: ↩ vraagt het Melo; vastzetten maakt er een echte kaart van.
        Text(toetsen ? rekenTekst("Tab zet hem vast, ↩ vraagt het Melo", "Tab keeps it, ↩ asks Melo", "Tab hält sie fest, ↩ fragt Melo")
                     : rekenTekst("Tik om vast te zetten", "Tap to keep", "Tippen zum Festhalten"))
          .font(.system(size: 13)).foregroundStyle(.secondary)
      }
    }
    .padding(.horizontal, 6).padding(.top, 4)
    .opacity(vorm.zeker ? 1 : 0.5)
    .contentShape(Rectangle())
    .onTapGesture { if !vorm.zeker { zetVast() } }
    .animation(Beweging.groei, value: vorm)
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("vormKaart")
  }

  private var onderkant: some View {
    HStack(spacing: 8) {
      Button(action: leeg) {
        HStack(spacing: 5) {
          if toetsen { ToetsTeken("esc") } else { Image(systemName: "xmark").font(.system(size: 12, weight: .semibold)) }
          Text(rekenTekst("leegmaken", "to clear", "leeren"))
        }
        .font(.system(size: 13)).foregroundStyle(.secondary).frame(minHeight: 32).contentShape(Rectangle())
      }
      .buttonStyle(.plain).accessibilityIdentifier("vormLeeg")
      .accessibilityLabel(rekenTekst("Leegmaken", "Clear", "Leeren"))
      Spacer(minLength: 0)
      if vorm.soort != .som {
        Button(action: vraagMelo) {
          Text(rekenTekst("Vraag Melo", "Ask Melo", "Frag Melo")).font(.system(size: 14)).foregroundStyle(.secondary)
            .padding(.horizontal, 8).frame(minHeight: 32).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier("vormVraag")
      }
      Button(action: voegToe) {
        HStack(spacing: 6) {
          Text(vorm.soort.knop).fontWeight(.semibold).lineLimit(1)
          if toetsen { Image(systemName: "return").font(.system(size: 11, weight: .semibold)).opacity(0.7) }
        }
        .font(.system(size: 14)).foregroundStyle(.background)
        .padding(.horizontal, 14).frame(height: 34)
        .background(Capsule().fill(.primary))  // zwart in licht, wit in donker
      }
      .buttonStyle(.plain).disabled(bezig)
      .accessibilityIdentifier("vormToevoegen")
    }
  }
}

/// Wat er op de kaart staat (titel, dag, tijd, plek, mensen, items of de uitkomst). Ook voor PlanKaart en KlaarKaart.
struct VormInhoud: View {
  let vorm: Vorm
  /// Met deze: de agenda is een knop met je andere agenda's (één klik). Zonder (KlaarKaart): alleen de naam.
  var kiesAgenda: ((AgendaKiezer.Agenda) -> Void)? = nil

  /// "Donderdag 5 nov · 19:30 · Noma · Priya". Een geraden tijd krijgt een vraagteken.
  private var regel: String {
    var delen: [String] = []
    if let d = vorm.dag { delen.append(vorm.herhaling.map { $0.tekst(d) } ?? Vormen.dagTekst(d)) }
    if let b = vorm.begin { delen.append(Vormen.tijdTekst(b) + (vorm.tijdGeraden ? "?" : "")) }
    else if vorm.soort == .herinnering { delen.append(rekenTekst("Hele dag", "All day", "Ganztägig")) }
    if !vorm.plek.isEmpty { delen.append(vorm.plek) }
    delen += vorm.personen
    return delen.joined(separator: " · ")
  }

  var body: some View {
    switch vorm.soort {
    case .som:
      VStack(alignment: .leading, spacing: 4) {
        Text(vorm.titel).font(.system(size: 14)).foregroundStyle(.secondary).lineLimit(1)
        Text("= " + vorm.uitkomst).font(.system(size: 26, weight: .semibold)).tracking(-0.5).monospacedDigit()
          .contentTransition(.numericText()).textSelection(.enabled)
      }
    case .lijst:
      VStack(alignment: .leading, spacing: 8) {
        Text(vorm.titel).font(.system(size: 17, weight: .semibold))
        ForEach(Array(vorm.items.enumerated()), id: \.offset) { _, item in
          HStack(spacing: 10) {
            Circle().strokeBorder(Color.primary.opacity(0.3), lineWidth: 1.5).frame(width: 16, height: 16)
            Text(item).font(.system(size: 15))
          }
        }
        if let d = vorm.dag { Text(Vormen.dagTekst(d)).font(.system(size: 14)).foregroundStyle(.secondary) }
      }
    case .afspraak, .herinnering:
      // Eén regel onder de titel: dag, tijd, plek en wie erbij is (1 nov: "veeeeel cleaner"; eerder grijze chips met icoontjes).
      VStack(alignment: .leading, spacing: 3) {
        Text(vorm.titel).font(.system(size: 15, weight: .semibold)).lineLimit(2)
        Text(regel).font(.system(size: 13)).foregroundStyle(.secondary).monospacedDigit().lineLimit(2)
          .accessibilityHint(vorm.tijdGeraden ? rekenTekst("Tijd niet genoemd", "Time not given", "Zeit nicht genannt") : "")
        if !vorm.botsing.isEmpty {
          Label {
            Text(vorm.botsing).font(.system(size: 14)).foregroundStyle(.secondary).lineLimit(2)
          } icon: {
            Image(systemName: "calendar.badge.exclamationmark").font(.system(size: 13)).foregroundStyle(Color.orange)
          }
          .transition(.opacity)
          .accessibilityIdentifier("vormBotsing")
        }
        if vorm.soort == .afspraak, let a = vorm.agenda { AgendaRegel(agenda: a, kies: kiesAgenda).padding(.top, 2) }
      }
    }
  }
}

extension Vorm {
  /// Wat het model wil inplannen (PlanTool) als dezelfde kaart als bij typen.
  init(_ p: PlanPunt) {
    self.init(soort: p.herinnering ? .herinnering : .afspraak, titel: p.titel,
              dag: Calendar.current.startOfDay(for: p.begin), begin: p.metTijd ? p.begin : nil, minuten: p.minuten, plek: p.plek)
    agenda = p.agenda
  }
}

/// De agenda op de kaart: een stip in de kleur uit Agenda en de naam. Met `kies` een menu met je andere agenda's per bron
/// (iCloud, Gmail), zoals in Apple Agenda; de huidige met een vinkje.
struct AgendaRegel: View {
  let agenda: AgendaKiezer.Agenda
  var kies: ((AgendaKiezer.Agenda) -> Void)?

  private var label: some View {
    HStack(spacing: 6) {
      Circle().fill(AgendaRegel.kleur(agenda)).frame(width: 8, height: 8)
      Text(agenda.naam).lineLimit(1)
      if kies != nil { Image(systemName: "chevron.up.chevron.down").font(.system(size: 9, weight: .semibold)).foregroundStyle(.tertiary) }
    }
    .font(.system(size: 13)).foregroundStyle(.secondary)
  }

  static func kleur(_ a: AgendaKiezer.Agenda) -> Color {
    a.kleur.count >= 3 ? Color(red: a.kleur[0], green: a.kleur[1], blue: a.kleur[2]) : Color.secondary
  }

  var body: some View {
    if let kies {
      Menu {
        let lijst = AgendaKiezer.voorMenu()
        ForEach(Array(Dictionary(grouping: lijst, by: \.bron).sorted { $0.key < $1.key }), id: \.key) { bron, agendas in
          Section(bron) {
            ForEach(agendas) { a in
              Button { kies(a) } label: {
                if a.id == agenda.id { Label(a.naam, systemImage: "checkmark") } else { Text(a.naam) }
              }
            }
          }
        }
      } label: { label.contentShape(Rectangle()) }
      .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
      .accessibilityIdentifier("vormAgenda")
      .accessibilityLabel(rekenTekst("Agenda: \(agenda.naam)", "Calendar: \(agenda.naam)", "Kalender: \(agenda.naam)"))
      .help(rekenTekst("Kies een andere agenda", "Choose another calendar", "Anderen Kalender wählen"))
    } else {
      label.accessibilityIdentifier("vormAgenda")
    }
  }
}

/// Na "Zet erin": wat erin staat, als kaart in het gesprek in plaats van een zin (zoals Sana: "Invite sent").
/// De knop opent Agenda of Herinneringen.
struct KlaarKaart: View {
  let vormen: [Vorm]
  /// Uit een bewaard gesprek (8 nov, zoals ronde 1 op de iPhone): wanneer Melo het erin zette. Dan "In Agenda gezet op …" in
  /// plaats van "Staat in Agenda": Melo kijkt niet opnieuw in je agenda, en de afspraak kan sindsdien verplaatst of gewist zijn.
  var gezetOp: Date? = nil
  /// Buiten de app meteen erin gezet (Meteen, Plannen.swift): de id om het terug te draaien. Nil: geen knop.
  var terug: String? = nil
  @State private var teruggedraaid = false
  @State private var draait = false
  private var agenda: Bool { vormen.contains { $0.soort == .afspraak } }
  private var kop: String {
    if teruggedraaid {
      return rekenTekst("Teruggedraaid: staat er niet meer in", "Undone: no longer in there", "Rückgängig gemacht: nicht mehr eingetragen")
    }
    if let gezetOp {
      let d = gezetOp.formatted(.dateTime.day().month(.abbreviated).hour().minute())
      return agenda ? rekenTekst("In Agenda gezet op \(d)", "Added to Calendar on \(d)", "Am \(d) in den Kalender eingetragen")
                    : rekenTekst("In Herinneringen gezet op \(d)", "Added to Reminders on \(d)", "Am \(d) in Erinnerungen eingetragen")
    }
    return agenda ? (vormen.compactMap(\.agenda).first.map { a in rekenTekst("Staat in \(a.naam)", "Added to \(a.naam)", "In \(a.naam)") }
                     ?? rekenTekst("Staat in Agenda", "Added to Calendar", "Im Kalender"))
                  : rekenTekst("Staat in Herinneringen", "Added to Reminders", "In Erinnerungen")
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Label {
        Text(kop)
      } icon: {
        Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(Color(hex: 0x1A8CFF))
      }
      .font(.system(size: 13)).foregroundStyle(.secondary)
      ForEach(Array(vormen.enumerated()), id: \.offset) { _, v in VormInhoud(vorm: v).opacity(teruggedraaid ? 0.45 : 1) }
      if !teruggedraaid {
        HStack(spacing: 8) {
          Button(action: open) {
            Text(agenda ? rekenTekst("Open Agenda", "Open Calendar", "Kalender öffnen")
                        : rekenTekst("Open Herinneringen", "Open Reminders", "Erinnerungen öffnen"))
              .font(.system(size: 13)).foregroundStyle(.primary)
              .padding(.horizontal, 12).frame(height: 30)
              .background(Capsule().strokeBorder(Color.primary.opacity(0.15)))
              .contentShape(Capsule())
          }
          .buttonStyle(.plain).accessibilityIdentifier("klaarOpen")
          // Meteen erin gezet (buiten de app): terug met één klik, zonder eerst een vraag.
          if let terug {
            Button {
              draait = true
              Task { @MainActor in
                if await Meteen.draaiTerug(terug) != nil { withAnimation(Beweging.groei) { teruggedraaid = true } }
                draait = false
              }
            } label: {
              Text(rekenTekst("Terugdraaien", "Undo", "Rückgängig"))
                .font(.system(size: 13)).foregroundStyle(.secondary)
                .padding(.horizontal, 10).frame(height: 30).contentShape(Rectangle())
            }
            .buttonStyle(.plain).disabled(draait).accessibilityIdentifier("klaarTerug")
          }
        }
      }
    }
    .padding(18)
    .frame(maxWidth: 440, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.background))
    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.primary.opacity(0.07)))
    .transition(Beweging.komt(.opacity.combined(with: .scale(scale: 0.97, anchor: .topLeading))))
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("klaarKaart")
  }

  private func open() {
    #if os(macOS)
    let app = agenda ? "/System/Applications/Calendar.app" : "/System/Applications/Reminders.app"
    NSWorkspace.shared.open(URL(fileURLWithPath: app))
    #else
    let begin = vormen.first.flatMap { $0.begin ?? $0.dag } ?? Date()
    if let u = URL(string: agenda ? "calshow:\(begin.timeIntervalSinceReferenceDate)" : "x-apple-reminderkit://") { UIApplication.shared.open(u) }
    #endif
  }
}

/// Een grijs bolletje met icoon en tekst: dag en tijd. `geraden`: niet genoemd, de app koos (zie Vormen.maaltijd).
/// Een toets zoals op het toetsenbord ("esc").
private struct ToetsTeken: View {
  let t: String
  init(_ t: String) { self.t = t }
  var body: some View {
    Text(t).font(.system(size: 11, weight: .medium)).padding(.horizontal, 5).frame(height: 18)
      .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
  }
}

/// "/": de soorten die Melo nu al afmaakt, elk met een voorbeeld. Een tik zet het voorbeeld in de invoer.
struct VormPalet: View {
  let kies: (String) -> Void
  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(rekenTekst("Typ en het wordt een kaart", "Type and it becomes a card", "Tippe und es wird eine Karte"))
        .font(.system(size: 13)).foregroundStyle(.secondary).padding(.horizontal, 6).padding(.bottom, 6)
      ForEach(VormSoort.allCases, id: \.self) { s in
        Button { kies(s.voorbeeld) } label: {
          HStack(spacing: 10) {
            Image(systemName: s.icoon).font(.system(size: 13, weight: .semibold)).foregroundStyle(Color(hex: 0x1A8CFF))
              .frame(width: 28, height: 28).background(Color(hex: 0x1A8CFF).opacity(0.12), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
              Text(s.naam).font(.system(size: 15, weight: .medium)).foregroundStyle(.primary)
              Text(s.voorbeeld).font(.system(size: 13)).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
          }
          .padding(.horizontal, 6).padding(.vertical, 5).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("vormPalet-\(s.rawValue)")
      }
    }
    .padding(.top, 4)
  }
}

// MARK: - Datums en tijden uit de vraag, uitgerekend door de app (12 nov 2026)
// Gemma 4 E4B rekent "maandag", "over drie dagen" en "half drie" vaak fout om (meting 11 nov: half drie werd 15:30, maandag
// de verkeerde week). De app rekent ze hier zelf uit, met dezelfde lezer als de typkaart (Vormen.dagEnTijd), en het model
// krijgt de uitkomst als nagekeken feit na de vraag. Het model rekent dan niets meer zelf.
enum Datumfeiten {
  /// "half drie", "kwart over 4", "om half 3", "om 8", "om acht uur". Kloktijden met cijfers (14:30) zijn al duidelijk, en
  /// "drie uur" zonder "om" kan ook een duur zijn: die blijven staan.
  static let tijdUitdrukking = Vormen.rx("(?<!\\p{L})(?:(?:om|um|at)\\s+)?(?:half|halb|kwart over|kwart voor|viertel nach|viertel vor)\\s+(?:\\d{1,2}|een|één|twee|drie|vier|vijf|zes|zeven|acht|negen|tien|elf|twaalf|eins|zwei|drei|fünf|sechs|sieben|neun|zehn|zwölf)(?![\\p{L}\\d:.])|(?<!\\p{L})(?:om|um)\\s+(?:\\d{1,2}(?:\\s*(?:uur|uhr))?|(?:een|één|twee|drie|vier|vijf|zes|zeven|acht|negen|tien|elf|twaalf|eins|zwei|drei|fünf|sechs|sieben|neun|zehn|zwölf)\\s+(?:uur|uhr))(?![\\p{L}\\d:.])")
  static let alleenWeek = Vormen.rx("^(?:volgende week|komende week|next week|nächste woche)$")

  /// Elke dag- en tijduitdrukking uit de vraag met wat hij betekent. Leeg als er niets uit te rekenen viel.
  static func feiten(_ vraag: String, nu: Date = Date()) -> [(woorden: String, betekent: String)] {
    let ns = vraag as NSString, alles = NSRange(location: 0, length: ns.length)
    let dag = DateFormatter(); dag.locale = Vormen.locale; dag.setLocalizedDateFormatFromTemplate("EEEEdMMMMyyyy")
    let uur = DateFormatter(); uur.locale = Locale(identifier: "en_GB"); uur.dateFormat = "HH:mm"
    // Dagen: "maandag", "volgende week vrijdag", "over drie dagen". Aangrenzende stukken samen ("over twee weken op dinsdag",
    // "zaterdag 7 november"), zoals dagEnTijd ze samen leest.
    var stukken = (Vormen.dagUitdrukking.matches(in: vraag, range: alles) + Vormen.vanafNu.matches(in: vraag, range: alles))
      .map(\.range).sorted { $0.location < $1.location }
    var samen: [NSRange] = []
    for r in stukken {
      if let v = samen.last, r.location <= v.location + v.length + 4 {
        let tussen = r.location > v.location + v.length ? ns.substring(with: NSRange(location: v.location + v.length, length: r.location - v.location - v.length)) : ""
        if tussen.trimmingCharacters(in: .whitespaces).isEmpty || ["op", "on", "am", ","].contains(tussen.trimmingCharacters(in: .whitespaces).lowercased()) {
          samen[samen.count - 1] = NSUnionRange(v, r); continue
        }
      }
      samen.append(r)
    }
    stukken = samen
    var uit: [(String, String)] = []
    func voegToe(_ w: String, _ b: String) { if !uit.contains(where: { $0.0.lowercased() == w.lowercased() }) { uit.append((w, b)) } }
    let k = Calendar.current
    for r in stukken {
      let w = ns.substring(with: r).trimmingCharacters(in: .whitespacesAndNewlines)
      let kaal = w.lowercased().replacingOccurrences(of: "^((op|on|am)\\s+)+", with: "", options: .regularExpression)
      if ["vandaag", "today", "heute"].contains(kaal) { continue }
      if Vormen.treft(alleenWeek, kaal) {
        let ma = Vormen.volgendeMaandag(nu)
        if let zo = k.date(byAdding: .day, value: 6, to: ma) { voegToe(w, "the week from \(dag.string(from: ma)) to \(dag.string(from: zo))") }
        continue
      }
      let d = Vormen.dagEnTijd(w, nu: nu)
      guard !d.twijfel, let datum = d.dag else { continue }
      // "over een uur", "over 20 minuten": een moment.
      if let u = d.uur, Vormen.treft(Vormen.vanafNu, w), let m = k.date(bySettingHour: u.0, minute: u.1, second: 0, of: datum) {
        voegToe(w, dag.string(from: datum) + " at " + uur.string(from: m)); continue
      }
      voegToe(w, dag.string(from: datum))
    }
    // Tijden: met het dagdeel uit de hele vraag ("half drie 's nachts" blijft 02:30, "half acht vanavond" wordt 19:30).
    let dagdeel = Vormen.treft(Vormen.ochtend, vraag) ? " ochtend" : Vormen.treft(Vormen.avond, vraag) ? " avond" : ""
    for m in tijdUitdrukking.matches(in: vraag, range: alles) {
      let w = ns.substring(with: m.range).trimmingCharacters(in: .whitespacesAndNewlines)
      guard let u = Vormen.dagEnTijd(w + dagdeel, nu: nu).uur, let t = k.date(bySettingHour: u.0, minute: u.1, second: 0, of: nu) else { continue }
      voegToe(w, uur.string(from: t))
    }
    return Array(uit.prefix(6))
  }

  /// De aanwijzing voor het model, of nil als de vraag geen dag of tijd noemt die de app kon uitrekenen.
  static func aanwijzing(_ vraag: String, nu: Date = Date()) -> String? {
    let f = feiten(vraag, nu: nu)
    guard !f.isEmpty else { return nil }
    let dag = DateFormatter(); dag.locale = Vormen.locale; dag.setLocalizedDateFormatFromTemplate("EEEEdMMMMyyyy")
    let regels = f.map { "\"\($0.woorden)\" is \($0.betekent)." }.joined(separator: " ")
    return "(Note for Melo: checked dates and times, worked out by the app. Today is \(dag.string(from: nu)). \(regels) Use exactly these; don't work out dates or times yourself.)"
  }
}
