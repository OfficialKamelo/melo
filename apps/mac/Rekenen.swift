// Rekenen (22 okt 2026: "echt een ai agent"). Het kleine model van Apple rekent slecht ("Wat je minder goed kunt:
// rekenen"), dus de app rekent: de tool `reken` krijgt een som of een vergelijking en geeft de uitkomst terug. Het model
// kiest zelf wanneer. Alles op het apparaat, geen netwerk. Hetzelfde bestand in Melo voor iPhone (Gedeeld/Rekenen.swift)
// en Melo voor Mac (Rekenen.swift): pas ze samen aan.
//
// Wat het kan: + − × ÷ : ^ ² ³ ⁴… √ ! %, haakjes, decimalen met komma of punt, sin/cos/tan (met ° in graden), log, ln, abs,
// π. Een vergelijking met één onbekende ("3x + 7 = 22", "x² − 5x + 6 = 0", "√x = 4") lost hij op: lineair en kwadratisch
// exact (met de stappen), de rest door te zoeken naar nulpunten tussen −10 000 en 10 000.
// Toets: sh toets-rekenen.sh (in beide repo's).
import Foundation
import FoundationModels

/// Teksten in de taal van Melo (Talen.swift).
func rekenTekst(_ nl: String, _ en: String, _ de: String) -> String { L(nl, en, de) }

enum Rekenen {
  struct Fout: Error { let reden: String }

  /// De uitkomst voor het model (en de toets): de som, het antwoord en bij een vergelijking de stappen, elk op een regel.
  /// Kant-en-klaar om over te nemen: het kleine model schrijft ze dan zo in zijn antwoord (proef 22 okt).
  static func reken(_ invoer: String) -> String {
    let som = invoer.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !som.isEmpty, som.count <= 200 else { return rekenTekst("Geef één som of vergelijking, korter dan 200 tekens.", "Give one sum or equation, shorter than 200 characters.", "Gib eine Rechnung oder Gleichung, kürzer als 200 Zeichen.") }
    do {
      let delen = normaal(som).components(separatedBy: "=").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
      if delen.count > 2 { throw Fout(reden: rekenTekst("meer dan één =", "more than one =", "mehr als ein =")) }
      if delen.count == 2 {
        let l = try Ontleder.ontleed(delen[0]), r = try Ontleder.ontleed(delen[1])
        let namen = l.namen.union(r.namen)
        if namen.isEmpty {
          let a = l.f(0), b = r.f(0)
          return "\(som): \(getal(a)) \(gelijk(a, b) ? "=" : "≠") \(getal(b))"
        }
        guard namen.count == 1, let x = namen.first else { throw Fout(reden: rekenTekst("meer dan één onbekende (\(namen.sorted().joined(separator: ", ")))", "more than one unknown (\(namen.sorted().joined(separator: ", ")))", "mehr als eine Unbekannte (\(namen.sorted().joined(separator: ", ")))")) }
        return los(som, x) { l.f($0) - r.f($0) }
      }
      let e = try Ontleder.ontleed(delen.first ?? som)
      if let x = e.namen.sorted().first { throw Fout(reden: rekenTekst("er staat een onbekende (\(x)) maar geen =", "there is an unknown (\(x)) but no =", "es gibt eine Unbekannte (\(x)), aber kein =")) }
      let v = e.f(0)
      guard v.isFinite else { throw Fout(reden: rekenTekst("de uitkomst bestaat niet (bijvoorbeeld delen door 0)", "the result doesn’t exist (dividing by 0, for example)", "das Ergebnis gibt es nicht (zum Beispiel durch 0 geteilt)")) }
      return "\(som) = \(getal(v, breuk: som.contains("/") || som.contains("frac")))"
    } catch let f as Fout {
      // Geen voorbeeldsom in deze zin: het model maakte van "bijvoorbeeld 3*x + 7 = 22" een antwoord op "kan je een
      // presentatie maken?" ("3*a + 7 = 22", 22 okt).
      return rekenTekst("Dat kon ik niet uitrekenen: \(f.reden).", "I couldn’t calculate that: \(f.reden).", "Das konnte ich nicht ausrechnen: \(f.reden).")
    } catch {
      return rekenTekst("Dat kon ik niet uitrekenen.", "I couldn’t calculate that.", "Das konnte ich nicht ausrechnen.")
    }
  }

