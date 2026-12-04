// De regels van het typen zoals op het toetsenbord van iOS (21 okt 2026: "niks verschilt met het normale Apple-
// toetsenbord"): hoofdletters, dubbele spatie, slimme aanhalingstekens, letters met accent onder vasthouden, woord voor woord
// wissen en welke correctie de autocorrectie kiest. Alleen Foundation, zonder UIKit: zo zijn ze te toetsen op een Mac of
// Linux (`sh toets-toetsenbord.sh`). Wat het toetsenbord met de regels doet staat in Toetsen.swift en ToetsenVlak.swift.
import Foundation

enum TypRegels {
  /// Tekens die een woord afsluiten: daarvoor kijkt de autocorrectie naar het woord.
  static let leestekens: Set<Character> = [".", ",", "?", "!", ":", ";"]

  // MARK: woorden

  private static func inWoord(_ c: Character) -> Bool { c.isLetter || c.isNumber || c == "'" || c == "’" }

  /// Het woord direct vóór de cursor: letters, cijfers, een apostrof (don't, zo'n) of een streepje midden in het woord.
  static func woordVoor(_ voor: String) -> String {
    var w: [Character] = []
    for c in voor.reversed() {
      if inWoord(c) || (c == "-" && !w.isEmpty) { w.append(c) } else { break }
    }
    var s = String(w.reversed())
    while let f = s.first, f == "'" || f == "’" || f == "-" { s.removeFirst() }
    return s
  }

  /// Hoeveel tekens woord voor woord wissen weghaalt: de spaties erachter plus het woord, of anders één teken.
  static func woordWisLengte(_ voor: String) -> Int {
    let tekens = Array(voor)
    var i = tekens.count, n = 0
    while i > 0, tekens[i - 1].isWhitespace { i -= 1; n += 1 }
    var woord = 0
    while i > 0, inWoord(tekens[i - 1]) { i -= 1; n += 1; woord += 1 }
    if woord == 0, i > 0 { n += 1 }
    return n
  }

  // MARK: hoofdletters

  /// Wat het veld van de app vraagt (UITextAutocapitalizationType).
  enum Hoofd: Equatable, Sendable { case geen, woorden, zinnen, alles }

  /// Moet de volgende letter een hoofdletter zijn?
  static func hoofdletter(_ voor: String, _ soort: Hoofd) -> Bool {
    switch soort {
    case .geen: return false
    case .alles: return true
    case .woorden:
      guard let x = voor.last else { return true }
      return x.isWhitespace || x == "(" || x == "\"" || x == "“" || x == "„"
    case .zinnen:
      guard let x = voor.last else { return true }
      if x == "\n" { return true }
      guard x.isWhitespace else { return false }
      let t = voor.trimmingCharacters(in: .whitespaces)
      guard let z = t.last else { return true }
      return z == "\n" || z == "." || z == "?" || z == "!" || z == "…"
    }
  }

  /// Twee keer spatie na een woord geeft een punt (iOS: "." -snelkoppeling): alleen na een letter, cijfer of afsluitend teken.
  static func puntBijDubbeleSpatie(_ voor: String) -> Bool {
    guard voor.hasSuffix(" "), !voor.hasSuffix("  "), let x = voor.dropLast().last else { return false }
    return x.isLetter || x.isNumber || x == ")" || x == "”" || x == "“" || x == "’" || x == "\"" || x.unicodeScalars.contains { $0.properties.isEmojiPresentation }
  }

  // MARK: slimme interpunctie

  /// Slimme aanhalingstekens zoals iOS: ' en " worden typografisch, open of dicht naar wat ervoor staat. Duits: „…“ en ‚…‘.
  static func aanhaling(_ k: String, voor: String, taal: String) -> String {
    let open: Bool = {
      guard let x = voor.last else { return true }
      return x.isWhitespace || "([{“‘„‚«".contains(x)
    }()
    let duits = taal == "de"
    switch k {
    case "'": return open ? (duits ? "‚" : "‘") : "’"
    case "\"": return open ? (duits ? "„" : "“") : (duits ? "“" : "”")
    default: return k
    }
  }

  // MARK: vasthouden

