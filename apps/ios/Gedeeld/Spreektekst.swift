// Tekst klaarmaken voor de stem van Supertonic (stem-supertonic, 10 nov 2026; "deze gebruiken aub", "volledig vervangen").
// Supertonic leest tekens, geen woorden: "€ 1.234,56" werd "Ancient Wind Vindeki", "CJIB" werd "CGB" en een IBAN werd
// verzonnen woorden (proef 10 nov, uitvoer/supertonic-proef/RAPPORT.md). Uitgeschreven ging het wel goed, mits:
// - getallen in woorden, met de tientallen los ("zes en vijftig": aan elkaar hoorde Whisper bij de helft "57");
// - letters en cijfers van een code elk apart, met een komma ertussen ("en, el, negen, één"): zo haalden M4 en M5 15 van 15.
// Hier gebeurt dat voor bedragen, datums, tijden, getallen, procenten, telefoonnummers, postcodes, IBAN's en afkortingen.
// Nederlands volledig, Engels en Duits basaal. Alleen Foundation: getoetst zonder stem in toets-spreektekst.sh.
// Draait ná Voorlezen.stukken (opmaak, emoji en links zijn dan al weg) en alleen voor Supertonic: de stem van Apple kan het zelf.
import Foundation

enum Spreektekst {
  /// Eén stuk tekst klaar om te zeggen. `taal` is "nl", "en" of "de" (de rest: alleen getallen en codes als cijfers apart).
  static func maak(_ s: String, taal: String) -> String {
    let t = Taal(String(taal.prefix(2)))
    var x = s
    x = x.replacingOccurrences(of: "\u{00A0}", with: " ").replacingOccurrences(of: "\u{202F}", with: " ")
    x = iban(x, t)
    x = telefoon(x, t)
    x = postcode(x, t)
    x = bedragen(x, t)
    x = procenten(x, t)
    x = tijden(x, t)
    x = datums(x, t)
    x = eenheden(x, t)
    x = rangtelwoorden(x, t)
    x = codes(x, t)
    x = afkortingen(x, t)
    x = cijfergroepen(x, t)
    x = getallen(x, t)
    // Na een gespelde afkorting of code die midden in de zin staat een komma: "Het see-bee-err heeft" werd "CB'er heeft"
    // (2 van 6), met komma 6 van 6 (proef 10 nov).
    x = x.replacingOccurrences(of: eind + "(?=\\s+\\p{L})", with: ",", options: .regularExpression).replacingOccurrences(of: eind, with: "")
    x = x.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
      .replacingOccurrences(of: " ([,.;:!?])", with: "$1", options: .regularExpression)
      .replacingOccurrences(of: ",{2,}", with: ",", options: .regularExpression)
      .replacingOccurrences(of: "(?<!\\.)\\.{2}(?!\\.)", with: ".", options: .regularExpression)
      .replacingOccurrences(of: "\\.,", with: ".", options: .regularExpression)
      .replacingOccurrences(of: ",\\.", with: ".", options: .regularExpression)
    return x.trimmingCharacters(in: .whitespaces)
  }

  /// Onzichtbaar teken achter een gespelde code: daarna een komma als er een woord volgt.
  private static let eind = "\u{1}"

  enum Taal { case nl, en, de, anders
    init(_ s: String) { self = s == "nl" ? .nl : s == "en" ? .en : s == "de" ? .de : .anders }
  }

  // MARK: getallen in woorden

  static func woorden(_ n: Int, _ t: Taal) -> String {
    switch t {
    case .nl, .anders: return nl(n)
    case .en: return en(n)
    case .de: return de(n)
    }
  }

  private static let nlTot20 = ["nul", "één", "twee", "drie", "vier", "vijf", "zes", "zeven", "acht", "negen", "tien", "elf", "twaalf",
                                "dertien", "veertien", "vijftien", "zestien", "zeeventien", "achttien", "negentien"]
  // "zeeventien" met twee e's: "zeventien" sprak Supertonic uit als "zevenzien" (3 van 6 goed), zo 6 van 6 (10 nov).
  private static let nlTig = ["", "", "twintig", "dertig", "veertig", "vijftig", "zestig", "zeventig", "tachtig", "negentig"]

