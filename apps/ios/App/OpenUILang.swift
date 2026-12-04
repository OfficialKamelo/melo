// OpenUI Lang lezen (2 dec 2026: "https://github.com/thesysdev/openui moet gebruikt worden bij Melo"; gekozen: OpenUI Lang
// met een eigen SwiftUI-renderer, niet hun web-renderer). Het model schrijft waar het past een ```openui-lang-block; dit bestand
// leest dat. De catalogus (MeloUICatalogus.swift) maakt er kaarten van, MeloUIVlak.swift tekent ze.
//
// Gevolgd: thesysdev/openui (MIT), commit 2d9a646f0018, spec/language.md 1.1 en packages/lang-core 1.2.0
// (parser/lexer.ts, statements.ts, expressions.ts, parser.ts: stripFences, stripComments, autoClose, split, de Pratt-parser
// en createStreamParser). Zelfde grammatica, zelfde statement-grenzen (ook de ternary over meerdere regels), zelfde fences
// (1.2), zelfde herstel: een fout haalt het kleinste stuk weg (8.1), een regel zonder `naam =` wordt overgeslagen, lexen faalt nooit.
// Bewust anders (Melo heeft geen state, tools of acties): operatoren, ternary, member en index worden wel geparsed maar niet
// uitgerekend (Waarde.expressie, telt als null); Query/Mutation draaien nooit; @-aanroepen worden nooit uitgevoerd.
// Streng (eigen grenzen): hooguit 16 000 tekens, 12 lagen diep, 24 kinderen per lijst of aanroep, 64 statements.
// Zelfde bestand op de iPhone (App/) en de Mac. Toets: sh toets-openui.sh.
import Foundation

enum OpenUILang {
  static let versie = "OpenUI Lang 1.1, lang-core 1.2.0, thesysdev/openui commit 2d9a646f0018 (MIT)"

  struct Grenzen: Equatable, Sendable {
    var tekens = 16_000
    var diepte = 12
    var kinderen = 24
    var statements = 64
    static let standaard = Grenzen()
  }

  indirect enum Waarde: Equatable, Sendable {
    case tekst(String), getal(Double), waarheid(Bool), niets
    case lijst([Waarde]), object([String: Waarde])
    /// Een aanroep met een hoofdletter: `Kaart("x", [...])`.
    case onderdeel(naam: String, argumenten: [Waarde])
    /// Een naam (`titel`) of state (`$keus`).
    case verwijzing(String)
    /// `@Naam(...)`, de naam zonder @. Wordt nooit uitgevoerd.
    case functie(naam: String, argumenten: [Waarde])
    /// Operatoren, ternary, member en index: geparsed, niet uitgerekend.
    case expressie
  }

  struct Statement: Equatable, Sendable { let naam: String; let waarde: Waarde }
  struct Fout: Equatable, Sendable {
    let code: String
    let statement: String?
    let melding: String
    init(code: String, statement: String?, melding: String) { self.code = code; self.statement = statement; self.melding = melding }
  }

  struct Programma: Equatable, Sendable {
    var statements: [Statement] = []
    var wortel: String? = nil
    var fouten: [Fout] = []
    var onvolledig = false
    func waarde(van naam: String) -> Waarde? { statements.last(where: { $0.naam == naam })?.waarde }
  }

  // MARK: fences (spec 1.2)

  /// Begint deze tekst een statement (`naam =` of `$naam =`, niet `==`)?
  static func begintStatement(_ regel: Substring) -> Bool {
    var i = regel.startIndex
    while i < regel.endIndex, regel[i] == " " || regel[i] == "\t" { i = regel.index(after: i) }
    if i < regel.endIndex, regel[i] == "$" { i = regel.index(after: i) }
    guard i < regel.endIndex, regel[i].isASCII, regel[i].isLetter || regel[i] == "_" else { return false }
    while i < regel.endIndex, regel[i].isASCII, regel[i].isLetter || regel[i].isNumber || regel[i] == "_" { i = regel.index(after: i) }
    while i < regel.endIndex, regel[i] == " " || regel[i] == "\t" { i = regel.index(after: i) }
    guard i < regel.endIndex, regel[i] == "=" else { return false }
    let na = regel.index(after: i)
    return na == regel.endIndex || regel[na] != "="
  }
  static func begintStatement(_ regel: String) -> Bool { begintStatement(regel[...]) }

