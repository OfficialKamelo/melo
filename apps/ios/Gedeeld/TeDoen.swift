// Jij moet nog (18 nov 2026, dagfuncties stap 4a). Uit een mail van een mens met een vraag aan jou maakt dit een korte klus
// ("Offerte naar Ingrid") en, als die er letterlijk staat, een deadline ("vóór vrijdag", "uiterlijk 1 december"), gerekend
// vanaf de dag van de mail. Geen deadline in de mail: geen datum. Twee verschillende deadlines: geen datum (twijfel).
// Wie een mens is en wat een vraag is, beslist MailRegels.vraagtAntwoord (net als MailBron.opvolgen, label .vraag).
// Alleen regels, zonder model. Alleen Foundation. Toets: sh toets-tedoen.sh.
import Foundation

enum TeDoen {
  struct Mail: Sendable {
    /// "Ingrid de Wit <ingrid@bureau.nl>".
    var afzender: String
    var onderwerp: String
    var tekst: String
    var datum: Date
    /// Een List-Unsubscribe-kop (verzendlijst).
    var lijst = false
  }

  struct Klus: Equatable, Sendable {
    /// "Offerte naar Ingrid", "Ingrid bellen", "Antwoord aan Ingrid: planning maart".
    var titel: String
    /// Begin van de dag van de deadline. Nil: de mail noemt er geen (of twee).
    var deadline: Date?
    /// De woorden uit de mail: "vóór vrijdag".
    var deadlineTekst: String?
    var van: String
  }

  static func re(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }

  static let verzoekRx = re(#"\b(kun|kunt|kan|wil|wilt|zou|zoudt|graag|mag ik|could|can|would|will you|please|kannst|kannst du|könntest|könnten|können|würdest|würden|bitte)\b"#)
  static let stuurRx = re(#"\b(sturen|opsturen|toesturen|doorsturen|mailen|sturen|stuur|send|forward|email|e-mail|share|schicken|senden|zusenden|zuschicken|weiterleiten|schick)\b"#)
  static let belRx = re(#"\b(bel|bellen|terugbellen|bel me|call|ring|anrufen|zurückrufen|ruf)\b"#)
  /// Wat iemand van je wil hebben. Het woord komt zo op de kaart.
  static let dingen: [(String, String, String)] = [
    ("offerte", "quote", "Angebot"), ("factuur", "invoice", "Rechnung"), ("contract", "contract", "Vertrag"),
    ("presentatie", "presentation", "Präsentation"), ("slides", "slides", "Folien"), ("rapport", "report", "Bericht"),
    ("verslag", "report", "Bericht"), ("cijfers", "figures", "Zahlen"), ("voorstel", "proposal", "Vorschlag"),
    ("planning", "schedule", "Zeitplan"), ("begroting", "budget", "Budget"), ("concept", "draft", "Entwurf"),
    ("cv", "CV", "Lebenslauf"), ("foto's", "photos", "Fotos"), ("documenten", "documents", "Unterlagen"),
  ]
  static let dingRx: NSRegularExpression = {
    var w: [String] = []
    for (a, b, c) in dingen { w += [a, b, c] }
    w += ["proposal", "draft", "numbers", "deck", "angebot", "rechnung", "unterlagen", "entwurf", "präsentation", "zahlen", "dokumente"]
    let uniek = Array(Set(w.map { NSRegularExpression.escapedPattern(for: $0.lowercased()) })).sorted { $0.count > $1.count }
    return re(#"(?<![\p{L}])("# + uniek.joined(separator: "|") + #")(?![\p{L}])"#)
  }()

  // MARK: deadline

  static let weekdagen: [String: Int] = [
    "zondag": 1, "maandag": 2, "dinsdag": 3, "woensdag": 4, "donderdag": 5, "vrijdag": 6, "zaterdag": 7,
    "sunday": 1, "monday": 2, "tuesday": 3, "wednesday": 4, "thursday": 5, "friday": 6, "saturday": 7,
    "sonntag": 1, "montag": 2, "dienstag": 3, "mittwoch": 4, "donnerstag": 5, "freitag": 6, "samstag": 7,
  ]
  /// "vóór vrijdag", "uiterlijk 1 december", "graag voor morgen", "by Friday", "bis Freitag", "spätestens am 3. Dezember".
  static let deadlineRx = re(#"(?<![\p{L}])(vóór|voor|uiterlijk(?: op)?|liefst voor|deadline(?: is)?:?|before|by|no later than|bis(?: spätestens)?(?: zum| am)?|spätestens(?: am| bis)?)\s+(?:a\.?s\.?\s+|aanstaande\s+|this\s+|diesen\s+|kommenden\s+)?(vandaag|morgen|overmorgen|übermorgen|today|tomorrow|heute|eind van de week|einde van de week|end of (?:the )?week|ende der woche|eind van de maand|end of (?:the )?month|ende des monats|maandag|dinsdag|woensdag|donderdag|vrijdag|zaterdag|zondag|monday|tuesday|wednesday|thursday|friday|saturday|sunday|montag|dienstag|mittwoch|donnerstag|freitag|samstag|sonntag|\d{1,2}(?:[-/.]\d{1,2}(?:[-/.]\d{2,4})?|\.?\s+\p{L}+(?:\s+\d{4})?))"#)
  /// "Bedankt voor vrijdag": dat is geen deadline.
  static let dankRx = re(#"\b(bedankt|dank (je|u)( wel)?|dankjewel|dankuwel|thanks|thank you|danke|sorry|excuses)\s*$"#)

  /// De deadline als dag, gerekend vanaf de dag van de mail. Nil: geen, twee verschillende, of niet zeker.
  static func deadline(in tekst: String, maildatum: Date, kalender k: Calendar = .current) -> (dag: Date, tekst: String)? {
    let t = tekst as NSString
    let maildag = k.startOfDay(for: maildatum)
    var gevonden: [(Date, String)] = []
    for m in deadlineRx.matches(in: tekst, range: NSRange(location: 0, length: t.length)) {
      let woord = t.substring(with: m.range(at: 1)).lowercased()
      // Gewoon "voor" (zonder accent) alleen in een zin met een verzoek, en niet na "bedankt".
      if woord == "voor" {
        let zin = BronZin.zinRond(m.range, in: t)
        let zinTekst = t.substring(with: zin)
        guard verzoekRx.firstMatch(in: zinTekst, range: NSRange(location: 0, length: (zinTekst as NSString).length)) != nil else { continue }
        let ervoor = t.substring(with: NSRange(location: zin.location, length: m.range.location - zin.location))
        if dankRx.firstMatch(in: ervoor, range: NSRange(location: 0, length: (ervoor as NSString).length)) != nil { continue }
      }
      let wat = t.substring(with: m.range(at: 2)).lowercased()
      var dag: Date? = nil
      switch wat {
      case "vandaag", "today", "heute": dag = maildag
      case "morgen", "tomorrow": dag = k.date(byAdding: .day, value: 1, to: maildag)
      case "overmorgen", "übermorgen": dag = k.date(byAdding: .day, value: 2, to: maildag)
      case _ where wat.hasPrefix("eind van de week") || wat.hasPrefix("einde van de week") || wat.hasPrefix("end of") && wat.hasSuffix("week") || wat == "ende der woche":
        // De vrijdag van deze week; in het weekend is het niet zeker welke week.
        let wd = k.component(.weekday, from: maildag)
        if (2...6).contains(wd) { dag = k.date(byAdding: .day, value: 6 - wd, to: maildag) }
      case _ where wat.hasPrefix("eind van de maand") || wat.hasPrefix("end of") && wat.hasSuffix("month") || wat == "ende des monats":
        if let i = k.dateInterval(of: .month, for: maildag) { dag = k.date(byAdding: .day, value: -1, to: i.end) }
      case _ where weekdagen[wat] != nil:
        // De eerstvolgende die dag ná de mail. Op die dag zelf geschreven: welke week? Niet zeker, dus geen datum.
        let doel = weekdagen[wat]!, wd = k.component(.weekday, from: maildag)
        if doel != wd { dag = k.date(byAdding: .day, value: (doel - wd + 7) % 7, to: maildag) }
      default:
        let stuk = t.substring(with: m.range(at: 2))
        if let d = BronZin.datums(in: stuk).first { dag = BronZin.alsDatum(d, nu: maildatum, k).map { k.startOfDay(for: $0) } }
      }
      guard let dag, dag >= maildag else { continue }
      if !gevonden.contains(where: { $0.0 == dag }) { gevonden.append((dag, t.substring(with: m.range))) }
    }
    return gevonden.count == 1 ? gevonden[0] : nil
  }

  // MARK: klus

  /// De voornaam van de afzender ("Ingrid de Wit <…>" → "Ingrid").
  static func voornaam(_ afzender: String) -> String {
    let n = MailRegels.naam(afzender)
    return n.split(separator: " ").first.map(String.init) ?? n
  }
  static func zonderRe(_ onderwerp: String) -> String {
    var s = onderwerp
    while let r = s.range(of: #"^\s*(re|fw|fwd|aw|wg|antw|doorst)\s*:\s*"#, options: [.regularExpression, .caseInsensitive]) { s.removeSubrange(r) }
    return s.trimmingCharacters(in: .whitespaces)
  }

  /// De klus in een mail, of nil: geen mens, geen vraag aan jou, of verdacht.
  static func lees(_ m: Mail, eigen: [String] = [], taal: String = MeloTaal.nu.rawValue, kalender k: Calendar = .current) -> Klus? {
    guard MailRegels.vraagtAntwoord(afzender: m.afzender, onderwerp: m.onderwerp, inhoud: m.tekst, lijst: m.lijst, eigen: eigen),
          !MailRegels.verdacht(afzender: m.afzender, onderwerp: m.onderwerp, stukje: String(m.tekst.prefix(300)), tekst: m.tekst)
    else { return nil }
    let tekst = MailRegels.zonderCitaat(m.tekst)
    let wie = voornaam(m.afzender)
    let t = tekst as NSString
    return MeloTaal.$vraag.withValue(MeloTaal(rawValue: taal) ?? .en) {
      var titel: String? = nil
      // Een zin met een verzoek, een stuurwerkwoord en iets om te sturen: "<ding> naar <naam>".
      for zin in zinnen(t) {
        let z = zin as NSString, r = NSRange(location: 0, length: z.length)
        guard verzoekRx.firstMatch(in: zin, range: r) != nil else { continue }
        if stuurRx.firstMatch(in: zin, range: r) != nil, let d = dingRx.firstMatch(in: zin, range: r) {
          let w = z.substring(with: d.range).lowercased()
          let ding = dingen.first { [$0.0, $0.1.lowercased(), $0.2.lowercased()].contains(w) }
          let (nl, en, de) = ding ?? (w, w, w.prefix(1).uppercased() + w.dropFirst())
          titel = L(nl.prefix(1).uppercased() + nl.dropFirst() + " naar \(wie)", "Send \(en) to \(wie)", "\(de) an \(wie) schicken")
          break
        }
        if titel == nil, belRx.firstMatch(in: zin, range: r) != nil {
          titel = L("\(wie) bellen", "Call \(wie)", "\(wie) anrufen")
          break
        }
      }
      let onderwerp = kort(zonderRe(m.onderwerp), 40)
      let klus = titel ?? L("Antwoord aan \(wie)", "Reply to \(wie)", "Antwort an \(wie)") + (onderwerp.isEmpty ? "" : ": " + onderwerp)
      let d = deadline(in: m.onderwerp + "\n" + tekst, maildatum: m.datum, kalender: k)
      return Klus(titel: klus, deadline: d?.dag, deadlineTekst: d?.tekst, van: wie)
    }
  }

  /// Eén regel van hooguit `n` tekens, zonder punt aan het eind (zoals Ochtend.kort).
  static func kort(_ s: String, _ n: Int) -> String {
    var t = s.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
    while t.hasSuffix(".") { t.removeLast() }
    return t.count > n ? String(t.prefix(n - 1)).trimmingCharacters(in: .whitespaces) + "…" : t
  }

  static func zinnen(_ t: NSString) -> [String] {
    var uit: [String] = []
    var i = 0
    while i < t.length {
      let z = BronZin.zinRond(NSRange(location: i, length: 0), in: t)
      let eind = max(z.location + z.length, i + 1)
      let s = t.substring(with: NSRange(location: i, length: eind - i)).trimmingCharacters(in: .whitespacesAndNewlines)
      if !s.isEmpty { uit.append(s) }
      i = eind
    }
    return uit
  }
}