  /// Nederlands, met de tientallen los: 56 → "zes en vijftig", 1234 → "twaalfhonderd vier en dertig".
  static func nl(_ n: Int) -> String {
    if n < 0 { return "min " + nl(-n) }
    if n < 20 { return nlTot20[n] }
    if n < 100 {
      let e = n % 10, tig = nlTig[n / 10]
      if e == 0 { return tig }
      // "een en twintig", niet "één en twintig"; "drie ën dertig" schrijft de stem als "drie en dertig".
      return (e == 1 ? "een" : nlTot20[e]) + " en " + tig
    }
    if n < 1000 {
      let h = n / 100, r = n % 100
      let kop = h == 1 ? "honderd" : nlTot20[h] + "honderd"
      return r == 0 ? kop : kop + " " + nl(r)
    }
    // 1100 tot 1999 (geen 1000-1099) zoals je het zegt: "twaalfhonderd", "dertienhonderd een en twintig".
    if n >= 1100, n < 2000 {
      let h = n / 100, r = n % 100
      let kop = nlTot20[h] + "honderd"
      return r == 0 ? kop : kop + " " + nl(r)
    }
    if n < 1_000_000 {
      let d = n / 1000, r = n % 1000
      let kop = d == 1 ? "duizend" : d < 10 ? nlTot20[d] + "duizend" : nl(d) + " duizend"
      return r == 0 ? kop : kop + " " + nl(r)
    }
    if n < 1_000_000_000 {
      let m = n / 1_000_000, r = n % 1_000_000
      let kop = nl(m) + " miljoen"
      return r == 0 ? kop : kop + " " + nl(r)
    }
    let m = n / 1_000_000_000, r = n % 1_000_000_000
    let kop = nl(m) + " miljard"
    return r == 0 ? kop : kop + " " + nl(r)
  }