  /// Een fence-regel: ``` met een tag en de rest van de regel. nil: geen fence.
  private static func fence(_ regel: Substring) -> (tag: String, rest: String)? {
    var s = regel
    while let c = s.first, c == " " || c == "\t" { s = s.dropFirst() }
    guard s.hasPrefix("```") else { return nil }
    s = s.dropFirst(3)
    while let c = s.first, c == " " || c == "\t" { s = s.dropFirst() }
    let tag = s.prefix(while: { $0.isASCII && ($0.isLetter || $0.isNumber || "_.+-".contains($0)) })
    s = s.dropFirst(tag.count)
    var rest = String(s)
    if rest.hasSuffix("\r") { rest.removeLast() }
    return (String(tag), rest.trimmingCharacters(in: CharacterSet(charactersIn: " \t")))
  }

  private static func openerCode(_ tag: String, _ rest: String) -> String? {
    if begintStatement(rest) { return rest }
    if !tag.isEmpty, rest.hasPrefix("="), !rest.hasPrefix("==") { return tag + " " + rest }
    return nil
  }

  private static func scan(_ regel: Substring, _ open: inout Bool, _ diepte: inout Int) {
    var sla = false
    for c in regel {
      if sla { sla = false; continue }
      if open { if c == "\\" { sla = true } else if c == "\"" { open = false } }
      else if c == "\"" { open = true }
      else if c == "(" || c == "[" || c == "{" { diepte += 1 }
      else if (c == ")" || c == "]" || c == "}") && diepte > 0 { diepte -= 1 }
    }
  }

  private static func startProgramma(_ blok: String) -> Bool {
    for regel in blok.split(separator: "\n", omittingEmptySubsequences: false) {
      let t = regel.trimmingCharacters(in: .whitespaces)
      if t.isEmpty || t.hasPrefix("//") || t.hasPrefix("#") { continue }
      return begintStatement(regel)
    }
    return false
  }

  /// De delen van een antwoord: tekst buiten de fences en de blokken erin (spec 1.2). Een blok `openui-js` wordt overgeslagen.
  struct Fences {
    var buiten: [(regel: Int, tekst: String)] = []
    var blokken: [(regel: Int, code: String, tag: String)] = []
  }
  static func fences(_ invoer: String) -> Fences {
    let invoer = invoer.replacingOccurrences(of: "\r\n", with: "\n")   // in Swift is \r\n één Character
    var uit = Fences()
    var body: [String]? = nil, bodyRegel = 0, bodyTag = "", script = false
    var open = false, diepte = 0
    let regels = invoer.split(separator: "\n", omittingEmptySubsequences: false)
    for (n, regel) in regels.enumerated() {
      let f = open ? nil : fence(regel)
      guard let f else {
        if script { continue }
        if body != nil { body!.append(String(regel)) } else { uit.buiten.append((n, String(regel))) }
        if open || diepte > 0 || body != nil || begintStatement(regel) { scan(regel, &open, &diepte) }
        continue
      }
      diepte = 0
      if let b = body {
        if !script { uit.blokken.append((bodyRegel, b.joined(separator: "\n"), bodyTag)) }
        body = nil; script = false
        continue
      }
      if f.rest.contains("```") { uit.buiten.append((n, String(regel))); continue }   // inline code in proza
      let code = openerCode(f.tag, f.rest)
      script = f.tag.lowercased() == "openui-js"
      body = code.map { [$0] } ?? []
      bodyRegel = n
      bodyTag = f.tag.lowercased()
    }
    if let b = body, !script { uit.blokken.append((bodyRegel, b.joined(separator: "\n"), bodyTag)) }
    return uit
  }