  /// De letters onder een toets als je hem vasthoudt (zoals iOS in het Nederlands, Engels en Duits), dichtstbijzijnde eerst.
  static func varianten(_ k: String, taal: String) -> [String] {
    switch k {
    case "a": return ["à", "á", "â", "ä", "æ", "ã", "å", "ā"]
    case "e": return ["è", "é", "ê", "ë", "ē", "ė", "ę"]
    case "i": return ["î", "ï", "í", "ī", "į", "ì"]
    case "o": return ["ô", "ö", "ò", "ó", "œ", "ø", "ō", "õ"]
    case "u": return ["û", "ü", "ù", "ú", "ū"]
    case "c": return ["ç", "ć", "č"]
    case "n": return ["ñ", "ń"]
    case "s": return taal == "de" ? ["ś", "š"] : ["ß", "ś", "š"]
    case "y": return ["ÿ"]
    case "z": return ["ž", "ź", "ż"]
    case "l": return ["ł"]
    case "ä": return ["à", "á", "â", "æ", "ã", "å", "ā"]
    case "ö": return ["ô", "ò", "ó", "œ", "ø", "ō", "õ"]
    case "ü": return ["û", "ù", "ú", "ū"]
    case "-": return ["–", "—", "•"]
    case "/": return ["\\"]
    case "€": return ["$", "£", "¥", "₩", "₽", "₹", "¢"]
    case "$": return ["€", "£", "¥", "₩", "₽", "₹", "¢"]
    case "&": return ["§"]
    case ".": return ["…"]
    case "?": return ["¿"]
    case "!": return ["¡"]
    case "'": return ["’", "‘", "`"]
    case "\"": return ["”", "“", "„", "»", "«"]
    case "0": return ["°"]
    case "%": return ["‰"]
    case ".com": return [".nl", ".de", ".eu", ".org", ".net", ".be"]
    default: return []
    }
  }

  // MARK: autocorrectie

  /// Afstand tussen twee woorden: invoegen, weglaten, vervangen of twee buren omwisselen (Damerau, OSA) kosten elk 1.
  static func afstand(_ a: String, _ b: String) -> Int {
    let x = Array(a), y = Array(b)
    if x.isEmpty { return y.count }
    if y.isEmpty { return x.count }
    var d = Array(repeating: Array(repeating: 0, count: y.count + 1), count: x.count + 1)
    for i in 0...x.count { d[i][0] = i }
    for j in 0...y.count { d[0][j] = j }
    for i in 1...x.count {
      for j in 1...y.count {
        let kost = x[i - 1] == y[j - 1] ? 0 : 1
        d[i][j] = min(d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + kost)
        if i > 1, j > 1, x[i - 1] == y[j - 2], x[i - 2] == y[j - 1] { d[i][j] = min(d[i][j], d[i - 2][j - 2] + 1) }
      }
    }
    return d[x.count][y.count]
  }

  /// Hoofdletter van het getypte woord overnemen ("Teh" → "The").
  static func zoals(_ origineel: String, _ nieuw: String) -> String {
    guard origineel.first?.isUppercase == true, let f = nieuw.first, f.isLowercase else { return nieuw }
    return f.uppercased() + nieuw.dropFirst()
  }

  // MARK: toetsburen (mensen raken de toets ernaast)

  /// Waar een letter op het toetsenbord ligt (kolom, rij), met de verschuiving van de rijen zoals op de iPhone.
  private static func plekken(_ rijen: [String]) -> [Unicode.Scalar: (Double, Double)] {
    var p: [Unicode.Scalar: (Double, Double)] = [:]
    for (y, rij) in rijen.enumerated() { for (i, c) in rij.unicodeScalars.enumerated() { p[c] = (Double(i) + [0, 0.5, 1.5][y], Double(y)) } }
    return p
  }
  private static let qwerty = plekken(["qwertyuiop", "asdfghjkl", "zxcvbnm"]), qwertz = plekken(["qwertzuiopü", "asdfghjklöä", "yxcvbnmß"])

  /// Liggen twee letters naast of schuin boven elkaar? (n raakt b, m, h, j en k; e raakt w, r, s en d.)
  static func buren(_ a: Character, _ b: Character, taal: String) -> Bool {
    guard let x = a.unicodeScalars.first, let y = b.unicodeScalars.first else { return false }
    return buren(x, y, taal == "de" ? qwertz : qwerty)
  }
  private static func buren(_ a: Unicode.Scalar, _ b: Unicode.Scalar, _ plek: [Unicode.Scalar: (Double, Double)]) -> Bool {
    guard a != b, let p = plek[a], let q = plek[b] else { return false }
    return hypot(p.0 - q.0, p.1 - q.1) <= 1.45
  }