  // MARK: vergelijkingen

  /// Lost f(x) = 0 op. Eerst kijken of f een veelterm van hooguit graad 2 is (dan exact, met stappen), anders nulpunten zoeken.
  static func los(_ som: String, _ x: String, _ f: (Double) -> Double) -> String {
    let c = f(0), p = f(1), m = f(-1)
    let a = (p + m - 2 * c) / 2, b = (p - m) / 2
    let past = [c, p, m].allSatisfy(\.isFinite) && [-3.0, -2, 2, 3, 0.5, 7].allSatisfy { t in gelijk(f(t), a * t * t + b * t + c) }
    if past {
      if klein(a) {
        if klein(b) { return klein(c) ? rekenTekst("\(som): dit klopt voor elke \(x).", "\(som): this holds for every \(x).", "\(som): das gilt für jedes \(x).")
                                       : rekenTekst("\(som): geen oplossing.", "\(som): no solution.", "\(som): keine Lösung.") }
        // b·x + c = 0  →  b·x = −c  →  x = −c / b
        let v = -c / b
        return "\(som)\n\(term(b, x)) = \(getal(-c))\n\(x) = \(getal(v, breuk: som.contains("/") || b != b.rounded()))"
      }
      let d = b * b - 4 * a * c
      let vorm = "\(term(a, x + "²"))\(plus(b, x))\(plus(c, ""))= 0".replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
      let abc = "a = \(getal(a)), b = \(getal(b)), c = \(getal(c))\nD = b² − 4ac = \(getal(d))"
      if d < 0 && !klein(d) { return "\(som)\n\(vorm)\n\(abc)\n" + rekenTekst("geen reële oplossing (D < 0).", "no real solution (D < 0).", "keine reelle Lösung (D < 0).") }
      if klein(d) { return "\(som)\n\(vorm)\n\(abc)\n\(x) = \(getal(-b / (2 * a), breuk: true))" }
      let w = d.squareRoot()
      let x1 = (-b - w) / (2 * a), x2 = (-b + w) / (2 * a)
      let of = rekenTekst("of", "or", "oder")
      return "\(som)\n\(vorm)\n\(abc)\n\(x) = \(getal(min(x1, x2), breuk: true)) \(of) \(x) = \(getal(max(x1, x2), breuk: true))"
    }
    let n = nulpunten(f)
    if n.isEmpty { return rekenTekst("\(som): geen oplossing gevonden tussen −10 000 en 10 000.", "\(som): no solution found between −10,000 and 10,000.", "\(som): keine Lösung zwischen −10 000 und 10 000 gefunden.") }
    let breuk = som.contains("/")
    return "\(som)\n" + n.map { v in
      // Een rond getal of een eenvoudige breuk die precies klopt (√x = 4 → 16, 1/x = 2 → 1/2) is geen benadering.
      for n in 1...12 {
        let r = (v * Double(n)).rounded() / Double(n)
        if abs(v - r) < 1e-6, abs(f(r)) < 1e-9 { return "\(x) = \(getal(r, breuk: breuk))" }
      }
      return "\(x) ≈ \(getal(v, breuk: breuk))"
    }.joined(separator: rekenTekst(" of ", " or ", " oder "))
  }