  /// lang-core stripFences: het programma uit de fences, of de invoer zelf als geen fence er een heeft.
  static func zonderFences(_ invoer: String) -> String {
    guard invoer.contains("```") else { return invoer }
    let f = fences(invoer)
    let blokken = f.blokken.map(\.code)
    if blokken.contains(where: startProgramma) { return blokken.joined(separator: "\n") }
    let buiten = f.buiten.map(\.tekst)
    let los = buiten.contains { begintStatement($0) }
    return los || blokken.allSatisfy({ $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) ? buiten.joined(separator: "\n") : blokken.joined(separator: "\n")
  }

  /// De code uit de fences van een chatantwoord, of nil als er geen programma in staat. Anders dan lang-core alleen uit een
  /// fence: proza met toevallig "x = 3" erin is voor Melo gewone tekst.
  static func programmaUit(_ antwoord: String) -> String? {
    guard antwoord.contains("```") else { return nil }
    let f = fences(antwoord).blokken
    // Een block met het label openui-lang (of openui) is altijd ons programma, ook als het kapot is: dan nooit de code tonen.
    guard f.contains(where: { startProgramma($0.code) || ["openui-lang", "openui"].contains($0.tag) }) else { return nil }
    return f.map(\.code).joined(separator: "\n")
  }

  /// `//` en `#` tot het eind van de regel, niet in strings (lang-core stripComments).
  static func zonderCommentaar(_ invoer: String) -> String {
    var inStr: Character? = nil
    return invoer.split(separator: "\n", omittingEmptySubsequences: false).map { regel -> String in
      let r = Array(regel)
      var i = 0
      while i < r.count {
        let c = r[i]
        if let q = inStr {
          if c == "\\" && i + 1 < r.count { i += 2; continue }
          if c == q { inStr = nil }
          i += 1; continue
        }
        if c == "\"" || c == "'" { inStr = c; i += 1; continue }
        if (c == "/" && i + 1 < r.count && r[i + 1] == "/") || c == "#" {
          return String(r[..<i]).replacingOccurrences(of: #"\s+$"#, with: "", options: .regularExpression)
        }
        i += 1
      }
      return String(regel)
    }.joined(separator: "\n")
  }

  static func voorbereid(_ invoer: String) -> String {
    let invoer = invoer.replacingOccurrences(of: "\r\n", with: "\n")
    return zonderCommentaar(zonderFences(invoer.trimmingCharacters(in: .whitespacesAndNewlines))).trimmingCharacters(in: .whitespacesAndNewlines)
  }

  /// Open strings en haakjes dicht (lang-core autoClose, spec 4 regel 2).
  static func sluit(_ invoer: String) -> (tekst: String, onvolledig: Bool) {
    var stapel: [Character] = []
    var inStr: Character? = nil, esc = false
    for c in invoer {
      if esc { esc = false; continue }
      if c == "\\" && inStr != nil { esc = true; continue }
      if let q = inStr { if c == q { inStr = nil }; continue }
      if c == "\"" || c == "'" { inStr = c; continue }
      if c == "(" || c == "[" || c == "{" { stapel.append(c) }
      else if c == ")", stapel.last == "(" { stapel.removeLast() }
      else if c == "]", stapel.last == "[" { stapel.removeLast() }
      else if c == "}", stapel.last == "{" { stapel.removeLast() }
    }
    guard inStr != nil || !stapel.isEmpty else { return (invoer, false) }
    var uit = invoer
    if let q = inStr { if esc { uit += "\\" }; uit.append(q) }
    for c in stapel.reversed() { uit.append(c == "(" ? ")" : c == "[" ? "]" : "}") }
    return (uit, true)
  }

  // MARK: lexer (lang-core lexer.ts)

  enum Tok: Equatable {
    case nl, lp, rp, lb, rb, lc, rc, komma, dubbelepunt, toewijzing, waar, onwaar, null, eind
    case str(String), num(Double), ident(String), type(String), state(String), aanroep(String)
    case punt, plus, min, keer, deel, procent, gelijk, ongelijk, groter, kleiner, groterIs, kleinerIs, en, of, niet, vraag
  }

  static func lex(_ bron: String) -> [Tok] {
    let s = Array(bron)
    let n = s.count
    var i = 0
    var t: [Tok] = []
    t.reserveCapacity(n / 3)
    func isLetter(_ c: Character) -> Bool { c.isASCII && (c.isLetter || c == "_") }
    func isWoord(_ c: Character) -> Bool { c.isASCII && (c.isLetter || c.isNumber || c == "_") }
    func isCijfer(_ c: Character) -> Bool { c >= "0" && c <= "9" }
    while i < n {
      while i < n, s[i] == " " || s[i] == "\t" || s[i] == "\r" { i += 1 }
      if i >= n { break }
      let c = s[i]
      let volgende: Character? = i + 1 < n ? s[i + 1] : nil
      switch c {
      case "\n": t.append(.nl); i += 1; continue
      case "\r\n": t.append(.nl); i += 1; continue
      case "(": t.append(.lp); i += 1; continue
      case ")": t.append(.rp); i += 1; continue
      case "[": t.append(.lb); i += 1; continue
      case "]": t.append(.rb); i += 1; continue
      case "{": t.append(.lc); i += 1; continue
      case "}": t.append(.rc); i += 1; continue
      case ",": t.append(.komma); i += 1; continue
      case ":": t.append(.dubbelepunt); i += 1; continue
      case "=": if volgende == "=" { t.append(.gelijk); i += 2 } else { t.append(.toewijzing); i += 1 }; continue
      case "!": if volgende == "=" { t.append(.ongelijk); i += 2 } else { t.append(.niet); i += 1 }; continue
      case ">": if volgende == "=" { t.append(.groterIs); i += 2 } else { t.append(.groter); i += 1 }; continue
      case "<": if volgende == "=" { t.append(.kleinerIs); i += 2 } else { t.append(.kleiner); i += 1 }; continue
      case "&": t.append(.en); i += volgende == "&" ? 2 : 1; continue
      case "|": t.append(.of); i += volgende == "|" ? 2 : 1; continue
      case ".": t.append(.punt); i += 1; continue
      case "?": t.append(.vraag); i += 1; continue
      case "+": t.append(.plus); i += 1; continue
      case "*": t.append(.keer); i += 1; continue
      case "%": t.append(.procent); i += 1; continue
      default: break
      }
      if c == "#" || (c == "/" && volgende == "/") { while i < n, s[i] != "\n" { i += 1 }; continue }
      if c == "/" { t.append(.deel); i += 1; continue }
      if c == "\"" {
        i += 1
        var r = ""
        while i < n {
          let d = s[i]
          if d == "\\" {
            i += 1
            guard i < n else { break }
            let e = s[i]
            switch e {
            case "n": r.append("\n")
            case "t": r.append("\t")
            case "r": r.append("\r")
            case "b": r.append("\u{8}")
            case "f": r.append("\u{c}")
            case "u":
              let hex = String(s[min(n, i + 1)..<min(n, i + 5)])
              if hex.count == 4, let v = UInt32(hex, radix: 16), let u = Unicode.Scalar(v) { r.unicodeScalars.append(u); i += 4 }
              else { r.append("u") }
            default: r.append(e)
            }
            i += 1
          } else if d == "\"" { i += 1; break }
          else { r.append(d); i += 1 }
        }
        t.append(.str(r)); continue
      }
      if c == "'" {
        i += 1
        var r = ""
        while i < n {
          let d = s[i]
          if d == "\\" {
            i += 1
            if i < n {
              let e = s[i]
              r.append(e == "n" ? "\n" : e == "t" ? "\t" : e)
              i += 1
            }
          } else if d == "'" { i += 1; break }
          else { r.append(d); i += 1 }
        }
        t.append(.str(r)); continue
      }
      if c == "-" {
        let naWaarde: Bool
        switch t.last {
        case .num, .str, .ident, .type, .rp, .rb, .waar, .onwaar, .null, .state, .aanroep: naWaarde = true
        default: naWaarde = false
        }
        if naWaarde || !(volgende.map(isCijfer) ?? false) { t.append(.min); i += 1; continue }
      }
      if isCijfer(c) || c == "-" {
        let begin = i
        if s[i] == "-" { i += 1 }
        while i < n, isCijfer(s[i]) { i += 1 }
        if i + 1 < n, s[i] == ".", isCijfer(s[i + 1]) { i += 1; while i < n, isCijfer(s[i]) { i += 1 } }
        if i < n, s[i] == "e" || s[i] == "E" {
          i += 1
          if i < n, s[i] == "+" || s[i] == "-" { i += 1 }
          while i < n, isCijfer(s[i]) { i += 1 }
        }
        t.append(.num(Double(String(s[begin..<i])) ?? 0)); continue
      }
      if c == "$", let v = volgende, isLetter(v) {
        let begin = i
        i += 1
        while i < n, isWoord(s[i]) { i += 1 }
        t.append(.state(String(s[begin..<i]))); continue
      }
      if isLetter(c) {
        let begin = i
        while i < n, isWoord(s[i]) { i += 1 }
        let w = String(s[begin..<i])
        switch w {
        case "true": t.append(.waar)
        case "false": t.append(.onwaar)
        case "null": t.append(.null)
        default: t.append(c.isUppercase ? .type(w) : .ident(w))
        }
        continue
      }
      if c == "@", let v = volgende, isLetter(v) {
        i += 1
        let begin = i
        while i < n, isWoord(s[i]) { i += 1 }
        t.append(.aanroep(String(s[begin..<i]))); continue
      }
      i += 1   // een teken dat nergens bij past: overslaan (lexen faalt nooit)
    }
    t.append(.eind)
    return t
  }

  // MARK: statements (lang-core split)

  struct RuwStatement { let naam: String; let tokens: [Tok] }

  static func splits(_ tokens: [Tok]) -> [RuwStatement] {
    var uit: [RuwStatement] = []
    var p = 0
    func naarRegelEind() { while p < tokens.count, tokens[p] != .nl, tokens[p] != .eind { p += 1 } }
    while p < tokens.count {
      while p < tokens.count, tokens[p] == .nl { p += 1 }
      if p >= tokens.count || tokens[p] == .eind { break }
      let naam: String
      switch tokens[p] {
      case .ident(let v), .type(let v), .state(let v): naam = v
      default: naarRegelEind(); continue
      }
      p += 1
      guard p < tokens.count, tokens[p] == .toewijzing else { naarRegelEind(); continue }
      p += 1
      var expr: [Tok] = []
      var diepte = 0, ternary = 0
      while p < tokens.count, tokens[p] != .eind {
        let tt = tokens[p]
        if tt == .nl && diepte <= 0 && ternary <= 0 {
          var kijk = p + 1
          while kijk < tokens.count, tokens[kijk] == .nl { kijk += 1 }
          let volgende = kijk < tokens.count ? tokens[kijk] : .eind
          if volgende == .vraag || (volgende == .dubbelepunt && ternary > 0) { p += 1; continue }
          break
        }
        if tt == .nl { p += 1; continue }
        switch tt {
        case .lp, .lb, .lc: diepte += 1
        case .rp, .rb, .rc: if diepte > 0 { diepte -= 1 }
        case .vraag: if diepte == 0 { ternary += 1 }
        case .dubbelepunt: if diepte == 0 && ternary > 0 { ternary -= 1 }
        default: break
        }
        expr.append(tt)
        p += 1
      }
      if !expr.isEmpty { uit.append(RuwStatement(naam: naam, tokens: expr)) }
    }
    return uit
  }

  // MARK: expressies (lang-core expressions.ts, Pratt)

  /// Gereserveerde aanroepen zonder @ (spec 1.3): Action werkt met en zonder @; de ingebouwde functies alleen met @.
  static let ingebouwd: Set<String> = ["Count", "First", "Last", "Sum", "Avg", "Min", "Max", "Filter", "Sort", "Round", "Abs", "Floor",
                                       "Ceil", "Each", "Set", "Reset", "Run", "ToAssistant", "OpenUrl"]

  struct TeDiep: Error {}

  private struct ExprLezer {
    let t: [Tok]
    let grenzen: Grenzen
    var p = 0
    var recursie = 0
    var teVeel = false

    init(_ t: [Tok], _ g: Grenzen) { self.t = t; self.grenzen = g }
    var cur: Tok { p < t.count ? t[p] : .eind }
    mutating func adv() { p += 1 }
    mutating func eet(_ k: Tok) { if cur == k { p += 1 } }

    func voorrang(_ k: Tok) -> Int {
      switch k {
      case .vraag: 1
      case .of: 2
      case .en: 3
      case .gelijk, .ongelijk: 4
      case .groter, .kleiner, .groterIs, .kleinerIs: 5
      case .plus, .min: 6
      case .keer, .deel, .procent: 7
      case .punt, .lb: 9
      default: 0
      }
    }

    mutating func expr(_ min: Int = 0) throws -> Waarde {
      recursie += 1
      defer { recursie -= 1 }
      // Een bewaker naast de diepte van de haakjes: ook !!!!x en a ? b : c ? … mogen de stapel niet opblazen.
      if recursie > grenzen.diepte * 4 + 8 { throw TeDiep() }
      var links = try prefix()
      while voorrang(cur) > min { links = try infix(links) }
      return links
    }

    mutating func prefix() throws -> Waarde {
      let k = cur
      switch k {
      case .str(let s): adv(); return .tekst(s)
      case .num(let x): adv(); return .getal(x)
      case .waar: adv(); return .waarheid(true)
      case .onwaar: adv(); return .waarheid(false)
      case .null: adv(); return .niets
      case .lb: return try lijst()
      case .lc: return try object()
      case .state(let naam):
        adv()
        if cur == .toewijzing { adv(); _ = try expr(0); return .expressie }
        return .verwijzing(naam)
      case .type(let naam):
        if p + 1 < t.count, t[p + 1] == .lp, !ingebouwd.contains(naam) || naam == "Action" {
          let (n, a) = try aanroep()
          return .onderdeel(naam: n, argumenten: a)
        }
        adv(); return .verwijzing(naam)
      case .aanroep(let naam):
        if p + 1 < t.count, t[p + 1] == .lp { let (n, a) = try aanroep(); return .functie(naam: n, argumenten: a) }
        adv(); return .verwijzing(naam)
      case .ident(let naam): adv(); return .verwijzing(naam)
      case .niet, .min: adv(); _ = try expr(8); return .expressie
      case .lp:
        adv()
        let binnen = try expr(0)
        eet(.rp)
        return binnen
      default: adv(); return .niets
      }
    }

    mutating func infix(_ links: Waarde) throws -> Waarde {
      let k = cur
      adv()
      switch k {
      case .plus, .min: _ = try expr(6)
      case .keer, .deel, .procent: _ = try expr(7)
      case .gelijk, .ongelijk: _ = try expr(4)
      case .groter, .kleiner, .groterIs, .kleinerIs: _ = try expr(5)
      case .en: _ = try expr(3)
      case .of: _ = try expr(2)
      case .vraag: _ = try expr(0); eet(.dubbelepunt); _ = try expr(0)
      case .punt: if cur != .eind { adv() }
      case .lb: _ = try expr(0); eet(.rb)
      default: return links
      }
      return .expressie
    }

    mutating func aanroep() throws -> (String, [Waarde]) {
      var naam = ""
      switch cur { case .type(let n), .aanroep(let n): naam = n; default: break }
      adv(); eet(.lp)
      var a: [Waarde] = []
      while cur != .rp && cur != .eind {
        let w = try expr(0)
        if a.count < grenzen.kinderen { a.append(w) } else { teVeel = true }
        if cur == .komma { adv() }
      }
      eet(.rp)
      return (naam, a)
    }

    mutating func lijst() throws -> Waarde {
      adv()
      var els: [Waarde] = []
      while cur != .rb && cur != .eind {
        let w = try expr(0)
        if els.count < grenzen.kinderen { els.append(w) } else { teVeel = true }
        if cur == .komma { adv() }
      }
      eet(.rb)
      return .lijst(els)
    }

    mutating func object() throws -> Waarde {
      adv()
      var o: [String: Waarde] = [:]
      var aantal = 0
      while cur != .rc && cur != .eind {
        let sleutel: String
        switch cur {
        case .ident(let v), .str(let v), .type(let v): sleutel = v; adv()
        case .num(let x): sleutel = x == x.rounded() && abs(x) < 1e15 ? String(Int(x)) : String(x); adv()
        case .state(let v): sleutel = String(v.dropFirst()); adv()
        default: sleutel = "?"; adv()
        }
        eet(.dubbelepunt)
        let w = try expr(0)
        aantal += 1
        if aantal <= grenzen.kinderen { o[sleutel] = w } else { teVeel = true }
        if cur == .komma { adv() }
      }
      eet(.rc)
      return .object(o)
    }
  }

  /// Hoe diep de haakjes gaan in een rij tokens.
  private static func haakDiepte(_ t: [Tok]) -> Int {
    var d = 0, m = 0
    for k in t {
      switch k {
      case .lp, .lb, .lc: d += 1; m = max(m, d)
      case .rp, .rb, .rc: d = max(0, d - 1)
      default: break
      }
    }
    return m
  }

  /// Eén statement lezen. nil: valt weg (te diep); de fout staat dan in `fouten`.
  private static func statement(_ r: RuwStatement, _ g: Grenzen, _ fouten: inout [Fout]) -> Statement? {
    if haakDiepte(r.tokens) > g.diepte {
      fouten.append(Fout(code: "te-diep", statement: r.naam, melding: "dieper dan \(g.diepte) lagen"))
      return nil
    }
    var l = ExprLezer(r.tokens, g)
    do {
      let w = try l.expr(0)
      if l.teVeel { fouten.append(Fout(code: "te-veel", statement: r.naam, melding: "meer dan \(g.kinderen) kinderen; de rest valt weg")) }
      return Statement(naam: r.naam, waarde: w)
    } catch {
      fouten.append(Fout(code: "te-diep", statement: r.naam, melding: "dieper dan \(g.diepte) lagen"))
      return nil
    }
  }

  /// Statements in een lijst zoals een JavaScript-Map: een dubbele naam houdt zijn plek, de laatste waarde wint.
  private static func zet(_ s: Statement, in lijst: inout [Statement], plek: inout [String: Int]) {
    if let i = plek[s.naam] { lijst[i] = s } else { plek[s.naam] = lijst.count; lijst.append(s) }
  }

  private static func programma(_ stmts: [Statement], fouten: [Fout], onvolledig: Bool, g: Grenzen) -> Programma {
    var p = Programma()
    p.fouten = fouten
    p.onvolledig = onvolledig
    if stmts.count > g.statements {
      p.fouten.append(Fout(code: "te-veel", statement: nil, melding: "meer dan \(g.statements) statements; de rest valt weg"))
      p.statements = Array(stmts.prefix(g.statements))
    } else {
      p.statements = stmts
    }
    p.wortel = p.statements.contains(where: { $0.naam == "root" }) ? "root" : nil
    return p
  }

  /// De hele tekst in één keer (lang-core parse). `bron` mag fences en commentaar bevatten.
  static func lees(_ bron: String, grenzen g: Grenzen = .standaard) -> Programma {
    if bron.count > g.tekens {
      return Programma(statements: [], wortel: nil, fouten: [Fout(code: "te-groot", statement: nil, melding: "meer dan \(g.tekens) tekens")], onvolledig: false)
    }
    let schoon = voorbereid(bron)
    guard !schoon.isEmpty else { return Programma() }
    let (tekst, onvolledig) = sluit(schoon)
    var fouten: [Fout] = []
    var lijst: [Statement] = [], plek: [String: Int] = [:]
    for r in splits(lex(tekst)) { if let s = statement(r, g, &fouten) { zet(s, in: &lijst, plek: &plek) } }
    if lijst.isEmpty && fouten.isEmpty { fouten.append(Fout(code: "parse-failed", statement: nil, melding: "geen statements")) }
    return programma(lijst, fouten: fouten, onvolledig: onvolledig, g: g)
  }

  /// Incrementeel lezen voor streaming (lang-core createStreamParser, spec 4): afgemaakte statements worden één keer gelezen
  /// en veranderen niet meer; het open stuk aan het eind wordt bij elk stuk opnieuw gelezen, na sluit(). Een open stuk dat
  /// moest worden gesloten, overschrijft geen afgemaakt statement met dezelfde naam. klaar() is gelijk aan lees(hele tekst).
  struct Lezer {
    let grenzen: Grenzen
    private var buf = ""
    private var schoon = ""
    private var tot = 0          // tot hier (in tekens van `schoon`) is alles afgemaakt
    private var af: [Statement] = []
    private var plek: [String: Int] = [:]
    private var afFouten: [Fout] = []

    init(grenzen: Grenzen = .standaard) { self.grenzen = grenzen }

    mutating func voegToe(_ stuk: String) -> Programma {
      buf += stuk
      if buf.count > grenzen.tekens { return OpenUILang.lees(buf, grenzen: grenzen) }
      let volgende = OpenUILang.voorbereid(buf)
      if !volgende.hasPrefix(schoon.prefix(tot)) { tot = 0; af = []; plek = [:]; afFouten = [] }
      schoon = volgende
      let tekens = Array(schoon)
      var diepte = 0, ternary = 0, inStr: Character? = nil, esc = false
      var begin = tot
      var i = tot
      while i < tekens.count {
        let c = tekens[i]
        defer { i += 1 }
        if esc { esc = false; continue }
        if c == "\\" && inStr != nil { esc = true; continue }
        if let q = inStr { if c == q { inStr = nil }; continue }
        if c == "\"" || c == "'" { inStr = c; continue }
        if c == "(" || c == "[" || c == "{" { diepte += 1 }
        else if c == ")" || c == "]" || c == "}" { diepte = max(0, diepte - 1) }
        else if c == "?" && diepte == 0 { ternary += 1 }
        else if c == ":" && diepte == 0 && ternary > 0 { ternary -= 1 }
        else if c == "\n" && diepte <= 0 && ternary <= 0 {
          var kijk = i + 1
          while kijk < tekens.count, " \t\r\n".contains(tekens[kijk]) { kijk += 1 }
          if kijk < tekens.count, tekens[kijk] == "?" || (tekens[kijk] == ":" && ternary > 0) { continue }
          // Nog niet zeker: de volgende regel kan met ? beginnen zolang er niets na de witruimte staat.
          if kijk >= tekens.count { break }
          let t = String(tekens[begin..<i]).trimmingCharacters(in: .whitespacesAndNewlines)
          if !t.isEmpty { for r in OpenUILang.splits(OpenUILang.lex(t)) { if let s = OpenUILang.statement(r, grenzen, &afFouten) { OpenUILang.zet(s, in: &af, plek: &plek) } } }
          begin = i + 1
          tot = i + 1
        }
      }
      return stand(open: String(tekens[min(begin, tekens.count)...]))
    }

    private func stand(open: String) -> Programma {
      let staart = open.trimmingCharacters(in: .whitespacesAndNewlines)
      var lijst = af, p = plek, fouten = afFouten
      var onvolledig = false
      if !staart.isEmpty {
        let (gesloten, moest) = OpenUILang.sluit(staart)
        onvolledig = moest
        var f: [Fout] = []
        for r in OpenUILang.splits(OpenUILang.lex(gesloten)) {
          if plek[r.naam] != nil && moest { continue }
          if let s = OpenUILang.statement(r, grenzen, &f) { OpenUILang.zet(s, in: &lijst, plek: &p) }
        }
        fouten += f
      }
      return OpenUILang.programma(lijst, fouten: fouten, onvolledig: onvolledig, g: grenzen)
    }

    /// Einde van de stroom: precies wat lees(heleTekst) geeft.
    mutating func klaar() -> Programma { OpenUILang.lees(buf, grenzen: grenzen) }
  }
}