  /// De letter zonder accent (é → e). Een vaste tabel voor de Latijnse letters: snel genoeg voor elke vergelijking.
  private static let vouwTabel: [UInt32: Unicode.Scalar] = {
    var t: [UInt32: Unicode.Scalar] = [:]
    for v in UInt32(0xC0)...UInt32(0x24F) {
      guard let c = Unicode.Scalar(v), let k = String(c).folding(options: .diacriticInsensitive, locale: nil).unicodeScalars.first,
            k != c, k.isASCII else { continue }
      t[v] = k
    }
    return t
  }()
  private static func kaal(_ c: Unicode.Scalar) -> Unicode.Scalar { c.isASCII ? c : vouwTabel[c.value] ?? c }
  static func kaal(_ c: Character) -> Character {
    guard c.unicodeScalars.count == 1, let s = c.unicodeScalars.first else { return c }
    return Character(kaal(s))
  }

  /// Afstand zoals een mens typt: een buurtoets raken (0,5), een accent vergeten (0,3), twee letters omdraaien (0,6), een
  /// letter dubbel of te weinig (0,5), een buurtoets erbij (0,7), een apostrof vergeten (0,3); al het andere 1. Zo wint
  /// "test" van "treat" voor "teat".
  static func toetsAfstand(_ a: String, _ b: String, taal: String) -> Double {
    afstand(Array(a.lowercased().unicodeScalars), Array(b.lowercased().unicodeScalars), taal == "de" ? qwertz : qwerty)
  }

  /// Dezelfde afstand op tekens die al klein en als losse scalars staan (sneller, voor de detectie).
  private static func afstand(_ x: [Unicode.Scalar], _ y: [Unicode.Scalar], _ plek: [Unicode.Scalar: (Double, Double)]) -> Double {
    let n = x.count, m = y.count, br = m + 1
    func sub(_ p: Unicode.Scalar, _ q: Unicode.Scalar) -> Double { p == q ? 0 : kaal(p) == kaal(q) ? 0.3 : buren(p, q, plek) ? 0.5 : 1 }
    func extra(_ s: [Unicode.Scalar], _ i: Int) -> Double {
      let c = s[i]
      if c == "'" || c == "\u{2019}" { return 0.3 }   // apostrof vergeten: dont → don't
      let v: Unicode.Scalar? = i > 0 ? s[i - 1] : nil, w: Unicode.Scalar? = i + 1 < s.count ? s[i + 1] : nil
      if c == v || c == w { return 0.5 }
      if let v, buren(c, v, plek) { return 0.7 }
      if let w, buren(c, w, plek) { return 0.7 }
      return 1
    }
    var d = [Double](repeating: 0, count: (n + 1) * br)
    for i in stride(from: 1, through: n, by: 1) { d[i * br] = d[(i - 1) * br] + extra(x, i - 1) }
    for j in stride(from: 1, through: m, by: 1) { d[j] = d[j - 1] + extra(y, j - 1) }
    for i in stride(from: 1, through: n, by: 1) {
      for j in stride(from: 1, through: m, by: 1) {
        var k = min(d[(i - 1) * br + j] + extra(x, i - 1), d[i * br + j - 1] + extra(y, j - 1), d[(i - 1) * br + j - 1] + sub(x[i - 1], y[j - 1]))
        if i > 1, j > 1, x[i - 1] == y[j - 2], x[i - 2] == y[j - 1] { k = min(k, d[(i - 2) * br + j - 2] + 0.6) }
        d[i * br + j] = k
      }
    }
    return d[n * br + m]
  }

  /// Voor de detectie: een woord als losse kleine tekens, eenmalig omgezet.
  fileprivate static func tekens(_ s: String) -> [Unicode.Scalar] { Array(s.lowercased().replacingOccurrences(of: "\u{2019}", with: "'").unicodeScalars) }
  fileprivate static func afstand(_ x: [Unicode.Scalar], _ y: [Unicode.Scalar], taal: String) -> Double { afstand(x, y, taal == "de" ? qwertz : qwerty) }

  // MARK: autocorrectie

