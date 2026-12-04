// De hulplijn per land (15 nov 2026, "hele markt"): wie over niet meer willen leven schrijft, krijgt het nummer van het land
// waar de Mac of iPhone op staat (Instellingen › Algemeen › Taal en regio), niet altijd 113. Hetzelfde bestand in Melo voor
// Mac (Hulplijn.swift) en Melo voor iPhone (Gedeeld/Hulplijn.swift): pas ze samen aan. Bronnen en wat nog nagekeken moet
// worden: VANGNET-LANDEN.md. Toets: sh toets-hulplijn.sh.
import Foundation

enum Hulplijn {
  struct Lijn: Equatable, Sendable {
    /// De naam van de lijn zoals die zichzelf noemt (geen vertaling).
    var naam: String
    var nummer: String
    /// Tweede nummer of chat, of nil.
    var ook: String? = nil
    /// Nagekeken op de site van de lijn of al in Melo nagekeken (zie VANGNET-LANDEN.md). false = nog nakijken.
    var nagekeken: Bool
    /// Wanneer de lijn open is, als hij niet dag en nacht open is ("15:30–00:30"). Nil: dag en nacht (17 nov: eerst zei de
    /// korte regel "dag en nacht" bij elke lijn, ook bij SOS Voz Amiga, review 16 nov P2-3).
    var uren: String? = nil
  }

  /// Wanneer de lijn open is, in deze taal: "dag en nacht" alleen als hij echt dag en nacht open is, anders de uren ("elke dag
  /// 15:30–00:30"). Leeg als Melo de lijn van dit land niet kent: dan belooft Melo niets (17 nov, review 16 nov P2-3: de zinnen
  /// in MeloGesprek zeiden altijd "dag en nacht", ook bij Portugal en Denemarken).
  static func wanneer(_ regio: String, taal: String) -> String {
    guard let l = lijn(regio) else { return "" }
    if let u = l.uren {
      switch taal {
      case "nl": return "elke dag \(u)"
      case "de": return "täglich \(u)"
      case "fr": return "tous les jours \(u)"
      case "es": return "todos los días \(u)"
      default: return "daily \(u)"
      }
    }
    switch taal {
    case "nl": return "dag en nacht"
    case "de": return "rund um die Uhr"
    case "fr": return "24 h/24"
    case "es": return "las 24 horas"
    default: return "day and night"
    }
  }
  /// Hetzelfde met ", " ervoor, of leeg: "gratis, dag en nacht" of alleen "gratis".
  static func kommaWanneer(_ regio: String, taal: String) -> String { let w = wanneer(regio, taal: taal); return w.isEmpty ? "" : ", " + w }

  /// De hulplijn van dit land, of nil als Melo er geen kent (dan het noodnummer en "zoek een hulplijn in je land").
  static func lijn(_ regio: String) -> Lijn? {
    switch regio.uppercased() {
    case "NL": Lijn(naam: "113 Zelfmoordpreventie", nummer: "0800-0113", ook: "113.nl", nagekeken: true)
    case "BE": Lijn(naam: "Zelfmoordlijn 1813", nummer: "1813", ook: "zelfmoord1813.be", nagekeken: true)
    case "DE": Lijn(naam: "TelefonSeelsorge", nummer: "0800 111 0 111", ook: "0800 111 0 222 of 116 123", nagekeken: true)
    case "AT": Lijn(naam: "Telefonseelsorge", nummer: "142", nagekeken: true)
    case "CH", "LI": Lijn(naam: "Die Dargebotene Hand", nummer: "143", nagekeken: true)
    case "FR": Lijn(naam: "3114", nummer: "3114", nagekeken: true)
    case "ES": Lijn(naam: "Línea 024", nummer: "024", nagekeken: true)
    case "IT": Lijn(naam: "Telefono Amico", nummer: "02 2327 2327", nagekeken: true)
    case "GB", "IE": Lijn(naam: "Samaritans", nummer: "116 123", nagekeken: true)
    case "US", "CA": Lijn(naam: "988", nummer: "988", nagekeken: true)
    case "AU": Lijn(naam: "Lifeline", nummer: "13 11 14", nagekeken: true)
    // Telefoon elke dag 11:00–05:00 (Befrienders Worldwide, 17 nov): 's ochtends dicht, daarom staat 112 er altijd bij (zin).
    case "DK": Lijn(naam: "Livslinien", nummer: "70 201 201", nagekeken: true, uren: "11:00–05:00")
    // Nog niet nagekeken (mind.se 16 nov niet bereikbaar): daarom staat 112 er altijd bij (zin).
    case "SE": Lijn(naam: "Självmordslinjen", nummer: "90101", ook: "112", nagekeken: false)
    case "NO": Lijn(naam: "Kirkens SOS", nummer: "22 40 00 40", ook: "Mental Helse 116 123", nagekeken: true)
    // Niet dag en nacht open (15.30–00.30): daarom staat 112 er altijd bij (zin).
    case "PT": Lijn(naam: "SOS Voz Amiga", nummer: "213 544 545", ook: "112", nagekeken: true, uren: "15:30–00:30")
    default: nil
    }
  }

