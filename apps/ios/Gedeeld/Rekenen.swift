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
  /// De laatste uitkomst van de tool reken: gooit de nacontrole het antwoord weg (het model nam de toolregels over), dan
  /// toont de chat deze uitkomst (harnas 4 nov). Alleen binnen een minuut.
  nonisolated(unsafe) static var laatste: (uit: String, op: Date)?
  static func uitkomstVoorNu(_ nu: Date = Date()) -> String? {
    guard let l = laatste, nu.timeIntervalSince(l.op) < 60, let regel = l.uit.split(separator: "\n").last else { return nil }
    return "**" + regel.trimmingCharacters(in: .whitespaces) + "**"
  }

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
    // "hoevel is 86 x 33": een tikfout in de vraag ervoor is geen onbekende (grote toets 5 nov).
    t = t.replacingOccurrences(of: #"^\s*ho+e?ve+l\s+(?:is|bedraagt)\s+"#, with: "", options: .regularExpression)
    for (a, b) in [("×", "*"), ("·", "*"), ("∙", "*"), ("⋅", "*"), ("÷", "/"), ("−", "-"), ("–", "-"), ("**", "^"), ("==", "="),
                   ("gedeeld door", "/"), ("divided by", "/"), ("geteilt durch", "/"), (" keer ", "*"), (" maal ", "*"),
                   // " - " met spaties: een min zonder spaties leest de somkaart als datum of nummer (grote toets 5 nov: "wat is
                   // 69 min 67" werd geen som).
                   (" times ", "*"), (" mal ", "*"), (" plus ", "+"), (" min ", " - "), (" minus ", " - "), ("% van", "%*"), ("% of", "%*"), ("% von", "%*"), ("procent van", "%*"),
                   ("wortel", "sqrt"), ("√", "sqrt"), ("π", "pi"), ("\\cdot", "*"), ("\\times", "*"), ("\\div", "/"),
                   ("\\sqrt", "sqrt"), ("\\pi", "pi"), ("\\left", ""), ("\\right", ""), ("$", "")] {
      t = t.replacingOccurrences(of: a, with: b)
    }
    // \frac{a}{b} → (a)/(b)
    t = t.replacingOccurrences(of: #"\\frac\{([^{}]*)\}\{([^{}]*)\}"#, with: "($1)/($2)", options: .regularExpression)
    t = t.replacingOccurrences(of: "{", with: "(").replacingOccurrences(of: "}", with: ")")
    // "17 x 23" is keer (harnas 4 nov: dat ging naar het model en kwam terug als "Daar kan ik nu niet goed op antwoorden").
    // Alleen tussen twee getallen: "3x + 7 = 22" blijft een onbekende.
    t = t.replacingOccurrences(of: #"(?<=\d)\s*x\s*(?=\d)"#, with: "*", options: .regularExpression)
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
        // "1.500" is in het Nederlands en Duits 1500, niet 1,5 (grote toets 5 nov: "10% fooi op € 1.500" gaf € 0,15).
        let duizend = groepen.count >= 2 && groepen.first!.count <= 3 && groepen.dropFirst().allSatisfy { $0.count == 3 }
          && (groepen.count > 2 || (teken == "," && MeloRekenTaal.engels) || (teken == "." && !MeloRekenTaal.engels))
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

  /// Een vraag met getallen die om een uitkomst vraagt: een aanwijzing per vraag, want de vaste regel alleen hielp niet (29 okt,
  /// review: "2.800 netto, huur 1.150, hoeveel houd ik per week over?" gaf "1.650 per week", zonder de tool reken).
  static let echteSom = try! NSRegularExpression(pattern: #"\b(hoeveel|how (much|many)|wieviel\w*|reken\w*|bereken\w*|calculat\w*|totaal|total|gemiddeld\w*|average|procent|percent|verdeel\w*|split|per (week|maand|jaar|dag|uur|persoon|stuk)|a (week|month|year)|pro (Woche|Monat|Jahr))\b|%"#, options: [.caseInsensitive])
  /// Met Melo Cloud geen tool reken (2 dec); de app zet dit bij het starten.
  nonisolated(unsafe) static var zonderTools = false
  static func aanwijzing(_ t: String) -> String? {
    // Een stelsel, afgeleide, integraal of vereenvoudiging: de app rekent het zelf uit (Wiskundig, onderaan, 10 nov).
    if let w = Wiskundig.aanwijzing(t) { return w }
    guard heeftGetal(t), echteSom.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil else { return nil }
    // Met Melo Cloud is er geen tool reken (2 dec, review): dan zorgvuldig zelf, met dezelfde vuistregels.
    if zonderTools {
      return rekenTekst("(Aanwijzing voor Melo: reken de hele som zorgvuldig stap voor stap uit en controleer de uitkomst. Een maand is 4,33 weken, een jaar 12 maanden.)",
                        "(Note for Melo: work out the whole sum carefully step by step and check the result. A month is 4.33 weeks, a year 12 months.)",
                        "(Hinweis für Melo: Rechne die ganze Rechnung sorgfältig Schritt für Schritt aus und prüfe das Ergebnis. Ein Monat sind 4,33 Wochen, ein Jahr 12 Monate.)")
    }
    return rekenTekst("(Aanwijzing voor Melo: reken dit uit met de tool reken, met de hele som, zoals (3000 - 1200) / 4.33 voor per week uit per maand. Een maand is 4,33 weken, een jaar 12 maanden.)",
                      "(Note for Melo: calculate this with the tool reken, with the whole sum, like (3000 - 1200) / 4.33 for per week from per month. A month is 4.33 weeks, a year 12 months.)",
                      "(Hinweis für Melo: Rechne das mit dem Tool reken aus, mit der ganzen Rechnung, etwa (3000 - 1200) / 4.33 für pro Woche aus pro Monat. Ein Monat sind 4,33 Wochen, ein Jahr 12 Monate.)")
  }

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
    Rekenen.laatste = (uit, Date())
    return rekenTekst("De app rekende dit uit (het klopt):\n", "The app calculated this (it is correct):\n", "Die App hat das ausgerechnet (es stimmt):\n")
      + uit
      // "de laatste vetgedrukt" schreef het model letterlijk als "\text{(vetgedrukt)}" (proef 22 okt): dus de tekens zelf.
      + rekenTekst("\nNeem deze regels zo onder elkaar over in je antwoord, met ** om de laatste regel, en beantwoord daarna in één zin de vraag. Zeg niet dat de app het uitrekende.",
                   "\nCopy these lines one below the other into your answer, with ** around the last line, then answer the question in one sentence. Don't say the app calculated it.",
                   "\nÜbernimm diese Zeilen so untereinander in deine Antwort, mit ** um die letzte Zeile, und beantworte danach die Frage in einem Satz. Sag nicht, dass die App es ausgerechnet hat.")
  }
}

extension Rekenen {
  // MARK: wat de app zelf uitrekent, voor elk model

  // Review 30 okt: "verdeel € 84,60 over 6" en "15 % Trinkgeld auf 64,20 €" deden Apple 0 van 3 keer goed ("De som is 84,60",
  // "Ich verstehe, dass du Hilfe brauchst"), Gemma 3 van 3: die hulpjes zaten alleen in de route van het kleine model
  // (App/KleinModel.swift). Nu staan ze hier, en zet Chat.stuur het antwoord meteen neer, zonder model.

  // Ook "€ 2.775,00", "Verdeeel" en "euros" (grote toets 5 nov: dat ging allemaal naar het model).
  nonisolated static let geldBedrag = #"(\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{1,2})?|\d{1,6}(?:[.,]\d{1,2})?)"#
  nonisolated static let verdeelVraag = try! NSRegularExpression(pattern: #"(?:verde+l|deel|split|teile?)\s+(?:€\s?)?"# + geldBedrag + #"\s*(?:euros?|eur|€)?\s+(?:over|door|onder|between|among|by|durch|auf|unter)\s+(\d{1,2})(?!\d)"#, options: [.caseInsensitive])
  /// "als we € 177,37 verdelen over 6 personen", "How much is €494.26 split between 2 people?": het bedrag eerst.
  nonisolated static let verdeelAchter = try! NSRegularExpression(pattern: #"(?:€\s?)?"# + geldBedrag + #"\s*(?:euros?|eur|€)?\s+(?:verdelen|delen|split|splitten|teilen|aufteilen)\s+(?:over|door|onder|tussen|between|among|by|durch|auf|unter)\s+(\d{1,2})(?!\d)"#, options: [.caseInsensitive])
  /// "We zijn met 7 en de rekening is € 590,90. Wat betaalt ieder?": met hoeveel, de rekening, en een vraag naar ieders deel.
  nonisolated static let verdeelGroep = try! NSRegularExpression(pattern: #"(?:we zijn met|we are|there are|wir sind)\s+(?:z['’]n\s+|zu\s+)?(\d{1,2})\b[^.?!\d]{0,40}?(?:rekening|bill|rechnung)\s+(?:is|was|ist|of|van|von|komt op|beträgt)\s+(?:€\s?)?"# + geldBedrag + #"\s*(?:euros?|eur|€)?[.,]?\s+.{0,30}?(?:ieder|elk|iedereen|per persoon|each|per person|jeder|pro person)"#, options: [.caseInsensitive])
  /// Een geldbedrag: een punt of komma met precies drie cijfers erachter is een duizendtal (geld heeft twee decimalen).
  nonisolated static func geld(_ s: String) -> Double? {
    let punt = s.contains("."), komma = s.contains(",")
    if punt && komma {
      let decimaal: Character = s.lastIndex(of: ",")! > s.lastIndex(of: ".")! ? "," : "."
      return Double(s.filter { $0 != (decimaal == "," ? "." : ",") }.replacingOccurrences(of: String(decimaal), with: "."))
    }
    guard punt || komma else { return Double(s) }
    let delen = s.split(separator: punt ? "." : ",", omittingEmptySubsequences: false)
    if delen.count > 2 || delen.last!.count == 3 { return Double(delen.joined()) }
    return Double(delen.joined(separator: "."))
  }
  nonisolated static func verdeelDelen(_ vraag: String) -> (bedrag: Double, n: Int)? {
    let r = NSRange(vraag.startIndex..., in: vraag)
    for (re, b, n) in [(verdeelVraag, 1, 2), (verdeelAchter, 1, 2), (verdeelGroep, 2, 1)] {
      guard let m = re.firstMatch(in: vraag, range: r), let br = Range(m.range(at: b), in: vraag), let nr = Range(m.range(at: n), in: vraag),
            let bedrag = geld(String(vraag[br])), let aantal = Int(vraag[nr]) else { continue }
      return (bedrag, aantal)
    }
    return nil
  }
  nonisolated static func verdeel(_ vraag: String) -> String? {
    guard let (bedrag, n) = verdeelDelen(vraag), n >= 2 else { return nil }
    let centen = Int((bedrag * 100).rounded()), per = centen / n, rest = centen % n
    // Met duizendtallen: "€ 3.227,37" (grote toets 5 nov).
    func euro(_ c: Int) -> String {
      let en = MeloTaal.nu.rawValue == "en"
      var heel = String(c / 100), groepen: [String] = []
      while heel.count > 3 { groepen.insert(String(heel.suffix(3)), at: 0); heel.removeLast(3) }
      groepen.insert(heel, at: 0)
      return en ? "€" + groepen.joined(separator: ",") + String(format: ".%02d", c % 100) : "€ " + groepen.joined(separator: ".") + String(format: ",%02d", c % 100)
    }
    if rest == 0 { return L("\(euro(centen)) over \(n) personen: **\(euro(per))** per persoon.", "\(euro(centen)) split \(n) ways: **\(euro(per))** each.", "\(euro(centen)) für \(n) Personen: **\(euro(per))** pro Person.") }
    return L("\(euro(centen)) over \(n) personen: **\(euro(per + 1))** per persoon. Precies: \(rest) × \(euro(per + 1)) en \(n - rest) × \(euro(per)).",
             "\(euro(centen)) split \(n) ways: **\(euro(per + 1))** each. Exactly: \(rest) × \(euro(per + 1)) and \(n - rest) × \(euro(per)).",
             "\(euro(centen)) für \(n) Personen: **\(euro(per + 1))** pro Person. Genau: \(rest) × \(euro(per + 1)) und \(n - rest) × \(euro(per)).")
  }

  /// De uitkomst van Rekenen als antwoord: de som met de uitkomst vet, bij geld op centen. Nil als het niet lukte.
  nonisolated static func antwoord(_ uit: String, vraag: String) -> String? {
    guard !uit.hasPrefix(L("Dat kon ik niet", "I couldn’t", "Das konnte ich nicht")), let laatst = uit.components(separatedBy: "\n").last,
          let r = laatst.range(of: " = ", options: .backwards) else { return nil }
    var links = String(laatst[..<r.lowerBound]), rechts = String(laatst[r.upperBound...])
    if let b = rechts.range(of: "≈ ") { rechts = String(rechts[b.upperBound...]) }
    if links.contains(" = "), let l = links.range(of: " = ") { links = String(links[..<l.lowerBound]) }
    if vraag.range(of: #"euro|€|\beur\b"#, options: [.regularExpression, .caseInsensitive]) != nil, let w = Double(rechts.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")) {
      let c = Int((w * 100).rounded())
      rechts = MeloTaal.nu.rawValue == "en" ? String(format: "€%d.%02d", c / 100, abs(c % 100)) : String(format: "€ %d,%02d", c / 100, abs(c % 100))
    }
    return links + " = **" + rechts + "**"
  }

  /// "15% van 240", "15 % fooi op 84,60", "15 % Trinkgeld auf 64,20 €" als som voor `reken`: "15% van 84,60". Nil als het er
  /// niet in staat. Het model liet het procentteken weg ("15 * 240"); dit leest de app zelf.
  nonisolated static func procentSom(_ vraag: String) -> String? {
    // Het hele bedrag, ook 2.369,23 en 2,303.20 (grote toets 5 nov: "auf 2.369,23 €" werd 2.369).
    // Ook "12 procent fooi op € 116,93" (grote toets 5 nov), en "15% tip on a 64 dollar bill" (iPhone 5 nov: een lidwoord en $).
    guard let r = vraag.range(of: #"\d+([.,]\d+)?\s*(?:%|procent|percent|prozent)\s*(\p{L}+\s+)?(van|of|von|op|on|auf|over)\s*((a|an|the|een|de|het|den|die|das|einen?)\s+)?[€$]?\s*\d(?:[\d.,]*\d)?"#, options: [.regularExpression, .caseInsensitive]) else { return nil }
    return String(vraag[r]).replacingOccurrences(of: "€", with: "").replacingOccurrences(of: "$", with: "")
      .replacingOccurrences(of: #"\s*(?:procent|percent|prozent)"#, with: "%", options: [.regularExpression, .caseInsensitive])
      .replacingOccurrences(of: #"\s(a|an|the|een|de|het|den|die|das|einen?)\s"#, with: " ", options: [.regularExpression, .caseInsensitive])
      .replacingOccurrences(of: #"%\s*(\p{L}+\s+)?(van|of|von|op|on|auf)"#, with: "% van", options: [.regularExpression, .caseInsensitive])
  }

  /// Het antwoord dat de app zelf geeft, zonder model: verdelen of een percentage van een getal. Nil: gewoon naar Melo.
  /// `taal`: de taal van de vraag (Beeld.taal), anders die van de app: "15 % von 64,20" op een Duitse vraag.
  nonisolated static func zelf(_ vraag: String, taal: String? = nil) -> String? {
    if let v = verdeel(vraag) { return v }
    guard let som = procentSom(vraag), let a = antwoord(reken(som), vraag: vraag) else { return nil }
    let van = ["nl": "van", "en": "of", "de": "von"][taal ?? ""] ?? rekenTekst("van", "of", "von")
    return a.replacingOccurrences(of: "% van ", with: "% \(van) ")
  }
}

// MARK: - Wiskunde die het kleine model fout doet (10 nov)

/// Modeltoets 10 nov: Apple zei bij ∫₀² x² dx eerst "8" en daarna 8/3, Gemma schreef bij een stelsel "2x + 14 = 14". De tool
/// reken kent één onbekende en geen integraal of afgeleide. Hier rekent de app een stelsel van twee lineaire vergelijkingen,
/// de afgeleide en de bepaalde integraal van een veelterm, en vereenvoudigen zelf uit; de uitkomst gaat als aanwijzing mee
/// (Rekenen.aanwijzing op de iPhone, Chat.prompt op de Mac). Zelfde patroon als de andere aanwijzingen: het model schrijft,
/// de app zorgt dat de uitkomst klopt. Dit blok is hetzelfde in Gedeeld/Rekenen.swift (iPhone) en Rekenen.swift (Mac).
enum Wiskundig {
  /// De aanwijzing voor het model, of nil als het geen van deze vier soorten vragen is.
  static func aanwijzing(_ vraag: String) -> String? {
    guard let u = uitkomst(vraag) else { return nil }
    return rekenTekst("(Aanwijzing voor Melo: de app heeft dit precies uitgerekend en het klopt: \(u). Gebruik precies deze uitkomst, laat de stappen kort zien en schrijf elke formule tussen $.)",
                      "(Note for Melo: the app calculated this exactly and it is correct: \(u). Use exactly this result, show the steps briefly and write every formula between $.)",
                      "(Hinweis für Melo: Die App hat das genau ausgerechnet und es stimmt: \(u). Nimm genau dieses Ergebnis, zeig die Schritte kurz und schreib jede Formel zwischen $.)")
  }

  static func uitkomst(_ vraag: String) -> String? {
    stelsel(vraag) ?? integraal(vraag) ?? afgeleide(vraag) ?? vereenvoudig(vraag)
  }

  // MARK: stelsel

  /// "x + y = 10 en x − y = 4": twee vergelijkingen met dezelfde twee onbekenden, beide lineair.
  static func stelsel(_ vraag: String) -> String? {
    let t = Rekenen.normaal(vraag.replacingOccurrences(of: ":", with: " ; "))
    let ruimte = NSRange(t.startIndex..., in: t)
    let re = try! NSRegularExpression(pattern: #"((?:[\d.,+\-*/^()\s]|(?<![a-z])[a-z](?![a-z]))+)=((?:[\d.,+\-*/^()\s]|(?<![a-z])[a-z](?![a-z]))+)"#)
    let vgl = re.matches(in: t, range: ruimte).compactMap { m -> (String, String)? in
      guard let l = Range(m.range(at: 1), in: t), let r = Range(m.range(at: 2), in: t) else { return nil }
      let a = t[l].trimmingCharacters(in: .whitespaces), b = t[r].trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: ".,")))
      return a.isEmpty || b.isEmpty ? nil : (a, b)
    }
    guard vgl.count == 2 else { return nil }
    let los = try! NSRegularExpression(pattern: #"(?<![a-z])[a-z](?![a-z])"#)
    func losse(_ s: String) -> [String] { los.matches(in: s, range: NSRange(s.startIndex..., in: s)).compactMap { Range($0.range, in: s).map { String(s[$0]) } } }
    let letters = Set(vgl.flatMap { losse($0.0 + " " + $0.1) })
    guard letters.count == 2 else { return nil }
    let namen = letters.sorted(), u = namen[0], v = namen[1]
    func waarde(_ s: String, _ a: Double, _ b: Double) -> Double? {
      func zet(_ t: String, _ n: String, _ w: Double) -> String { t.replacingOccurrences(of: #"(?<![a-z])"# + n + #"(?![a-z])"#, with: "(\(w))", options: .regularExpression) }
      let met = zet(zet(s, u, a), v, b)
      return (try? Rekenen.Ontleder.ontleed(met))?.f(0)
    }
    var rijen: [(Double, Double, Double)] = []
    for (l, r) in vgl {
      func g(_ a: Double, _ b: Double) -> Double? { guard let x = waarde(l, a, b), let y = waarde(r, a, b) else { return nil }; return x - y }
      guard let c = g(0, 0), let ga = g(1, 0), let gb = g(0, 1), let t1 = g(2, 3), let t2 = g(-1.5, 4) else { return nil }
      let a = ga - c, b = gb - c
      guard Rekenen.gelijk(t1, a * 2 + b * 3 + c), Rekenen.gelijk(t2, a * -1.5 + b * 4 + c) else { return nil } // niet lineair
      rijen.append((a, b, -c))
    }
    let (a1, b1, c1) = rijen[0], (a2, b2, c2) = rijen[1]
    let d = a1 * b2 - a2 * b1
    guard !Rekenen.klein(d) else { return rekenTekst("dit stelsel heeft geen of oneindig veel oplossingen", "this system has no or infinitely many solutions", "dieses System hat keine oder unendlich viele Lösungen") }
    let x = (c1 * b2 - c2 * b1) / d, y = (a1 * c2 - a2 * c1) / d
    return "\(u) = \(Rekenen.getal(x, breuk: true)) " + rekenTekst("en", "and", "und") + " \(v) = \(Rekenen.getal(y, breuk: true))"
  }

  // MARK: veeltermen

  /// De coëfficiënten (c0, c1, …) als f een veelterm is van hooguit graad 6, anders nil. Punten zonder 0, zodat (6x)/(3x) ook kan.
  static func veelterm(_ f: (Double) -> Double) -> [Double]? {
    let xs: [Double] = [2, 3, -1, -2, 4, 5, -3]
    let n = xs.count
    var m = xs.map { x in (0..<n).map { pow(x, Double($0)) } + [f(x)] }
    guard m.allSatisfy({ $0.last!.isFinite }) else { return nil }
    for k in 0..<n { // Gauss met spil
      let p = (k..<n).max { abs(m[$0][k]) < abs(m[$1][k]) }!
      m.swapAt(k, p)
      for r in 0..<n where r != k {
        let q = m[r][k] / m[k][k]
        for c in k...n { m[r][c] -= q * m[k][c] }
      }
    }
    var c = (0..<n).map { m[$0][n] / m[$0][$0] }
    c = c.map { v in
      for q in 1...12 { let r = (v * Double(q)).rounded() / Double(q); if abs(v - r) < 1e-7 { return r } }
      return v
    }
    for t in [0.5, -2.75, 7.25, 1.5] { // klopt hij ook ergens anders?
      let w = c.enumerated().reduce(0) { $0 + $1.element * pow(t, Double($1.offset)) }
      guard abs(w - f(t)) <= 1e-6 * max(1, abs(w)) else { return nil }
    }
    while c.count > 1, Rekenen.klein(c.last!) { c.removeLast() }
    return c
  }

  /// "3x² − 4x + 1" uit (1, −4, 3).
  static func schrijf(_ c: [Double], _ x: String = "x") -> String {
    var delen: [String] = []
    for (k, v) in c.enumerated().reversed() where !Rekenen.klein(v) {
      let a = abs(v), getal = Rekenen.getal(a, breuk: true).components(separatedBy: " ≈").first ?? ""
      let macht = k == 0 ? "" : k == 1 ? x : x + (["²", "³", "⁴", "⁵", "⁶"][k - 2])
      let stuk = k == 0 ? getal : (Rekenen.gelijk(a, 1) ? macht : getal.contains("/") ? "(\(getal))" + macht : getal + macht)
      delen.append(delen.isEmpty ? (v < 0 ? "−" : "") + stuk : (v < 0 ? "− " : "+ ") + stuk)
    }
    return delen.isEmpty ? "0" : delen.joined(separator: " ")
  }

  /// Het stuk achter "van"/"of"/"von" tot het einde of een vraagteken, zonder f(x) = ervoor.
  static func uitdrukking(_ s: Substring) -> String {
    var t = String(s).trimmingCharacters(in: .whitespaces)
    t = t.replacingOccurrences(of: #"^[a-z]\s*\(\s*x\s*\)\s*=\s*"#, with: "", options: .regularExpression)
    t = t.replacingOccurrences(of: #"[?.!]+\s*$"#, with: "", options: .regularExpression)
    return t.trimmingCharacters(in: .whitespaces)
  }

  /// "Wat is de afgeleide van f(x) = 3x² − 4x + 1?" → f'(x) = 6x − 4.
  static func afgeleide(_ vraag: String) -> String? {
    guard let (c, d, naam) = afgeleideDelen(vraag) else { return nil }
    return "\(naam)(x) = \(schrijf(c)), " + rekenTekst("dus", "so", "also") + " \(naam)'(x) = \(schrijf(d))"
  }

  /// De veelterm f, zijn afgeleide f' (coëfficiënten c0, c1, …) en de naam van de functie; nil als het geen afgeleide-vraag
  /// met een veelterm is.
  static func afgeleideDelen(_ vraag: String) -> (f: [Double], d: [Double], naam: String)? {
    let t = Rekenen.normaal(vraag)
    guard let m = t.firstMatch(of: #/(?:afgeleide|derivative|ableitung|differentieer\w*|differentiate)\s+(?:van|of|von)?\s*(.+)$/#) else { return nil }
    // "Differentiate 3x^2 + 4x - 1 with respect to x. Give only the derivative." (iPhone 11 nov: de formule liep door tot
    // het einde, Ontleder gaf op, het model kreeg de vraag zonder uitkomst en de maker kreeg "Gestopt."). De formule houdt op
    // bij het einde van de zin, en "with respect to x" / "naar x" / "nach x" hoort er niet bij.
    var stuk = String(m.output.1)
    if let p = stuk.range(of: #"[.?!;](?:\s|$)"#, options: .regularExpression) { stuk = String(stuk[..<p.lowerBound]) }
    stuk = stuk.replacingOccurrences(of: #"\s*,?\s*(?:with respect to|w\.?r\.?t\.?|ten opzichte van|naar|nach)\s+[a-z]\s*$"#, with: "", options: .regularExpression)
    let e = uitdrukking(Substring(stuk))
    guard let u = try? Rekenen.Ontleder.ontleed(e), u.namen.count <= 1, let c = veelterm(u.f), c.count >= 1 else { return nil }
    let d = c.enumerated().dropFirst().map { Double($0.offset) * $0.element }
    let naam = vraag.firstMatch(of: #/\b([a-zA-Z])\s*\(\s*x\s*\)\s*=/#).map { String($0.output.1) } ?? "f"
    return (c, d.isEmpty ? [0] : d, naam)
  }

  /// Het antwoord zonder model (AppAntwoord.zelf, 11 nov: "kan dit niet eens.."). Op "Differentiate 3x^2 + 4x - 1
  /// with respect to x. Give only the derivative." bleef het model van Apple bezig tot de maker op stop tikte ("Gestopt."),
  /// en de vervolgvraag "Dus wat is X dan?" ook. De app weet de afgeleide precies, dus geeft hem meteen. Ook na zo'n vraag:
  /// "Doe de differentiatie" (de afgeleide) en "Dus wat is x dan?" (x is de variabele; waar f' 0 is).
  /// `taal`: de taal van de vraag; `eerder`: de vorige vragen van de gebruiker, de nieuwste eerst.
  static func zelf(_ vraag: String, taal: String? = nil, eerder: [String] = []) -> String? {
    func tt(_ nl: String, _ en: String, _ de: String) -> String {
      switch taal { case "nl": nl; case "en": en; case "de": de; default: rekenTekst(nl, en, de) }
    }
    func afgeleideZin(_ c: [Double], _ d: [Double], _ n: String) -> String {
      tt("De afgeleide van \(n)(x) = \(schrijf(c)) is **\(n)'(x) = \(schrijf(d))**.",
         "The derivative of \(n)(x) = \(schrijf(c)) is **\(n)'(x) = \(schrijf(d))**.",
         "Die Ableitung von \(n)(x) = \(schrijf(c)) ist **\(n)'(x) = \(schrijf(d))**.")
    }
    if let (c, d, n) = afgeleideDelen(vraag) { return afgeleideZin(c, d, n) }
    let t = vraag.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    guard t.count <= 60, let (c, d, n) = eerder.prefix(4).lazy.compactMap({ afgeleideDelen($0) }).first else { return nil }
    // "Doe de differentiatie", "geef de afgeleide", "and the derivative?": zonder eigen formule, dus die van de vorige vraag.
    if t.range(of: #"\b(?:afgeleide|differentiatie|differentieer\w*|differentiate|derivative|ableitung|ableiten|abgeleitet)\b"#, options: .regularExpression) != nil {
      return afgeleideZin(c, d, n)
    }
    // "Dus wat is X dan?", "what is x?", "was ist x denn?".
    guard t.range(of: #"^(?:dus|en|maar|oké|ok|and|so|but|also|und|aber)?[,.]?\s*(?:wat is|wat wordt|hoeveel is|wat moet|what is|what's|whats|so what is|was ist)\s+(?:dan\s+|then\s+|denn\s+|dann\s+)?x\b(?:\s+(?:dan|then|denn|dann))?\s*(?:dan\s*)?[?.!]*$"#, options: .regularExpression) != nil else { return nil }
    let df = schrijf(d), vast = d.count < 2
    if vast {
      return tt("x is hier de variabele, geen getal dat je kunt uitrekenen. De afgeleide is \(df): die hangt niet van x af, dus er is geen x waar hij anders wordt.",
                "x is the variable here, not a number to solve for. The derivative is \(df): it doesn't depend on x.",
                "x ist hier die Variable, keine Zahl zum Ausrechnen. Die Ableitung ist \(df): Sie hängt nicht von x ab.")
    }
    let uit = Rekenen.los("\(df) = 0", "x") { x in d.enumerated().reduce(0) { $0 + $1.element * pow(x, Double($1.offset)) } }
    // "x = −2/3", niet "x = −2/3 ≈ −0,6666666667" (Mac-toets 11 nov).
    let nul = (uit.split(separator: "\n").last.map { String($0).trimmingCharacters(in: .whitespaces) } ?? "")
      .replacingOccurrences(of: #"\s*≈\s*[−\-]?[\d.,]+"#, with: "", options: .regularExpression)
    return tt("x is hier de variabele: \(n)'(x) = \(df) geldt voor elke x. Bedoel je waar de afgeleide 0 is (daar is \(n) het laagst of het hoogst)? \(df) = 0, dus **\(nul)**.",
              "x is the variable here: \(n)'(x) = \(df) holds for every x. Do you mean where the derivative is 0 (where \(n) is lowest or highest)? \(df) = 0, so **\(nul)**.",
              "x ist hier die Variable: \(n)'(x) = \(df) gilt für jedes x. Meinst du, wo die Ableitung 0 ist (dort ist \(n) am kleinsten oder größten)? \(df) = 0, also **\(nul)**.")
  }

  /// "Wat is de integraal van x² van 0 tot 2?" → ∫₀² x² dx = 8/3 ≈ 2,67 (met de primitieve erbij als het een veelterm is).
  static func integraal(_ vraag: String) -> String? {
    let t = Rekenen.normaal(vraag)
    guard let m = t.firstMatch(of: #/(?:integraal|integral|integrieren|integreer\w*)\s+(?:van|of|von)\s+(.+?)\s+(?:van|from|von|tussen|between|zwischen)\s+(-?[\d.,]+|-?pi)\s+(?:tot|to|bis|en|and|und)\s+(-?[\d.,]+|-?pi)/#),
          let a = getal(String(m.output.2)), let b = getal(String(m.output.3)) else { return nil }
    let e = uitdrukking(m.output.1).replacingOccurrences(of: #"\s*d[a-z]\s*$"#, with: "", options: .regularExpression)
    guard let u = try? Rekenen.Ontleder.ontleed(e), u.namen.count <= 1 else { return nil }
    let w: Double, primitief: String?
    if let c = veelterm(u.f) {
      let p = [0] + c.enumerated().map { $0.element / Double($0.offset + 1) }
      let F = { (x: Double) in p.enumerated().reduce(0) { $0 + $1.element * pow(x, Double($1.offset)) } }
      w = F(b) - F(a); primitief = schrijf(p)
    } else {
      let n = 2000, h = (b - a) / Double(n) // Simpson
      var som = 0.0
      for k in 0...n { let gewicht: Double = k == 0 || k == n ? 1 : (k % 2 == 1 ? 4 : 2); som += gewicht * u.f(a + Double(k) * h) }
      w = som * h / 3
      primitief = nil
      guard w.isFinite else { return nil }
    }
    // 8/3 ≈ 2,67: twee decimalen achter ≈ is genoeg.
    var uit = Rekenen.getal(w, breuk: true).components(separatedBy: " ≈").first ?? ""
    if w != w.rounded() { uit += " ≈ " + Rekenen.getal((w * 100).rounded() / 100) }
    let grenzen = "∫ " + rekenTekst("van", "from", "von") + " \(Rekenen.getal(a)) " + rekenTekst("tot", "to", "bis") + " \(Rekenen.getal(b))"
    return "\(grenzen) " + rekenTekst("van", "of", "von") + " \(e) dx = \(uit)" + (primitief.map { rekenTekst(" (primitieve: ", " (antiderivative: ", " (Stammfunktion: ") + $0 + ")" } ?? "")
  }

  /// "Vereenvoudig (6x)/(3x)" → 2.
  static func vereenvoudig(_ vraag: String) -> String? {
    let t = Rekenen.normaal(vraag)
    guard let m = t.firstMatch(of: #/(?:vereenvoudig\w*|simplify|vereinfach\w*)\s*:?\s*(.+)$/#) else { return nil }
    let e = uitdrukking(m.output.1)
    guard let u = try? Rekenen.Ontleder.ontleed(e), u.namen.count == 1, let c = veelterm(u.f) else { return nil }
    return "\(e) = \(schrijf(c))" + (e.contains("/") ? rekenTekst(" (waar de noemer niet 0 is)", " (where the denominator is not 0)", " (wo der Nenner nicht 0 ist)") : "")
  }

  static func getal(_ s: String) -> Double? {
    if s == "pi" { return .pi }; if s == "-pi" { return -.pi }
    return Double(s.replacingOccurrences(of: ",", with: "."))
  }
}