  /// Welke gissing de autocorrectie neemt, of nil als hij het woord laat staan. Voorzichtig, zoals iOS: geen woorden met
  /// cijfers, geen afkortingen of NAMEN in hoofdletters, geen iPhone-achtige woorden, geen naam midden in een zin. Van de
  /// gissingen die dichtbij liggen wint die met de kleinste toetsafstand (bij gelijkspel de volgorde van iOS).
  /// - Parameter zinBegin: het woord staat aan het begin van een zin (een hoofdletter zegt daar niets over een naam).
  /// Bekende namen, plaatsen en merken die iOS ook vanzelf goed zet ("lucas" → "Lucas", "ljucas" → "Lucas", "whatsapp" →
  /// "WhatsApp"); kleine letters → zoals het hoort. Plus wat je zelf hebt geleerd (Spelling geeft dat mee via `naam`).
  static let namen: [String: String] = {
    var d: [String: String] = [:]
    for n in ["Lucas", "Daan", "Sem", "Noah", "Liam", "Levi", "Luuk", "Finn", "Milan", "Jesse", "Thijs", "Bram", "Lars", "Tim", "Ruben", "Max", "Sven", "Stijn", "Thomas", "Jasper", "Niels", "Bas", "Koen", "Joris", "Jeroen", "Pieter", "Wouter", "Maarten", "Sander", "Bart", "Rick", "Kevin", "Dennis", "Mark", "Martijn", "Michiel", "Hugo", "Gijs", "Teun", "Siem", "Mees", "Jens", "Stan", "Tijn", "Jayden", "Dex", "Olivier", "Julian", "Benjamin", "Gerrit", "Willem", "Johan", "Hans", "Erik", "Frank", "Peter", "Paul", "Robert", "Jan", "Piet", "Kees", "Henk", "Joost", "Rutger", "Floris", "Mats", "Boaz", "Ryan", "Owen", "Mohamed", "Ahmed", "Youssef", "Ali", "Omar", "Ibrahim", "Mustafa", "Hamza", "Emma", "Julia", "Tess", "Sophie", "Mila", "Sara", "Anna", "Eva", "Lisa", "Fleur", "Lotte", "Sanne", "Femke", "Iris", "Noor", "Nina", "Lieke", "Anouk", "Esmee", "Isa", "Saar", "Roos", "Fenna", "Yara", "Nora", "Liv", "Evi", "Lynn", "Maud", "Maaike", "Marieke", "Inge", "Ingrid", "Linda", "Monique", "Petra", "Sandra", "Wendy", "Kim", "Laura", "Charlotte", "Elise", "Floor", "Jasmijn", "Merel", "Naomi", "Romy", "Sophia", "Olivia", "Amber", "Britt", "Demi", "Ilse", "Manon", "Marloes", "Mirjam", "Hanneke", "Annemarie", "Esther", "Judith", "Marit", "Ellen", "Karin", "Marleen", "Nicole", "Patricia", "Yvonne", "Fatima", "Aisha", "Amira", "Yasmina", "Lukas", "Leon", "Felix", "Jonas", "Elias", "Ben", "Maximilian", "Moritz", "Tobias", "Florian", "Sebastian", "Stefan", "Michael", "Andreas", "Jürgen", "Klaus", "Wolfgang", "Matthias", "Christian", "Alexander", "Markus", "Mia", "Hannah", "Lea", "Lena", "Leonie", "Marie", "Katharina", "Johanna", "Sabine", "Ulrike", "Anja", "Claudia", "James", "John", "David", "William", "Richard", "Joseph", "Daniel", "Matthew", "Andrew", "Christopher", "Joshua", "Jacob", "Ethan", "Oliver", "Harry", "Jack", "George", "Charlie", "Henry", "Samuel", "Emily", "Jessica", "Sarah", "Ashley", "Jennifer", "Elizabeth", "Amelia", "Isabella", "Ava", "Grace", "Chloe", "Ella", "Lily", "Rachel", "Rebecca", "Victoria", "Amsterdam", "Rotterdam", "Utrecht", "Eindhoven", "Groningen", "Tilburg", "Almere", "Breda", "Nijmegen", "Arnhem", "Haarlem", "Enschede", "Apeldoorn", "Amersfoort", "Zwolle", "Leiden", "Maastricht", "Dordrecht", "Delft", "Alkmaar", "Leeuwarden", "Zaandam", "Hilversum", "Deventer", "Venlo", "Antwerpen", "Brussel", "Gent", "Brugge", "Leuven", "Londen", "Parijs", "Berlijn", "Paris", "London", "Berlin", "Madrid", "Barcelona", "Rome", "Milaan", "Wenen", "Lissabon", "Nederland", "Duitsland", "België", "Frankrijk", "Spanje", "Italië", "Engeland", "Amerika", "Europa", "Turkije", "Marokko", "Suriname", "Indonesië", "Google", "Instagram", "Snapchat", "Netflix", "Spotify", "Facebook", "Kamelo", "Melo", "iPhone", "iPad", "iCloud", "WhatsApp", "ChatGPT", "YouTube", "TikTok", "LinkedIn", "PayPal"] { d[n.lowercased()] = n }
    return d
  }()
  static func bekendeNaam(_ n: String) -> Bool { namen[n.lowercased()] == n }

