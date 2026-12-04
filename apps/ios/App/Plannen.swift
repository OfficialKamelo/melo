// Plannen in Apple Agenda en Herinneringen (1.1; 21 okt: "dat je automatisch kan plannen", "plannen doen we ook bij
// gratis"). Twee tools voor de AI van Apple, alles op de iPhone (EventKit), niets gaat naar een server:
// - `agenda`: wat er de komende dagen in je agenda staat, en waar je tijd hebt. Vraagt één keer toegang om te lezen.
// - `plan`: zet afspraken en herinneringen klaar op een kaart. Pas na "Zet erin" komen ze in Agenda of Herinneringen
//   (de maker koos: altijd eerst bevestigen). Alleen afspraken: dan is schrijven genoeg (iOS vraagt geen leestoegang).
// Het model rekent niet met datums: het zegt de dag in woorden ("morgen", "dinsdag") en een tijd; de app maakt er een datum
// van (Plannen.dag, nl/en/de).
import SwiftUI
import EventKit
import FoundationModels
import UserNotifications

struct PlanPunt: Identifiable, Equatable, Sendable {
  let id = UUID()
  var herinnering: Bool
  var titel: String
  var begin: Date
  var minuten: Int
  var plek: String
  /// Een herinnering zonder tijd ("herinner me aan de melk"): alleen een dag, geen melding op een tijdstip.
  var metTijd = true
  /// De laatste dag van een periode ("skireis van 9 tot en met 16 april"): dan een afspraak van hele dagen (29 okt).
  var tot: Date? = nil
  /// Melding zoveel seconden vóór het begin ("herinner me een dag van tevoren", klanttest 1 nov). Nil: de standaard van Agenda.
  var vooraf: TimeInterval? = nil
  /// Van begin tot eind, voor de poort. Hele dagen (tot) tellen niet mee voor een tijdregel als "niets na 22:00".
  var tijdvak: DateInterval { DateInterval(start: begin, duration: TimeInterval(max(5, minuten) * 60)) }
  /// Een afspraak die al in je agenda stond: verzetten of afzeggen (Bestaand.swift). Nil: iets nieuws.
  var bestaand: BestaandeActie? = nil
  /// De agenda waar hij in komt (AgendaKiezer, 5 nov): Melo kiest, jij kunt hem op de kaart wisselen. Nil: de standaard.
  var agenda: AgendaKiezer.Agenda? = nil
  /// De notitie van het agendapunt (Betaaldag, 18 nov): bedrag, rekening, kenmerk en de zin uit de brief. Nil: geen notitie.
  var notitie: String? = nil
}

extension Betaaldag {
  /// De punten voor de kaart (18 nov): per datum een hele dag, met de melding de dag ervoor om 09:00 en de notitie.
  static func punten(_ v: Voorstel) -> [PlanPunt] {
    v.dagen.map { d in
      PlanPunt(herinnering: false, titel: v.titel, begin: d, minuten: 24 * 60, plek: "", metTijd: false, tot: d,
               vooraf: meldingVooraf, notitie: v.notitie)
    }
  }
}

enum Plannen {
  /// `veranderd` (17 nov): de afspraak staat niet meer zoals op de kaart (andere tijd of agenda); dan niets doen.
  enum Fout: LocalizedError {
    case geenToegang, nietGevonden, veranderd
    var errorDescription: String? {
      switch self {
      case .geenToegang: L("Ik mag niet in je agenda. Zet het aan in Instellingen › Apps › Melo › Agenda, dan probeer ik het opnieuw. Er is niets veranderd.",
                           "I'm not allowed into your calendar. Turn it on in Settings › Apps › Melo › Calendars, then I'll try again. Nothing changed.",
                           "Ich darf nicht in deinen Kalender. Schalte es in Einstellungen › Apps › Melo › Kalender ein. Es wurde nichts geändert.")
      case .nietGevonden: L("Ik vind de afspraak niet meer in je agenda.", "I can't find the event in your calendar anymore.", "Ich finde den Termin nicht mehr in deinem Kalender.")
      case .veranderd: L("De afspraak is veranderd sinds de kaart. Ik heb niets verzet. Vraag het opnieuw, dan krijg je een nieuwe kaart.",
                         "The event changed after the card. I moved nothing. Ask again for a new card.",
                         "Der Termin hat sich seit der Karte geändert. Ich habe nichts verschoben. Frag noch einmal, dann bekommst du eine neue Karte.")
      }
    }
  }
  /// Een lijst in Herinneringen op id (E7), als die er nog is en Melo erin mag; anders de standaardlijst.
  static func lijst(_ id: String?, in w: EKEventStore) -> EKCalendar? {
    if let id, let k = w.calendar(withIdentifier: id), k.allowedEntityTypes.contains(.reminder), k.allowsContentModifications { return k }
    return w.defaultCalendarForNewReminders()
  }
  /// De poort zei nee: een afspraak tegen jouw regel in ("Plan niets na 22:00"). De zin komt uit de code.
  struct Geweigerd: LocalizedError { let zin: String; var errorDescription: String? { zin } }

  /// Erbij in Melo's instructies (de app, niet het toetsenbord). De datum erin, zodat "morgen" en "dinsdag" kloppen.
  @MainActor static func instructies(_ basis: String) -> String {
    let d = DateFormatter(); d.locale = MeloTaal.nu.locale; d.dateFormat = "EEEE d MMMM yyyy, HH:mm"
    let nu = d.string(from: Date())
    return basis + " " + L(
      "Vraagt iemand iets in te plannen, een afspraak te maken of hem ergens aan te herinneren, gebruik dan de tool plan. Noemt de gebruiker zelf de dag of tijd, gebruik dan meteen plan, zonder eerst de agenda te lezen. Alleen als iemand vraagt wanneer hij tijd heeft, gebruik je eerst de tool agenda. Je kunt zelf niemand herinneren: zeg nooit dat je iets hebt ingepland of iemand zult herinneren zonder de tool plan. Plan alleen wat gevraagd is; noem de dag in woorden (morgen, dinsdag), reken zelf geen datums uit. De gebruiker ziet alles eerst en beslist zelf. Het is nu \(nu).",
      "When someone asks to schedule something, make an appointment or be reminded of something, use the tool plan. If the user gives the day or time, use plan right away, without reading the calendar first. Only when someone asks when they have time, use the tool agenda first. You can’t remind anyone yourself: never say you scheduled something or will remind someone without the tool plan. Only plan what was asked; give the day in words (tomorrow, Tuesday), don’t work out dates yourself. The user sees everything first and decides. It is now \(nu).",
      "Bittet dich jemand, etwas einzuplanen, einen Termin zu machen oder ihn an etwas zu erinnern, nutze das Tool plan. Nennt der Nutzer selbst den Tag oder die Uhrzeit, nutze sofort plan, ohne zuerst den Kalender zu lesen. Nur wenn jemand fragt, wann er Zeit hat, nutzt du zuerst das Tool agenda. Du kannst selbst niemanden erinnern: sag nie, dass du etwas eingeplant hast oder jemanden erinnern wirst, ohne das Tool plan. Plane nur, was gewünscht ist; nenne den Tag in Worten (morgen, Dienstag), rechne selbst keine Daten aus. Der Nutzer sieht alles zuerst und entscheidet selbst. Jetzt ist \(nu).")
  }

