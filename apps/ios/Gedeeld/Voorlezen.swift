// Wat Melo hardop zegt (stem-beter, 9 nov 2026; "die stem terug mag ook wel echt beter.. als je praat").
// Een antwoord is geschreven om te lezen: kopjes, lijstjes, een link, een emoji. Voorgelezen klonk dat als één lap tekst,
// met "https dubbele punt" en "kasteel" voor 🏰. Hier wordt het een gesproken tekst:
// - opmaak weg (sterretjes, hekjes, code, formules), emoji weg, links worden hun naam, losse adressen en bronnen vallen weg;
// - een kopje, een alinea en elk punt van een lijst is een eigen stuk met een korte pauze erna, zodat je hoort waar iets
//   ophoudt; een lange lijst stopt na vijf punten ("De rest staat in de chat");
// - een tabel of code leest Melo niet voor, Melo zegt dat die in de chat staat;
// - afkortingen voluit ("ca." wordt "ongeveer").
// Alleen Foundation: getoetst zonder stem in toets-voorlezen.sh. De stem zelf (welke, tempo) staat in Stem.swift.
import Foundation

enum Voorlezen {
  /// Een stuk dat Melo in één adem zegt, en hoe lang Melo daarna stil is (seconden).
  struct Stuk: Equatable, Sendable {
    var tekst: String
    var pauze: Double
  }

  /// Pauzes na een stuk. Gekozen door te luisteren (docs/melo-ios/STEM.md): kort genoeg dat het niet sleept, lang genoeg
  /// dat een nieuw punt hoorbaar nieuw is.
  static let naKop = 0.35, naAlinea = 0.30, naPunt = 0.20
  /// Zoveel punten van een lijst leest Melo voor; daarna "de rest staat in de chat".
  static let maxPunten = 5