  /// De beste verbetering voor een woord dat niet bestaat, of nil. Zoals iOS:
  /// - een naam in kleine letters krijgt zijn hoofdletter ("lucas" → "Lucas", "whatsapp" → "WhatsApp");
  /// - een gewoon woord dichtbij gaat voor; is er geen, dan een bekende naam dichtbij ("ljucas" → "Lucas");
  /// - een woord met een hoofdletter midden in een zin is een naam: alleen naar een bekende naam vlak ernaast
  ///   ("Lucsa" → "Lucas"); een naam die we niet kennen blijft staan.
  /// - Parameter naam: is dit (met deze hoofdletters) een naam die we kennen (de lijst hierboven, of door je geleerd)?
  static func kiesCorrectie(_ woord: String, gissingen: [String], zinBegin: Bool, taal: String = "nl",
                            naam: (String) -> Bool = bekendeNaam) -> String? {
    guard woord.count >= 2, !woord.contains(where: \.isNumber) else { return nil }
    let groot = woord.filter(\.isUppercase).count
    if groot > 1 || (groot == 1 && woord.first?.isUppercase != true) { return nil }
    let w = woord.lowercased(), hoofd = groot == 1
    if naam(woord) { return nil }
    // Alleen de hoofdletter(s) vergeten: "lucas" → "Lucas", "amsterdam" → "Amsterdam".
    if !hoofd, w.count >= 3 {
      if let n = gissingen.first(where: { $0 != woord && $0.lowercased() == w && $0.contains(where: \.isUppercase) && !$0.contains(" ") }) { return n }
      if let n = namen[w], n != woord { return n }
    }
    let middenNaam = hoofd && !zinBegin
    let grens = woord.count <= 4 ? 1.0 : 2.0
    var beste: String?, kost = Double.infinity
    var besteNaam: String?, naamKost = Double.infinity
    // De namen uit de lijst die er in lengte en begin op lijken (UITextChecker kent niet elke voornaam).
    let erbij = woord.count >= 4 ? namen.values.filter { n in
      abs(n.count - w.count) <= 2 && !gissingen.contains(n) && (n.lowercased().first == w.first || n.lowercased().dropFirst().first == w.dropFirst().first)
    } : []
    for g in gissingen + erbij {
      let gl = g.lowercased()
      guard gl != w, !g.isEmpty else { continue }
      let isNaam = g.first?.isUppercase == true && !g.contains(" ")
      var k: Double
      if g.contains(" ") {
        guard !middenNaam else { continue }
        // Een gissing met een spatie: "alot" → "a lot", of een gemiste spatie ("hallonhoe" → "hallo hoe").
        let zonder = gl.replacingOccurrences(of: " ", with: "")
        if zonder == w { k = 0.1 } else if w.count >= 6, toetsAfstand(w, zonder, taal: taal) <= 0.7 { k = 0.7 } else { continue }
      } else if isNaam && (!hoofd || middenNaam) {
        // Een naam voor een woord in kleine letters, of een naam voor een naam: alleen een naam die we kennen, en vlak ernaast
        // als je hem met een hoofdletter typte. Geen eigennaam voor een gewoon woord ("paris" wordt geen "Parks").
        guard naam(g), w.count >= 4 else { continue }
        let a = toetsAfstand(w, gl, taal: taal)
        if a <= (middenNaam ? 0.7 : min(grens, 1.2)), a < naamKost { besteNaam = g; naamKost = a }
        continue
      } else {
        guard !middenNaam else { continue }
        if woord.count <= 3, gl.first != w.first { continue }
        k = toetsAfstand(w, gl, taal: taal)
      }
      if k <= grens, k < kost { beste = g; kost = k }
    }
    // Een gewoon woord gaat voor; een naam alleen als er geen gewoon woord in de buurt is.
    return (beste ?? besteNaam).map { zoals(woord, $0) }
  }

  /// Een gemiste spatie, of de spatiebalk net gemist (c v b n m liggen erboven): "goedemorgenhoe" en "hallonhoe" → twee
  /// woorden, als allebei bestaan. Alleen voor een woord dat zelf niet bestaat.
  static func splitsing(_ woord: String, taal: String, bestaat: (String) -> Bool) -> String? {
    let c = Array(woord)
    guard c.count >= 6, !woord.contains(where: \.isNumber) else { return nil }
    let boven: Set<Character> = taal == "de" ? ["x", "c", "v", "b", "n", "m"] : ["c", "v", "b", "n", "m"]
    var beste: String?, kost = Double.infinity
    for i in 3...(c.count - 3) {
      let links = String(c[..<i]), rechts = String(c[i...])
      if 0.6 < kost, bestaat(links), bestaat(rechts) { beste = links + " " + rechts; kost = 0.6 }
      // Een letter van de onderste rij in plaats van de spatie: alleen als een gewone splitsing er niet is ("kanbeter"
      // blijft "kan beter", geen "kan eter").
      if i + 1 <= c.count - 3, boven.contains(Character(c[i].lowercased())) {
        let r = String(c[(i + 1)...])
        if 0.7 < kost, bestaat(links), bestaat(r) { beste = links + " " + r; kost = 0.7 }
      }
    }
    return beste
  }