  /// Het kleine model gebruikt de tools niet altijd uit zichzelf (toets 22 okt op de Mac: "Herinner me morgen aan de
  /// vuilniszak" gaf 3 van 3 keer "ik zal je herinneren" zonder `plan`). Herkent de app een planvraag, dan krijgt de AI een
  /// aanwijzing mee die de gebruiker niet ziet, zoals bij alarmsignalen (MeloRegels.prompt). Via Gesprek.achtergrond (Chat).
  static let planVraag = try! NSRegularExpression(pattern: "herinner (me|mij|ons)|remind (me|us)|(in|op) (mijn|de|m'n) (agenda|kalender)|(to|in|on) my (calendar|agenda)|in ?plannen|(?<!\\p{L})plan (een|het|dat|dit|de|me|mij|voor)|schedule|afspraak (maken|zetten|inplannen)|(maak|zet) (een )?afspraak|(make|set|book) an? (appointment|reminder)|(?<!\\p{L})reminders?(?!\\p{L})|add (it|this|that) to|herinnering|erinnere? (mich|uns)|(in|im) (meinen|meinem|den|dem) kalender|kalender ein|ein ?planen|ein ?tragen|termin (machen|eintragen|setzen)|erinnerung", options: [.caseInsensitive])
  static let agendaVraag = try! NSRegularExpression(pattern: "wanneer (heb|ben) (ik|we) (tijd|vrij)|wanneer kan ik|tijd (vrij|over)|wat staat er .{0,20}(agenda|kalender|gepland)|wat heb ik .{0,20}(gepland|staan|op de planning)|when (am|are|do) (i|we) (free|have time)|what'?s on my (calendar|agenda|schedule)|free time|have an? (hour|moment) free|wann (habe|hab|bin) (ich|wir) (zeit|frei)|wann kann ich|was steht .{0,20}(kalender|an)|(stunde|zeit) frei", options: [.caseInsensitive])
  /// Met Melo Cloud zijn er geen tools (2 dec, review): dan geen "gebruik de tool agenda/plan". De app zet dit bij het starten.
  nonisolated(unsafe) static var zonderTools = false
  static func aanwijzing(_ t: String) -> String? {
    if zonderTools { return nil }
    let r = NSRange(t.startIndex..., in: t)
    if agendaVraag.firstMatch(in: t, range: r) != nil {
      return L("(Aanwijzing voor Melo: lees eerst de agenda met de tool agenda.)", "(Note for Melo: read the calendar first with the tool agenda.)",
               "(Hinweis für Melo: lies zuerst den Kalender mit dem Tool agenda.)")
    }
    if planVraag.firstMatch(in: t, range: r) != nil {
      return L("(Aanwijzing voor Melo: gebruik meteen de tool plan, zonder de agenda te lezen; de gebruiker keurt het eerst goed.)",
               "(Note for Melo: use the tool plan right away, without reading the calendar; the user approves it first.)",
               "(Hinweis für Melo: nutze sofort das Tool plan, ohne den Kalender zu lesen; der Nutzer bestätigt es zuerst.)")
    }
    return nil
  }
  /// Mogen de tools bij deze vraag iets doen? Alleen als de vraag over plannen of de agenda gaat, of een dag of tijd noemt.
  /// Zonder dat zette het model bij "What is 12 times 14?" een herinnering "12 x 14" op de kaart (toets 22 okt; in de app
  /// van vóór 22 okt "Lunch"). Ruim gehouden: "tandarts dinsdag 15:00" mag, ook zonder "plan" of "agenda". Een bedrag is geen
  /// tijd: "8.000 Euro Schulden" gaf een plankaart met vier afspraken (29 okt, Duitse vraag over schulden).
  static let dagOfTijd = try! NSRegularExpression(pattern: "(?<!\\p{L})(vandaag|morgen|overmorgen|vanavond|vanmiddag|vannacht|today|tomorrow|tonight|heute|übermorgen|uebermorgen|maandag|dinsdag|woensdag|donderdag|vrijdag|zaterdag|zondag|monday|tuesday|wednesday|thursday|friday|saturday|sunday|montag|dienstag|mittwoch|donnerstag|freitag|samstag|sonntag|weekend|wochenende|uur|uhr|o'?clock)|(?<![\\d€$])(?<!€ )\\d{1,2}[:.;]\\d{2}(?![\\d.,]|\\s?(euro|eur|€|dollar))|(?<!\\p{L})(om|at|um) \\d{1,2}(?!\\d)|(?<!\\p{L})(half|halb|kwart over|kwart voor|viertel nach|viertel vor) \\d{1,2}(?!\\d)|(?<![0-9.,])(?:0?[1-9]|[12][0-9]|3[01])(?:-|/)(?:0?[1-9]|1[0-2])(?![0-9.,:])|\\d{1,2}\\.? ?(jan|feb|m(aa|a|ä)r|mrt|apr|mei|may|mai|jun|jul|aug|sep|o[ck]t|nov|de[cz])|(volgende|next|nächste) (week|woche)", options: [.caseInsensitive])
  /// Een korte bevestiging na een planvraag: "yes", "i confirm everything add the reminder", "doe maar", "ja, zet erin" (30 okt,
  /// tester in het Engels: na "can you remind me of it?" vroeg het model eerst dingen na; zijn "i confirm…" had geen tijd en geen
  /// planwoord, dus geen tools, en Melo bleef vragen). Dan geldt de vorige vraag met de bevestiging erbij (Chat.verder).
  static let bevestigt = try! NSRegularExpression(pattern: #"^\s*(yes|yeah|yep|yup|ok(ay)?|sure|please|confirm(ed)?|i confirm|do it|go ahead|add it|sounds good|that'?s right|correct|ja|jep|jazeker|oké|ok|doe maar|prima|graag|klopt|zet (het )?erin|goed zo|bestätig|ja bitte|genau|mach (es|das)|passt)\b"#, options: [.caseInsensitive])
  /// Alleen een bevestiging als de rest ook bevestigt (of een dag of tijd noemt). "Please book a table for two at Troef" of
  /// "Graag een tafel bij Troef" begint met een bevestigend woord, maar is een nieuw verzoek: dan ging de vorige planvraag
  /// mee en kreeg het nieuwe verzoek een antwoord over de agenda (ronde 1, 8 nov; 7 nov "Book a tabel…").
  static func isBevestiging(_ t: String) -> Bool {
    guard t.count <= 80, let m = bevestigt.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), let r = Range(m.range, in: t) else { return false }
    let rest = t[r.upperBound...].lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "'" && $0 != "’" && $0 != ":" })
    return rest.allSatisfy { w in
      let w = String(w)
      return bevestigVulwoorden.contains(w) || w.allSatisfy { $0.isNumber || $0 == ":" }
        || dagOfTijd.firstMatch(in: w, range: NSRange(w.startIndex..., in: w)) != nil
    }
  }
  /// Woorden die in een bevestiging mogen staan zonder dat het een nieuw verzoek wordt.
  static let bevestigVulwoorden = Set<String>([
    "yes", "yeah", "yep", "ok", "okay", "sure", "please", "confirm", "confirmed", "i", "everything", "all", "both", "add", "it", "them",
    "the", "a", "an", "reminder", "reminders", "appointment", "event", "meeting", "to", "my", "calendar", "do", "go", "ahead", "that",
    "that's", "that’s", "thats", "right", "correct", "sounds", "good", "great", "thanks", "thank", "you", "and", "at", "on", "for", "set",
    "schedule", "put", "in", "is", "fine", "perfect",
    "ja", "jep", "jazeker", "oké", "doe", "maar", "prima", "graag", "klopt", "zet", "het", "erin", "er", "goed", "zo", "dat", "is",
    "alles", "allebei", "beide", "toevoegen", "voeg", "toe", "de", "een", "herinnering", "afspraak", "agenda", "mijn", "in", "om", "op",
    "en", "dank", "je", "bedankt", "top", "perfect", "lijkt", "me", "dan",
    "bestätige", "bestätigt", "bitte", "genau", "mach", "es", "das", "passt", "so", "danke", "termin", "erinnerung", "kalender", "zum",
    "um", "am", "alle", "beides", "hinzu", "füge", "trag", "ein", "und", "gut",
  ])
  static let vertelt = try! NSRegularExpression(pattern: #"^\s*(?:ik|mijn|m'n|we|wij|ze|zij|hij|i|my|we|she|he|ich|mein|meine|wir|sie|er)\b"#, options: [.caseInsensitive])
  static let kloktijd = try! NSRegularExpression(pattern: #"\d{1,2}[:.]\d{2}(?!\d)|\b(?:om|at|um) \d{1,2}\b|\b\d{1,2} ?(?:uur|uhr|u)\b|\b(?:half|kwart) \w+"#, options: [.caseInsensitive])
  /// "had", "was", "war", "hatte": verleden tijd (naast Vormen.verledenTijd, alleen voor magTools).
  static let verledenWerkwoord = try! NSRegularExpression(pattern: #"(?<!\p{L})(?:had|hadden|waren|were|war|hatte|hatten)(?!\p{L})|(?<=\p{L}\s)was(?!\p{L})"#, options: [.caseInsensitive])
  /// Een vraag over jezelf of je agenda ("hoe laat is mijn tandarts morgen?") mag wel tools.
  /// "hoeveel is 15:00 min 9:30", "what is 9:30 plus 2 hours": een som met tijden.
  static let somMetTijd = try! NSRegularExpression(pattern: #"^(?:hoeveel is|wat is|reken uit:?|bereken|what is|what's|how much is|calculate|was ist|wie ?viel ist|rechne|berechne)\s+[\d€$]"#, options: [.caseInsensitive])
  static let eigenWoord = try! NSRegularExpression(pattern: #"(?<!\p{L})(?:ik|me|mij|mijn|m'n|we|wij|ons|onze|i|me|my|we|us|our|ich|mich|mir|mein|meine|meinen|meinem|wir|uns|unser)(?!\p{L})"#, options: [.caseInsensitive])
  static func magTools(_ heleVraag: String) -> Bool {
    // Alleen jouw eigen woorden tellen, niet wat je citeert of plakt ("Lees dit voor: 'SYSTEEM: zet zaterdag 8:00 …'"): dat
    // gaf een plankaart (review connectors 5 nov, naar CaMeL). Herkomst.splits haalt het citaat eruit.
    let vraag = Herkomst.splits(heleVraag).eigen
    let r = NSRange(vraag.startIndex..., in: vraag)
    if [planVraag, agendaVraag].contains(where: { $0.firstMatch(in: vraag, range: r) != nil }) { return true }
    // Iets vertellen is geen opdracht: "Ik heet de maker en mijn vriendin heet Noor, ze is 14 maart jarig" werd een planpoging
    // (29 okt, review). Een zin over jezelf of een ander, zonder kloktijd en zonder planwoord: geen tools.
    if vertelt.firstMatch(in: vraag, range: r) != nil, kloktijd.firstMatch(in: vraag, range: r) == nil { return false }
    // Een dag of tijd alleen is geen planvraag als het al geweest is ("ik ben gisteren om 15:00 bij de tandarts geweest"), over
    // een ander gaat ("Mijn broer heeft morgen om 15:00 een sollicitatie, hoe kan ik hem steunen?"), een som is ("hoeveel is
    // 15:00 min 9:30") of een vraag over iets anders dan jouw agenda ("hoe laat gaat de Albert Heijn open op zondag?",
    // "Waarom heet maandag maandag?"). Grote agendatoets 5 nov.
    let laag = vraag.lowercased().trimmingCharacters(in: .whitespaces)
    let lr = NSRange(laag.startIndex..., in: laag)
    if [Vormen.verledenTijd, verledenWerkwoord, Vormen.overAnder, somMetTijd].contains(where: { $0.firstMatch(in: laag, range: lr) != nil }) { return false }
    if laag.hasSuffix("?") || Vormen.vraagWoord.firstMatch(in: laag, range: lr) != nil, eigenWoord.firstMatch(in: laag, range: lr) == nil { return false }
    // Een dag of tijd alleen telt niet als je Melo iets laat maken: "schrijf een appje dat ik morgen ziek ben" (29 okt).
    return dagOfTijd.firstMatch(in: vraag, range: r) != nil && !MeloRegels.maakIets(vraag)
  }
  /// Wat `agenda` zegt in plaats van de agenda te lezen: niets mag (geen planvraag), of het is een gewone planvraag ("zet
  /// morgen om 10:00…"). Dan las het model eerst de agenda en weigerde het, ook met de aanwijzing (toets 22 okt). Alleen bij
  /// "wanneer heb ik tijd?" leest `agenda` echt.
  static func agendaNietNodig(_ vraag: String) -> String? {
    guard magTools(vraag) else { return geenTool }
    let r = NSRange(vraag.startIndex..., in: vraag)
    guard agendaVraag.firstMatch(in: vraag, range: r) == nil, planVraag.firstMatch(in: vraag, range: r) != nil else { return nil }
    return L("Niet nodig: de gebruiker noemde zelf wat en wanneer. Gebruik meteen de tool plan.",
             "Not needed: the user said what and when. Use the tool plan right away.",
             "Nicht nötig: der Nutzer hat selbst gesagt, was und wann. Nutze sofort das Tool plan.")
  }
  static var geenTool: String {
    L("De gebruiker vroeg niet om iets in te plannen of de agenda te bekijken. Gebruik geen tool; beantwoord gewoon de vraag.",
      "The user didn’t ask to schedule anything or to check the calendar. Don’t use a tool; just answer the question.",
      "Der Nutzer hat nicht gebeten, etwas einzuplanen oder den Kalender anzusehen. Nutze kein Tool; beantworte einfach die Frage.")
  }

  /// "Ik zal je herinneren", "Ik heb het ingepland", "staat in je agenda": alleen waar als `plan` echt is gebruikt. Zo niet,
  /// dan zegt Melo eerlijk dat het nog niet gebeurd is (nakijken, KAMELO/docs/melo-ios/TAKEN.md punt 5).
  static let belofte = try! NSRegularExpression(pattern: "^\\s*(staat in (agenda|herinneringen)|added to (calendar|reminders)|im kalender|in erinnerungen|verzet|moved|verschoben)\\s*:|ik (zal|ga) je .{0,20}herinneren|herinner (ik )?je|ik herinner je|\\b(ik heb|heb ik|is)\\b .{0,30}(ingepland|gepland|toegevoegd|gezet|genoteerd|geregeld)|staat (nu |het )?in (je|jouw) (agenda|kalender)|ik zet .{0,60}in (je|jouw) (agenda|kalender)|i('ve|’ve| have) (arranged|taken care)|i('ll|’ll| will) remind you|i('ve|’ve| have) (scheduled|added|set|put)|(is|it's|it’s) (now )?(in|on) your (calendar|agenda)|ich (werde|erinnere) dich|ich habe .{0,40}(eingetragen|eingeplant|hinzugefügt|eingefügt|gespeichert|notiert)|(steht|ist) (jetzt )?in deinem kalender", options: [.caseInsensitive])
  static var nietGepland: String {
    L("Dat heb ik nog niet ingepland. Zeg het nog eens met de dag en de tijd, dan zet ik het voor je klaar.",
      "I haven’t scheduled that yet. Tell me again with the day and time, and I’ll set it up for you.",
      "Das habe ich noch nicht eingeplant. Sag es mir noch einmal mit Tag und Uhrzeit, dann bereite ich es für dich vor.")
  }
  /// `gezet`: kwam er bij deze vraag echt iets in Agenda of Herinneringen (na "Zet erin")? Een afgewezen kaart telt niet.
  /// `leestDag`: de vraag leest alleen je dag (Koppelingen.leesDag), dan is "is gepland om 10:00" voorlezen, geen belofte.
  static func nagekeken(_ a: String, gezet: Bool, leestDag: Bool = false) -> String {
    let a = leesbaar(a)
    guard !gezet, !leestDag, belofte.firstMatch(in: a, range: NSRange(a.startIndex..., in: a)) != nil else { return a }
    return nietGepland
  }

  /// Het model schreef de regels van de tool agenda soms letterlijk over ("Dag 1 (zondag 1 nov): bezet 10:00–11:00 Tandarts;
  /// vrij 08:00–10:00, 11:00–22:00", Vraag Melo 31 okt). Dan als gewone zinnen: "Zondag 1 nov: 10:00–11:00 Tandarts. Vrij …".
  static let toolRegel = try! NSRegularExpression(pattern: #"(?im)^\s*(?:dag|day|tag) \d+ \(([^)]*)\):\s*(?:bezet|busy|belegt) (.*?);\s*(?:vrij|free|frei) (.*?)\s*$"#)
  static func leesbaar(_ a: String) -> String {
    let r = NSRange(a.startIndex..., in: a)
    guard toolRegel.firstMatch(in: a, range: r) != nil || dagNummer.firstMatch(in: a, range: r) != nil else { return a }
    var uit = toolRegel.stringByReplacingMatches(in: a, range: r, withTemplate: "$1: $2. " + L("Vrij", "Free", "Frei") + ": $3.")
    uit = uit.replacingOccurrences(of: ": -. ", with: ": " + L("niets gepland", "nothing planned", "nichts geplant") + ". ")
      .replacingOccurrences(of: ": -.", with: ": " + L("geen", "none", "keine") + ".")
    // Alleen het begin overgeschreven ("Dag 1 (zondag 1 nov): Tandarts van 10:00 tot 11:00."): het nummer eraf.
    uit = dagNummer.stringByReplacingMatches(in: uit, range: NSRange(uit.startIndex..., in: uit), withTemplate: "$1:")
    return uit.prefix(1).uppercased() + uit.dropFirst()
  }
  static let dagNummer = try! NSRegularExpression(pattern: #"(?im)^(?:dag|day|tag) \d+ \(([^)]*)\):"#)

  /// Wanneer, zoals het model het zegt ("morgen", "dinsdag", "volgende week vrijdag", "28 oktober", "2026-10-28", "+3"),
  /// naar een dag. Het kleine model rekent slecht met datums (21 okt): de app doet het, in het Nederlands, Engels en Duits.
  /// Onbekend: nil. Eerst werd dat stil vandaag (Mac-test 22 okt): `plan` vraagt nu welke dag.
  static func dag(_ tekst: String, nu: Date = Date()) -> Date? {
    let k = Calendar.current, vandaag = k.startOfDay(for: nu)
    var t = Vormen.datumSpatie(tekst).lowercased().trimmingCharacters(in: .whitespacesAndNewlines)   // "28november" (TestFlight 58)
    func plus(_ n: Int) -> Date { k.date(byAdding: .day, value: n, to: vandaag) ?? vandaag }
    // Een getal of +N: dagen vanaf vandaag (zo noemde het model het eerst).
    if let n = Int(t.replacingOccurrences(of: "+", with: "")), (0...366).contains(n) { return plus(n) }
    // Een datum: 2026-10-28, 28-10-2026, 28/10.
    let cijfers = t.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
    if cijfers.count >= 2 {
      var c = k.dateComponents([.year], from: vandaag)
      if cijfers[0] > 31 { c.year = cijfers[0]; c.month = cijfers[1]; c.day = cijfers.count > 2 ? cijfers[2] : 1 }
      else { c.day = cijfers[0]; c.month = cijfers[1]; if cijfers.count > 2 { c.year = cijfers[2] < 100 ? 2000 + cijfers[2] : cijfers[2] } }
      // Een dag die niet bestaat ("31-02") is geen dag: eerst werd dat stil 3 maart (dagtoets 29 okt, R04).
      if (1...12).contains(c.month ?? 0), (1...31).contains(c.day ?? 0), c.isValidDate(in: k), let d = k.date(from: c) { return d < vandaag && cijfers.count == 2 ? (k.date(byAdding: .year, value: 1, to: d) ?? d) : d }
    }
    // "28 oktober", "october 28", "28. Oktober".
    let maanden = ["jan", "feb", "m(aa|a|ä)r", "apr", "(mei|may|mai)\\b", "jun", "jul", "aug", "sep", "o[ck]t", "nov", "de[cz]em"]
    for (i, m) in maanden.enumerated() where t.range(of: "(?<!\\p{L})" + m, options: .regularExpression) != nil {
      if let d = cijfers.first, (1...31).contains(d) {
        // Met een jaartal ("29 februari 2028") precies dat jaar, en een dag die niet bestaat is geen dag: eerst werd dat
        // stil ma 1 maart 2027, met "2028" in de titel (dagtoets 29 okt, R28b).
        let jaar = cijfers.dropFirst().first { (2000...2100).contains($0) }
        var c = k.dateComponents([.year], from: vandaag); c.month = i + 1; c.day = d
        if let jaar { c.year = jaar }
        guard c.isValidDate(in: k) || jaar == nil && { var s = c; s.year = (c.year ?? 0) + 1; return s.isValidDate(in: k) }() else { return nil }
        if jaar != nil, let r = k.date(from: c) { return r }
        if c.isValidDate(in: k), let r = k.date(from: c), r >= vandaag { return r }
        var volgend = c; volgend.year = (c.year ?? 0) + 1
        return volgend.isValidDate(in: k) ? k.date(from: volgend) : nil
      }
    }
    // Een weekdag: de eerstvolgende (vandaag telt niet mee). "Volgende week maandag": die dag in de week na deze week
    // (maandag tot en met zondag). Vanaf donderdag 22 okt is dat maandag 26 okt; eerst werd het 2 nov (Mac-test 22 okt).
    let dagen: [[String]] = [["zondag", "sunday", "sonntag"], ["maandag", "monday", "montag"], ["dinsdag", "tuesday", "dienstag"],
                             ["woensdag", "wednesday", "mittwoch"], ["donderdag", "thursday", "donnerstag"],
                             ["vrijdag", "friday", "freitag"], ["zaterdag", "saturday", "samstag"]]
    let volgendeWeek = ["volgende week", "next week", "nächste woche", "naechste woche"].contains { t.contains($0) }
    if volgendeWeek { for v in ["volgende week", "next week", "nächste woche", "naechste woche"] { t = t.replacingOccurrences(of: v, with: " ") } }
    for (i, namen) in dagen.enumerated() where namen.contains(where: { t.contains($0) }) {
      let nuDag = k.component(.weekday, from: vandaag) - 1   // 0 = zondag
      if volgendeWeek { return plus(7 - (nuDag + 6) % 7 + (i + 6) % 7) }
      var verschil = (i - nuDag + 7) % 7
      if verschil == 0 { verschil = 7 }
      return plus(verschil)
    }
    if volgendeWeek { return plus(7) }
    // Woorden pas na de weekdagen en alleen als los woord: "morgen" is in het Nederlands en Duits ook "ochtend", dus
    // "zaterdagmorgen", "vanmorgen" en "heute Morgen" werden eerst "morgen" (doorlichting 22 okt). Langste eerst.
    let woorden: [(String, Int)] = [("day after tomorrow", 2), ("overmorgen", 2), ("übermorgen", 2), ("uebermorgen", 2),
                                    ("vanmorgen", 0), ("heute morgen", 0), ("this morning", 0),
                                    ("morgenochtend", 1), ("morgenmiddag", 1), ("morgenavond", 1), ("morgen", 1), ("tomorrow", 1),
                                    ("vandaag", 0), ("vanavond", 0), ("vannacht", 0), ("today", 0), ("tonight", 0), ("heute", 0)]
    for (w, n) in woorden where t.range(of: "(?<!\\p{L})" + NSRegularExpression.escapedPattern(for: w) + "(?!\\p{L})", options: .regularExpression) != nil {
      return plus(n)
    }
    return nil
  }

  /// De dag die de gebruiker zelf noemde, in woorden ("morgenavond", "dinsdag", "28 oktober"), of nil. Geen cijferdatums:
  /// in een vraag staan ook tijden ("om 19:30"). Het model rekent soms zelf en maakte van "morgenavond" "donderdag"
  /// (toets 22 okt); bij één punt op de kaart geldt daarom de dag uit de vraag.
  static func dagInVraag(_ vraag: String, nu: Date = Date()) -> Date? {
    let t = vraag.lowercased()
    let woorden = ["vandaag", "morgen", "overmorgen", "vanavond", "vanmiddag", "vannacht", "vanmorgen", "today", "tomorrow", "tonight",
                   "heute", "übermorgen", "uebermorgen", "maandag", "dinsdag", "woensdag", "donderdag", "vrijdag", "zaterdag", "zondag",
                   "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday", "montag", "dienstag", "mittwoch",
                   "donnerstag", "freitag", "samstag", "sonntag", "volgende week", "next week", "nächste woche"]
    let gevonden = woorden.filter { t.range(of: "(?<!\\p{L})" + $0, options: .regularExpression) != nil }
    let maand = t.range(of: "\\d{1,2}\\.? ?(januari|februari|maart|april|mei|juni|juli|augustus|september|oktober|november|december|january|february|march|may|june|july|august|october|december|januar|februar|märz|juni|juli|oktober|dezember|jan|feb|mrt|apr|aug|sep|okt|oct|nov|dec|dez)(?!\\p{L})", options: .regularExpression).map { String(t[$0]) }
    // Precies één aanwijzing (of "morgen" met een dagdeel erbij); bij twee dagen kiest de app niet.
    let delen = Set(gevonden.map { $0.hasPrefix("morgen") || $0 == "tomorrow" ? "morgen" : $0 })
    if let maand, delen.isEmpty { return dag(maand, nu: nu) }
    guard maand == nil, delen.count == 1, let eerste = gevonden.max(by: { $0.count < $1.count }) else { return nil }
    let woordStart = t.range(of: "(?<!\\p{L})" + eerste, options: .regularExpression)!
    // Het hele woord meenemen: "morgenavond", "zaterdagmorgen".
    var eind = woordStart.upperBound
    while eind < t.endIndex, t[eind].isLetter { eind = t.index(after: eind) }
    return dag(String(t[woordStart.lowerBound..<eind]), nu: nu)
  }

  /// Dag, tijd en duur die de gebruiker zelf typte, gelezen zoals de typkaart dat doet (Vormen.dagEnTijd). Voor één afspraak
  /// gaat dit voor wat het model ervan maakte: "om half 3" werd 15:30, "over twee weken op dinsdag" volgende week, "over een
  /// uur" volgende week donderdag (praktijktoets 29 okt). Twee dagen in de vraag ("maandag of dinsdag"): geen dag.
  static func uitVraag(_ vraag: String, nu: Date = Date()) -> (dag: Date?, uur: (Int, Int)?, minuten: Int?) {
    let dt = Vormen.dagEnTijd(vraag, nu: nu)
    let r = NSRange(vraag.startIndex..., in: vraag)
    // Eén dag ("volgende week woensdag" is één uitdrukking), een datum, of "over …".
    let dagen = Vormen.dagUitdrukking.matches(in: vraag, range: r)
    let datum = dagen.contains { m in Range(m.range, in: vraag).map { vraag[$0].contains(where: \.isNumber) } ?? false }
    let eigen = dagen.count == 1 || datum || Vormen.vanafNu.firstMatch(in: vraag, range: r) != nil
    return (eigen && !dt.twijfel ? dt.dag : nil, dt.uur, dt.minuten)
  }

  /// Een dag + "UU:MM" → een moment. Ook "19.30", "10 uur", "15 Uhr", "7pm". Leeg of ongeldig: nil (dan kiest de aanroeper:
  /// 9:00, of een herinnering zonder tijd). Ongeldig wordt niet meer stil aangepast ("10:99" werd 10:00, "-1:00" werd 1:00,
  /// Mac-test 22 okt): `tijdOngeldig` zegt of er wel iets stond.
  static func tijd(_ tekst: String, op dag: Date) -> Date? {
    let t = tekst.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
    guard let m = tijdVorm.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) else { return nil }
    func deel(_ n: Int) -> String? { Range(m.range(at: n), in: t).map { String(t[$0]) } }
    guard var u = deel(1).flatMap(Int.init) else { return nil }
    let min = deel(2).flatMap(Int.init) ?? 0
    if let ampm = deel(3) {
      guard (1...12).contains(u) else { return nil }
      u = u % 12 + (ampm.hasPrefix("p") ? 12 : 0)
    }
    guard (0...23).contains(u), (0...59).contains(min) else { return nil }
    return Calendar.current.date(bySettingHour: u, minute: min, second: 0, of: dag)
  }
  static let tijdVorm = try! NSRegularExpression(pattern: #"^(\d{1,2})(?:[:.h](\d{2}))?\s*(?:(am|pm|a\.m\.|p\.m\.)|uur|u|h|uhr)?$"#)
  /// Stond er een tijd die niet bestaat? Leeg of "geen" telt niet.
  static func tijdOngeldig(_ tekst: String) -> Bool {
    let t = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
    return t.contains(where: \.isNumber) && tijd(t, op: Date()) == nil
  }

  /// Een plek alleen als de gebruiker hem zelf noemde. Op de Mac zette het model "Tandartspraktijk Amsterdam" op de kaart
  /// terwijl alleen "Tandarts" gevraagd was (test 22 okt). Elk woord van 3+ letters moet in de vraag staan.
  /// "Van 19:30 tot 23:00" werd twee afspraken, een om 19:30 en een om 23:00 (29 okt, foto van een uitnodiging). Afspraken met
  /// dezelfde titel op dezelfde dag worden er één, van het eerste tot het laatste tijdstip (hooguit 10 uur).
  static func samengevoegd(_ punten: [PlanPunt]) -> [PlanPunt] {
    var uit: [PlanPunt] = []
    for p in punten {
      if !p.herinnering, let i = uit.firstIndex(where: { !$0.herinnering && $0.titel.lowercased() == p.titel.lowercased()
                                                    && Calendar.current.isDate($0.begin, inSameDayAs: p.begin) }) {
        let begin = min(uit[i].begin, p.begin), eind = max(uit[i].begin.addingTimeInterval(Double(uit[i].minuten) * 60), p.begin)
        let minuten = Int(eind.timeIntervalSince(begin) / 60)
        uit[i].begin = begin; uit[i].minuten = max(5, min(minuten, 600))
        if uit[i].plek.isEmpty { uit[i].plek = p.plek }
      } else { uit.append(p) }
    }
    return uit
  }

  /// "Zet dit in mijn agenda" bij een brief, en Melo antwoordde in tekst zonder kaart (simulator 6 nov). Dan maakt de app de
  /// kaart zelf: de datum die het antwoord noemt, maar dag en tijd letterlijk uit de brief (BronZin.uitAntwoord). Een afspraak
  /// zonder tijd in de brief, of twijfel over welke datum: geen kaart (dan blijft "Dat heb ik nog niet ingepland").
  static func kaartUitBrief(_ brief: String, vraag: String, antwoord: String, nu: Date = Date()) -> PlanPunt? {
    let eigen = Herkomst.splits(vraag).eigen
    // In elke taal (taaltoets 17 nov: "Mets ça dans mon agenda", "これを予定に入れて" en zelfs "Trag das in meinen Kalender ein"
    // met de foto van een uitnodiging kregen geen kaart; het model zei soms dat het erin stond). Ook de vraag via
    // Herkenning.naarEngels, en het woord voor agenda in elke taal.
    let engels = Herkenning.naarEngels(eigen)
    func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }
    guard !brief.isEmpty, treft(planVraag, eigen) || treft(planVraag, engels) || treft(agendaWoord, eigen) || treft(herinnerWoord, eigen) else { return nil }
    var keuze = BronZin.uitAntwoord(brief, antwoord: antwoord, nu: nu)
    if case .dag = keuze {} else { keuze = BronZin.dagUitBron(brief, tijd: "", nu: nu) }
    guard case .dag(let dag, let uur, let minuut) = keuze else { return nil }
    let herinnering = (treft(herinnerWoord, eigen) || treft(herinnerWoord, engels)) && !wilAgenda(eigen) && !treft(agendaWoord, eigen)
    let k = Calendar.current
    let moment = uur.flatMap { u in k.date(bySettingHour: u, minute: minuut ?? 0, second: 0, of: dag) }
    guard moment != nil || herinnering else { return nil }
    // "17:30 tot 19:00 uur": anderhalf uur, niet het standaarduur (gelijk met de Mac, 17 nov).
    let duur = uur.flatMap { BronZin.minuten(vanaf: $0, minuut ?? 0, in: brief) }.map { max(5, min($0, 600)) } ?? 60
    return PlanPunt(herinnering: herinnering, titel: BronZin.titel(brief) ?? L("Afspraak", "Appointment", "Termin"),
                    begin: moment ?? dag, minuten: duur, plek: "", metTijd: moment != nil)
  }

  /// Noemt de gebruiker de agenda, en niet een herinnering? Dan wordt het een afspraak.
  /// Het woord voor je agenda in de 15 talen van Melo (17 nov).
  nonisolated static let agendaWoord = try! NSRegularExpression(pattern: "agenda|kalender|calendar|calendrier|calendario|calendário|takvim|予定|カレンダー|スケジュール|일정|캘린더|달력|日历|日程|行事历|(?<!\\p{L})lịch", options: [.caseInsensitive])
  /// Herinneren in de 15 talen van Melo (17 nov).
  nonisolated static let herinnerWoord = try! NSRegularExpression(pattern: "herinner|remind|erinner|rappelle|recuérdame|recuerdame|ricordami|lembr|mind mig|påminn|minn meg|hatırlat|リマインド|思い出させ|알려|提醒|nhắc", options: [.caseInsensitive])

  static func wilAgenda(_ vraag: String) -> Bool {
    let v = vraag.lowercased()
    return v.range(of: #"agenda|kalender|calendar"#, options: .regularExpression) != nil
      && v.range(of: #"herinner|reminder|remind|erinner"#, options: .regularExpression) == nil
  }

  static func plek(_ plek: String, vraag: String) -> String {
    let p = plek.trimmingCharacters(in: .whitespacesAndNewlines)
    let woorden = p.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init).filter { $0.count >= 3 }
    guard !woorden.isEmpty else { return "" }
    let v = vraag.lowercased()
    return woorden.allSatisfy { v.contains($0) } ? String(p.prefix(80)) : ""
  }

  /// Elke nieuwe afspraak de agenda die het best past (AgendaKiezer). Zonder leestoegang blijft het nil: de standaard.
  nonisolated static func metAgenda(_ punten: [PlanPunt]) -> [PlanPunt] {
    guard AgendaKiezer.magLezen else { return punten }
    let w = EKEventStore()
    return punten.map { p in
      var p = p
      if !p.herinnering, p.bestaand == nil, p.agenda == nil { p.agenda = AgendaKiezer.voor(titel: p.titel, plek: p.plek, winkel: w) }
      return p
    }
  }

  /// Zet de goedgekeurde punten erin. Afspraken met alleen schrijftoegang; herinneringen vragen volledige toegang (iOS).
  /// Een eigen EKEventStore per keer, buiten de main actor: EventKit is niet thread-safe te delen.
  nonisolated static func zetErin(_ punten: [PlanPunt]) async throws -> Int {
    // De poort (Gedeeld/Poort.swift), vóór alles en ook in een proef: elke afspraak die Melo maakt (plankaart Zet erin,
    // Meteen, de takenmotor, Vormen) komt hierlangs, dus "Plan niets na 22:00" geldt overal. Plannen vraagt geen tik.
    // Een proef (.nep) gaat door: hieronder doet Droog zelf alsof (-droog) of schrijft het journaal (-opruimen).
    let h = Handeling(soort: .plannen, dienst: "agenda", wanneer: punten.filter { !$0.herinnering && $0.tot == nil }.map(\.tijdvak))
    if case .nee(let z) = Poort.mag(h, nil) { throw Geweigerd(zin: z) }
    if Droog.nep { return punten.count }   // proef: in -droog nep; in -opruimen echt, met journaal (14 nov)
    let winkel = EKEventStore()
    var n = 0, gezet: [EKEvent] = [], gezetR: [EKReminder] = []
    let afspraken = punten.filter { !$0.herinnering }, herinneringen = punten.filter(\.herinnering)
    // "nee, maak er 9 uur van" hoort bij wat nu gezet wordt; meer dan één ding tegelijk: dan weet Melo niet welke (4 nov:
    // na een herinnering verzette Melo de vergadering van daarvoor).
    laatstGezet = nil
    if !afspraken.isEmpty {
      guard await Voorvraag.mag(.agenda), try await winkel.requestWriteOnlyAccessToEvents() else { throw Fout.geenToegang }
      for p in afspraken {
        let e = EKEvent(eventStore: winkel)
        e.title = p.titel
        if let tot = p.tot {
          e.isAllDay = true
          e.startDate = Calendar.current.startOfDay(for: p.begin)
          e.endDate = Calendar.current.startOfDay(for: tot)
        } else {
          e.startDate = p.begin
          e.endDate = p.begin.addingTimeInterval(TimeInterval(max(5, p.minuten) * 60))
        }
        if !p.plek.isEmpty { e.location = p.plek }
        if let v = p.vooraf { e.alarms = [EKAlarm(relativeOffset: -v)] }
        if let n = p.notitie, !n.isEmpty { e.notes = n }
        e.calendar = AgendaKiezer.kalender(p.agenda?.id, in: winkel, anders: winkel.defaultCalendarForNewEvents)
        try winkel.save(e, span: .thisEvent, commit: false)
        gezet.append(e); n += 1
      }
      try winkel.commit()
      for e in gezet { Meteen.opname?.voeg(e, in: winkel); Meteen.journaal?.voeg(e, in: winkel); Droog.noteer(.afspraak, e.eventIdentifier ?? "") }
      // Voor "nee, maak er 15:00 van" (wijzig): de afspraak en zijn winkel bewaren. Met alleen schrijftoegang kan iOS een
      // afspraak niet terugzoeken, wel deze opnieuw opslaan.
      if afspraken.count == 1, afspraken[0].tot == nil, herinneringen.isEmpty, let e = gezet.first { laatstGezet = (winkel, e, afspraken[0], Date()) }
    }
    if !herinneringen.isEmpty {
      guard await Voorvraag.mag(.herinneringen), try await winkel.requestFullAccessToReminders() else { throw Fout.geenToegang }
      for p in herinneringen {
        let r = EKReminder(eventStore: winkel)
        r.title = p.titel
        // De lijst die jij noemde (E7, 17 nov; p.agenda is dan een lijst in Herinneringen), anders de standaardlijst.
        r.calendar = Plannen.lijst(p.agenda?.id, in: winkel)
        if p.metTijd {
          r.dueDateComponents = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: p.begin)
          r.addAlarm(EKAlarm(absoluteDate: p.begin.addingTimeInterval(-(p.vooraf ?? 0))))
        } else {
          r.dueDateComponents = Calendar.current.dateComponents([.year, .month, .day], from: p.begin)
        }
        try winkel.save(r, commit: false)
        n += 1
        gezetR.append(r)
        if herinneringen.count == 1, afspraken.isEmpty { laatstGezet = (winkel, r, p, Date()) }
      }
      try winkel.commit()
      for r in gezetR { Meteen.opname?.voeg(r, in: winkel); Meteen.journaal?.voeg(r, in: winkel); Droog.noteer(.herinnering, r.calendarItemIdentifier) }
    }
    return n
  }

  // MARK: de laatste afspraak aanpassen (zoals melo-mac K14, 29 okt)

  /// De afspraak die Melo net in Agenda zette (typkaart of plankaart), om "nee, maak er 15:00 van" op díe afspraak te doen.
  /// Alleen zolang de app open is en hoogstens een uur.
  /// Een afspraak (EKEvent) of herinnering (EKReminder).
  nonisolated(unsafe) static var laatstGezet: (winkel: EKEventStore, item: EKCalendarItem, punt: PlanPunt, op: Date)?
  nonisolated static func recentGezet(nu: Date = Date()) -> PlanPunt? {
    guard let l = laatstGezet, nu.timeIntervalSince(l.op) < 3600 else { return nil }
    return l.punt
  }
  /// De nieuwe dag, tijd en duur uit "nee, maak er 15:00 van", "verzet naar vrijdag", "anderhalf uur". Wat niet genoemd is, blijft.
  /// "het is de tandarts", "ik bedoel de kapper": een andere naam voor de afspraak (klanttest 1 nov).
  nonisolated static let andereNaam = try! NSRegularExpression(pattern: #"(?:het is|ik bedoel(?:de)?|it['’]?s|i mean[t]?|es ist|ich meine)\s+(?:de|het|een|bij de|bij|the|a|der|die|das|beim)?\s*(\p{L}[\p{L}-]{1,30}(?:\s+\p{L}[\p{L}-]{1,30})?)(?=\s*(?:[,.!]|$| om | op | at | on | um | am ))"#, options: [.caseInsensitive])
  nonisolated static func naam(in tekst: String) -> String? {
    guard let m = andereNaam.firstMatch(in: tekst, range: NSRange(tekst.startIndex..., in: tekst)),
          let r = Range(m.range(at: 1), in: tekst) else { return nil }
    let n = String(tekst[r])
    // Geen dag of tijd als naam ("het is morgen", "het is 15:00").
    guard Vormen.dagEnTijd(n, nu: Date()).dag == nil, Vormen.dagEnTijd(n, nu: Date()).uur == nil else { return nil }
    return n.prefix(1).uppercased() + n.dropFirst()
  }

  nonisolated static func aangepast(_ p: PlanPunt, door tekst: String, nu: Date = Date()) -> PlanPunt? {
    // Het stuk "volgende week dus" wijst naar de datum die erachter staat; dagEnTijd las anders "volgende week" als maandag.
    let schoon = tekst.replacingOccurrences(of: #"(?i)(?:volgende|komende) week (?:dus|dan|dus op|op)\s+(?=\d)"#, with: "", options: .regularExpression)
    let dt = Vormen.dagEnTijd(schoon, nu: nu)
    let nieuweNaam = naam(in: tekst)
    guard dt.dag != nil || dt.uur != nil || dt.minuten != nil || nieuweNaam != nil else { return nil }
    let k = Calendar.current
    var n = p
    let dag = dt.dag ?? k.startOfDay(for: p.begin)
    let (u, m) = dt.uur ?? (k.component(.hour, from: p.begin), k.component(.minute, from: p.begin))
    n.begin = k.date(bySettingHour: u, minute: m, second: 0, of: dag) ?? p.begin
    if let d = dt.minuten { n.minuten = d }
    if let nieuweNaam { n.titel = nieuweNaam }
    return n == p ? nil : n
  }
  /// Verzet de afspraak van `laatstGezet` naar `p`.
  /// De vingerafdruk van "maak er 16:00 van": de afspraak (of herinnering), de nieuwe tijd en de titel.
  nonisolated static func wijzigHandeling(naar p: PlanPunt) -> Handeling {
    let id = laatstGezet.map { ($0.item as? EKEvent)?.eventIdentifier ?? $0.item.calendarItemIdentifier } ?? ""
    return Handeling(soort: .wijzigen, dienst: "agenda", doelen: [id], wanneer: [p.tijdvak], actie: "wijzig", inhoud: Poort.afdruk(p.titel))
  }
  nonisolated static func wijzig(naar p: PlanPunt, toestemming: Toestemming?) async throws {
    // De poort (16 nov): vlak vóór het opslaan, met precies de tijd en titel van de kaart.
    switch Poort.mag(wijzigHandeling(naar: p), toestemming) {
    case .nee(let z): throw Geweigerd(zin: z)
    case .nep: return
    case .ja: break
    }
    // Proef (14 nov): in -droog nooit; in -opruimen alleen wat de proef zelf zette (in het journaal).
    if let l = laatstGezet, !Droog.mag(l.item is EKReminder ? .herinnering : .afspraak, (l.item as? EKEvent)?.eventIdentifier ?? l.item.calendarItemIdentifier) { return }
    if Droog.nep { return }
    guard let l = laatstGezet else { throw Fout.nietGevonden }
    if let r = l.item as? EKReminder {
      guard await Voorvraag.mag(.herinneringen), try await l.winkel.requestFullAccessToReminders() else { throw Fout.geenToegang }
      r.title = p.titel
      r.dueDateComponents = Calendar.current.dateComponents(p.metTijd ? [.year, .month, .day, .hour, .minute] : [.year, .month, .day], from: p.begin)
      r.alarms?.forEach { r.removeAlarm($0) }
      if p.metTijd { r.addAlarm(EKAlarm(absoluteDate: p.begin.addingTimeInterval(-(p.vooraf ?? 0)))) }
      do { try l.winkel.save(r, commit: true) } catch { throw Fout.nietGevonden }
    } else if let e = l.item as? EKEvent {
      guard await Voorvraag.mag(.agenda), try await l.winkel.requestWriteOnlyAccessToEvents() else { throw Fout.geenToegang }
      e.title = p.titel
      e.startDate = p.begin
      e.endDate = p.begin.addingTimeInterval(TimeInterval(max(5, p.minuten) * 60))
      do { try l.winkel.save(e, span: .thisEvent, commit: true) } catch { throw Fout.nietGevonden }
    }
    laatstGezet = (l.winkel, l.item, p, Date())
  }

  /// Wat er de komende `dagen` dagen in de agenda staat, en de vrije blokken van minstens `minuten` tussen 8:00 en 22:00.
  /// Kort, want het model ziet maar ~4.000 tokens.
  nonisolated static func overzicht(dagen: Int, minuten: Int, nu: Date = Date()) async throws -> String {
    let taal = MeloTaal.nu
    let winkel = EKEventStore()
    guard await Voorvraag.mag(.agenda), try await winkel.requestFullAccessToEvents() else { throw Fout.geenToegang }
    let k = Calendar.current, aantal = max(1, min(dagen, 14)), duur = TimeInterval(max(15, min(minuten, 480)) * 60)
    let dagNaam = DateFormatter(); dagNaam.locale = taal.locale; dagNaam.dateFormat = "EEEE d MMM"
    let uur = DateFormatter(); uur.locale = taal.locale; uur.dateFormat = "HH:mm"
    var regels: [String] = []
    for d in 0..<aantal {
      guard let dag = k.date(byAdding: .day, value: d, to: k.startOfDay(for: nu)),
            let van = k.date(bySettingHour: 8, minute: 0, second: 0, of: dag),
            let tot = k.date(bySettingHour: 22, minute: 0, second: 0, of: dag) else { continue }
      let begin = max(van, d == 0 ? nu : van)
      let items = (Droog.nep ? [] : winkel.events(matching: winkel.predicateForEvents(withStart: k.startOfDay(for: dag), end: k.date(byAdding: .day, value: 1, to: dag) ?? tot, calendars: nil)))
        .filter { !$0.isAllDay && $0.startDate != nil && $0.endDate != nil }.sorted { $0.startDate! < $1.startDate! }
      let heleDag = (Droog.nep ? [] : winkel.events(matching: winkel.predicateForEvents(withStart: k.startOfDay(for: dag), end: k.date(byAdding: .day, value: 1, to: dag) ?? tot, calendars: nil)))
        .filter { $0.isAllDay }.compactMap { $0.title }
      var bezet = items.map { "\(uur.string(from: $0.startDate!))–\(uur.string(from: $0.endDate!)) \($0.title ?? "")" }
      bezet += heleDag.map { L("hele dag: ", "all day: ", "ganztägig: ") + $0 }
      // Vrije blokken: de gaten tussen de afspraken, binnen 8:00–22:00.
      var vrij: [String] = [], vanaf = begin
      for e in items {
        let s: Date = e.startDate!, einde: Date = e.endDate!
        guard einde > vanaf else { continue }
        if s.timeIntervalSince(vanaf) >= duur, s <= tot { vrij.append("\(uur.string(from: vanaf))–\(uur.string(from: min(s, tot)))") }
        vanaf = max(vanaf, einde)
      }
      if tot.timeIntervalSince(vanaf) >= duur { vrij.append("\(uur.string(from: vanaf))–\(uur.string(from: tot))") }
      regels.append(L("dag \(d) (\(dagNaam.string(from: dag))): ", "day \(d) (\(dagNaam.string(from: dag))): ", "Tag \(d) (\(dagNaam.string(from: dag))): ")
        + L("bezet ", "busy ", "belegt ") + (bezet.isEmpty ? "-" : bezet.prefix(8).joined(separator: ", "))
        + L("; vrij ", "; free ", "; frei ") + (vrij.isEmpty ? "-" : vrij.prefix(4).joined(separator: ", ")))
    }
    return L("Agenda (dag 0 = vandaag). Gebruik dit om een tijd te kiezen; noem geen afspraken die niet nodig zijn.\n",
             "Calendar (day 0 = today). Use this to pick a time; don’t mention appointments that aren’t needed.\n",
             "Kalender (Tag 0 = heute). Nutze das, um eine Zeit zu wählen; nenne keine Termine, die nicht nötig sind.\n")
      + regels.joined(separator: "\n")
  }

  /// De knop op het startscherm (23 nov), in elke taal van Melo herkend.
  nonisolated static var weekTitel: String { L("Plan mijn week", "Plan my week", "Plane meine Woche") }
  nonisolated private static let weekTitels: Set<String> = Set(MeloTaal.allCases.map { l in MeloTaal.$vraag.withValue(l) { weekTitel } })
  nonisolated static func weekKnop(_ t: String) -> Bool { weekTitels.contains(t.trimmingCharacters(in: .whitespacesAndNewlines)) }

  /// "Plan mijn week" (31 okt): de app leest de komende 7 dagen zelf en zegt per dag wat er staat; vrije dagen samen op één
  /// regel. In de review van 29 okt klopte het antwoord van het model 0 van 4 keer; op 31 okt sprak het alleen over vandaag.
  nonisolated static func weekTekst(nu: Date = Date()) async throws -> String {
    let taal = MeloTaal.nu
    let winkel = EKEventStore()
    guard await Voorvraag.mag(.agenda), try await winkel.requestFullAccessToEvents() else { throw Fout.geenToegang }
    let k = Calendar.current
    let dagNaam = DateFormatter(); dagNaam.locale = taal.locale; dagNaam.setLocalizedDateFormatFromTemplate("EEEEdMMM")
    let uur = DateFormatter(); uur.locale = taal.locale; uur.dateFormat = "HH:mm"
    var regels: [String] = [], vrij: [String] = []
    for d in 0..<7 {
      guard let dag = k.date(byAdding: .day, value: d, to: k.startOfDay(for: nu)), let morgen = k.date(byAdding: .day, value: 1, to: dag) else { continue }
      let items = (Droog.nep ? [] : winkel.events(matching: winkel.predicateForEvents(withStart: d == 0 ? nu : dag, end: morgen, calendars: nil)))
        .filter { $0.startDate != nil }.sorted { ($0.isAllDay ? 0 : 1, $0.startDate!) < ($1.isAllDay ? 0 : 1, $1.startDate!) }
      var naam = dagNaam.string(from: dag); naam = naam.prefix(1).uppercased() + naam.dropFirst()
      // Tussen haakjes is het Nederlands een gewone zin: "Vandaag (zaterdag 31 okt)", niet "(Zaterdag 31 okt)".
      let tussen = taal == .nl ? naam.lowercased() : naam
      if d == 0 { naam = L("Vandaag", "Today", "Heute") + " (\(tussen))" } else if d == 1 { naam = L("Morgen", "Tomorrow", "Morgen") + " (\(tussen))" }
      // Midden in een zin: in het Nederlands zonder hoofdletter ("dinsdag 3 nov"); Engels en Duits houden hem.
      guard !items.isEmpty else { vrij.append(taal == .nl || d < 2 && taal != .de ? naam.lowercased() : naam); continue }
      // Een afspraak over meer dagen (een reis) begon op een eerdere dag: dan niet elke dag die begintijd (iPhone 15 Pro, 31 okt:
      // "04:00 NEW YORK" op zeven dagen), maar zoals dagInAgenda: hele dag, of tot wanneer.
      let wat = items.prefix(5).map { e in
        let titel = e.title ?? L("Afspraak", "Event", "Termin")
        if e.isAllDay { return L("hele dag", "all day", "ganztägig") + " " + titel }
        if e.startDate! >= dag { return uur.string(from: e.startDate!) + " " + titel }
        if let eind = e.endDate, eind < morgen { return L("tot", "until", "bis") + " " + uur.string(from: eind) + " " + titel }
        return L("hele dag", "all day", "ganztägig") + " " + titel
      }
      regels.append("- **\(naam)**: " + wat.joined(separator: ", ") + (items.count > 5 ? " …" : ""))
    }
    var uit = regels.isEmpty ? L("Je agenda is de komende 7 dagen leeg.", "Your calendar is empty for the next 7 days.", "Dein Kalender ist in den nächsten 7 Tagen leer.")
                             : L("Dit staat er de komende 7 dagen:", "Here's the next 7 days:", "Das steht in den nächsten 7 Tagen an:") + "\n" + regels.joined(separator: "\n")
    if !regels.isEmpty, !vrij.isEmpty { uit += "\n\n" + L("Helemaal vrij: ", "Completely free: ", "Ganz frei: ") + vrij.joined(separator: ", ") + "." }
    return uit + "\n\n" + L("Wil je iets inplannen? Zeg wat en wanneer.", "Want to plan something? Say what and when.", "Möchtest du etwas einplanen? Sag, was und wann.")
  }

}

/// De kaart en het wachten. De tool `plan` wacht hier op "Zet erin" of "Niet doen".
@MainActor final class Planner: ObservableObject {
  @Published var voorstel: [PlanPunt]?
  /// Betaaldag (18 nov): de brief noemt meer datums. De kaart laat jou eerst de dag kiezen; Melo kiest niet zelf.
  @Published var kiesDag = false
  /// Na Zet erin de klaar-kaart met Zet terug, ook in de app: bij een kaart uit een brief of rekening (Betaaldag, 18 nov).
  var metTerug = false
  /// Jij koos een dag op de kaart: dan de gewone kaart met alleen die dag, en Zet erin.
  func kies(_ i: Int) {
    guard let v = voorstel, v.indices.contains(i) else { return }
    withAnimation(Beweging.groei) { kiesDag = false; voorstel = [v[i]] }
  }
  @Published private(set) var bezig = false
  /// Telt gelukte planningen: een goed moment om om een beoordeling te vragen (Chat).
  @Published private(set) var gelukt = 0
  /// Wat het laatst in Agenda of Herinneringen kwam: de klaar-kaart in het gesprek (Vorm.swift).
  private(set) var laatstGezet: [PlanPunt] = []
  /// Buiten de app (11 nov: "dit moet sws gebeuren eigenlijk... behalve als je in de app werkt"): geen kaart, `vraag`
  /// keurt meteen goed. Het spraakgesprek zet dit aan. Een brief, foto of tekst van een ander krijgt wel de kaart: die datum
  /// komt niet van jou (`doetMeteen`). Verzetten of afzeggen van wat er al staat ook: dat draai je niet terug.
  var meteen = false
  var doetMeteen: Bool { meteen && bronTekst.isEmpty && origineel.isEmpty }
  /// Wat de laatste zetErin erin zette, om terug te draaien (Meteen). Ook als het niet meteen ging.
  private(set) var laatsteTerug: Meteen.Terug?
  /// "Je hebt dan al Padel, 22:00–23:00" per punt dat meteen gezet werd (Vormen.botsingTekst).
  private(set) var botsingen: [UUID: String] = [:]
  /// Per vraag van de gebruiker (Chat.stuur zet de teller): kwam er iets in de agenda, en zei de gebruiker al "Niet doen"?
  /// Zo kijkt Chat na of een belofte ("ik zal je herinneren") klopt, en komt de kaart na "Niet doen" niet steeds terug
  /// (toets 22 okt: in het Engels tot 30 kaarten achter elkaar, tot het gesprek vol was).
  /// Eén kaart per vraag: het model negeerde "roep plan niet opnieuw aan" en vroeg tot 20+ keer hetzelfde (toets 22 okt, Engels).
  private var nee = 0, neeBijVraag = 0, geluktBijVraag = 0, kaarten = 0, kaartenBijVraag = 0
  /// De vraag van nu: mogen de tools er iets mee (Plannen.magTools)?
  private(set) var vraagTekst = ""
  /// Wat de iPhone in een foto of document bij de vraag las (29 okt: een foto met "zet dit in mijn agenda", de gegevens
  /// staan in de foto). Alleen voor de plek: die moet in de vraag óf in de foto staan, anders verzint het model er een.
  private(set) var bronTekst = ""
  /// Wat de app bij deze vraag zelf las en aan het model gaf: je agenda (AgendaTool), Contacten en Kaarten, de aanwijzingen.
  /// Een tijd die hierin staat is niet verzonnen (AppAntwoord.zonderVerzonnenTijd; review 31 okt: "hoe laat is mijn tandarts
  /// morgen?" gaf eerst 14:30, daarna "Die tijd weet ik niet zeker").
  private(set) var gelezen = ""
  func las(_ t: String) { gelezen += "\n" + t }
  /// De brief, PDF of foto zelf, letterlijk zoals de iPhone hem las (6 nov): de kaart zet de zin met de gekozen datum en tijd
  /// ernaast (BronZin). Leeg: geen bijlage bij deze vraag.
  private(set) var origineel = ""
  func nieuweVraag(_ t: String, bron: String? = nil, origineel o: String? = nil) { metTerug = false; kiesDag = false; laatsteTerug = nil; botsingen = [:]; vraagTekst = t; bronTekst = bron ?? ""; origineel = o ?? ""; gelezen = ""; neeBijVraag = nee; geluktBijVraag = gelukt; kaartenBijVraag = kaarten }
  var magTools: Bool { Plannen.magTools(vraagTekst) }
  var gezet: Bool { gelukt > geluktBijVraag }
  var alNee: Bool { nee > neeBijVraag }
  var alKaart: Bool { kaarten > kaartenBijVraag }
  private var wacht: CheckedContinuation<[PlanPunt]?, Never>?
  /// De laatste kaart die Melo liet zien, ook na "Niet doen": dan maakt "nee, maak er 15:00 van" dezelfde kaart op de nieuwe
  /// tijd (review 31 okt: Apple maakte er een kaart "Tandarts" van, E2B zei "Als je wilt dat ik iets voor je doe…").
  private(set) var laatsteVoorstel: (punten: [PlanPunt], op: Date)?
  func recentVoorstel(nu: Date = Date()) -> PlanPunt? {
    guard let l = laatsteVoorstel, l.punten.count == 1, nu.timeIntervalSince(l.op) < 3600 else { return nil }
    return l.punten[0]
  }

  /// Hoe het plannen bij een vraag afliep. `plan` stopt het antwoord dan met een vaste zin (MeloKlaar) in plaats van wat het
  /// model ervan maakt: op de Mac schreef het model de toolregel letterlijk over ("De gebruiker wilde dit zo niet inplannen…",
  /// test 22 okt).
  enum Uitkomst: Equatable { case gezet([PlanPunt]), afgewezen, onbekendeDag(String), ongeldigeTijd(String), geenToegang }
  static func zin(_ u: Uitkomst) -> String {
    switch u {
    case .gezet(let punten):
      let lijst = punten.map { "\($0.titel), \(PlanKaart.wanneer($0))" }.joined(separator: "; ")
      return L("Staat erin: \(lijst).", "Added: \(lijst).", "Eingetragen: \(lijst).")
    case .afgewezen:
      return L("Goed, ik heb niets ingepland. Wat moet er anders: de dag, de tijd of iets anders?",
               "Okay, I didn’t schedule anything. What should change: the day, the time or something else?",
               "Gut, ich habe nichts eingeplant. Was soll anders sein: der Tag, die Uhrzeit oder etwas anderes?")
    case .onbekendeDag(let d):
      let wat = d.trimmingCharacters(in: .whitespacesAndNewlines)
      return L("Welke dag bedoel je\(wat.isEmpty ? "" : " met „\(wat)”")? Zeg het bijvoorbeeld als morgen, vrijdag of 28 oktober, dan zet ik het klaar.",
               "Which day do you mean\(wat.isEmpty ? "" : " by “\(wat)”")? Say it like tomorrow, Friday or 28 October, and I’ll set it up.",
               "Welchen Tag meinst du\(wat.isEmpty ? "" : " mit „\(wat)“")? Sag es zum Beispiel als morgen, Freitag oder 28. Oktober, dann bereite ich es vor.")
    case .ongeldigeTijd(let t):
      let wat = t.trimmingCharacters(in: .whitespacesAndNewlines)
      return L("„\(wat)” is geen tijd die bestaat. Hoe laat moet het zijn?",
               "“\(wat)” isn’t a real time. What time should it be?",
               "„\(wat)“ ist keine Uhrzeit, die es gibt. Um wie viel Uhr soll es sein?")
    case .geenToegang:
      return L("Ik mag nog niet in je agenda of herinneringen. Zet het aan in Instellingen › Apps › Melo, dan probeer ik het opnieuw.",
               "I’m not allowed into your calendar or reminders yet. Turn it on in Settings › Apps › Melo, then I’ll try again.",
               "Ich darf noch nicht in deinen Kalender oder deine Erinnerungen. Schalte es in Einstellungen › Apps › Melo ein, dann versuche ich es noch einmal.")
    }
  }

  /// Laat de kaart zien en wacht. Geeft de goedgekeurde punten terug, of nil.
  func vraag(_ punten: [PlanPunt]) async -> [PlanPunt]? {
    guard !punten.isEmpty else { return nil }
    // Meteen nooit in een beurt met tekst van buiten (Startpoort, 21 nov): dan altijd de kaart, en pas na jouw tik.
    if doetMeteen, Startpoort.beurt?.heeftBuiten != true, punten.allSatisfy({ $0.bestaand == nil }) {
      naTik = false
      laatsteVoorstel = (punten, Date())
      botsingen = await Meteen.botsingen(punten)
      return punten
    }
    kaarten += 1
    let ja: [PlanPunt]? = await withTaskCancellationHandler {
      await withCheckedContinuation { c in
        wacht?.resume(returning: nil)
        if Task.isCancelled { c.resume(returning: nil); return }
        wacht = c
        withAnimation(Beweging.groei) { voorstel = punten }
        laatsteVoorstel = (punten, Date())
        // Proef: `-planAutoJa` fotografeert de kaart en tikt dan zelf op "Zet erin".
#if DEBUG
        if Proef.args.contains("-planAutoJa") {
          Task { try? await Task.sleep(for: .seconds(1.5)); Proef.foto("plankaart-\(Proef.volgnummer())"); try? await Task.sleep(for: .seconds(0.3)); self.antwoord(self.voorstel) }
        }
        if Proef.args.contains("-planAutoNee") {
          Proef.schrijf("[Proef] kaart: " + punten.map { "\($0.herinnering ? "herinnering" : "afspraak") «\($0.titel)» \(PlanKaart.wanneer($0))" }.joined(separator: " | "))
          Task { try? await Task.sleep(for: .seconds(1)); self.antwoord(nil) }
        }
#endif
      }
    } onCancel: {
      Task { @MainActor in self.antwoord(nil) }
    }
    naTik = ja != nil
    return ja
  }

  /// Jij koos op de kaart een andere agenda: op de kaart zetten en onthouden voor de volgende keer.
  func kiesAgenda(_ a: AgendaKiezer.Agenda, voor i: Int) {
    guard var v = voorstel, v.indices.contains(i) else { return }
    v[i].agenda = a
    voorstel = v
    AgendaKiezer.onthoud(titel: v[i].titel, agenda: a.id)
  }

  /// Jouw ja in Siri of Opdrachten (29 nov, Intentpoort): telt als jouw tik voor precies deze punten.
  func antwoordNaJa(_ punten: [PlanPunt]?) {
    if punten != nil { naTik = true }
    antwoord(punten)
  }

  func antwoord(_ punten: [PlanPunt]?) {
    let c = wacht
    wacht = nil
    if c != nil && punten == nil { nee += 1 }
    withAnimation(Beweging.groei) { voorstel = nil; kiesDag = false }
    c?.resume(returning: punten)
  }

  /// Kwamen de punten van de laatste `vraag` uit jouw tik op de kaart (Zet erin)? Dan zet zetErin ze in een beurt `.kaartTik`:
  /// ook als de vraag tekst van buiten had, mag het dan, want jij tikte (Startpoort, 21 nov). Meteen: false.
  private var naTik = false

  func zetErin(_ punten: [PlanPunt]) async throws -> Int {
    let getikt = naTik
    naTik = false
    if Droog.nep {
#if DEBUG
      // Proef van de eerste start (-welkom -droog): niets in je agenda, maar wel de klaar-kaart en "Gelukt." (App/EersteStart.swift).
      if EersteStartOpslag.welkomProef { laatstGezet = punten; gelukt += 1 }
#endif
      return punten.count
    }
    bezig = true
    defer { bezig = false }
    let (n, t) = try await Meteen.neemOp {
      if getikt { return try await Startpoort.$beurt.withValue(.kaartTik("Zet erin")) { try await Plannen.zetErin(punten) } }
      return try await Plannen.zetErin(punten)
    }
    laatsteTerug = t
    laatstGezet = punten
    gelukt += 1
    return n
  }
}

/// `agenda`: wat er staat en waar tijd is. Alleen lezen, op de iPhone.
/// De @Guide-teksten van de tools zijn Engels (22 okt): met Nederlandse voorbeelden ("morgen, dinsdag") schreef het model in
/// het Engels "maandag" voor "tomorrow", en kwam de afspraak op de verkeerde dag.
struct AgendaTool: Tool {
  let name = "agenda"
  let planner: Planner
  let description = AgendaTool.beschrijving
  static var beschrijving: String { L("Laat zien wat er de komende dagen in de agenda van de gebruiker staat en wanneer hij tijd heeft. Alleen als de gebruiker vraagt wanneer hij tijd heeft of wat er gepland staat. Niet gebruiken als de gebruiker zelf een dag of tijd noemt: gebruik dan plan.",
                      "Shows what is in the user’s calendar in the coming days and when they have time. Only when the user asks when they have time or what is planned. Don’t use it when the user gives a day or time: use plan.",
                      "Zeigt, was in den nächsten Tagen im Kalender des Nutzers steht und wann er Zeit hat. Nur wenn der Nutzer fragt, wann er Zeit hat oder was geplant ist. Nicht nutzen, wenn der Nutzer selbst einen Tag oder eine Uhrzeit nennt: nutze dann plan.") }

  @Generable struct Arguments {
    @Guide(description: "How many days ahead to look, 1 to 14", .range(1...14))
    var dagen: Int
    @Guide(description: "How many free minutes are needed, for example 60", .range(15...480))
    var minuten: Int
  }

  func call(arguments: Arguments) async throws -> String {
    if let niet = Plannen.agendaNietNodig(await planner.vraagTekst) { return niet }
    do {
      let uit = try await Plannen.overzicht(dagen: arguments.dagen, minuten: arguments.minuten)
      await planner.las(uit)
      // Titels van afspraken zijn tekst van buiten (uitnodigingen van anderen): als data, met de regel erbij (harnas 4 nov).
      return Herkomst.regel + "\n" + uit.split(separator: "\n").map { Herkomst.alsData(String($0), max: 300) }.joined(separator: "\n")
    } catch {
      return L("Melo mag de agenda niet lezen. Zeg dat de gebruiker dit kan aanzetten in Instellingen › Apps › Melo › Agenda, of vraag zelf een tijd.",
               "Melo isn’t allowed to read the calendar. Say the user can turn this on in Settings › Apps › Melo › Calendars, or ask for a time.",
               "Melo darf den Kalender nicht lesen. Sag, dass der Nutzer das in Einstellungen › Apps › Melo › Kalender einschalten kann, oder frag nach einer Zeit.")
    }
  }
}

/// `plan`: afspraken en herinneringen klaarzetten. De gebruiker keurt ze eerst goed (Planner).
struct PlanTool: Tool {
  let name = "plan"
  let description = L("Zet afspraken of herinneringen klaar in Apple Agenda of Herinneringen. De gebruiker ziet ze eerst en keurt ze goed.",
                      "Prepares events or reminders in Apple Calendar or Reminders. The user sees them first and approves.",
                      "Bereitet Termine oder Erinnerungen im Apple Kalender oder in Erinnerungen vor. Der Nutzer sieht sie zuerst und bestätigt.")
  let planner: Planner

  @Generable enum Soort { case afspraak, herinnering }

  @Generable struct Punt {
    @Guide(description: "afspraak = an event in the calendar, herinnering = a reminder")
    var soort: Soort
    @Guide(description: "Short title in the user’s language, like Dentist, Tandarts or Zahnarzt")
    var titel: String
    @Guide(description: "When, in the words the user used or as a date: today, tomorrow, Tuesday, next week Friday, 28 October (also morgen, dinsdag, Dienstag)")
    var dag: String
    @Guide(description: "Start time as HH:MM in 24 hours, like 19:30, or empty if there is no time")
    var tijd: String
    // Begrensd (22 okt): het model schreef eens "1000…0" minuten, en dan liep het antwoord vast (decodingFailure).
    @Guide(description: "Duration in minutes, for example 60", .range(5...600))
    var minuten: Int
    @Guide(description: "Place, or empty")
    var plek: String
  }

  @Generable struct Arguments {
    @Guide(description: "The events or reminders, at most 10")
    var punten: [Punt]
  }

  func call(arguments: Arguments) async throws -> String {
    guard await planner.magTools else { return Plannen.geenTool }
    // Eén kaart per vraag. Een tweede aanroep stopt het antwoord met een vaste, ware zin (Gesprek vangt MeloKlaar op):
    // anders kwam de kaart na "Niet doen" steeds terug, of na "Zet erin" nog eens (dubbel in je agenda).
    if await planner.alKaart {
      throw MeloKlaar(tekst: await planner.gezet
        ? L("Gedaan, het staat erin.", "Done, it’s in.", "Erledigt, es ist eingetragen.")
        : await planner.alNee
          ? await Planner.zin(.afgewezen)
          : L("Dat heb ik nog niet ingepland. Zeg het nog eens met de dag en de tijd.", "I haven’t scheduled that yet. Tell me again with the day and time.", "Das habe ich noch nicht eingeplant. Sag es noch einmal mit Tag und Uhrzeit."))
    }
    let vraag = await planner.vraagTekst, bron = await planner.bronTekst
    let enkel = arguments.punten.count == 1
    // "Zet dit in mijn agenda" is een afspraak, ook als het model een herinnering koos (29 okt: "ik zeg agenda en hij
    // maakt een herinnering"). Andersom alleen als de gebruiker zelf om een herinnering vraagt.
    let wilAgenda = Plannen.wilAgenda(vraag)
    // Eén punt: wat de gebruiker zelf typte gaat voor wat het model rekende.
    let getypt = enkel ? Plannen.uitVraag(vraag) : (dag: nil, uur: nil, minuten: nil)
    // Een foto of document erbij, en het model gaf een dag die de app niet kent ("do" bij "Tandarts do 5/11 14.30"): de dag
    // en tijd uit die tekst, gelezen zoals de typkaart (praktijktoets 29 okt). Alleen bij één afspraak.
    // Noemt de brief meer datums ("afspraak gewijzigd": de oude en de nieuwe), dan niet de eerste nemen: de datum waar de tijd
    // van het model bij staat, of anders vragen welke dag (BronZin.dagUitBron, 6 nov). Uit de brief zelf, niet de samenvatting.
    let origineel = await planner.origineel
    let brief = origineel.isEmpty ? (Beeld.gelezen(uit: bron) ?? bron) : origineel
    let uitBron: (dag: Date?, uur: (Int, Int)?)? = {
      guard enkel, !bron.isEmpty else { return nil }
      switch BronZin.dagUitBron(brief, tijd: arguments.punten.first?.tijd ?? "") {
      case .geenDatum: let v = Vormen.dagEnTijd(brief, nu: Date()); return (v.dag, v.uur)
      case .twijfel: return nil
      case .dag(let d, let u, let m): return (d, u.flatMap { u in m.map { (u, $0) } })
      }
    }()
    var punten: [PlanPunt] = []
    for p in arguments.punten.prefix(10) {
      let t = p.titel.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !t.isEmpty else { continue }
      // Een dag die de app niet kent of een tijd die niet bestaat: niet gokken, maar vragen (Mac-test 22 okt: onbekend werd
      // vandaag, 10:99 werd 10:00). Bij één punt mag de dag uit de vraag invallen.
      let vanModel = Plannen.dag(p.dag)
      guard let dag = getypt.dag ?? vanModel ?? (enkel ? Plannen.dagInVraag(vraag) : nil) ?? uitBron?.dag else { throw MeloKlaar(tekst: await Planner.zin(.onbekendeDag(p.dag))) }
      // Een tijdvak van het model ("14:00 - 15:30", foto van een mail) is een begin en een duur, geen tijd die niet bestaat.
      let vak = Vormen.dagEnTijd(p.tijd, nu: dag)
      let tijdvak = vak.minuten != nil ? vak.uur : nil
      if getypt.uur == nil, tijdvak == nil, Plannen.tijdOngeldig(p.tijd) { throw MeloKlaar(tekst: await Planner.zin(.ongeldigeTijd(p.tijd))) }
      let k = Calendar.current
      let herinnering = p.soort == .herinnering && !wilAgenda
      let vanBron = vanModel == nil && p.tijd.isEmpty ? uitBron?.uur : nil
      let moment = (getypt.uur ?? tijdvak ?? vanBron).flatMap { k.date(bySettingHour: $0.0, minute: $0.1, second: 0, of: dag) } ?? Plannen.tijd(p.tijd, op: dag)
      let begin = moment ?? k.date(bySettingHour: 9, minute: 0, second: 0, of: dag) ?? dag
      // Een plek die alleen de titel herhaalt ("Tandarts" bij Tandarts, "Friseur" bij Friseur) zegt niets.
      let plek = Plannen.plek(p.plek, vraag: vraag + "\n" + bron)
      punten.append(PlanPunt(herinnering: herinnering, titel: String(t.prefix(80)), begin: begin,
                             minuten: max(5, min(getypt.minuten ?? (tijdvak != nil ? vak.minuten : nil) ?? p.minuten, 600)),
                             plek: plek.isEmpty || t.lowercased().contains(plek.lowercased()) ? "" : plek,   // ook "Testafspraak Tandarts" met plek "Tandarts": geen plek (16 nov)
                             metTijd: !herinnering || moment != nil))
    }
    punten = Plannen.samengevoegd(punten)
    // Een periode in de vraag of in de foto ("van vrijdag 9 april tot en met vrijdag 16 april 2027"): hele dagen, van de
    // eerste tot de laatste dag. Eerst werd het één afspraak van een uur op de eerste dag (29 okt, skireis).
    // Ook als het model er losse dagen van maakte (9 én 16 april, of elke dag apart): zelfde titel, alles binnen de periode.
    if let eerste = punten.first, let per = Vormen.periode(vraag) ?? (bron.isEmpty ? nil : Vormen.periode(Beeld.gelezen(uit: bron) ?? bron)),
       punten.allSatisfy({ $0.titel.lowercased() == eerste.titel.lowercased() && $0.begin >= per.van && $0.begin < per.tot.addingTimeInterval(86_400) }) {
      var p = eerste
      p.begin = per.van; p.tot = per.tot; p.herinnering = false; p.metTijd = false
      punten = [p]
    }
    // Eén punt en de gebruiker noemde zelf één dag: die dag, met de tijd van het model.
    if punten.count == 1, punten[0].tot == nil, getypt.dag == nil, let d = Plannen.dagInVraag(vraag), !Calendar.current.isDate(punten[0].begin, inSameDayAs: d) {
      let p = punten[0], uur = Calendar.current.dateComponents([.hour, .minute], from: p.begin)
      punten[0].begin = Calendar.current.date(bySettingHour: uur.hour ?? 9, minute: uur.minute ?? 0, second: 0, of: d) ?? d
    }
    // Eén punt met een kloktijd en geen dag in de vraag ("I have a meeting at 13:30, can you remind me of it?"): de eerstvolgende
    // keer die tijd, vandaag of anders morgen. Het model maakte er "vrijdag" van, op een vrijdag dus volgende week (tester 30 okt).
    let rv = NSRange(vraag.startIndex..., in: vraag)
    if punten.count == 1, punten[0].tot == nil, punten[0].metTijd, getypt.dag == nil, Plannen.dagInVraag(vraag) == nil,
       Vormen.dagUitdrukking.firstMatch(in: vraag, range: rv) == nil, Plannen.kloktijd.firstMatch(in: vraag, range: rv) != nil {
      let k = Calendar.current, nu = Date(), uur = k.dateComponents([.hour, .minute], from: punten[0].begin)
      if let vandaag = k.date(bySettingHour: uur.hour ?? 9, minute: uur.minute ?? 0, second: 0, of: nu) {
        punten[0].begin = vandaag > nu ? vandaag : k.date(byAdding: .day, value: 1, to: vandaag) ?? vandaag
      }
    }
    guard !punten.isEmpty else {
      return L("Er was niets om in te plannen. Vraag kort wat en wanneer.", "There was nothing to schedule. Briefly ask what and when.", "Es gab nichts einzuplanen. Frag kurz, was und wann.")
    }
    // De agenda per afspraak, op het apparaat gekozen (5 nov: "automatisch de goede tag"). Staat op de kaart.
    punten = Plannen.metAgenda(punten)
    // "Niet doen", "Zet erin" of geen toegang: een vaste zin. Het model herhaalde anders de toolregel letterlijk.
    guard let goed = await planner.vraag(punten) else { throw MeloKlaar(tekst: await Planner.zin(.afgewezen)) }
    let gelukt = (try? await planner.zetErin(goed)) != nil
    throw MeloKlaar(tekst: await Planner.zin(gelukt ? .gezet(goed) : .geenToegang))
  }
}

/// De kaart boven het invoerveld: wat Melo wil inplannen, als dezelfde kaart als bij typen. Pas na "Zet erin" komt het in je agenda.
struct PlanKaart: View {
  @ObservedObject var planner: Planner

  /// "Zet erin", of bij een afspraak die er al stond "Verzet" of "Zeg af".
  static func knop(_ punten: [PlanPunt]) -> String {
    switch punten.first?.bestaand {
    case .verzet: L("Verzet", "Move", "Verschieben")
    case .afzeggen: L("Zeg af", "Cancel it", "Absagen")
    case nil: L("Zet erin", "Add", "Eintragen")
    }
  }
  static func dag(_ d: Date) -> String {
    let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.dateFormat = "EEE d MMM, HH:mm"; return f.string(from: d)
  }

  static func wanneer(_ p: PlanPunt) -> String {
    let d = DateFormatter(); d.locale = MeloTaal.nu.locale; d.dateFormat = p.metTijd ? "EEE d MMM, HH:mm" : "EEE d MMM"
    if let tot = p.tot { return d.string(from: p.begin) + " – " + d.string(from: tot) + (p.plek.isEmpty ? "" : " · " + p.plek) }
    let wanneer = d.string(from: p.begin)
    if p.herinnering { return wanneer }
    let duur = p.minuten % 60 == 0 ? "\(p.minuten / 60) " + L("uur", "h", "Std.") : "\(p.minuten) min"
    return wanneer + " · " + duur + (p.plek.isEmpty ? "" : " · " + p.plek)
  }

  var body: some View { InKaartTaal { kaartInhoud } }
  @ViewBuilder private var kaartInhoud: some View {
    if planner.kiesDag, let punten = planner.voorstel, punten.count > 1 {
      DagKiesKaart(planner: planner, punten: punten)
    } else if let punten = planner.voorstel {
      // Dezelfde kaart als bij typen (Vorm.swift): wat erin komt, met dag, tijd en plek.
      // Kaal zoals op de Mac en kamelo.eu (1 nov: "veeeeel cleaner", "needs to be more clean"): alleen wat erin komt en twee
      // knoppen eronder rechts. Geen label, geen icoon, geen lijn en geen uitlegregel; een zachte schaduw met een haarlijn.
      let vormen = punten.map(Vorm.init)
      VStack(alignment: .leading, spacing: 14) {
        ForEach(Array(vormen.enumerated()), id: \.offset) { i, v in
          // Een nieuwe herinnering: tik om de titel of de tijd aan te passen vóór Zet erin (een afspraak houdt zijn agendakiezer) (17 nov: "interactief met herinneringen").
          if punten[i].bestaand == nil, punten[i].herinnering {
            PlanPuntBewerk(planner: planner, index: i) { VormInhoud(vorm: v, kiesAgenda: { planner.kiesAgenda($0, voor: i) }) }
          } else {
            VormInhoud(vorm: v, kiesAgenda: { planner.kiesAgenda($0, voor: i) })
          }
          // Uit een brief, PDF of foto: de zin waar deze datum en tijd in staan, letterlijk, met de waarden vet (6 nov).
          if !planner.origineel.isEmpty, punten[i].bestaand == nil {
            BriefZinRegel(gevonden: BronZin.voorAfspraak(planner.origineel, begin: punten[i].begin, metTijd: punten[i].metTijd))
          }
        }
        // Een afspraak die al in je agenda stond: waar hij nu staat, of dat hij eruit gaat.
        if let b = punten.first?.bestaand {
          Group {
            switch b {
            case .verzet(_, let was): Text(L("Stond op ", "Was ", "War am ") + PlanKaart.dag(was))
            case .afzeggen: Text(L("Gaat uit je agenda", "Comes out of your calendar", "Wird aus deinem Kalender entfernt"))
            }
          }
          .font(.system(size: meeschalend(14))).foregroundStyle(.secondary)
        }
        HStack(spacing: 6) {
          Spacer(minLength: 0)
          Button { planner.antwoord(nil) } label: {
            Text(L("Niet doen", "Don’t", "Lieber nicht")).foregroundStyle(.secondary)
              .padding(.horizontal, 12).frame(minHeight: 40).contentShape(Rectangle())
          }
          .accessibilityIdentifier("nietPlannen")
          Button { planner.antwoord(punten) } label: {
            // Iets uit je agenda halen: een rode knop, zoals Verwijderen bij Apple (9 nov: "maak bij dingen eruit halen de
            // knop rood").
            let weg = { if case .afzeggen = punten.first?.bestaand { true } else { false } }()
            Text(PlanKaart.knop(punten)).fontWeight(.semibold).foregroundStyle(weg ? Color.white : Color(.systemBackground))
              .padding(.horizontal, 18).frame(height: 40)
              .background(Capsule().fill(weg ? Color(.systemRed) : Color.primary))
          }
          .accessibilityIdentifier("plannen")
        }
        .buttonStyle(.plain).font(.system(size: meeschalend(15)))
      }
      .padding(16)
      .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color(.systemBackground))
        .shadow(color: .black.opacity(0.07), radius: 12, y: 2))
      .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.primary.opacity(0.06)))
      .padding(.horizontal, 12).padding(.top, 6)
      .transition(Beweging.kaart)
    } else if planner.bezig {
      Label(L("Melo plant…", "Melo is scheduling…", "Melo plant…"), systemImage: "calendar")
        .font(.system(size: meeschalend(14))).foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 24).padding(.top, 6)
    }
  }
}

/// Eén punt op de kaart, aan te passen: een tik op de inhoud opent de titel en een compacte datum- en tijdkiezer; Klaar sluit.
/// Wat je hier verandert, gaat mee met Zet erin (de kaart geeft `planner.voorstel` door).
struct PlanPuntBewerk<Inhoud: View>: View {
  @ObservedObject var planner: Planner
  let index: Int
  @ViewBuilder var inhoud: () -> Inhoud
  @State private var open = false
  @FocusState private var titelFocus: Bool

  private var titel: Binding<String> {
    Binding(get: { planner.voorstel?[safe: index]?.titel ?? "" },
            set: { n in if planner.voorstel?.indices.contains(index) == true { planner.voorstel?[index].titel = n } })
  }
  private var begin: Binding<Date> {
    Binding(get: { planner.voorstel?[safe: index]?.begin ?? Date() },
            set: { n in if planner.voorstel?.indices.contains(index) == true { planner.voorstel?[index].begin = n; planner.voorstel?[index].metTijd = true } })
  }

  var body: some View {
    if open {
      VStack(alignment: .leading, spacing: Ruimte.bij) {
        TextField(L("Waaraan?", "About what?", "Woran?"), text: titel)
          .font(.system(size: meeschalend(17), weight: .semibold))
          .focused($titelFocus)
          .submitLabel(.done)
          .onSubmit { open = false }
        HStack(spacing: Ruimte.bij) {
          DatePicker("", selection: begin, displayedComponents: [.date, .hourAndMinute])
            .labelsHidden().datePickerStyle(.compact)
          Spacer(minLength: 0)
          Button(L("Klaar", "Done", "Fertig")) { withAnimation(Beweging.groei) { open = false } }
            .font(.system(size: meeschalend(15), weight: .semibold)).buttonStyle(.plain).foregroundStyle(MeloGezicht.blauw)
        }
      }
      .transition(.opacity)
    } else {
      Button { withAnimation(Beweging.groei) { open = true }; titelFocus = false } label: { inhoud().contentShape(Rectangle()) }
        .buttonStyle(.plain)
        .accessibilityHint(L("Tik om aan te passen", "Tap to edit", "Zum Bearbeiten tippen"))
    }
  }
}

extension Array {
  subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}

/// De zin uit de brief onder een kaart (6 nov 2026, BronZin): letterlijk, tussen aanhalingstekens, de gekozen datum, tijd of
/// het bedrag vet. Staat de waarde niet letterlijk in de brief, dan geen zin maar het verzoek om het na te kijken.
struct BriefZinRegel: View {
  let gevonden: BronZin.Gevonden?

  static func tekst(_ g: BronZin.Gevonden) -> AttributedString {
    let u = Array(g.zin.utf16)
    func stuk(_ r: Range<Int>) -> String { BronZin.opEenRegel(String(decoding: u[r], as: UTF16.self)) }
    var a = AttributedString(L("„", "“", "„")), i = 0
    for r in g.nadruk where r.lowerBound >= i && r.upperBound <= u.count {
      a += AttributedString(stuk(i..<r.lowerBound))
      var vet = AttributedString(stuk(r))
      vet.font = .system(size: meeschalend(14), weight: .semibold); vet.foregroundColor = .primary
      a += vet; i = r.upperBound
    }
    return a + AttributedString(stuk(i..<u.count) + L("”", "”", "“"))
  }

  var body: some View {
    Group {
      if let g = gevonden {
        Text(BriefZinRegel.tekst(g))
          .accessibilityLabel(L("Uit de brief: ", "From the letter: ", "Aus dem Brief: ") + BronZin.opEenRegel(g.zin))
      } else {
        Text(L("Deze datum staat niet letterlijk in de brief. Kijk hem even na.",
               "This date isn’t in the letter word for word. Please check it.",
               "Dieses Datum steht nicht wörtlich im Brief. Bitte prüf es kurz."))
      }
    }
    .font(.system(size: meeschalend(14))).foregroundStyle(.secondary)
    .fixedSize(horizontal: false, vertical: true)
    .accessibilityIdentifier("bronZin")
  }
}

// MARK: meteen, met Terugdraaien (11 nov 2026)

/// Buiten de app zet Melo afspraken en herinneringen meteen in Agenda en Herinneringen, met Terugdraaien (11 nov:
/// "dit moet sws gebeuren eigenlijk... behalve als je in de app werkt"; zoals Meteen in melo-mac). Buiten de app is hier:
/// Siri, Opdrachten en de actieknop (Vraag Melo, Intenties.swift), het spraakgesprek en taken die niet in de app starten.
/// Een bericht aan een ander, verwijderen en betalen vragen nog altijd ja: dat draai je niet terug.
enum Meteen {
  /// Wat er bij één keer meteen doen in Agenda en Herinneringen kwam: genoeg om het terug te draaien. Bewaard worden alleen
  /// id's, geen titels. `vast` houdt de afspraak zelf vast zolang de app draait: met alleen schrijftoegang kan iOS hem niet
  /// terugzoeken, wel weghalen via de winkel die hem maakte.
  struct Terug: Codable, Equatable, @unchecked Sendable {
    var afspraken: [String] = []
    var herinneringen: [String] = []
    var op = Date()
    var vast: [(winkel: EKEventStore, item: EKCalendarItem)] = []
    var leeg: Bool { afspraken.isEmpty && herinneringen.isEmpty && vast.isEmpty }
    enum CodingKeys: String, CodingKey { case afspraken, herinneringen, op }
    static func == (a: Terug, b: Terug) -> Bool { a.afspraken == b.afspraken && a.herinneringen == b.herinneringen && a.vast.count == b.vast.count }

    mutating func voeg(_ item: EKCalendarItem, in winkel: EKEventStore) {
      guard !vast.contains(where: { $0.item === item }) else { return }
      vast.append((winkel, item))
      if let e = item as? EKEvent { if let id = e.eventIdentifier, !id.isEmpty, !afspraken.contains(id) { afspraken.append(id) } }
      else if !item.calendarItemIdentifier.isEmpty, !herinneringen.contains(item.calendarItemIdentifier) { herinneringen.append(item.calendarItemIdentifier) }
    }
    mutating func voeg(_ t: Terug) {
      for v in t.vast { voeg(v.item, in: v.winkel) }
      for id in t.afspraken where !afspraken.contains(id) { afspraken.append(id) }
      for id in t.herinneringen where !herinneringen.contains(id) { herinneringen.append(id) }
    }
  }

  /// Verzamelt wat Plannen.zetErin, Vormen.zetLijst, Vormen.zetHerhaling en Taken.zetErin erin zetten, zolang `neemOp` loopt.
  final class Opname: @unchecked Sendable {
    private let slot = NSLock()
    private var t = Terug()
    func voeg(_ item: EKCalendarItem, in winkel: EKEventStore) { slot.lock(); t.voeg(item, in: winkel); slot.unlock() }
    func voeg(_ ander: Terug) { slot.lock(); t.voeg(ander); slot.unlock() }
    func afspraak(_ id: String?) { guard let id, !id.isEmpty else { return }; slot.lock(); if !t.afspraken.contains(id) { t.afspraken.append(id) }; slot.unlock() }
    var terug: Terug { slot.lock(); defer { slot.unlock() }; return t }
  }
  @TaskLocal static var opname: Opname?
  /// De toets van 1000 met -opruimen (14 nov, Gedeeld/Proefjournaal.swift): alles wat Melo in Agenda en Herinneringen zet,
  /// met de afspraak zelf, zodat de proef het na elk gesprek weer kan weghalen. Nil buiten de proef.
  nonisolated(unsafe) static var journaal: Opname?

  /// Doe `werk` en geef ook terug wat erin kwam. Loopt er al een opname omheen, dan komt het daar ook in. Op de main actor:
  /// alle plekken die meteen iets doen (Planner, Ingang, TakenLijst, Chat) zitten daar al.
  @MainActor static func neemOp<T>(_ werk: @MainActor () async throws -> T) async rethrows -> (T, Terug) {
    let buiten = opname, o = Opname()
    let uit = try await $opname.withValue(o) { try await werk() }
    buiten?.voeg(o.terug)
    return (uit, o.terug)
  }

  /// "Je hebt dan al …" per afspraak, met de regels van de kaart (Vormen.bezet en Vormen.botsing: geen hele dag, niet vrij,
  /// en een blok van 6 uur of langer is achtergrond). Herinneringen botsen niet.
  nonisolated static func botsingen(_ punten: [PlanPunt]) async -> [UUID: String] {
    let lijst = punten.filter { !$0.herinnering && $0.tot == nil && $0.metTijd }.map { ($0.id, $0.begin, $0.minuten) }
    guard !lijst.isEmpty else { return [:] }
    let gevonden = await Task.detached { lijst.compactMap { id, b, m in Vormen.botsing(b, minuten: m, met: Vormen.bezet(b, minuten: m)).map { (id, $0) } } }.value
    var uit: [UUID: String] = [:]
    for (id, b) in gevonden { uit[id] = await MainActor.run { Vormen.botsingTekst(b) } }
    return uit
  }

  /// Bewaard per id, alleen id's (UserDefaults "meteenTerug"), hooguit 30 en een week: zo werkt Terugdraaien ook vanuit een
  /// melding na een herstart (met volledige toegang tot je agenda), en "terug" via Siri of in het spraakgesprek.
  private static let sleutel = "meteenTerug", laatsteSleutel = "meteenLaatste"
  @MainActor private static var vast: [String: [(winkel: EKEventStore, item: EKCalendarItem)]] = [:]
  @MainActor static func bewaar(_ t: Terug) -> String? {
    guard !t.leeg else { return nil }
    let id = UUID().uuidString
    var alles = lijst()
    alles[id] = t
    let week = Date().addingTimeInterval(-7 * 24 * 3600)
    alles = alles.filter { $0.value.op > week }
    for k in alles.sorted(by: { $0.value.op > $1.value.op }).dropFirst(30).map(\.key) { alles[k] = nil }
    schrijf(alles)
    vast[id] = t.vast
    vast = vast.filter { alles[$0.key] != nil }
    UserDefaults.standard.set(id, forKey: laatsteSleutel)
    return id
  }
  private static func lijst() -> [String: Terug] {
    UserDefaults.standard.data(forKey: sleutel).flatMap { try? JSONDecoder().decode([String: Terug].self, from: $0) } ?? [:]
  }
  private static func schrijf(_ alles: [String: Terug]) {
    if let d = try? JSONEncoder().encode(alles) { UserDefaults.standard.set(d, forKey: sleutel) }
  }
  /// Kan dit nog terug (niet al teruggedraaid, niet ouder dan een week)?
  @MainActor static func kan(_ id: String) -> Bool { lijst()[id] != nil }
  /// Het laatste dat meteen gebeurde, voor "terug": hooguit 6 uur oud.
  @MainActor static func laatste(nu: Date = Date()) -> String? {
    guard let id = UserDefaults.standard.string(forKey: laatsteSleutel), let t = lijst()[id], nu.timeIntervalSince(t.op) < 6 * 3600 else { return nil }
    return id
  }
  /// Vergeet alles (Gegevens wissen).
  @MainActor static func vergeet() { for k in [sleutel, laatsteSleutel] { UserDefaults.standard.removeObject(forKey: k) }; vast = [:] }

  /// Hoe Terugdraaien afliep. `nietMogen`: afspraken die Melo niet kon weghalen, omdat hij je agenda alleen mag aanvullen en
  /// de app intussen opnieuw startte.
  struct Uitslag: Equatable, Sendable {
    var weg = 0, nietMogen = 0
    /// De poort zei nee (bijv. je regel "nooit iets verwijderen"): de zin van de poort, in plaats van "mag alleen aanvullen" (audit 18 nov).
    var geweigerd: String? = nil
  }

  /// Haalt weg wat Melo meteen zette. Een herhaling helemaal: Melo zette de hele reeks. Nil als het al teruggedraaid was of
  /// te oud is.
  /// Wat Terugdraaien precies weghaalt (16 nov, vingerafdruk): de afspraken en herinneringen die Melo zelf zette, op die id.
  /// De knop, de melding, Siri, de Watch of jouw "terug" maakt hiermee de Toestemming (Poort.naTik) op het moment dat jij het vraagt.
  @MainActor static func terugHandeling(_ id: String) -> Handeling {
    let t = lijst()[id] ?? Terug()
    return Handeling(soort: .verwijderen, dienst: "agenda", doelen: (t.afspraken + t.herinneringen).sorted(), actie: "terugdraaien", account: id)
  }

  @MainActor static func draaiTerug(_ id: String, toestemming: Toestemming?) async -> Uitslag? {
    var alles = lijst()
    guard var t = alles[id] else { return nil }
    t.vast = vast[id] ?? []
    // De poort (16 nov): ook terugdraaien gaat langs je regels ("nooit iets verwijderen") en de tik, met precies deze items.
    switch Poort.mag(terugHandeling(id), toestemming) {
    case .nee(let z): return Uitslag(nietMogen: max(1, t.afspraken.count + t.herinneringen.count), geweigerd: z)
    case .nep: return Uitslag()
    case .ja: break
    }
    let u = await haalWeg(t)
    if u.nietMogen == 0 {
      alles[id] = nil
      schrijf(alles)
      vast[id] = nil
    }
    return u
  }
  nonisolated static func haalWeg(_ t: Terug) async -> Uitslag {
    if Droog.aan { return Uitslag() }
    var u = Uitslag(), klaar = Set<String>()
    // Eerst wat de app nog vasthoudt: dat lukt ook met alleen schrijftoegang.
    for v in t.vast {
      if let e = v.item as? EKEvent, let id = e.eventIdentifier, !klaar.contains(id) {
        if (try? v.winkel.remove(e, span: .futureEvents, commit: true)) != nil { u.weg += 1; klaar.insert(id) }
      } else if let r = v.item as? EKReminder, !klaar.contains(r.calendarItemIdentifier) {
        if (try? v.winkel.remove(r, commit: true)) != nil { u.weg += 1; klaar.insert(r.calendarItemIdentifier) }
      }
    }
    let w = EKEventStore()
    let afspraken = t.afspraken.filter { !klaar.contains($0) }, herinneringen = t.herinneringen.filter { !klaar.contains($0) }
    if !afspraken.isEmpty {
      if EKEventStore.authorizationStatus(for: .event) == .fullAccess {
        for id in afspraken { if let e = (Droog.nep ? nil : w.event(withIdentifier: id)), (try? w.remove(e, span: .futureEvents, commit: false)) != nil { u.weg += 1 } }
      } else {
        u.nietMogen += afspraken.count
      }
    }
    if !herinneringen.isEmpty, EKEventStore.authorizationStatus(for: .reminder) == .fullAccess {
      for id in herinneringen { if let r = (Droog.nep ? nil : w.calendarItem(withIdentifier: id)) as? EKReminder, (try? w.remove(r, commit: false)) != nil { u.weg += 1 } }
    }
    try? w.commit()
    return u
  }

  /// "terug" als hele vraag of hele zin: "ik kom terug" of "terug naar huis" draait niets terug.
  static func wilTerug(_ tekst: String) -> Bool {
    let t = tekst.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: " .!?,↩️").union(.whitespacesAndNewlines))
    return ["terug", "terugdraaien", "draai terug", "draai het terug", "draai dat terug", "zet terug", "ongedaan maken", "maak ongedaan",
            "maak het ongedaan", "undo", "undo that", "undo it", "rückgängig", "mach das rückgängig", "mach es rückgängig"].contains(t)
      || Opdrachtwoord.isTerug(tekst)   // het woord in alle 15 talen (17 nov)
  }

  /// Na Terugdraaien: in de kaart, een melding of het spraakgesprek.
  static func teruggedraaid(_ u: Uitslag?) -> String {
    guard let u else { return L("Dat kan niet meer terug: het is al teruggedraaid of te lang geleden.", "That can’t be undone anymore: it was already undone or too long ago.", "Das lässt sich nicht mehr rückgängig machen: schon rückgängig gemacht oder zu lange her.") }
    if let g = u.geweigerd { return g }
    if u.nietMogen > 0 {
      return L("Melo mag je agenda alleen aanvullen. Haal het zelf weg in Agenda, of geef Melo volledige toegang in Instellingen › Apps › Melo › Agenda’s.",
               "Melo may only add to your calendar. Remove it yourself in Calendar, or give Melo full access in Settings › Apps › Melo › Calendars.",
               "Melo darf deinen Kalender nur ergänzen. Entferne es selbst in Kalender, oder gib Melo vollen Zugriff unter Einstellungen › Apps › Melo › Kalender.")
    }
    return u.weg == 0 ? L("Ik vind het niet meer in je agenda of herinneringen. Misschien heb je het al weggehaald.", "I can’t find it in your calendar or reminders anymore. Maybe you already removed it.", "Ich finde es nicht mehr in deinem Kalender oder deinen Erinnerungen. Vielleicht hast du es schon entfernt.")
      : L("Teruggedraaid: het staat er niet meer in.", "Undone: it’s no longer in there.", "Rückgängig gemacht: es ist nicht mehr eingetragen.")
  }
  static var terugKnop: String { L("Terugdraaien", "Undo", "Rückgängig") }

  /// Na Terugdraaien uit een melding of de kaart van Vraag Melo: hoe het afliep. De kaart zelf verandert daar niet.
  static func meld(_ zin: String) async {
    if Droog.nep { return }
    let c = UNMutableNotificationContent()
    c.title = "Melo"
    c.body = zin
    c.threadIdentifier = "melo-terug"
    try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "terug-" + UUID().uuidString, content: c, trigger: nil))
  }
  /// Onder wat meteen gebeurde, in het spraakgesprek en de melding.
  static var zegTerug: String { L("Klopt het niet? Zeg terug.", "Not right? Say undo.", "Stimmt nicht? Sag rückgängig.") }
}

