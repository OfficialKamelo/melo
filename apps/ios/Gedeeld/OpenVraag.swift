// Een open vraag van de app (13 nov, bug van de maker op de Mac): "wat is het weer vandaag?" kreeg de vaste zin "Ik weet niet
// waar je bent: locatie staat uit. … of noem de plaats." de maker zei "in amsterdam", en Melo antwoordde "Ik weet niet wat je
// precies bedoelt met 'in Amsterdam'": de vraag waar het antwoord bij hoorde was weg.
// Nu: vraagt een vast antwoord om een detail dat ontbreekt (een plaats, een vertrekpunt, waarheen, een dag of tijd, welke
// persoon), dan onthoudt de chat dat als open vraag. Een kort antwoord daarna ("in amsterdam", "morgen", "om 3 uur", "Sanne de
// Vries") wordt weer een hele vraag ("wat is het weer vandaag in amsterdam?") en gaat de gewone route, dus het weer wordt dan
// echt opgehaald. Een nieuwe vraag, "ja"/"nee"/"bedankt" of een open vraag van meer dan 10 minuten geleden: niets samenvoegen.
// Zuiver (alleen Foundation), zodat toets-openvraag het zonder model of netwerk nakijkt. Zelfde bestand op iPhone (Gedeeld/)
// en Mac.
import Foundation

struct OpenVraag: Equatable, Sendable {
  /// Wat er ontbrak in de vraag.
  enum Mist: String, Sendable { case plaats, vertrek, bestemming, dagTijd, naam }
  var vraag: String
  var mist: Mist
  /// Bij `naam`: de naam waar er meer van zijn ("Sanne"), uit het antwoord van de app.
  var wie: String?
  /// Bij `naam`: of de app om de achternaam vroeg (meer dan 5 mensen, niet allemaal genoemd), en de genoemde namen.
  var achternaamGevraagd = false
  var genoemd = ""
  /// Wanneer de vraag gesteld werd.
  var op: Date

  /// Zo lang blijft een open vraag open.
  static let geldig: TimeInterval = 10 * 60
  /// Een antwoord op een open vraag is kort: hooguit zoveel woorden.
  static let maxWoorden = 6