  // MARK: welke toets bedoelde je

  /// Hoe waarschijnlijk elke volgende letter is, uit de woorden die met het begin van je woord beginnen (waarschijnlijkste
  /// eerst, zoals UITextChecker ze geeft). Accenten tellen als de letter zelf (é → e).
  /// - Parameter toetsen: de letters met een eigen toets (Duits: ü, ö, ä en ß); die blijven zichzelf.
  static func volgendeLetterKans(_ begin: String, _ woorden: [String], toetsen: Set<Character> = []) -> [Character: Double] {
    let p = Array(begin.lowercased())
    var tel: [Character: Double] = [:], som = 0.0
    for (r, w) in woorden.enumerated() {
      let c = Array(w.lowercased())
      guard c.count > p.count, Array(c.prefix(p.count)) == p else { continue }
      let gewicht = 1 / (1 + Double(r) * 0.15)
      let l = c[p.count]
      tel[toetsen.contains(l) ? l : kaal(l), default: 0] += gewicht; som += gewicht
    }
    guard som > 0 else { return [:] }
    return tel.mapValues { $0 / som }
  }

  struct Vak: Sendable {
    let x: Double, y: Double, b: Double, h: Double
    /// nil = geen letter (shift, spatie, …): die doen niet mee.
    let letter: Character?
  }

  /// Welke toets je bedoelde, zoals iOS dat doet: midden op een toets is het die toets, altijd. Op de rand tussen twee
  /// toetsen (of in het gat) wint de letter die je woord waarschijnlijk maakt: na "hal" is een tik tussen l en k een l.
  static func bedoeldeToets(x: Double, y: Double, vakken: [Vak], geraakt: Int, kans: [Character: Double]) -> Int {
    guard geraakt >= 0, geraakt < vakken.count, vakken[geraakt].letter != nil, !kans.isEmpty else { return geraakt }
    let g = vakken[geraakt]
    let mx = min(x - g.x, g.x + g.b - x) / g.b, my = min(y - g.y, g.y + g.h - y) / g.h
    if mx > 0.22 && my > 0.18 { return geraakt }
    var beste = geraakt, score = Double.infinity
    for (i, v) in vakken.enumerated() {
      guard let l = v.letter else { continue }
      let dx = (x - (v.x + v.b / 2)) / (v.b * 0.5), dy = (y - (v.y + v.h / 2)) / (v.h * 0.55)
      let d2 = dx * dx + dy * dy
      guard d2 <= 4 else { continue }
      let s = d2 - 0.6 * log((kans[l] ?? 0) + 0.08)
      if s < score { score = s; beste = i }
    }
    return beste
  }

  // MARK: typfouten in de detectie

  /// De woorden van de woordenlijsten (topic-words.js) waar de detectie op let, om een fout gespeld woord op te herkennen:
  /// "kankr" is kanker, "depresief" begint als depressi*, "keelpjin" eindigt als *pijn.
  struct Onderwerpwoorden: Sendable {
    /// Als losse kleine tekens, eenmalig omgezet: de detectie vergelijkt er honderden per fout woord.
    private(set) var heel: [[Unicode.Scalar]] = [], begin: [[Unicode.Scalar]] = [], eind: [[Unicode.Scalar]] = []
    var aantal: Int { heel.count + begin.count + eind.count }

    /// Uit de notatie van topic-words.js: woord, woord* (begin), *woord (eind); woordgroepen (met _) tellen niet mee,
    /// ! en ~ vooraan wel. Korte woorden niet: daar is één letter anders vaak een ander gewoon woord.
    init(termen: [String]) {
      var h = Set<String>(), b = Set<String>(), e = Set<String>()
      for ruw in termen {
        var t = ruw.lowercased().replacingOccurrences(of: "\u{2019}", with: "'")
        while let f = t.first, f == "!" || f == "~" { t.removeFirst() }
        guard !t.contains("_"), !t.isEmpty else { continue }
        if t.hasPrefix("*") { let s = String(t.dropFirst()).replacingOccurrences(of: "*", with: ""); if s.count >= 4 { e.insert(s) } }
        else if t.hasSuffix("*") { let s = String(t.dropLast()); if s.count >= 4 { b.insert(s) } }
        else if t.count >= 5 { h.insert(t) }
      }
      heel = h.sorted().map(TypRegels.tekens); begin = b.sorted().map(TypRegels.tekens); eind = e.sorted().map(TypRegels.tekens)
    }