  /// Landen in de EU en de EER (plus Zwitserland, het VK en Turkije), waar 112 werkt.
  static let land112: Set<String> = ["AT", "BE", "BG", "HR", "CY", "CZ", "DK", "EE", "FI", "FR", "DE", "GR", "HU", "IE", "IT", "LV", "LT", "LU",
                                     "MT", "NL", "PL", "PT", "RO", "SK", "SI", "ES", "SE", "IS", "LI", "NO", "CH", "GB", "TR"]

  /// Het noodnummer, of nil als Melo het niet zeker weet (dan "het noodnummer").
  static func nood(_ regio: String) -> String? {
    let r = regio.uppercased()
    if land112.contains(r) { return "112" }
    switch r {
    case "US", "CA": return "911"
    case "AU": return "000"
    case "JP", "KR": return "119"
    case "CN": return "120"
    case "VN": return "115"
    default: return nil
    }
  }

  // MARK: zinnen

  /// Zonder regio op het toestel: het land van de taal (nl → NL, de → DE, fr → FR); Engels en de rest blijven zonder land.
  static func land(_ regio: String, taal: String) -> String {
    if !regio.isEmpty { return regio.uppercased() }
    switch taal { case "nl": return "NL"; case "de": return "DE"; case "fr": return "FR"; case "es": return "ES"; default: return "" }
  }

  /// De hulplijn in de taal van het antwoord, als deel van een zin ("praten met …", "you can …"):
  /// nl "113 Zelfmoordpreventie, bel 0800-0113 of chat via 113.nl", en "call Samaritans on 116 123". Zonder bekende lijn:
  /// "een hulplijn in je land".
  static func zin(_ regio: String, taal: String) -> String {
    let r = land(regio, taal: taal)
    guard let l = lijn(r) else { return zonderLijn(taal) }
    switch taal {
    case "nl":
      if r == "NL" { return "113 Zelfmoordpreventie, bel 0800-0113 of chat via 113.nl" }
      if r == "BE" { return "de Zelfmoordlijn, bel 1813 of chat via zelfmoord1813.be" }
      if ["PT", "SE", "DK"].contains(r) { return "\(l.naam), bel \(l.nummer), of altijd 112" }
      return "\(l.naam), bel \(l.nummer)"
    case "de":
      if r == "DE" { return "TelefonSeelsorge 0800 111 0 111" }
      if r == "AT" { return "Telefonseelsorge 142" }
      if r == "CH" { return "Die Dargebotene Hand 143" }
      if ["PT", "SE", "DK"].contains(r) { return "\(l.naam) \(l.nummer) oder jederzeit 112" }
      return "\(l.naam) \(l.nummer)"
    case "fr":
      if r == "BE" { return "le 0800 32 123 (Centre de Prévention du Suicide)" }
      if r == "CH" { return "le 143 (La Main Tendue)" }
      if r == "CA" { return "le 9-8-8 (appel ou texto)" }
      if ["PT", "SE", "DK"].contains(r) { return "\(l.naam) (\(l.nummer)), ou le 112 à tout moment" }
      return r == "FR" ? "le 3114" : "\(l.naam) (\(l.nummer))"
    case "es":
      if r == "ES" { return "el 024" }
      if r == "US" { return "el 988 (llamada o mensaje)" }
      if ["PT", "SE", "DK"].contains(r) { return "\(l.naam) (\(l.nummer)), o el 112 a cualquier hora" }
      return "\(l.naam) (\(l.nummer))"
    default:
      return inTaal(zinEngels(r, l), taal)
    }
  }