  private static let enTot20 = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve",
                                "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen"]
  private static let enTig = ["", "", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"]
  static func en(_ n: Int) -> String {
    if n < 0 { return "minus " + en(-n) }
    if n < 20 { return enTot20[n] }
    if n < 100 { return enTig[n / 10] + (n % 10 == 0 ? "" : " " + enTot20[n % 10]) }
    if n < 1000 { return enTot20[n / 100] + " hundred" + (n % 100 == 0 ? "" : " and " + en(n % 100)) }
    if n < 1_000_000 { return en(n / 1000) + " thousand" + (n % 1000 == 0 ? "" : (n % 1000 < 100 ? " and " : " ") + en(n % 1000)) }
    if n < 1_000_000_000 { return en(n / 1_000_000) + " million" + (n % 1_000_000 == 0 ? "" : " " + en(n % 1_000_000)) }
    return en(n / 1_000_000_000) + " billion" + (n % 1_000_000_000 == 0 ? "" : " " + en(n % 1_000_000_000))
  }

  private static let deTot20 = ["null", "eins", "zwei", "drei", "vier", "fünf", "sechs", "sieben", "acht", "neun", "zehn", "elf", "zwölf",
                                "dreizehn", "vierzehn", "fünfzehn", "sechzehn", "siebzehn", "achtzehn", "neunzehn"]
  private static let deZig = ["", "", "zwanzig", "dreißig", "vierzig", "fünfzig", "sechzig", "siebzig", "achtzig", "neunzig"]
  static func de(_ n: Int) -> String {
    if n < 0 { return "minus " + de(-n) }
    if n < 20 { return deTot20[n] }
    // Aan elkaar ("sechsundzwanzig"): los las de stem "2026" als "2006 und 20" (simulator 10 nov).
    if n < 100 { return n % 10 == 0 ? deZig[n / 10] : (n % 10 == 1 ? "ein" : deTot20[n % 10]) + "und" + deZig[n / 10] }
    if n < 1000 { return (n / 100 == 1 ? "ein" : deTot20[n / 100]) + "hundert" + (n % 100 == 0 ? "" : " " + de(n % 100)) }
    if n < 1_000_000 { return (n / 1000 == 1 ? "ein" : de(n / 1000)) + "tausend" + (n % 1000 == 0 ? "" : " " + de(n % 1000)) }
    if n < 1_000_000_000 { return (n / 1_000_000 == 1 ? "eine Million" : de(n / 1_000_000) + " Millionen") + (n % 1_000_000 == 0 ? "" : " " + de(n % 1_000_000)) }
    return (n / 1_000_000_000 == 1 ? "eine Milliarde" : de(n / 1_000_000_000) + " Milliarden") + (n % 1_000_000_000 == 0 ? "" : " " + de(n % 1_000_000_000))
  }

  /// Een getal zoals het in de tekst staat ("1.234", "1234", "3,5", "3.5") naar woorden. nil als het geen getal is.
  static func getal(_ s: String, _ t: Taal) -> String? {
    let (heel, deel) = splits(s, t)
    guard let h = Int(heel) else { return nil }
    var w = woorden(h, t)
    if let deel, !deel.isEmpty {
      let komma = t == .en ? "point" : t == .de ? "Komma" : "komma"
      // Cijfer voor cijfer: "3,75" → "drie komma zeven vijf". "drie komma vijf en zeventig" verstond Whisper als "3,5 en 70".
      w += " " + komma + " " + deel.compactMap { $0.wholeNumberValue }.map { woorden($0, t) }.joined(separator: " ")
    }
    return w
  }

  /// "1.234,56" → ("1234", "56") in nl/de; "1,234.56" → ("1234", "56") in en. Eén scheidingsteken met 3 cijfers erna is
  /// een duizendtal ("1.500"), anders een komma ("3,5").
  private static func splits(_ s: String, _ t: Taal) -> (String, String?) {
    let dec: Character = t == .en ? "." : ","
    let dui: Character = t == .en ? "," : "."
    var s = s
    // Engels in een Nederlandse tekst ("3.5") of andersom: één punt met 1-2 cijfers erna is een komma.
    if !s.contains(dec), let i = s.lastIndex(of: dui), s.distance(from: i, to: s.endIndex) - 1 != 3, s.filter({ $0 == dui }).count == 1 {
      s = s.replacingOccurrences(of: String(dui), with: String(dec))
    }
    let delen = s.split(separator: dec, maxSplits: 1, omittingEmptySubsequences: false)
    let heel = String(delen[0]).replacingOccurrences(of: String(dui), with: "")
    return (heel, delen.count > 1 ? String(delen[1]) : nil)
  }

  // MARK: letters en cijfers apart (codes)

  static func letter(_ c: Character, _ t: Taal) -> String {
    let k = String(c).uppercased()
    // Dubbele medeklinker ("enn", "ess", "err"): "en" en "er" las de stem als het woord ("B S en", "CB er"). Gemeten 10 nov:
    // letternamen met streepjes 68 van 72 goed, met komma's 48, de afkorting zelf 54 (fase2/letters).
    let nl = ["A": "aa", "B": "bee", "C": "see", "D": "dee", "E": "ee", "F": "eff", "G": "gee", "H": "haa", "I": "ie", "J": "jee",
              "K": "kaa", "L": "ell", "M": "emm", "N": "enn", "O": "oo", "P": "pee", "Q": "kuu", "R": "err", "S": "ess", "T": "tee",
              "U": "uu", "V": "vee", "W": "wee", "X": "iks", "Y": "ei", "Z": "zett"]
    let en = ["A": "ay", "B": "bee", "C": "see", "D": "dee", "E": "ee", "F": "eff", "G": "jee", "H": "aitch", "I": "eye", "J": "jay",
              "K": "kay", "L": "el", "M": "em", "N": "en", "O": "oh", "P": "pee", "Q": "cue", "R": "ar", "S": "ess", "T": "tee",
              "U": "you", "V": "vee", "W": "double you", "X": "ex", "Y": "why", "Z": "zed"]
    let de = ["A": "a", "B": "be", "C": "ze", "D": "de", "E": "e", "F": "eff", "G": "ge", "H": "ha", "I": "i", "J": "jott",
              "K": "ka", "L": "ell", "M": "emm", "N": "enn", "O": "o", "P": "pe", "Q": "ku", "R": "err", "S": "ess", "T": "te",
              "U": "u", "V": "fau", "W": "we", "X": "iks", "Y": "üpsilon", "Z": "zett"]
    if let d = c.wholeNumberValue { return woorden(d, t) }
    switch t {
    case .nl, .anders: return nl[k] ?? k
    case .en: return en[k] ?? k
    case .de: return de[k] ?? k
    }
  }

  /// Staat er een gespelde code in een zin ("nul, vier, één" of "bee-ess-enn")? Dan spreekt Stembron iets langzamer.
  static func heeftCode(_ zin: String) -> Bool {
    zin.range(of: "(?i)(\\b(nul|één|een|twee|drie|vier|vijf|zes|zeven|acht|negen|zero|one|two|three|four|five|six|seven|eight|nine|null|eins|zwei|drei|fünf|sechs|sieben|neun), ){2,}|\\b\\p{L}{1,4}-\\p{L}{1,4}-\\p{L}{1,4}", options: .regularExpression) != nil
  }

  /// Elk teken apart: letters met een streepje ertussen ("CJIB" → "see-jee-iie-bee"), cijfers met een komma ("0417" →
  /// "nul, vier, één, zeven"), en een komma tussen letters en cijfers ("NL91" → "enn-ell, negen, één").
  static func apart(_ s: String, _ t: Taal) -> String {
    var delen: [String] = []
    var letters: [String] = []
    func sluit() { if !letters.isEmpty { delen.append(letters.joined(separator: "-")); letters = [] } }
    for c in s where c.isLetter || c.isNumber {
      if c.isNumber { sluit(); delen.append(letter(c, t)); continue }
      var l = letter(c, t)
      // "ie" na een andere letter smolt samen ("see-jee-ie-bee" werd "CJB"); "iie" niet (8 van 8).
      if l == "ie", !letters.isEmpty { l = "iie" }
      letters.append(l)
    }
    sluit()
    return delen.joined(separator: ", ")
  }

  // MARK: regels

  private static func vervang(_ s: String, _ patroon: String, opties: NSRegularExpression.Options = [], _ maak: ([String]) -> String?) -> String {
    guard let re = try? NSRegularExpression(pattern: patroon, options: opties) else { return s }
    var uit = s
    for m in re.matches(in: s, range: NSRange(s.startIndex..., in: s)).reversed() {
      let groepen = (0..<m.numberOfRanges).map { i -> String in
        let r = m.range(at: i)
        guard r.location != NSNotFound, let rr = Range(r, in: s) else { return "" }
        return String(s[rr])
      }
      guard let nieuw = maak(groepen), let r = Range(m.range, in: uit) else { continue }
      uit.replaceSubrange(r, with: nieuw)
    }
    return uit
  }

  /// IBAN: "NL91 ABNA 0417 1643 00" → "en, el, negen, één. aa, bee, en, aa. nul, vier, één, zeven. …" (groepen met een punt).
  private static func iban(_ s: String, _ t: Taal) -> String {
    vervang(s, "\\b([A-Z]{2}\\d{2}(?:[ ]?[A-Z0-9]{4}){2,7}(?:[ ]?[A-Z0-9]{1,3})?)\\b") { g in
      let kaal = g[1].replacingOccurrences(of: " ", with: "")
      guard kaal.count >= 15 else { return nil }
      var groepen: [String] = []
      var i = kaal.startIndex
      while i < kaal.endIndex {
        let j = kaal.index(i, offsetBy: 4, limitedBy: kaal.endIndex) ?? kaal.endIndex
        groepen.append(String(kaal[i..<j])); i = j
      }
      return " " + groepen.map { apart($0, t) }.joined(separator: ". ") + ". "
    }
  }

  /// Telefoonnummers: "06-12345678", "06 1234 5678", "+31 6 12345678", "+31 20 794 0123", "020-1234567", "0800 0123" → per
  /// groep cijfer voor cijfer, lange groepen in stukjes van drie of vier.
  private static func telefoon(_ s: String, _ t: Taal) -> String {
    vervang(s, "(?<![\\w.,+])(\\+\\d{1,3}|0\\d{1,4})(?:[ -]?\\(0\\))?(?:[ -]?\\d{1,8}){1,5}(?![\\w]|[.,]\\d)") { g in
      let alles = g[0]
      let cijfers = alles.filter { $0.isNumber }
      let gratis = alles.hasPrefix("0800") || alles.hasPrefix("0900") || alles.hasPrefix("0880")
      guard cijfers.count >= 9 || (gratis && cijfers.count >= 7) || (alles.hasPrefix("+") && cijfers.count >= 8) else { return nil }
      let plus = alles.hasPrefix("+") ? "plus, " : ""
      let delen = alles.replacingOccurrences(of: "+", with: "").replacingOccurrences(of: "(0)", with: " ")
        .split(whereSeparator: { $0 == " " || $0 == "-" }).map(String.init)
      return plus + delen.flatMap { stukjes($0) }.map { apart($0, t) }.joined(separator: ". ") + eind
    }
  }

  /// Een lange reeks cijfers in stukjes die je kunt volgen: 7 → 3 + 4, 8 → 4 + 4, 9 → 3 + 3 + 3. Cijfers vielen anders
  /// weg in lange reeksen ("0417" werd "041", een BSN van 9 cijfers werd 8; simulator 10 nov).
  static func stukjes(_ s: String) -> [String] {
    guard s.count > 4, s.allSatisfy({ $0.isNumber }) else { return [s] }
    var uit: [String] = [], rest = Substring(s)
    while rest.count > 4 {
      let n = rest.count == 8 ? 4 : rest.count == 7 ? 3 : rest.count == 5 ? 2 : 3
      uit.append(String(rest.prefix(n))); rest = rest.dropFirst(n)
    }
    if !rest.isEmpty { uit.append(String(rest)) }
    return uit
  }

  /// Codes met letters en cijfers of met streepjes: een kenteken ("GZ-123-K"), factuur- en ordernummers ("2026-00481",
  /// "112-7738291-0045"), referenties ("AB-2026-0042"), een btw-nummer ("NL123456789B01"), een trackingcode
  /// ("3SABCD1234567"). Elk stuk apart (letters en cijfers los), met een punt ertussen.
  private static func codes(_ s: String, _ t: Taal) -> String {
    vervang(s, "(?<![\\p{L}\\d.,-])([A-Za-z0-9]+(?:-[A-Za-z0-9]+)+|(?=[A-Z0-9]*[A-Z])(?=[A-Z0-9]*\\d)[A-Z0-9]{5,})(?![\\p{L}\\d]|-[\\p{L}\\d])") { g in
      let code = g[1]
      let delen = code.split(separator: "-").map(String.init)
      let letters = code.contains { $0.isLetter }, cijfers = code.filter { $0.isNumber }.count
      if delen.count > 1 {
        // Een gewoon woord met een streepje ("KvK-nummer", "e-mail") of een bereik ("2-3"): niet.
        if delen.contains(where: { $0.count > 3 && $0.allSatisfy { $0.isLetter } && $0.contains { $0.isLowercase } }) { return nil }
        guard (letters && cijfers > 0) || cijfers >= 6 else { return nil }
      }
      // Letters en cijfers in één stuk los: "NL123456789B01" → NL, 123 456 789, B, 01.
      var runs: [String] = []
      for d in delen {
        var huidig = ""
        for c in d {
          if let l = huidig.last, l.isNumber != c.isNumber { runs.append(huidig); huidig = "" }
          huidig.append(c)
        }
        if !huidig.isEmpty { runs.append(huidig) }
      }
      // Eén losse letter hoort bij de cijfers erna ("B01" → "bee, nul, één"): los werd het "Bil 1" (3 van 6).
      var groepen: [String] = []
      var i = 0
      let alle = runs.flatMap { stukjes($0) }
      while i < alle.count {
        if alle[i].count == 1, alle[i].first!.isLetter, i + 1 < alle.count, alle[i + 1].first!.isNumber {
          groepen.append(apart(alle[i].uppercased(), t) + ", " + apart(alle[i + 1], t)); i += 2
        } else { groepen.append(apart(alle[i].uppercased(), t)); i += 1 }
      }
      return groepen.joined(separator: ". ") + eind
    }
  }

  /// Postcode: "1234 AB" → "één, twee, drie, vier, aa, bee".
  private static func postcode(_ s: String, _ t: Taal) -> String {
    guard t == .nl || t == .anders else { return s }
    return vervang(s, "\\b([1-9]\\d{3}) ?([A-Z]{2})\\b") { g in apart(g[1], t) + ", " + apart(g[2], t) + eind }
  }

  private static func valuta(_ teken: String, _ t: Taal) -> (String, String) {
    switch (teken, t) {
    case ("€", .en), ("EUR", .en): return ("euros", "cents")
    case ("€", .de), ("EUR", .de): return ("Euro", "Cent")
    case ("€", _), ("EUR", _): return ("euro", "cent")
    case ("$", .nl), ("$", .anders): return ("dollar", "cent")
    case ("$", .de): return ("Dollar", "Cent")
    case ("$", _): return ("dollars", "cents")
    case ("£", .en): return ("pounds", "pence")
    case ("£", .de): return ("Pfund", "Pence")
    default: return ("pond", "pence")
    }
  }

  /// "€ 1.234,56", "€1234", "1.234,56 euro", "€ 12,-", "$5.99" → "twaalfhonderd vier en dertig euro en zes en vijftig cent".
  private static func bedragen(_ s: String, _ t: Taal) -> String {
    let getal = "(\\d{1,3}(?:[.,]\\d{3})+(?:[.,]\\d{1,2})?|\\d+(?:[.,]\\d{1,2})?)(?:[.,]-{1,2})?"
    func zeg(_ teken: String, _ bedrag: String) -> String? {
      let (heel, deel) = splits(bedrag, t)
      guard let h = Int(heel) else { return nil }
      let (hoofd, klein) = valuta(teken, t)
      let en = t == .en ? "and" : t == .de ? "und" : "en"
      let c = deel.flatMap { Int($0.count == 1 ? $0 + "0" : $0) } ?? 0
      if h == 0, c > 0 { return woorden(c, t) + " " + klein }
      let enkel = t == .en && h == 1 ? String(hoofd.dropLast()) : hoofd
      return woorden(h, t) + " " + enkel + (c > 0 ? " " + en + " " + woorden(c, t) + " " + klein : "")
    }
    var x = vervang(s, "(€|\\$|£|EUR)\\s?" + getal) { g in zeg(g[1], g[2]) }
    x = vervang(x, getal + "\\s?(€|euro|EUR|eur)(?![\\p{L}])", opties: .caseInsensitive) { g in zeg("€", g[1]) }
    return x
  }

  private static func procenten(_ s: String, _ t: Taal) -> String {
    vervang(s, "(\\d+(?:[.,]\\d+)?)\\s?%") { g in
      guard let w = getal(g[1], t) else { return nil }
      return w + (t == .en ? " percent" : t == .de ? " Prozent" : " procent")
    }
  }

  /// "10:30", "10.30 uur", "om 9 uur" → "half elf", "tien uur", "negen uur". Na 12 uur 's middags: "veertien uur dertig".
  private static func tijden(_ s: String, _ t: Taal) -> String {
    func zeg(_ h: Int, _ m: Int) -> String? {
      guard h < 24, m < 60 else { return nil }
      switch t {
      case .en:
        let uur = h % 12 == 0 ? 12 : h % 12
        return m == 0 ? en(uur) + " o'clock" : en(uur) + " " + (m < 10 ? "oh " + en(m) : en(m))
      case .de:
        return de(h == 1 ? 1 : h).replacingOccurrences(of: "eins", with: "ein") + " Uhr" + (m == 0 ? "" : " " + de(m))
      default:
        if h <= 12 {
          let volgend = h % 12 + 1
          switch m {
          case 0: return nl(h) + " uur"
          case 15: return "kwart over " + nl(h == 0 ? 12 : h)
          case 30: return "half " + nl(volgend)
          case 45: return "kwart voor " + nl(volgend)
          default: break
          }
        }
        return nl(h) + " uur" + (m == 0 ? "" : " " + nl(m))
      }
    }
    var x = vervang(s, "\\b([01]?\\d|2[0-3])[:.]([0-5]\\d)(?:\\s?(uur|u|Uhr|h)\\b)?(?![.,]?\\d)") { g in
      // Een bedrag of getal ("12.50" na € is al weg) of een datum ("14.11.") niet: alleen met ':' of met 'uur' erna, of na 'om'.
      zeg(Int(g[1])!, Int(g[2])!)
    }
    x = vervang(x, "\\b(om|tot|vanaf|at|um|bis)\\s([01]?\\d|2[0-3])\\s?(uur|u|Uhr)\\b", opties: .caseInsensitive) { g in
      g[1] + " " + (zeg(Int(g[2])!, 0) ?? g[2])
    }
    x = vervang(x, "\\b([01]?\\d|2[0-3])\\s?(uur|Uhr)\\b") { g in zeg(Int(g[1])!, 0) }
    return x
  }

  private static let maandenNl = ["januari", "februari", "maart", "april", "mei", "juni", "juli", "augustus", "september", "oktober", "november", "december"]
  private static let maandenEn = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
  private static let maandenDe = ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"]

  /// "14-11-2026", "14/11", "14.11.2026" → "veertien november tweeduizend zes en twintig"; "14 nov." → "veertien november".
  private static func datums(_ s: String, _ t: Taal) -> String {
    let maanden = t == .en ? maandenEn : t == .de ? maandenDe : maandenNl
    func jaar(_ j: Int) -> String {
      if t == .en, j >= 1100, j < 2000 || j >= 2010 { return en(j / 100) + " " + (j % 100 == 0 ? "hundred" : j % 100 < 10 ? "oh " + en(j % 100) : en(j % 100)) }
      return woorden(j, t)
    }
    func dag(_ d: Int) -> String {
      switch t {
      case .en: return rangEn(d)
      case .de: return rangDe(d) + "n"
      default: return nl(d)
      }
    }
    var x = vervang(s, "\\b([0-3]?\\d)[-/.]([01]?\\d)[-/.](\\d{4}|\\d{2})\\b") { g in
      guard let d = Int(g[1]), let m = Int(g[2]), (1...31).contains(d), (1...12).contains(m), var j = Int(g[3]) else { return nil }
      if g[3].count == 2 { j += 2000 }
      return t == .en ? maanden[m - 1] + " " + dag(d) + ", " + jaar(j) : dag(d) + " " + maanden[m - 1] + " " + jaar(j)
    }
    x = vervang(x, "\\b([0-3]?\\d)/([01]?\\d)\\b(?!/)") { g in
      guard let d = Int(g[1]), let m = Int(g[2]), (1...31).contains(d), (1...12).contains(m) else { return nil }
      return t == .en ? maanden[m - 1] + " " + dag(d) : dag(d) + " " + maanden[m - 1]
    }
    // "14 nov." of "14 november 2026"
    let kort = ["jan", "feb", "mrt", "mar", "apr", "mei", "may", "jun", "jul", "aug", "sep", "sept", "okt", "oct", "nov", "dec"]
    let naarMaand = ["jan": 0, "feb": 1, "mrt": 2, "mar": 2, "apr": 3, "mei": 4, "may": 4, "jun": 5, "jul": 6, "aug": 7, "sep": 8,
                     "sept": 8, "okt": 9, "oct": 9, "nov": 10, "dec": 11]
    x = vervang(x, "\\b([0-3]?\\d)\\.?\\s(" + kort.joined(separator: "|") + ")\\.(?=\\s|$|,)", opties: .caseInsensitive) { g in
      guard let d = Int(g[1]), let m = naarMaand[g[2].lowercased()] else { return nil }
      return "\(d) " + maanden[m]
    }
    let alle = (maandenNl + maandenEn + maandenDe).joined(separator: "|")
    x = vervang(x, "\\b([0-3]?\\d)(?:e|ste|de|st|nd|rd|th)?\\.?\\s(" + alle + ")(?:\\s(\\d{4}))?\\b", opties: .caseInsensitive) { g in
      guard let d = Int(g[1]), (1...31).contains(d) else { return nil }
      return dag(d) + " " + g[2] + (g[3].isEmpty ? "" : " " + jaar(Int(g[3])!))
    }
    // Engels: "November 14" en "November 14, 2026".
    if t == .en {
      x = vervang(x, "\\b(" + maandenEn.joined(separator: "|") + ")\\s([0-3]?\\d)(?:st|nd|rd|th)?\\b(?:,\\s(\\d{4}))?") { g in
        guard let d = Int(g[2]), (1...31).contains(d) else { return nil }
        return g[1] + " " + dag(d) + (g[3].isEmpty ? "" : ", " + jaar(Int(g[3])!))
      }
    }
    // Een los jaartal na "in", "sinds", "van", "tot": "in 1999" → "negentienhonderd negen en negentig".
    x = vervang(x, "\\b(in|sinds|van|tot|since|from|until|seit|bis)\\s(1[1-9]\\d{2}|20\\d{2})\\b", opties: .caseInsensitive) { g in
      g[1] + " " + jaar(Int(g[2])!)
    }
    return x
  }

  private static func rangEn(_ n: Int) -> String {
    let speciaal = [1: "first", 2: "second", 3: "third", 5: "fifth", 8: "eighth", 9: "ninth", 12: "twelfth", 20: "twentieth", 30: "thirtieth"]
    if let s = speciaal[n] { return s }
    if n > 20, n % 10 != 0 { return enTig[n / 10] + " " + rangEn(n % 10) }
    return en(n) + "th"
  }
  private static func rangDe(_ n: Int) -> String {
    let speciaal = [1: "erste", 3: "dritte", 7: "siebte", 8: "achte"]
    if let s = speciaal[n] { return s }
    return de(n) + (n < 20 ? "te" : "ste")
  }
  private static func rangNl(_ n: Int) -> String {
    let speciaal = [1: "eerste", 3: "derde", 8: "achtste"]
    if let s = speciaal[n] { return s }
    // Aan elkaar: "een en tachtigste" werd "in een tachtigste" (1 van 6 fout), "eenentachtigste" 6 van 6.
    if n > 20, n < 100, n % 10 != 0 { return nl(n).replacingOccurrences(of: " en ", with: "en") + "ste" }
    if n < 20 { return nl(n) + "de" }
    if n % 10 == 1 || n % 10 == 8, n % 100 > 20 { return nl(n) + "ste" }
    return nl(n) + "ste"
  }

  /// "1e", "2de", "21ste", "3rd", "3." (de) → "eerste", "tweede", "een en twintigste", "third".
  private static func rangtelwoorden(_ s: String, _ t: Taal) -> String {
    switch t {
    case .en: return vervang(s, "\\b(\\d{1,3})(st|nd|rd|th)\\b") { g in rangEn(Int(g[1])!) }
    case .de: return s
    default: return vervang(s, "\\b(\\d{1,3})(e|ste|de)\\b") { g in rangNl(Int(g[1])!) }
    }
  }

  /// Eenheden achter een getal: "5 km" → "5 kilometer", "20°C" → "20 graden".
  private static func eenheden(_ s: String, _ t: Taal) -> String {
    let lijst: [(String, String, String, String)] = [
      ("km/u", "kilometer per uur", "kilometres per hour", "Kilometer pro Stunde"), ("km/h", "kilometer per uur", "kilometres per hour", "Kilometer pro Stunde"),
      ("km", "kilometer", "kilometres", "Kilometer"), ("kg", "kilo", "kilos", "Kilo"), ("cm", "centimeter", "centimetres", "Zentimeter"),
      ("mm", "millimeter", "millimetres", "Millimeter"), ("ml", "milliliter", "millilitres", "Milliliter"), ("mg", "milligram", "milligrams", "Milligramm"),
      ("gr", "gram", "grams", "Gramm"), ("g", "gram", "grams", "Gramm"), ("m", "meter", "metres", "Meter"), ("l", "liter", "litres", "Liter"),
      ("°C", "graden", "degrees", "Grad"), ("°", "graden", "degrees", "Grad"), ("min", "minuten", "minutes", "Minuten"), ("sec", "seconden", "seconds", "Sekunden"),
      ("GB", "gigabyte", "gigabytes", "Gigabyte"), ("MB", "megabyte", "megabytes", "Megabyte"), ("kWh", "kilowattuur", "kilowatt hours", "Kilowattstunden")]
    var x = s
    for (kort, n, e, d) in lijst {
      let w = t == .en ? e : t == .de ? d : n
      x = vervang(x, "(\\d)\\s?" + NSRegularExpression.escapedPattern(for: kort) + "(?![\\p{L}\\d])") { g in g[1] + " " + w }
    }
    return x
  }

  /// Afkortingen in hoofdletters die je als woord zegt (geen letters apart).
  private static let alsWoord: Set<String> = ["DUO", "NAVO", "NATO", "HAVO", "MAVO", "UNESCO", "UNICEF", "AIDS", "COVID", "LAN", "NASA",
                                              "OPEC", "ASAP", "PIN", "AMRO", "WIFI", "ANVR", "ISIS", "FIFA", "UEFA", "KNVB", "ICE", "TÜV", "OK"]
  /// Hoe je ze uitspreekt als dat anders is dan de letters.
  private static let alsWoordUitspraak: [String: String] = ["DUO": "duo", "NAVO": "navo", "NATO": "nato", "HAVO": "havo", "MAVO": "mavo",
                                                            "PIN": "pin", "WIFI": "wifi", "OK": "oké", "COVID": "covid", "ASAP": "asap",
                                                            "AIDS": "aids", "AMRO": "amro", "UNICEF": "unicef", "UNESCO": "unesco", "NASA": "nasa"]
  /// Gewone woorden in hoofdletters (een kop, nadruk): niet spellen.
  private static let gewoon: Set<String> = ["IK", "JE", "DE", "HET", "EEN", "EN", "OF", "NIET", "WEL", "NU", "LET", "OP", "LETOP", "AL",
                                            "I", "A", "THE", "AND", "NOT", "NOW", "STOP", "DAS", "UND", "DER", "DIE", "NICHT"]

  /// "CJIB", "BSN", "GGD", "NS", "AH", "KvK", "btw" (in hoofdletters) → "see, jee, ie, bee". Twee tot zes hoofdletters, ook
  /// met een kleine letter ertussen (KvK) of een cijfer (A2). "DUO", "HAVO" en "OK" zeg je als woord.
  private static func afkortingen(_ s: String, _ t: Taal) -> String {
    var x = s
    // Merknamen met een afkorting erin.
    for (merk, zeg) in [("PostNL", "Post enn-ell")] where t == .nl || t == .anders { x = x.replacingOccurrences(of: merk, with: zeg) }
    x = vervang(x, "(?<![\\p{L}\\d])([A-Z](?:[A-Za-z]?[A-Z0-9]){1,5})(?![\\p{L}\\d])") { g in
      let w = g[1]
      if gewoon.contains(w.uppercased()) { return w.prefix(1) + w.dropFirst().lowercased() }
      if alsWoord.contains(w.uppercased()) { return alsWoordUitspraak[w.uppercased()] ?? w.lowercased() }
      // KvK, A2: alleen met minstens twee hoofdletters of een cijfer erin.
      guard w.filter({ $0.isUppercase }).count >= 2 || w.contains(where: { $0.isNumber }) else { return nil }
      return apart(w, t) + eind
    }
    // "sms", "btw", "pdf" in kleine letters: bekende afkortingen.
    let klein = t == .nl || t == .anders ? ["sms", "btw", "pdf", "bsn", "kvk", "ov", "wc", "tv", "ns", "ah", "ggd", "cjib", "uwv", "svb", "aow"] :
      t == .en ? ["sms", "pdf", "tv", "usb", "faq"] : ["sms", "pdf", "usw", "mwst", "pkw", "lkw"]
    for k in klein {
      x = vervang(x, "(?<![\\p{L}\\d])" + k + "(?![\\p{L}\\d])") { _ in apart(k, t) + eind }
    }
    return x
  }

  /// Drie of meer groepen cijfers met een spatie ertussen (een kenmerk, een kaartnummer): "4012 3456 7890 1234" → per groep
  /// cijfer voor cijfer, met een punt tussen de groepen.
  private static func cijfergroepen(_ s: String, _ t: Taal) -> String {
    vervang(s, "(?<![\\p{L}\\d,.])(\\d{2,6}(?: \\d{2,6}){2,})(?![\\p{L}\\d]|[.,]\\d)") { g in
      g[1].split(separator: " ").flatMap { stukjes(String($0)) }.map { apart($0, t) }.joined(separator: ". ") + eind
    }
  }

  /// Wat er nog aan getallen over is: "112 meter" → "honderd twaalf meter", "3,5" → "drie komma vijf". Een getal van meer
  /// dan negen cijfers (een kenmerk, een bestelnummer) cijfer voor cijfer.
  private static func getallen(_ s: String, _ t: Taal) -> String {
    vervang(s, "(?<![\\p{L}\\d])(-?\\d{1,3}(?:[.,]\\d{3})+(?:[.,]\\d+)?|-?\\d+(?:[.,]\\d+)?)(?![\\p{L}\\d])") { g in
      let n = g[1]
      let kaal = n.filter { $0.isNumber }
      // Zeven cijfers of meer zonder punten (BSN, kenmerk, klantnummer) of een voorloopnul: cijfer voor cijfer.
      if (kaal.count >= 7 && kaal.count == n.count) || kaal.count > 12 || (kaal.count >= 4 && kaal.hasPrefix("0")) {
        return stukjes(kaal).map { apart($0, t) }.joined(separator: ". ") + eind
      }
      if n.hasPrefix("-") { return (t == .en ? "minus " : t == .de ? "minus " : "min ") + (getal(String(n.dropFirst()), t) ?? n) }
      return getal(n, t)
    }
  }
}