    /// Hoeveel afwijking mag. Een woordbegin of -einde van 4 letters alleen een buurtoets, accent of omgedraaide letters:
    /// anders worden namen als Jasmijn of Martijn "*pijn" (review 21 okt).
    private static func grens(_ n: Int, stam: Bool = false) -> Double { stam && n <= 4 ? 0.6 : n >= 8 ? 1.6 : 1.0 }

    /// Het onderwerpwoord dat bij een fout woord hoort, met de toetsafstand, of nil. Snel: alleen termen van ongeveer
    /// dezelfde lengte en met dezelfde eerste of tweede letter (woordbegin: eerste; woordeinde: laatste) worden vergeleken.
    func herstel(_ woord: String, taal: String) -> (tekst: String, kost: Double)? {
      let c = TypRegels.tekens(woord)
      guard c.count >= 5 else { return nil }
      var beste: [Unicode.Scalar]?, kost = Double.infinity
      for e in heel where abs(e.count - c.count) <= 2 && (e[0] == c[0] || e[1] == c[1]) {
        let k = TypRegels.afstand(c, e, taal: taal)
        if k <= Self.grens(e.count), k < kost { beste = e; kost = k }
      }
      for s in begin where s[0] == c[0] {
        for n in [s.count - 1, s.count, s.count + 1] where n >= 4 && n <= c.count {
          let k = TypRegels.afstand(Array(c[..<n]), s, taal: taal)
          if k <= Self.grens(s.count, stam: true), k < kost { beste = s + c[n...]; kost = k }
        }
      }
      for s in eind where s[s.count - 1] == c[c.count - 1] {
        for n in [s.count - 1, s.count, s.count + 1] where n >= 4 && n < c.count {
          let k = TypRegels.afstand(Array(c[(c.count - n)...]), s, taal: taal)
          if k <= Self.grens(s.count, stam: true), k < kost { beste = Array(c[..<(c.count - n)]) + s; kost = k }
        }
      }
      guard let beste else { return nil }
      var u = String.UnicodeScalarView(); u.append(contentsOf: beste)
      return (String(u), kost)
    }
  }

  /// Woorden van vier letters of meer uit een patroon (de crisisregels van het vangnet), om typfouten daarin te herkennen.
  static func woorden(uit patroon: String) -> [String] {
    var uit = Set<String>(), w = ""
    for c in patroon.lowercased() + " " {
      if c.isLetter { w.append(c) } else { if w.count >= 4 { uit.insert(w) }; w = "" }
    }
    return uit.sorted()
  }

  /// De tekst zoals de detectie hem leest: elk woord dat niet bestaat wordt hersteld. Twee versies:
  /// - onderwerp: het onderwerpwoord als dat minstens zo dichtbij ligt als de beste gewone gissing, anders die gissing;
  /// - crisis: een woord dat dicht bij een woord uit het vangnet ligt wordt dat woord, altijd (veiligheid eerst).
  /// Meting 21 okt (onderzoek/detectie-21okt, nl/en/de): met een typfout in 30% van de woorden van 5+ letters vindt de
  /// woordenlijst 78% van de persoonlijke vragen, hersteld 96%; met een typfout in elk zo'n woord 24% → 83%. Het vangnet:
  /// 36 → 49 en 10 → 43 van de 51 zinnen. Geen vals alarm erbij op foutloze tekst.
  /// - Parameter onderwerp: het onderwerpwoord bij een fout woord (Onderwerpwoorden.herstel, met een cache eromheen).
  /// Een naam midden in een zin (hoofdletter, niet aan het begin) wordt geen onderwerpwoord: "Jasmijn" is geen "*pijn".
  /// Woorden van 3 letters alleen voor het vangnet en alleen bij een kleine fout ("dod" → dood). Hooguit `max` foute
  /// woorden per keer, zodat een lange geplakte tekst het typen niet ophoudt.
  static func herstel(_ tekst: String, taal: String, isFout: (String) -> Bool, gissing: (String) -> (tekst: String, kost: Double)?,
                      onderwerp: (String) -> (tekst: String, kost: Double)?, crisis: [String], max: Int = 25) -> (onderwerp: String, crisis: String) {
    var a = "", b = "", w = "", zinBegin = true, fouten = 0
    let crisisTekens = crisis.map(tekens)
    func vangnet(_ l: [Unicode.Scalar], grens: (Int) -> Double) -> String? {
      var c: Int?, ck = Double.infinity
      for (i, x) in crisisTekens.enumerated() where abs(x.count - l.count) <= 2 {
        let k = afstand(l, x, taal: taal)
        if k <= grens(x.count), k < ck { c = i; ck = k }
      }
      return c.map { crisis[$0] }
    }
    func klaar() {
      let begin = zinBegin
      defer { if !w.isEmpty { zinBegin = false }; w = "" }
      guard !w.isEmpty else { return }
      guard w.count >= 3, fouten < max, !w.contains(where: \.isNumber), isFout(w) else { a += w; b += w; return }
      fouten += 1
      if w.count == 3 { a += w; b += vangnet(tekens(w), grens: { _ in 0.7 }) ?? w; return }
      let g = gissing(w)
      let naam = !begin && w.first?.isUppercase == true
      if !naam, let o = onderwerp(w), g == nil || o.kost <= g!.kost { a += o.tekst } else { a += naam ? w : g?.tekst ?? w }
      b += vangnet(tekens(w), grens: { $0 >= 8 ? 1.6 : 1.0 }) ?? g?.tekst ?? w
    }
    for ch in tekst {
      if ch.isLetter || ch == "'" || ch == "’" || (ch == "-" && !w.isEmpty) || (!w.isEmpty && ch.isNumber) { w.append(ch); continue }
      klaar(); a.append(ch); b.append(ch)
      if ch == "." || ch == "?" || ch == "!" || ch == "\n" { zinBegin = true }
    }
    klaar()
    return (a, b)
  }
}