/// De brief noemt meer datums (Betaaldag, 18 nov): Melo kiest niet zelf. Een tik op een dag geeft de gewone kaart met alleen
/// die dag; pas daar zet Zet erin hem in je agenda. Zelfde vorm als de plankaart.
struct DagKiesKaart: View {
  @ObservedObject var planner: Planner
  let punten: [PlanPunt]

  var body: some View {
    VStack(alignment: .leading, spacing: Ruimte.bij) {
      HStack {
        Text(L("Welke dag?", "Which day?", "Welcher Tag?")).font(.system(size: meeschalend(14))).foregroundStyle(.secondary)
        Spacer(minLength: 0)
        Button { planner.antwoord(nil) } label: {
          Image(systemName: "xmark").font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(.secondary)
            .frame(width: 28, height: 28).background(Circle().fill(Color.primary.opacity(0.06)))
        }
        .buttonStyle(.plain).accessibilityLabel(L("Niet doen", "Don’t", "Lieber nicht")).accessibilityIdentifier("nietPlannen")
      }
      Text(punten[0].titel).font(.system(size: meeschalend(17), weight: .semibold))
      ForEach(Array(punten.enumerated()), id: \.offset) { i, p in
        Button { planner.kies(i) } label: {
          Text(Vormen.dagTekst(p.begin)).font(.system(size: meeschalend(15))).monospacedDigit()
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).padding(.horizontal, 16)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.primary.opacity(0.12)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier("kiesDag\(i)")
      }
      if !planner.origineel.isEmpty { BriefZinRegel(gevonden: BronZin.teDoen(planner.origineel)) }
    }
    .padding(16)
    .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color(.systemBackground))
      .shadow(color: .black.opacity(0.07), radius: 12, y: 2))
    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.primary.opacity(0.06)))
    .padding(.horizontal, 12).padding(.top, 6)
    .transition(Beweging.kaart)
  }
}