  // Vaste zinnen die om een ontbrekend detail vragen (Koppelingen Weer en reistijd, Rit, Plekken, Openingstijden, Plannen,
  // Taakmotor, Contacten), in nl, en en de. De volgorde telt: vertrek en bestemming vóór plaats ("Noem de plek waar je vertrekt").
  private static let patronen: [(Mist, String)] = [
    (.vertrek, #"noem de plek waar je vertrekt|name the place you leave from|nenn den startort|waar vertrek je|where are you leaving from"#),
    (.bestemming, #"waar wil je naartoe|where do you want to go|wohin möchtest du|naar welke plek|which place do you want to go"#),
    (.naam, #"welke bedoel je\?|which one do you mean|welche meinst du|noem ook de achternaam|add the last name|nenn auch den nachnamen|wie bedoel je|who do you mean|wen meinst du"#),
    (.plaats, #"noem de plaats|name the place|nenne den ort|noem de stad|add the city|nenne die stadt|in welke plaats|which town|in welchem ort|in welke stad|which city|in welcher stadt|staat de naam of de stad goed|is the name or city right"#),
    (.dagTijd, #"welke dag|which day|welchen tag|welcher tag|hoe laat moet|what time should|wie spät soll|naar welke dag of tijd|which day or time|tot wanneer moet|noem de datum|welke datum"#),
  ]

  /// De open vraag in een antwoord van de app op `vraag`, of nil als het antwoord niets vraagt.
  static func uit(vraag: String, antwoord: String, op: Date) -> OpenVraag? {
    let a = antwoord.lowercased()
    let v = vraag.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !v.isEmpty, a.count <= 400 else { return nil }
    for (mist, p) in patronen where a.range(of: p, options: .regularExpression) != nil {
      var o = OpenVraag(vraag: v, mist: mist, wie: nil, op: op)
      if mist == .naam {
        o.wie = naamUit(antwoord)
        o.achternaamGevraagd = a.range(of: #"achternaam|last name|nachnamen"#, options: .regularExpression) != nil
        o.genoemd = antwoord
      }
      return o
    }
    return nil
  }

  /// "mensen die Sanne heten", "people called Sanne", "Personen namens Sanne".
  private static func naamUit(_ antwoord: String) -> String? {
    for p in [#"mensen die (\S+) heten"#, #"people called (\S+)"#, #"Personen namens (\S+?)[,:]"#] {
      if let r = antwoord.range(of: p, options: .regularExpression) {
        let deel = String(antwoord[r])
        let woorden = deel.split(separator: " ")
        let naam = p.hasPrefix("mensen") ? woorden[2] : woorden.last!
        return naam.trimmingCharacters(in: CharacterSet(charactersIn: ",:.")).nilAlsLeegOV
      }
    }
    return nil
  }

  // Een nieuwe vraag of opdracht: begint met een vraagwoord of een werkwoord. Dan geen antwoord op de open vraag.
  private static let nieuw = #"^(wat|wie|waar|waarom|wanneer|hoe|welke|welk|kun|kan|kunt|mag|moet|is|zijn|heb|heeft|ben|zou|wil|zet|plan|maak|stuur|bel|zoek|schrijf|herinner|vertaal|geef|vertel|lees|open|verzet|zeg|what|what's|whats|who|where|why|when|how|which|can|could|would|should|is|are|do|does|did|will|have|has|set|make|send|call|find|search|write|remind|translate|give|tell|read|move|was|wer|wo|warum|wann|wie|welche|welcher|kannst|kann|ist|sind|hast|mach|schick|ruf|such|schreib|erinner|übersetz|gib|sag|lies)\b"#
  // Geen antwoord maar een reactie.
  private static let reactie = #"^(ja|nee|nope|ok|oké|okay|oke|top|prima|goed|bedankt|dank je|dank je wel|dankjewel|dank u|thanks|thank you|thx|yes|yeah|yep|no|nah|cool|nice|great|danke|danke schön|nein|gut|super|klopt|laat maar|never mind|egal|stop|hoi|hallo|hi|hey|hello)[.!?]*$"#

  /// Een kort antwoord op een vraag terug: hooguit `maxWoorden` woorden, geen nieuwe vraag of opdracht, geen "ja"/"bedankt".
  /// Ook voor de context van het model: een kort vervolg ziet de vorige beurt, ook als de app die schreef.
  static func isKort(_ tekst: String) -> Bool {
    let t = tekst.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    guard !t.isEmpty, !t.contains("\n"), t.split(whereSeparator: \.isWhitespace).count <= maxWoorden else { return false }
    if t.range(of: reactie, options: .regularExpression) != nil { return false }
    if Gespreksvorm.isSociaal(t) { return false }   // "haha", "ok top": geen plaats (review 15 nov: "Weer morgen in haha?")
    if t.range(of: nieuw, options: .regularExpression) != nil { return false }
    return true
  }

  // Een dag of tijd: past niet als plaats ("morgen" op "noem de plaats").
  private static let dagOfTijd = #"^(vandaag|morgen|overmorgen|vanavond|vanmiddag|vannacht|straks|today|tomorrow|tonight|heute|morgen|übermorgen|heute abend|maandag|dinsdag|woensdag|donderdag|vrijdag|zaterdag|zondag|monday|tuesday|wednesday|thursday|friday|saturday|sunday|montag|dienstag|mittwoch|donnerstag|freitag|samstag|sonntag|om |at |um |volgende|next|nächste)|\d{1,2}[:.]\d{2}|\d+ ?uur\b|\d+ ?(am|pm)\b"#
  // Weg vóór de plaats: "ik ben in", "I'm in", "ich bin in", en een voorzetsel.
  private static let ikBen = #"^(ik ben|ik zit|ik woon|i'?m|i am|i live|ich bin|ich wohne)\s+"#
  private static let voorzetsel = #"^(in|te|bij|naar|vanaf|van|uit|at|to|from|near|nach|von|aus|im|bei|zu)\s+"#

  /// De hele vraag uit de open vraag en een kort antwoord, of nil: dan is het geen antwoord en vervalt de open vraag.
  static func samenvoegen(open: OpenVraag?, antwoord: String, nu: Date = Date()) -> String? {
    guard let open, nu.timeIntervalSince(open.op) >= 0, nu.timeIntervalSince(open.op) <= geldig, isKort(antwoord) else { return nil }
    let a = antwoord.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: ".!?"))
    guard !a.isEmpty else { return nil }
    let (romp, slot) = romp(open.vraag)
    let taal = taal(van: open.vraag)
    switch open.mist {
    case .plaats, .vertrek, .bestemming:
      // Een dag of tijd is geen plaats.
      if a.lowercased().range(of: dagOfTijd, options: .regularExpression) != nil { return nil }
      var plek = a.replacingOccurrences(of: ikBen, with: "", options: [.regularExpression, .caseInsensitive])
      plek = plek.replacingOccurrences(of: voorzetsel, with: "", options: [.regularExpression, .caseInsensitive])
      guard !plek.isEmpty else { return nil }
      // "Albert Heijn in Utrecht" op "hoe heet de winkel, en in welke plaats?": het voorzetsel staat er al.
      if plek.range(of: #"\s(in|te|bij|at|near|im|bei)\s"#, options: [.regularExpression, .caseInsensitive]) != nil { return romp + " " + plek + slot }
      let voor: String
      switch (open.mist, taal) {
      case (.vertrek, "en"): voor = "from"
      case (.vertrek, "de"): voor = "von"
      case (.vertrek, _): voor = "vanaf"
      case (.bestemming, "en"): voor = "to"
      case (.bestemming, "de"): voor = "nach"
      case (.bestemming, _): voor = "naar"
      default: voor = "in"
      }
      return romp + " " + voor + " " + plek + slot
    case .dagTijd:
      return romp + " " + a + slot
    case .naam:
      // "Sanne de Vries": vervangt "Sanne" in de vraag. "de Vries": achter de naam uit het antwoord van de app.
      if let eerste = a.split(separator: " ").first.map(String.init),
         let r = romp.range(of: #"\b\#(NSRegularExpression.escapedPattern(for: eerste))\b"#, options: [.regularExpression, .caseInsensitive]) {
        return romp.replacingCharacters(in: r, with: a) + slot
      }
      // Alleen een achternaam die de app noemde, of als de app er zelf om vroeg: "Piet" na "welke Sanne?" is geen "Sanne Piet".
      if let wie = open.wie, open.achternaamGevraagd || open.genoemd.range(of: wie + " " + a, options: .caseInsensitive) != nil,
         let r = romp.range(of: #"\b\#(NSRegularExpression.escapedPattern(for: wie))\b"#, options: [.regularExpression, .caseInsensitive]) {
        return romp.replacingCharacters(in: r, with: wie + " " + a) + slot
      }
      return nil
    }
  }

  /// De vraag zonder leesteken aan het eind, en dat leesteken ("?" of "").
  private static func romp(_ vraag: String) -> (String, String) {
    var r = vraag.trimmingCharacters(in: .whitespacesAndNewlines)
    var slot = ""
    while let l = r.last, ".!?".contains(l) { if l == "?" { slot = "?" }; r.removeLast() }
    return (r.trimmingCharacters(in: .whitespaces), slot)
  }

  /// De taal van de vraag, grof: genoeg om het voorzetsel te kiezen (in/vanaf/naar, from/to, von/nach).
  static func taal(van tekst: String) -> String {
    let w = Set(tekst.lowercased().split { !$0.isLetter && $0 != "'" && $0 != "’" }.map(String.init))
    let en: Set = ["what", "what's", "what’s", "whats", "the", "weather", "how", "when", "where", "today", "tomorrow", "will", "it", "rain", "is", "my", "to", "from", "long", "take", "does", "do", "i", "need", "set", "remind", "me"]
    let de: Set = ["wie", "wird", "das", "wetter", "heute", "ist", "wann", "wo", "ich", "mein", "meine", "regnet", "es", "lange", "brauche", "dauert", "nach", "zum", "und", "soll", "erinnere", "mich"]
    let nl: Set = ["wat", "het", "weer", "vandaag", "is", "hoe", "laat", "wanneer", "waar", "ik", "mijn", "de", "wordt", "regent", "het", "lang", "naar", "moet", "zet", "herinner", "me", "doe", "over"]
    let s = (en: w.intersection(en).count, de: w.intersection(de).count, nl: w.intersection(nl).count)
    if s.en > s.nl, s.en >= s.de { return "en" }
    if s.de > s.nl, s.de > s.en { return "de" }
    return "nl"
  }
}

private extension String {
  var nilAlsLeegOV: String? { isEmpty ? nil : self }
}