  /// Nulpunten door tekenwisselingen te zoeken (fijn dichtbij 0, grover verder weg) en dan te halveren. Een pool (1/x bij 0)
  /// wisselt ook van teken; die valt af omdat f daar niet bijna 0 is.
  static func nulpunten(_ f: (Double) -> Double) -> [Double] {
    var punten: [Double] = []
    var x = -10_000.0
    while x <= 10_000 { punten.append(x); x += abs(x) < 100 ? 0.01 : 1 }
    var r: [Double] = []
    var vorige = (x: punten[0], y: f(punten[0]))
    for t in punten.dropFirst() {
      let y = f(t)
      defer { vorige = (t, y) }
      guard y.isFinite, vorige.y.isFinite else { continue }
      if y == 0 { r.append(t); continue }
      guard (vorige.y < 0) != (y < 0), vorige.y != 0 else { continue }
      var lo = vorige.x, hi = t, flo = vorige.y
      for _ in 0..<80 {
        let mid = (lo + hi) / 2, fm = f(mid)
        if (fm < 0) == (flo < 0) { lo = mid; flo = fm } else { hi = mid }
      }
      let w = (lo + hi) / 2
      if abs(f(w)) < 1e-7 * max(1, abs(w)) { r.append(w) }
      if r.count >= 6 { break }
    }
    // Een nulpunt dat precies op een rasterpunt valt, telt anders twee keer.
    return r.reduce(into: [Double]()) { lijst, v in if !lijst.contains(where: { abs($0 - v) < 1e-6 }) { lijst.append(v) } }
  }

  // MARK: getallen

  static func klein(_ v: Double) -> Bool { abs(v) < 1e-9 }
  static func gelijk(_ a: Double, _ b: Double) -> Bool { abs(a - b) <= 1e-9 * max(1, abs(a), abs(b)) }

  /// Een getal zoals een mens het schrijft: 5, 2,5 (komma in het Nederlands en Duits), 1/3 ≈ 0,3333. Een breuk alleen als
  /// de som zelf breuken had (breuk) of als de decimalen niet ophouden: 0,1 + 0,2 is 0,3, niet 3/10.
  static func getal(_ v: Double, breuk: Bool = false) -> String {
    guard v.isFinite else { return v.isNaN ? "?" : (v > 0 ? "∞" : "−∞") }
    let r = v.rounded()
    if abs(v - r) < 1e-9 * max(1, abs(v)) { return tekst(r) }
    let d = tekst(v)
    let lang = d.split(whereSeparator: { $0 == "," || $0 == "." }).last.map { $0.count > 4 } ?? false
    if breuk || lang {
      for n in 2...1000 {
        let t = v * Double(n), tr = t.rounded()
        if abs(t - tr) < 1e-9 * max(1, abs(t)) { return "\(tekst(tr))/\(n) \(lang ? "≈" : "=") \(d)" }
      }
    }
    return d
  }
  private static func tekst(_ v: Double) -> String {
    let f = NumberFormatter()
    f.locale = MeloTaal.nu.locale
    f.numberStyle = .decimal
    f.usesGroupingSeparator = abs(v) >= 10_000
    f.maximumSignificantDigits = 10
    f.usesSignificantDigits = true
    return (f.string(from: NSNumber(value: v == 0 ? 0 : v)) ?? String(v)).replacingOccurrences(of: "-", with: "−")
  }
  /// "3x", "−x", "x" voor b·x.
  private static func term(_ b: Double, _ x: String) -> String {
    gelijk(b, 1) ? x : gelijk(b, -1) ? "−" + x : getal(b) + x
  }
  /// " + 5x " of " − 5x " (leeg bij 0).
  private static func plus(_ b: Double, _ x: String) -> String {
    if klein(b) { return " " }
    let t = x.isEmpty ? getal(abs(b)) : term(abs(b), x)
    return (b < 0 ? " − " : " + ") + t + " "
  }

  // MARK: ontleden