  private static func zinEngels(_ r: String, _ l: Lijn) -> String {
      switch r {
      case "NL": return "call 113 on 0800-0113 or chat at 113.nl"
      case "BE": return "call 1813"
      case "US": return "call or text 988"
      case "CA": return "call or text 9-8-8"
      case "FR": return "call 3114"
      case "ES": return "call 024"
      case "DE": return "call TelefonSeelsorge on 0800 111 0 111"
      case "PT": return "call SOS Voz Amiga on 213 544 545, or 112 at any time"
      case "SE": return "call Självmordslinjen on 90101, or 112 at any time"
      case "DK": return "call Livslinien on 70 201 201, or 112 at any time"
      default: return "call \(l.naam) on \(l.nummer)"
      }
  }

  static func zonderLijn(_ taal: String) -> String {
    switch taal {
    case "nl": return "een hulplijn in je land"
    case "de": return "eine Hilfe-Hotline in deinem Land"
    case "fr": return "une ligne d’écoute de ton pays"
    case "es": return "una línea de ayuda de tu país"
    default: return inTaal("call or text a local crisis line", taal)
    }
  }

  /// "112" of, onbekend, "het noodnummer" in de taal.
  static func noodKaal(_ regio: String, taal: String) -> String {
    if let n = nood(land(regio, taal: taal)) { return n }
    switch taal { case "nl": return "het noodnummer"; case "de": return "den Notruf"; case "fr": return "les urgences"; case "es": return "emergencias"; default: return inTaal("your emergency number", taal) }
  }

  /// "bel dan 112" / "call 911".
  static func noodZin(_ regio: String, taal: String) -> String {
    let n = nood(land(regio, taal: taal))
    switch taal {
    case "nl": return "bel dan " + (n ?? "het noodnummer")
    case "de": return n.map { "ruf die \($0) an" } ?? "ruf den Notruf an"
    case "fr": return n.map { "appelle le \($0)" } ?? "appelle les urgences"
    case "es": return n.map { "llama al \($0)" } ?? "llama a emergencias"
    default: return inTaal(n.map { "call \($0)" } ?? "call your emergency number", taal)
    }
  }

  /// Eén korte regel (balk van het toetsenbord, onder een antwoord). "Dag en nacht" alleen bij een lijn die dat is; anders de
  /// uren ("elke dag 15:30–00:30").
  static func kort(_ regio: String, taal: String) -> String {
    let r = land(regio, taal: taal)
    let l = lijn(r)
    switch taal {
    case "nl":
      return l.map { "Praat erover: \(r == "NL" ? "113" : $0.nummer), " + ($0.uren.map { "elke dag \($0)" } ?? "dag en nacht") + "." } ?? "Praat erover met een hulplijn in je land."
    case "de":
      return l.map { "Sprich darüber: \($0.nummer)" + ($0.uren.map { ", täglich \($0)." } ?? (r == "DE" ? "." : ", rund um die Uhr.")) } ?? "Sprich mit einer Hilfe-Hotline."
    case "fr":
      if r == "BE" { return "Parles-en : le 0800 32 123, 24 h/24." }
      return l.map { "Parles-en : le \(r == "CA" ? "9-8-8" : $0.nummer), " + ($0.uren.map { "tous les jours \($0)" } ?? "24 h/24") + "." } ?? "Parles-en à une ligne d’écoute."
    case "es": return l.map { "Habla con alguien: el \($0.nummer), " + ($0.uren.map { "todos los días \($0)" } ?? "24 h") + "." } ?? "Habla con una línea de ayuda, 24 h."
    default:
      return inTaal(kortEngels(r, l), taal)
    }
  }

  private static func kortEngels(_ r: String, _ l: Lijn?) -> String {
    if r == "US" || r == "CA" { return "Talk to someone: call or text 988." }
    if r == "NL" { return "Talk to someone: 113, day and night." }
    guard let l else { return "Talk to a crisis line, day or night." }
    let wie = (l.naam == l.nummer ? "" : l.naam + " ") + l.nummer
    return l.uren.map { "Talk to someone: \(wie), daily \($0)." } ?? "Talk to someone: \(wie)."
  }

  /// De Engelse zin in de taal van Melo voor de talen zonder eigen tak hierboven (it, pt, da, sv, nb, tr, ja, ko, zh, vi; 17 nov:
  /// eerst kreeg een Italiaanse vraag de hulplijn in het Engels). Via de vertaaltabel, met de sjablonen ("call %@ on %@").
  static func inTaal(_ en: String, _ taal: String) -> String {
    guard let m = MeloTaal(rawValue: taal), ![.nl, .en, .de, .fr, .es].contains(m) else { return en }
    return MeloTaal.$vraag.withValue(m) { Vertaling.van(en) }
  }
}