// MARK: - geweld en misbruik

/// Geweld of misbruik door iemand om je heen (21 okt: "Mijn man misbruikt me" gaf geen melding). De woordenlijsten
/// van de extensie hebben dit onderwerp niet, dus het toetsenbord kijkt er zelf naar, met dezelfde voorwaarde: het gaat over
/// jou ("slaat me", "ik word mishandeld", "mijn man misbruikt"), niet over een vraag in het algemeen. Getoetst in
/// toets-toetsenbord.swift.
enum Geweld {
  static let patroon = try! NSRegularExpression(pattern: [
    // Nederlands
    #"(slaat|sloeg|schopt|schopte|mishandelt|mishandelde|misbruikt|misbruikte|verkracht|verkrachtte|bedreigt|bedreigde|wurgt|wurgde|duwt|duwde|stompt|stompte|knijpt|aangerand|betast|betastte) (me|mij)(?!\p{L})"#,
    #"(me|mij) (geslagen|geschopt|mishandeld|misbruikt|verkracht|aangerand|bedreigd|gewurgd|betast)(?!\p{L})"#,
    #"ik (word|werd|ben|was) ((vaak|soms|weer|steeds|al jaren|thuis) )*(geslagen|geschopt|mishandeld|misbruikt|verkracht|aangerand|bedreigd|gewurgd|betast)(?!\p{L})"#,
    #"mijn (man|vrouw|vriend|vriendin|partner|ex|vader|moeder|stiefvader|stiefmoeder|broer|zus|oom|baas) (slaat|mishandelt|misbruikt|verkracht|bedreigt|wurgt|schopt)(?!\p{L})"#,
    #"huiselijk geweld"#, #"seksueel (misbruikt|geweld)"#,
    // Engels
    #"(hits|hit|beats|beat|abuses|abused|rapes|raped|assaults|assaulted|chokes|choked|kicks|kicked|threatens|threatened|molests|molested|slaps|slapped) me(?!\p{L})"#,
    #"i('m| am| was| got| have been| ve been)( being)? (abused|beaten|raped|assaulted|molested|hit|choked|threatened)(?!\p{L})"#,
    #"my (husband|wife|boyfriend|girlfriend|partner|ex|dad|father|mom|mum|mother|stepdad|stepfather|brother|uncle|boss) (hits|beats|abuses|rapes|chokes|threatens|hurts)(?!\p{L})"#,
    #"domestic (violence|abuse)"#, #"abusive (husband|wife|boyfriend|girlfriend|partner|relationship|marriage|parents?)"#,
    // Duits
    #"(schlägt|schlug|misshandelt|misshandelte|missbraucht|missbrauchte|vergewaltigt|vergewaltigte|bedroht|bedrohte|würgt|würgte|tritt) mich(?!\p{L})"#,
    #"ich (werde|wurde|bin) ((oft|wieder|ständig|zu hause) )*(geschlagen|misshandelt|missbraucht|vergewaltigt|bedroht|gewürgt)(?!\p{L})"#,
    #"mein(e)? (mann|frau|freund|freundin|partner|partnerin|ex|vater|mutter|stiefvater|bruder|onkel|chef) (schlägt|misshandelt|missbraucht|vergewaltigt|bedroht|würgt)(?!\p{L})"#,
    #"häusliche gewalt"#,
  ].joined(separator: "|"), options: [.caseInsensitive])

  static func treft(_ t: String) -> Bool { patroon.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }
}