  /// De stukken om voor te lezen, in volgorde. `taal` is "nl", "en" of "de" (de rest valt terug op Engels).
  static func stukken(_ tekst: String, taal: String) -> [Stuk] {
    let t = String(taal.prefix(2))
    var uit: [Stuk] = []
    var alinea: [String] = []
    var inCode = false, codeGezegd = false, tabelGezegd = false
    var punten = 0, puntenOver = 0
    var inBronnen = false

    func sluitAlinea() {
      let z = zin(alinea.joined(separator: " "))
      alinea = []
      if !z.isEmpty { uit.append(Stuk(tekst: z, pauze: naAlinea)) }
    }
    func sluitLijst() {
      if puntenOver > 0 { uit.append(Stuk(tekst: rest(puntenOver, t), pauze: naAlinea)) }
      if punten > 0, var l = uit.last { l.pauze = max(l.pauze, naAlinea); uit[uit.count - 1] = l }
      punten = 0; puntenOver = 0
    }

    for ruw in tekst.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n") {
      let regel = ruw.trimmingCharacters(in: .whitespaces)
      if regel.hasPrefix("```") {
        sluitAlinea(); sluitLijst()
        if !inCode, !codeGezegd { uit.append(Stuk(tekst: inChat("code", t), pauze: naAlinea)); codeGezegd = true }
        inCode.toggle(); continue
      }
      if inCode { continue }
      if regel.isEmpty { sluitAlinea(); continue }
      if regel.hasPrefix("|") {
        sluitAlinea(); sluitLijst()
        if !tabelGezegd { uit.append(Stuk(tekst: inChat("tabel", t), pauze: naAlinea)); tabelGezegd = true }
        continue
      }
      if Self.isBronKop(regel) { sluitAlinea(); sluitLijst(); inBronnen = true; continue }
      if let kop = Self.kop(regel) {
        sluitAlinea(); sluitLijst(); inBronnen = false
        let z = zin(spreekbaar(kop, t))
        if !z.isEmpty { uit.append(Stuk(tekst: z, pauze: naKop)) }
        continue
      }
      if inBronnen { continue }
      if Self.isBronRegel(regel) { continue }
      if let punt = Self.punt(regel) {
        sluitAlinea()
        punten += 1
        if punten > maxPunten { puntenOver += 1; continue }
        let z = zin(spreekbaar(punt, t))
        if !z.isEmpty { uit.append(Stuk(tekst: z, pauze: naPunt)) }
        continue
      }
      if punten > 0 { sluitLijst() }
      let s = spreekbaar(regel.hasPrefix(">") ? String(regel.drop(while: { $0 == ">" || $0 == " " })) : regel, t)
      // Een regel die alleen een kopje in vet is ("**De Domtoren**"), is een kop: eigen stuk.
      if Self.isVetteKop(regel) {
        sluitAlinea()
        let z = zin(s)
        if !z.isEmpty { uit.append(Stuk(tekst: z, pauze: naKop)) }
        continue
      }
      if !s.isEmpty { alinea.append(s) }
    }
    sluitAlinea(); sluitLijst()
    if var l = uit.last { l.pauze = 0; uit[uit.count - 1] = l }
    return uit
  }

  /// De hele gesproken tekst in één regel (voor de echo-controle en de proef): de stukken achter elkaar.
  static func tekst(_ s: String, taal: String) -> String {
    stukken(s, taal: taal).map(\.tekst).joined(separator: " ")
  }

  /// De stukken als SSML: één uiting met stiltes ertussen, zodat het gesprek één stroom geluid houdt (echo-onderdrukking,
  /// onderbreken, klaar-melding). `tempo` in procenten van het normale tempo van de stem (100 = normaal).
  static func ssml(_ stukken: [Stuk], tempo: Int = 100) -> String {
    var s = "<speak>"
    if tempo != 100 { s += "<prosody rate=\"\(tempo)%\">" }
    for (i, k) in stukken.enumerated() {
      s += xml(k.tekst)
      if i < stukken.count - 1 {
        s += k.pauze > 0 ? "<break time=\"\(Int((k.pauze * 1000).rounded()))ms\"/>" : " "
      }
    }
    if tempo != 100 { s += "</prosody>" }
    return s + "</speak>"
  }

  // MARK: regels

  private static func kop(_ r: String) -> String? {
    guard r.hasPrefix("#") else { return nil }
    let z = r.drop(while: { $0 == "#" })
    guard z.first == " " else { return nil }
    return z.trimmingCharacters(in: .whitespaces)
  }

  private static func isVetteKop(_ r: String) -> Bool {
    let z = r.trimmingCharacters(in: .whitespaces)
    guard z.hasPrefix("**") else { return false }
    let zonderEmoji = verwijderEmoji(z).trimmingCharacters(in: .whitespaces)
    return zonderEmoji.hasSuffix("**") || zonderEmoji.hasSuffix("**:")
  }

  private static func punt(_ r: String) -> String? {
    for p in ["- ", "* ", "• ", "+ ", "– "] where r.hasPrefix(p) { return String(r.dropFirst(p.count)) }
    // "1. tekst" of "1) tekst"
    var i = r.startIndex
    while i < r.endIndex, r[i].isNumber { i = r.index(after: i) }
    if i > r.startIndex, i < r.endIndex, r[i] == "." || r[i] == ")" {
      let na = r.index(after: i)
      if na < r.endIndex, r[na] == " " { return String(r[na...]).trimmingCharacters(in: .whitespaces) }
    }
    return nil
  }

  private static let bronWoorden = ["bron", "bronnen", "source", "sources", "quelle", "quellen", "meer info", "more info", "mehr infos", "meer informatie", "more information"]

  /// "Bronnen:" of "### Bronnen" alleen op een regel: alles eronder tot het volgende kopje valt weg.
  private static func isBronKop(_ r: String) -> Bool {
    let z = verwijderOpmaak(r).trimmingCharacters(in: CharacterSet(charactersIn: " :#")).lowercased()
    return bronWoorden.contains(z)
  }

  /// Een regel die alleen naar een bron of link wijst ("Bron: nu.nl", "Meer info: [x](https://…)", een los adres).
  private static func isBronRegel(_ r: String) -> Bool {
    let z = verwijderOpmaak(r).lowercased()
    if bronWoorden.contains(where: { z.hasPrefix($0 + ":") }) { return true }
    let zonderLinks = z.replacingOccurrences(of: "\\[[^\\]]*\\]\\([^)]*\\)", with: "", options: .regularExpression)
      .replacingOccurrences(of: "https?://\\S+", with: "", options: .regularExpression)
      .trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
    return zonderLinks.isEmpty && z != zonderLinks
  }

  // MARK: binnen een regel

  /// Eén regel klaar om te zeggen: links worden hun naam, adressen en emoji weg, opmaak weg, afkortingen voluit.
  static func spreekbaar(_ r: String, _ taal: String) -> String {
    var s = r
    s = s.replacingOccurrences(of: "\\$\\$?[^$]*\\$\\$?", with: " ", options: .regularExpression)
    s = s.replacingOccurrences(of: "!\\[[^\\]]*\\]\\([^)]*\\)", with: "", options: .regularExpression)       // plaatje
    s = s.replacingOccurrences(of: "\\[([^\\]]+)\\]\\([^)]*\\)", with: "$1", options: .regularExpression)   // [naam](link)
    s = s.replacingOccurrences(of: "\\[\\^?\\d+\\]", with: "", options: .regularExpression)                 // voetnoot [1]
    s = s.replacingOccurrences(of: "<?https?://[^\\s>)]+>?", with: "", options: .regularExpression)          // los adres
    s = s.replacingOccurrences(of: "\\(\\s*\\)", with: "", options: .regularExpression)
    s = verwijderEmoji(s)
    s = verwijderOpmaak(s)
    s = afkortingen(s, taal)
    s = tekens(s, taal)
    s = s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
      .replacingOccurrences(of: " ([,.;:!?])", with: "$1", options: .regularExpression)
    return s.trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: ":")))
  }

  static func verwijderOpmaak(_ s: String) -> String {
    s.replacingOccurrences(of: "(\\*\\*|__|~~|`)", with: "", options: .regularExpression)
      .replacingOccurrences(of: "(?<![\\w*])[*_](?=\\S)|(?<=\\S)[*_](?![\\w*])", with: "", options: .regularExpression)
      .replacingOccurrences(of: "[#>]+ ", with: "", options: .regularExpression)
  }

  static func verwijderEmoji(_ s: String) -> String {
    var uit = String.UnicodeScalarView()
    for c in s.unicodeScalars {
      let p = c.properties
      let emoji = p.isEmojiPresentation
        || (p.isEmoji && c.value > 0xFF && !(0x2000...0x206F).contains(c.value) && c.value != 0x20AC && !(0x2100...0x214F).contains(c.value))
        || c.value == 0xFE0F || c.value == 0x200D || (0x1F3FB...0x1F3FF).contains(c.value)
      if !emoji { uit.append(c) }
    }
    return String(uit)
  }

  private static func afkortingen(_ s: String, _ taal: String) -> String {
    let lijst: [(String, String)]
    switch taal {
    case "nl": lijst = [("ca.", "ongeveer"), ("bijv.", "bijvoorbeeld"), ("bv.", "bijvoorbeeld"), ("o.a.", "onder andere"),
                        ("p.p.", "per persoon"), ("d.w.z.", "dat wil zeggen"), ("z.s.m.", "zo snel mogelijk"), ("incl.", "inclusief"),
                        ("excl.", "exclusief"), ("evt.", "eventueel"), ("etc.", "enzovoort"), ("m.b.t.", "met betrekking tot"),
                        ("i.p.v.", "in plaats van"), ("t/m", "tot en met"), ("a.u.b.", "alsjeblieft"), ("enz.", "enzovoort"),
                        ("o.b.v.", "op basis van"), ("m.u.v.", "met uitzondering van")]
    case "de": lijst = [("ca.", "circa"), ("z.B.", "zum Beispiel"), ("bzw.", "beziehungsweise"), ("usw.", "und so weiter"),
                        ("d.h.", "das heißt"), ("inkl.", "inklusive"), ("ggf.", "gegebenenfalls"), ("u.a.", "unter anderem"),
                        ("etc.", "et cetera"), ("evtl.", "eventuell")]
    default: lijst = [("approx.", "approximately"), ("e.g.", "for example"), ("i.e.", "that is"), ("etc.", "et cetera"),
                      ("vs.", "versus"), ("incl.", "including"), ("ca.", "about")]
    }
    var s = s
    for (kort, lang) in lijst {
      // Alleen als los woord ("ca." wel, "Africa." niet), ook met een hoofdletter aan het begin van een zin ("Ca. 1 uur").
      guard let re = try? NSRegularExpression(pattern: "(?<![\\p{L}])" + NSRegularExpression.escapedPattern(for: kort) + "(?=\\s|$|[),;:])",
                                              options: .caseInsensitive) else { continue }
      for m in re.matches(in: s, range: NSRange(s.startIndex..., in: s)).reversed() {
        guard let r = Range(m.range, in: s) else { continue }
        var woord = s[r].first?.isUppercase == true ? lang.prefix(1).uppercased() + lang.dropFirst() : lang
        // Een afkorting aan het eind ("etc.") hield de punt van de zin: die moet blijven.
        if s[r.upperBound...].trimmingCharacters(in: .whitespaces).isEmpty { woord += "." }
        s.replaceSubrange(r, with: woord)
      }
    }
    return s
  }

  private static func tekens(_ s: String, _ taal: String) -> String {
    let en = taal == "nl" ? "en" : taal == "de" ? "und" : "and"
    let ongeveer = taal == "nl" ? "ongeveer" : taal == "de" ? "etwa" : "about"
    return s.replacingOccurrences(of: " & ", with: " \(en) ")
      .replacingOccurrences(of: "\\s*(→|->|⇒|➜)\\s*", with: ", ", options: .regularExpression)
      .replacingOccurrences(of: "(^|\\s)[~≈±]\\s?(?=\\d)", with: "$1\(ongeveer) ", options: .regularExpression)
      .replacingOccurrences(of: "[|•·]", with: ", ", options: .regularExpression)
  }

  /// Sluit een stuk af met een punt als het nergens op eindigt: dan zakt de stem aan het eind, zoals bij een zin.
  private static func zin(_ s: String) -> String {
    let z = s.trimmingCharacters(in: .whitespaces)
    guard let l = z.last else { return "" }
    if ".!?…".contains(l) { return z }
    if ",;:".contains(l) { return String(z.dropLast()) + "." }
    return z + "."
  }

  private static func rest(_ n: Int, _ taal: String) -> String {
    switch taal {
    case "nl": return n == 1 ? "En nog één; die staat in de chat." : "En nog \(n); die staan in de chat."
    case "de": return n == 1 ? "Und noch einer; der steht im Chat." : "Und noch \(n); die stehen im Chat."
    default: return n == 1 ? "And one more; it's in the chat." : "And \(n) more; they're in the chat."
    }
  }

  private static func inChat(_ wat: String, _ taal: String) -> String {
    switch (wat, taal) {
    case ("tabel", "nl"): return "De tabel staat in de chat."
    case ("tabel", "de"): return "Die Tabelle steht im Chat."
    case ("tabel", _): return "The table is in the chat."
    case (_, "nl"): return "De code staat in de chat."
    case (_, "de"): return "Der Code steht im Chat."
    default: return "The code is in the chat."
    }
  }

  private static func xml(_ s: String) -> String {
    s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
      .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
  }
}