  /// Andere tekens en woorden naar één schrijfwijze.
  static func normaal(_ s: String) -> String {
    var t = s.lowercased()
    for (a, b) in [("×", "*"), ("·", "*"), ("∙", "*"), ("⋅", "*"), ("÷", "/"), ("−", "-"), ("–", "-"), ("**", "^"), ("==", "="),
                   ("gedeeld door", "/"), ("divided by", "/"), ("geteilt durch", "/"), (" keer ", "*"), (" maal ", "*"),
                   (" times ", "*"), (" mal ", "*"), (" plus ", "+"), (" min ", "-"), (" minus ", "-"), ("% van", "%*"), ("% of", "%*"), ("% von", "%*"), ("procent van", "%*"),
                   ("wortel", "sqrt"), ("√", "sqrt"), ("π", "pi"), ("\\cdot", "*"), ("\\times", "*"), ("\\div", "/"),
                   ("\\sqrt", "sqrt"), ("\\pi", "pi"), ("\\left", ""), ("\\right", ""), ("$", "")] {
      t = t.replacingOccurrences(of: a, with: b)
    }
    // \frac{a}{b} → (a)/(b)
    t = t.replacingOccurrences(of: #"\\frac\{([^{}]*)\}\{([^{}]*)\}"#, with: "($1)/($2)", options: .regularExpression)
    t = t.replacingOccurrences(of: "{", with: "(").replacingOccurrences(of: "}", with: ")")
    // "12 : 4" is delen (zo schrijven ze het op school).
    t = t.replacingOccurrences(of: #"(?<=[\d)a-z])\s*:\s*(?=[\d(a-z])"#, with: "/", options: .regularExpression)
    return t
  }

  /// Een ontlede som: de functie en de namen van de onbekenden.
  struct Uitdrukking { let f: (Double) -> Double; let namen: Set<String> }

  struct Ontleder {
    enum Teken: Equatable { case getal(Double), naam(String), op(Character) }
    private var tekens: [Teken] = []
    private var i = 0
    private var namen = Set<String>()
    static let functies: [String: @Sendable (Double) -> Double] = [
      "sqrt": { $0.squareRoot() }, "sin": { sin($0) }, "cos": { cos($0) }, "tan": { tan($0) }, "asin": { asin($0) },
      "acos": { acos($0) }, "atan": { atan($0) }, "log": { log10($0) }, "ln": { log($0) }, "abs": { abs($0) }, "exp": { exp($0) },
    ]

    init(_ s: String) throws { tekens = try Self.tekens(s) }
    static let boven: [Character: Character] = ["⁰": "0", "¹": "1", "²": "2", "³": "3", "⁴": "4", "⁵": "5", "⁶": "6", "⁷": "7", "⁸": "8", "⁹": "9", "⁻": "-"]
    static func ontleed(_ s: String) throws -> Uitdrukking { var o = try Ontleder(s); return try o.ontleed() }

    mutating func ontleed() throws -> Uitdrukking {
      guard !tekens.isEmpty else { throw Fout(reden: rekenTekst("lege som", "empty sum", "leere Rechnung")) }
      let f = try som()
      guard i == tekens.count else { throw Fout(reden: rekenTekst("ik snap het teken bij \(beschrijf(tekens[i]))", "I don’t understand the sign at \(beschrijf(tekens[i]))", "ich verstehe das Zeichen bei \(beschrijf(tekens[i])) nicht")) }
      return Uitdrukking(f: f, namen: namen)
    }

    private func beschrijf(_ t: Teken) -> String {
      switch t { case .getal(let v): getal(v); case .naam(let n): n; case .op(let c): String(c) }
    }

    static func tekens(_ s: String) throws -> [Teken] {
      var r: [Teken] = []
      let c = Array(s)
      var i = 0
      while i < c.count {
        let ch = c[i]
        if ch.isWhitespace { i += 1; continue }
        // Alleen 0-9: "²" en "½" tellen in Swift ook als cijfer.
        if (ch.isASCII && ch.isNumber) || ch == "." || ch == "," {
          var j = i
          while j < c.count, (c[j].isASCII && c[j].isNumber) || ((c[j] == "." || c[j] == ",") && j + 1 < c.count && c[j + 1].isASCII && c[j + 1].isNumber) { j += 1 }
          let ruw = String(c[i..<j])
          guard !ruw.isEmpty, let v = Self.leesGetal(ruw) else { throw Fout(reden: rekenTekst("vreemd getal \"\(ch)\"", "odd number \"\(ch)\"", "seltsame Zahl \"\(ch)\"")) }
          r.append(.getal(v)); i = j; continue
        }
        if ch.isLetter && ch.isASCII {
          var j = i
          while j < c.count, c[j].isLetter, c[j].isASCII { j += 1 }
          var woord = Substring(String(c[i..<j]))
          // "3xsin" kan niet, maar "pix" of "2ab" wel: bekende namen eerst, anders letter voor letter.
          while !woord.isEmpty {
            if let n = (functies.keys.map { $0 } + ["pi"]).sorted(by: { $0.count > $1.count }).first(where: { woord.hasPrefix($0) }) {
              r.append(.naam(n)); woord = woord.dropFirst(n.count)
            } else {
              r.append(.naam(String(woord.first!))); woord = woord.dropFirst()
            }
          }
          i = j; continue
        }
        // Exponenten als ², ³, ¹⁰ of ⁻¹ (zo zet Beeld.swift ze terug).
        if let _ = Self.boven[ch] {
          var j = i, e = ""
          while j < c.count, let d = Self.boven[c[j]] { e.append(d); j += 1 }
          guard let v = Double(e) else { throw Fout(reden: rekenTekst("vreemde exponent", "odd exponent", "seltsamer Exponent")) }
          r += [.op("^"), .getal(v)]; i = j; continue
        }
        switch ch {
        case "+", "-", "*", "/", "^", "(", ")", "!", "%", "°", "|": r.append(.op(ch))
        case "[": r.append(.op("("))
        case "]": r.append(.op(")"))
        default: throw Fout(reden: rekenTekst("onbekend teken \"\(ch)\"", "unknown sign \"\(ch)\"", "unbekanntes Zeichen \"\(ch)\""))
        }
        i += 1
      }
      return r
    }

    /// 2,5 en 2.5 zijn 2,5; 1.000.000 en 1,000,000 (groepjes van drie) zijn een miljoen.
    static func leesGetal(_ s: String) -> Double? {
      let punten = s.filter { $0 == "." }.count, kommas = s.filter { $0 == "," }.count
      var t = s
      if punten > 0 && kommas > 0 {
        let decimaal: Character = s.lastIndex(of: ",")! > s.lastIndex(of: ".")! ? "," : "."
        t = String(s.filter { $0 != (decimaal == "," ? "." : ",") }).replacingOccurrences(of: String(decimaal), with: ".")
      } else if kommas > 0 || punten > 0 {
        let teken: Character = kommas > 0 ? "," : "."
        let groepen = s.split(separator: teken, omittingEmptySubsequences: false)
        let duizend = groepen.count >= 2 && groepen.first!.count <= 3 && groepen.dropFirst().allSatisfy { $0.count == 3 } && (groepen.count > 2 || (teken == "," && MeloRekenTaal.engels))
        t = duizend ? groepen.joined() : (groepen.count == 2 ? groepen.joined(separator: ".") : "")
      }
      return Double(t)
    }

    private func kijk() -> Teken? { i < tekens.count ? tekens[i] : nil }
    private mutating func neem(_ c: Character) -> Bool { if kijk() == .op(c) { i += 1; return true }; return false }

    private mutating func som() throws -> (Double) -> Double {
      var f = try product()
      while true {
        if neem("+") { let a = f, b = try product(); f = { a($0) + b($0) } }
        else if neem("-") { let a = f, b = try product(); f = { a($0) - b($0) } }
        else { return f }
      }
    }

    /// Ook zonder teken vermenigvuldigen: 3x, 2(x + 1), x(x − 1), 2pi.
    private mutating func product() throws -> (Double) -> Double {
      var f = try teken()
      while true {
        if neem("*") { let a = f, b = try teken(); f = { a($0) * b($0) } }
        else if neem("/") { let a = f, b = try teken(); f = { a($0) / b($0) } }
        else if let t = kijk(), Self.begint(t) { let a = f, b = try macht(); f = { a($0) * b($0) } }
        else { return f }
      }
    }
    private static func begint(_ t: Teken) -> Bool {
      switch t { case .getal, .naam: true; case .op(let c): c == "(" }
    }

    private mutating func teken() throws -> (Double) -> Double {
      if neem("-") { let a = try teken(); return { -a($0) } }
      if neem("+") { return try teken() }
      return try macht()
    }

    /// Macht van rechts naar links: 2^3^2 = 2^9. −2^2 = −4 (via teken()).
    private mutating func macht() throws -> (Double) -> Double {
      let grond = try achter()
      guard neem("^") else { return grond }
      let exp = try teken()
      return { pow(grond($0), exp($0)) }
    }

    private mutating func achter() throws -> (Double) -> Double {
      var f = try basis()
      while true {
        if neem("!") {
          let a = f
          f = { v in
            let n = a(v)
            guard n >= 0, n <= 170, n == n.rounded() else { return .nan }
            return n < 2 ? 1 : (2...Int(n)).reduce(1.0) { $0 * Double($1) }
          }
        } else if neem("%") { let a = f; f = { a($0) / 100 } }
        else if neem("°") { let a = f; f = { a($0) * .pi / 180 } }
        else { return f }
      }
    }

    private mutating func basis() throws -> (Double) -> Double {
      guard let t = kijk() else { throw Fout(reden: rekenTekst("de som houdt te vroeg op", "the sum ends too early", "die Rechnung hört zu früh auf")) }
      i += 1
      switch t {
      case .getal(let v): return { _ in v }
      case .op("("):
        let f = try som()
        guard neem(")") else { throw Fout(reden: rekenTekst("een haakje sluiten ontbreekt", "a closing bracket is missing", "eine schließende Klammer fehlt")) }
        return f
      case .op("|"):
        let f = try som()
        guard neem("|") else { throw Fout(reden: rekenTekst("een | ontbreekt", "a | is missing", "ein | fehlt")) }
        return { abs(f($0)) }
      case .naam("pi"): return { _ in .pi }
      case .naam(let n):
        if let fn = Self.functies[n] {
          // sin 30°, sin(30°), sqrt 16, sqrt(16): met of zonder haakjes.
          let arg = kijk() == .op("(") ? try basis() : try macht()
          return { fn(arg($0)) }
        }
        namen.insert(n)
        return { $0 }
      case .op(let c): throw Fout(reden: rekenTekst("ik snap het teken \"\(c)\"", "I don’t understand the sign \"\(c)\"", "ich verstehe das Zeichen \"\(c)\" nicht"))
      }
    }
  }
}

/// Schrijft de taal 1.5 met een punt (Engels, Japans, Chinees, Koreaans)? Dan is 1,000 duizend; in het Nederlands en Duits
/// is dat 1,0.
enum MeloRekenTaal {
  static var engels: Bool { !MeloTaal.nu.decimaleKomma }
}

/// De vraag waar Melo nu op antwoordt (met wat er in een afbeelding stond). De tool reken kijkt ernaar: zonder getal in de
/// vraag valt er niets te rekenen, wat het model ook als som invult (22 okt: "kan je een presentatie maken?" kreeg een som).
final class RekenVraag: @unchecked Sendable {
  private let slot = NSLock()
  private var t = ""
  var tekst: String {
    get { slot.lock(); defer { slot.unlock() }; return t }
    set { slot.lock(); t = newValue; slot.unlock() }
  }
}

extension Rekenen {
  /// Staat er iets in om mee te rekenen: een cijfer, een exponent, π of √?
  static func heeftGetal(_ t: String) -> Bool {
    t.contains { ($0.isASCII && $0.isNumber) || Ontleder.boven[$0] != nil || "π√½¼¾".contains($0) }
  }

  /// Vraagt iemand om een uitkomst: een som met tekens, of woorden als hoeveel, reken, verdeel, totaal? "Mag de verhuurder
  /// € 600 van mijn borg van € 1.500 houden?" heeft getallen maar vraagt niets uit te rekenen: de AI van Apple maakte er
  /// 1500 − 600 van (toets moeilijke vragen, 28 okt).
  static let rekenWoord = try! NSRegularExpression(pattern: #"\d\s*[-+*/×÷:^=x]\s*[\d(x]|[=√%²³^]|\b(hoeveel|hoe (lang|veel|groot)|how (many|much|long|big|far)|reken\w*|bereken\w*|calculat\w*|solve|los\b.*\bop|oplos\w*|totaal|total|gemiddeld\w*|average|procent|percent|verdeel\w*|split|divide|delen|keer|maal|times|plus|min|minus|wortel|kwadraat|square|vergelijking|equation|per|ieder|elk\w*|each|kost\w*|costs?|betal\w*|pay|wat is|what is|what's|wieviel|rechne\w*|kostet|summe)\b"#, options: [.caseInsensitive])
  static func vraagtRekenen(_ t: String) -> Bool { rekenWoord.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }

  /// De instructies met de tool reken erbij.
  static func instructies(_ i: String) -> String {
    i + rekenTekst(
      " Reken nooit zelf: moet er iets uitgerekend of opgelost worden, ook uit een afbeelding, gebruik dan de tool reken en neem de uitkomst en de stappen precies over. Staat de uitkomst al in de vraag of de afbeelding (zoals een totaal op een bon), reken dan niet.",
      " Never calculate yourself: if something must be calculated or solved, also from an image, use the tool reken and copy its result and steps exactly. If the result is already in the question or the image (like a total on a receipt), don't calculate.",
      " Rechne nie selbst: Muss etwas ausgerechnet oder gelöst werden, auch aus einem Bild, nutze das Werkzeug reken und übernimm Ergebnis und Schritte genau. Steht das Ergebnis schon in der Frage oder im Bild (wie eine Summe auf einem Kassenzettel), rechne nicht.")
  }
}

/// De tool voor de AI van Apple: het model schrijft de som, de app rekent.
struct RekenTool: Tool {
  let name = "reken"
  let description = rekenTekst(
    "Rekent een som precies uit of lost een vergelijking met één onbekende op. Gebruik dit voor elke berekening, ook een makkelijke; reken nooit zelf.",
    "Calculates a sum exactly or solves an equation with one unknown. Use it for every calculation, even an easy one; never calculate yourself.",
    "Rechnet eine Rechnung genau aus oder löst eine Gleichung mit einer Unbekannten. Nutze das für jede Rechnung, auch eine leichte; rechne nie selbst.")

  @Generable struct Arguments {
    // Geen voorbeelden hier: het kleine model nam ze letterlijk over ("(3 + 4)^2" bij de vraag 3x + 7 = 22, proef 22 okt).
    @Guide(description: "De som of vergelijking uit de vraag of de afbeelding, precies overgenomen als formule, met * voor keer en ^ voor een macht")
    var som: String
  }

  /// De vraag van de gebruiker (Melo voor Mac zet hem); nil = alleen naar de som kijken.
  var vraag: RekenVraag? = nil

  func call(arguments: Arguments) async throws -> String {
    let geenSom = rekenTekst("Hier valt niets uit te rekenen. Beantwoord de vraag van de gebruiker zelf en zeg niets over sommen of rekenen.",
                             "There is nothing to calculate here. Answer the user's question yourself and say nothing about sums or maths.",
                             "Hier gibt es nichts auszurechnen. Beantworte die Frage des Nutzers selbst und sag nichts über Rechnungen.")
    guard Rekenen.heeftGetal(arguments.som), vraag.map({ Rekenen.heeftGetal($0.tekst) && Rekenen.vraagtRekenen($0.tekst) }) ?? true else { return geenSom }
    let uit = Rekenen.reken(arguments.som)
    if uit.hasPrefix(rekenTekst("Dat kon ik niet", "I couldn’t", "Das konnte ich nicht")) { return uit + " " + geenSom }
    return rekenTekst("De app rekende dit uit (het klopt):\n", "The app calculated this (it is correct):\n", "Die App hat das ausgerechnet (es stimmt):\n")
      + uit
      // "de laatste vetgedrukt" schreef het model letterlijk als "\text{(vetgedrukt)}" (proef 22 okt): dus de tekens zelf.
      + rekenTekst("\nNeem deze regels zo onder elkaar over in je antwoord, met ** om de laatste regel, en beantwoord daarna in één zin de vraag. Zeg niet dat de app het uitrekende.",
                   "\nCopy these lines one below the other into your answer, with ** around the last line, then answer the question in one sentence. Don't say the app calculated it.",
                   "\nÜbernimm diese Zeilen so untereinander in deine Antwort, mit ** um die letzte Zeile, und beantworte danach die Frage in einem Satz. Sag nicht, dass die App es ausgerechnet hat.")
  }
}
