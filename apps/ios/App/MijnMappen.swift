// Mijn mappen (10 nov 2026, stap 1): Melo zoekt in je eigen mappen, op dit apparaat. Leest pdf (ook scans, met Vision), docx,
// xlsx, pptx, rtf, txt, md en eml, knipt ze in stukken van ~300 woorden, maakt per stuk een vector met EmbeddingGemma (hetzelfde
// model als Herkenner.swift) en bewaart alles in één SQLite-bestand met een woordenindex (FTS5). Zoeken = woorden (BM25) en
// betekenis (cosinus) los, samengevoegd met Reciprocal Rank Fusion. Niets gaat van het apparaat af.
// Alleen Foundation, SQLite3, PDFKit, Vision, Compression en Accelerate (en MLXEmbedders voor de standaard-inbedder), zodat
// hij ook op de iPhone draait. Zelfde bestand in melo-mac en melo-ios (App/MijnMappen.swift). Meten: `sh gemma-toets.sh mijnmappen` (toets-mijnmappen.swift, nepmap in werkmappen/mijn-mappen-toets).
import Foundation
import SQLite3
import PDFKit
import Vision
import Compression
import Accelerate
import CryptoKit
#if canImport(MLXLLM)
import MLX
import MLXEmbedders
import MLXLMCommon
#endif

enum MijnMappen {
  /// Geeft per zin een vector (welke lengte ook; we nemen de eerste `dimensies`).
  typealias Inbedder = @Sendable ([String]) async -> [[Float]]

  static let maxGrootte = 20 << 20
  static let dimensies = 256
  static let stukWoorden = 300, overlap = 50

  // MARK: lezen

  /// Tekst in een gescande pagina (Vision). Per platform gezet: Mac Documenten.herken, iPhone Documenten.tekst(uit:data:).
  nonisolated(unsafe) static var leesBeeld: (CGImage) async -> String = { _ in "" }

  /// Een pagina (pdf-pagina, dia, werkblad, of het hele bestand) als regels, elk met het kopje dat erboven staat.
  struct Pagina { var nummer: Int; var regels: [(kop: String, tekst: String)] }

  static func soort(_ url: URL) -> String? {
    switch url.pathExtension.lowercased() {
    case "pdf": return "pdf"
    case "docx": return "docx"
    case "xlsx": return "xlsx"
    case "pptx": return "pptx"
    case "rtf": return "rtf"
    case "txt", "text": return "txt"
    case "md", "markdown": return "md"
    case "eml": return "eml"
    default: return nil
    }
  }

  /// De pagina's van een bestand, of nil als we het niet kunnen of willen lezen.
  static func lees(_ url: URL) async -> [Pagina]? {
    guard let s = soort(url) else { return nil }
    switch s {
    case "pdf": return await leesPdf(url)
    case "docx": return Zip(url).flatMap { leesDocx($0) }
    case "xlsx": return Zip(url).flatMap { leesXlsx($0) }
    case "pptx": return Zip(url).flatMap { leesPptx($0) }
    case "rtf":
      guard let a = try? NSAttributedString(url: url, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil) else { return nil }
      return [Pagina(nummer: 1, regels: a.string.components(separatedBy: .newlines).map { ("", $0) })]
    case "txt": return tekstBestand(url).map { [Pagina(nummer: 1, regels: $0.components(separatedBy: .newlines).map { ("", $0) })] }
    case "md": return tekstBestand(url).map { [leesMarkdown($0)] }
    case "eml": return (try? Data(contentsOf: url)).flatMap { leesMail($0) }
    default: return nil
    }
  }

  static func tekstBestand(_ url: URL) -> String? {
    guard let d = try? Data(contentsOf: url) else { return nil }
    return String(data: d, encoding: .utf8) ?? String(data: d, encoding: .isoLatin1)
  }

  static func leesMarkdown(_ t: String) -> Pagina {
    var kop = "", regels: [(String, String)] = []
    for r in t.components(separatedBy: .newlines) {
      let k = r.trimmingCharacters(in: .whitespaces)
      if k.hasPrefix("#") { kop = k.drop(while: { $0 == "#" }).trimmingCharacters(in: .whitespaces) }
      regels.append((kop, r))
    }
    return Pagina(nummer: 1, regels: regels)
  }

  /// PDF per pagina via de tekstlaag; een pagina met minder dan 20 tekens is een scan en gaat door Vision.
  static func leesPdf(_ url: URL) async -> [Pagina]? {
    guard let doc = PDFDocument(url: url) else { return nil }
    var uit: [Pagina] = []
    for i in 0..<doc.pageCount {
      guard let p = doc.page(at: i) else { continue }
      var t = p.string ?? ""
      if t.trimmingCharacters(in: .whitespacesAndNewlines).count < 20, let cg = Documenten.plaatje(p, maat: 2200) {
        t = await leesBeeld(cg)
      }
      let regels = t.components(separatedBy: .newlines)
      // Kopje: de eerste korte regel van de pagina (meestal de titel).
      let kop = regels.lazy.map { $0.trimmingCharacters(in: .whitespaces) }.first { !$0.isEmpty } ?? ""
      uit.append(Pagina(nummer: i + 1, regels: regels.map { (kop.count <= 90 ? kop : "", $0) }))
    }
    return uit
  }

  // MARK: zip (docx, xlsx, pptx)

  /// Een zip lezen zonder bibliotheek: central directory, en per bestand opgeslagen of raw deflate (Compression).
  struct Zip {
    let data: Data
    var namen: [String: (methode: UInt16, gepakt: Int, groot: Int, kop: Int)] = [:]

    init?(_ url: URL) {
      guard let d = try? Data(contentsOf: url, options: .mappedIfSafe) else { return nil }
      self.init(data: d)
    }
    init?(data d: Data) {
      data = d
      let b = [UInt8](d)
      func u16(_ i: Int) -> Int { Int(b[i]) | Int(b[i + 1]) << 8 }
      func u32(_ i: Int) -> Int { u16(i) | u16(i + 2) << 16 }
      guard b.count >= 22 else { return nil }
      var eocd = -1
      for i in stride(from: b.count - 22, through: max(0, b.count - 65_557), by: -1) where u32(i) == 0x06054b50 { eocd = i; break }
      guard eocd >= 0 else { return nil }
      let aantal = u16(eocd + 10)
      var o = u32(eocd + 16)
      for _ in 0..<aantal {
        guard o + 46 <= b.count, u32(o) == 0x02014b50 else { return nil }
        let n = u16(o + 28), e = u16(o + 30), c = u16(o + 32)
        guard o + 46 + n <= b.count else { return nil }
        let naam = String(decoding: b[(o + 46)..<(o + 46 + n)], as: UTF8.self)
        namen[naam] = (UInt16(u16(o + 10)), u32(o + 20), u32(o + 24), u32(o + 42))
        o += 46 + n + e + c
      }
    }

    func bestand(_ naam: String) -> Data? {
      guard let f = namen[naam] else { return nil }
      let b = data
      func u16(_ i: Int) -> Int { Int(b[b.startIndex + i]) | Int(b[b.startIndex + i + 1]) << 8 }
      let start = f.kop + 30 + u16(f.kop + 26) + u16(f.kop + 28)
      guard start + f.gepakt <= b.count else { return nil }
      let ruw = b.subdata(in: (b.startIndex + start)..<(b.startIndex + start + f.gepakt))
      if f.methode == 0 { return ruw }
      guard f.methode == 8, f.groot > 0, f.groot < 200 << 20 else { return f.groot == 0 ? Data() : nil }
      var uit = Data(count: f.groot)
      let n = uit.withUnsafeMutableBytes { dst in
        ruw.withUnsafeBytes { src in
          compression_decode_buffer(dst.bindMemory(to: UInt8.self).baseAddress!, f.groot,
                                    src.bindMemory(to: UInt8.self).baseAddress!, f.gepakt, nil, COMPRESSION_ZLIB)
        }
      }
      return n == f.groot ? uit : nil
    }
  }

  /// Kleine XML-lezer: geeft elementen (naam zonder voorvoegsel, attributen), tekst en sluiters door aan één closure.
  final class XML: NSObject, XMLParserDelegate {
    enum Gebeurtenis { case open(String, [String: String]), tekst(String), dicht(String) }
    var bij: (Gebeurtenis) -> Void
    init(_ bij: @escaping (Gebeurtenis) -> Void) { self.bij = bij }
    static func kaal(_ n: String) -> String { n.split(separator: ":").last.map(String.init) ?? n }
    func parser(_ p: XMLParser, didStartElement e: String, namespaceURI: String?, qualifiedName: String?, attributes a: [String: String]) {
      var k: [String: String] = [:]
      for (n, v) in a { k[Self.kaal(n)] = v }
      bij(.open(Self.kaal(e), k))
    }
    func parser(_ p: XMLParser, foundCharacters s: String) { bij(.tekst(s)) }
    func parser(_ p: XMLParser, didEndElement e: String, namespaceURI: String?, qualifiedName: String?) { bij(.dicht(Self.kaal(e))) }
    static func loop(_ d: Data, _ bij: @escaping (Gebeurtenis) -> Void) {
      let p = XMLParser(data: d), x = XML(bij)
      p.delegate = x
      p.parse()
    }
  }

  /// Word: alinea's (w:p) met tekst (w:t), kopjes uit de stijl (Heading1, Kop1, Title).
  static func leesDocx(_ z: Zip) -> [Pagina]? {
    guard let d = z.bestand("word/document.xml") else { return nil }
    var regels: [(String, String)] = [], kop = "", nu = "", stijl = "", inTekst = false
    XML.loop(d) { g in
      switch g {
      case .open("p", _): nu = ""; stijl = ""
      case .open("pStyle", let a): stijl = a["val"] ?? ""
      case .open("t", _): inTekst = true
      case .open("tab", _): nu += "\t"
      case .open("br", _): nu += "\n"
      case .tekst(let s): if inTekst { nu += s }
      case .dicht("t"): inTekst = false
      case .dicht("p"):
        let s = stijl.lowercased()
        if s.hasPrefix("heading") || s.hasPrefix("kop") || s == "title" || s == "titel" { kop = nu.trimmingCharacters(in: .whitespaces) }
        regels.append((kop, nu))
      default: break
      }
    }
    return [Pagina(nummer: 1, regels: regels)]
  }

  /// PowerPoint: een pagina per dia (ppt/slides/slideN.xml), de eerste alinea is het kopje.
  static func leesPptx(_ z: Zip) -> [Pagina]? {
    let dias = z.namen.keys.compactMap { n -> Int? in
      guard n.hasPrefix("ppt/slides/slide"), n.hasSuffix(".xml") else { return nil }
      return Int(n.dropFirst("ppt/slides/slide".count).dropLast(4))
    }.sorted()
    var uit: [Pagina] = []
    for n in dias {
      guard let d = z.bestand("ppt/slides/slide\(n).xml") else { continue }
      var alineas: [String] = [], nu = "", inTekst = false
      XML.loop(d) { g in
        switch g {
        case .open("p", _): nu = ""
        case .open("t", _): inTekst = true
        case .tekst(let s): if inTekst { nu += s }
        case .dicht("t"): inTekst = false
        case .dicht("p"): if !nu.isEmpty { alineas.append(nu) }
        default: break
        }
      }
      let kop = alineas.first ?? ""
      uit.append(Pagina(nummer: n, regels: alineas.map { (kop, $0) }))
    }
    return uit
  }

  /// Excel: een pagina per werkblad, elke rij als "kolom: waarde; kolom: waarde" (kolomnamen uit de eerste rij).
  static func leesXlsx(_ z: Zip) -> [Pagina]? {
    var gedeeld: [String] = []
    if let d = z.bestand("xl/sharedStrings.xml") {
      var nu = "", inSi = false, inT = false, inRph = false
      XML.loop(d) { g in
        switch g {
        case .open("si", _): nu = ""; inSi = true
        case .open("rPh", _): inRph = true
        case .dicht("rPh"): inRph = false
        case .open("t", _): inT = true
        case .tekst(let s): if inSi && inT && !inRph { nu += s }
        case .dicht("t"): inT = false
        case .dicht("si"): gedeeld.append(nu); inSi = false
        default: break
        }
      }
    }
    // Werkbladnamen in volgorde: workbook.xml (sheet name + r:id) → workbook.xml.rels (r:id → bestand).
    var bladen: [(naam: String, pad: String)] = []
    if let wb = z.bestand("xl/workbook.xml"), let rels = z.bestand("xl/_rels/workbook.xml.rels") {
      var doel: [String: String] = [:]
      XML.loop(rels) { g in if case .open("Relationship", let a) = g, let id = a["Id"], let t = a["Target"] { doel[id] = t } }
      XML.loop(wb) { g in
        if case .open("sheet", let a) = g, let id = a["id"], let t = doel[id] {
          bladen.append((a["name"] ?? "", t.hasPrefix("/") ? String(t.dropFirst()) : "xl/" + t))
        }
      }
    }
    if bladen.isEmpty {
      bladen = z.namen.keys.filter { $0.hasPrefix("xl/worksheets/sheet") && $0.hasSuffix(".xml") }.sorted().map { ("", $0) }
    }
    func kolom(_ r: String) -> Int { r.prefix { $0.isLetter }.unicodeScalars.reduce(0) { $0 * 26 + Int($1.value) - 64 } - 1 }
    var uit: [Pagina] = []
    for (i, blad) in bladen.enumerated() {
      guard let d = z.bestand(blad.pad) else { continue }
      var rijen: [[Int: String]] = [], rij: [Int: String] = [:], col = 0, type = "", waarde = "", inV = false
      XML.loop(d) { g in
        switch g {
        case .open("row", _): rij = [:]
        case .open("c", let a): col = kolom(a["r"] ?? "A"); type = a["t"] ?? ""; waarde = ""
        case .open("v", _), .open("t", _): inV = true
        case .tekst(let s): if inV { waarde += s }
        case .dicht("v"), .dicht("t"): inV = false
        case .dicht("c"):
          var w = waarde
          if type == "s", let n = Int(w), n < gedeeld.count { w = gedeeld[n] }
          if type == "b" { w = w == "1" ? "ja" : "nee" }
          if !w.isEmpty { rij[col] = w }
        case .dicht("row"): if !rij.isEmpty { rijen.append(rij) }
        default: break
        }
      }
      guard let eerste = rijen.first else { continue }
      let kop = blad.naam
      var regels: [(String, String)] = [(kop, eerste.keys.sorted().compactMap { eerste[$0] }.joined(separator: " | "))]
      for r in rijen.dropFirst() {
        regels.append((kop, r.keys.sorted().map { k in
          if let h = eerste[k], !h.isEmpty { return "\(h): \(r[k]!)" }
          return r[k]!
        }.joined(separator: "; ")))
      }
      uit.append(Pagina(nummer: i + 1, regels: regels))
    }
    return uit
  }

  // MARK: mail

  /// Een .eml: Van, Onderwerp, Datum en de tekst (text/plain, anders html zonder tags), quoted-printable en base64 uitgepakt.
  static func leesMail(_ d: Data) -> [Pagina]? {
    guard let ruw = String(data: d, encoding: .utf8) ?? String(data: d, encoding: .isoLatin1) else { return nil }
    let (kop, lijf) = splits(ruw)
    let onderwerp = woorden(kop["subject"] ?? "")
    var regels = [
      "Van: \(woorden(kop["from"] ?? ""))", "Aan: \(woorden(kop["to"] ?? ""))",
      "Onderwerp: \(onderwerp)", "Datum: \(kop["date"] ?? "")", "",
    ]
    regels += mailTekst(kop, lijf).components(separatedBy: .newlines)
    return [Pagina(nummer: 1, regels: regels.map { (onderwerp, $0) })]
  }

  /// Kopregels (kleine letters, gevouwen regels samengevoegd) en de rest.
  static func splits(_ s: String) -> ([String: String], String) {
    let t = s.replacingOccurrences(of: "\r\n", with: "\n")
    let delen = t.components(separatedBy: "\n\n")
    let kopTekst = delen.first ?? "", lijf = delen.dropFirst().joined(separator: "\n\n")
    var kop: [String: String] = [:], laatste = ""
    for r in kopTekst.components(separatedBy: "\n") {
      if let c = r.first, c == " " || c == "\t" { kop[laatste, default: ""] += " " + r.trimmingCharacters(in: .whitespaces); continue }
      guard let i = r.firstIndex(of: ":") else { continue }
      laatste = r[..<i].lowercased()
      kop[laatste] = r[r.index(after: i)...].trimmingCharacters(in: .whitespaces)
    }
    return (kop, lijf)
  }

  static func mailTekst(_ kop: [String: String], _ lijf: String) -> String {
    let type = (kop["content-type"] ?? "text/plain").lowercased()
    if type.hasPrefix("multipart/"), let grens = parameter(kop["content-type"] ?? "", "boundary") {
      let delen = lijf.components(separatedBy: "--" + grens).dropFirst().filter { !$0.hasPrefix("--") }
      let gelezen = delen.map { splits($0.hasPrefix("\n") ? String($0.dropFirst()) : $0) }
      // Eerst text/plain, dan html, dan geneste multipart.
      if let p = gelezen.first(where: { ($0.0["content-type"] ?? "text/plain").lowercased().hasPrefix("text/plain") }) { return mailTekst(p.0, p.1) }
      if let p = gelezen.first(where: { ($0.0["content-type"] ?? "").lowercased().hasPrefix("text/html") }) { return mailTekst(p.0, p.1) }
      if let p = gelezen.first(where: { ($0.0["content-type"] ?? "").lowercased().hasPrefix("multipart/") }) { return mailTekst(p.0, p.1) }
      return ""
    }
    guard type.hasPrefix("text/") else { return "" }
    let tekenset = parameter(kop["content-type"] ?? "", "charset")?.lowercased() ?? "utf-8"
    var bytes: Data
    switch (kop["content-transfer-encoding"] ?? "").lowercased() {
    case "base64": bytes = Data(base64Encoded: lijf.filter { !$0.isWhitespace }) ?? Data()
    case "quoted-printable": bytes = qp(lijf)
    default: bytes = Data(lijf.utf8)
    }
    var t = String(data: bytes, encoding: tekenset.contains("8859") || tekenset.contains("1252") ? .isoLatin1 : .utf8)
      ?? String(data: bytes, encoding: .isoLatin1) ?? ""
    if type.hasPrefix("text/html") { t = zonderTags(t) }
    return t
  }

  static func parameter(_ waarde: String, _ naam: String) -> String? {
    for deel in waarde.split(separator: ";") {
      let kv = deel.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
      if kv.count == 2, kv[0].lowercased() == naam { return kv[1].trimmingCharacters(in: CharacterSet(charactersIn: "\"")) }
    }
    return nil
  }

  static func qp(_ s: String) -> Data {
    let b = Array(s.replacingOccurrences(of: "=\n", with: "").utf8)
    var uit = Data(capacity: b.count), i = 0
    func hex(_ c: UInt8) -> UInt8? {
      switch c { case 48...57: return c - 48; case 65...70: return c - 55; case 97...102: return c - 87; default: return nil }
    }
    while i < b.count {
      if b[i] == 61, i + 2 < b.count, let h = hex(b[i + 1]), let l = hex(b[i + 2]) { uit.append(h << 4 | l); i += 3 } else { uit.append(b[i]); i += 1 }
    }
    return uit
  }

  /// =?utf-8?Q?...?= en =?utf-8?B?...?= in kopregels.
  static func woorden(_ s: String) -> String {
    guard s.contains("=?") else { return s }
    let re = try! NSRegularExpression(pattern: "=\\?([^?]+)\\?([QqBb])\\?([^?]*)\\?=\\s*")
    var uit = s
    for m in re.matches(in: s, range: NSRange(s.startIndex..., in: s)).reversed() {
      guard let r = Range(m.range, in: s), let cs = Range(m.range(at: 1), in: s), let enc = Range(m.range(at: 2), in: s),
            let txt = Range(m.range(at: 3), in: s) else { continue }
      let b = s[enc].uppercased() == "B" ? Data(base64Encoded: String(s[txt])) : qp(s[txt].replacingOccurrences(of: "_", with: " "))
      let latin = s[cs].lowercased().contains("8859") || s[cs].lowercased().contains("1252")
      if let b, let t = String(data: b, encoding: latin ? .isoLatin1 : .utf8) { uit.replaceSubrange(r, with: t) }
    }
    return uit
  }

  static func zonderTags(_ h: String) -> String {
    var t = h.replacingOccurrences(of: "(?is)<(script|style)[^>]*>.*?</\\1>", with: " ", options: .regularExpression)
    t = t.replacingOccurrences(of: "(?i)<br\\s*/?>|</p>|</div>|</tr>|</li>", with: "\n", options: .regularExpression)
    t = t.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
    for (a, b) in ["&nbsp;": " ", "&amp;": "&", "&lt;": "<", "&gt;": ">", "&quot;": "\"", "&#39;": "'", "&euro;": "€"] { t = t.replacingOccurrences(of: a, with: b) }
    return t
  }

  // MARK: knippen

  struct Stuk { var pagina: Int; var kop: String; var tekst: String }

  /// Stukken van ~300 woorden met ~50 woorden overlap, nooit over een paginagrens. Regeleinden blijven staan.
  static func knip(_ paginas: [Pagina], woorden: Int = stukWoorden, overlap: Int = overlap) -> [Stuk] {
    var uit: [Stuk] = []
    for p in paginas {
      var w: [(woord: String, regel: Bool, kop: String)] = []
      for (kop, regel) in p.regels {
        let delen = regel.split(whereSeparator: { $0.isWhitespace })
        for (i, d) in delen.enumerated() { w.append((String(d), i == delen.count - 1, kop)) }
      }
      guard !w.isEmpty else { continue }
      var start = 0
      while true {
        let eind = min(start + woorden, w.count)
        var t = ""
        for i in start..<eind { t += w[i].woord + (i == eind - 1 ? "" : (w[i].regel ? "\n" : " ")) }
        uit.append(Stuk(pagina: p.nummer, kop: w[start].kop, tekst: t))
        if eind == w.count { break }
        start = eind - overlap
      }
    }
    return uit
  }

  // MARK: vectoren

  /// Eerste 256 dimensies (Matryoshka), opnieuw genormaliseerd.
  static func kort(_ v: [Float]) -> [Float] {
    var k = Array(v.prefix(dimensies))
    if k.count < dimensies { k += Array(repeating: 0, count: dimensies - k.count) }
    var n: Float = 0
    vDSP_svesq(k, 1, &n, vDSP_Length(k.count))
    n = sqrt(n)
    if n > 0 { var d = n; vDSP_vsdiv(k, 1, &d, &k, 1, vDSP_Length(k.count)) }
    return k
  }

  /// Float32 ↔ Float16 via vImage (ook op Intel, waar Swift geen Float16 heeft).
  static func half(_ v: [Float]) -> Data {
    var src = v, dst = [UInt16](repeating: 0, count: v.count)
    src.withUnsafeMutableBytes { s in
      dst.withUnsafeMutableBytes { d in
        var a = vImage_Buffer(data: s.baseAddress, height: 1, width: vImagePixelCount(v.count), rowBytes: v.count * 4)
        var b = vImage_Buffer(data: d.baseAddress, height: 1, width: vImagePixelCount(v.count), rowBytes: v.count * 2)
        _ = vImageConvert_PlanarFtoPlanar16F(&a, &b, 0)
      }
    }
    return dst.withUnsafeBytes { Data($0) }
  }
  static func vol(_ d: Data, naar uit: UnsafeMutablePointer<Float>, aantal: Int) {
    var bron = d
    bron.withUnsafeMutableBytes { s in
      var a = vImage_Buffer(data: s.baseAddress, height: 1, width: vImagePixelCount(aantal), rowBytes: aantal * 2)
      var b = vImage_Buffer(data: uit, height: 1, width: vImagePixelCount(aantal), rowBytes: aantal * 4)
      _ = vImageConvert_Planar16FtoPlanarF(&a, &b, 0)
    }
  }

  static func documentZin(_ naam: String, _ tekst: String) -> String { "title: \(naam) | text: \(tekst)" }
  static func vraagZin(_ v: String) -> String { "task: search result | query: \(v)" }

  #if canImport(MLXLLM)
  /// Zoals Herkenner.inbed, maar met hooguit 1.024 tokens per zin (een stuk vol getallen telt veel tokens).
  static func inbed(_ zinnen: [String], _ c: EmbedderModelContainer) async -> [[Float]] {
    await c.perform { ctx in
      let tok = ctx.tokenizer
      let ids = zinnen.map { Array(tok.encode(text: $0, addSpecialTokens: true).prefix(1024)) }
      let lang = ids.map(\.count).max() ?? 1
      let pad = tok.eosTokenId ?? 0
      let x = stacked(ids.map { MLXArray($0 + Array(repeating: pad, count: lang - $0.count)) })
      let masker = stacked(ids.map { MLXArray(Array(repeating: Int32(1), count: $0.count) + Array(repeating: Int32(0), count: lang - $0.count)) })
      // Een fout van MLX (15 nov, crash in de Release-bouw: mlx_array_eval in deze closure) gaat anders naar de standaard-
      // ErrorHandler, en die stopt de app. Nu: niets terug, dan slaat de index deze stukken over en leest ze later opnieuw.
      do {
        return try withError {
          guard let uit = ctx.model(x, positionIds: nil, tokenTypeIds: nil, attentionMask: masker).pooledOutput else { return [] }
          uit.eval()
          return (0..<zinnen.count).map { uit[$0].asArray(Float.self) }
        }
      } catch {
        print("[MijnMappen] inbedden mislukt (\(zinnen.count) stukken): \(error)")
        return []
      }
    }
  }
  #endif

  // MARK: zoekwoorden

  static let stopwoorden: Set<String> = Set("""
  de het een en van in op te dat die is was voor met als aan er maar om ook dan of bij nog zijn wordt worden door naar uit tot
  over heb hebt heeft hebben had ik je jij mijn me mij wat wie waar wanneer hoe hoeveel welke welk waarom kan kun kunt moet
  moeten mag mogen zal zou zullen ben bent waren nu niet geen wel dit deze daar hier al zo onze ons we wij u uw jullie hun hem
  haar zij ze hij iets veel meer per staat staan stond the a an of to is what when how which my i
  """.split(whereSeparator: { $0.isWhitespace }).map(String.init))

  /// Zoekwoorden uit een vraag: kleine letters, zonder accenten, zonder stopwoorden.
  static func termen(_ vraag: String) -> [String] {
    let t = vraag.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).lowercased()
    var gezien = Set<String>(), uit: [String] = []
    for w in t.split(whereSeparator: { !($0.isLetter || $0.isNumber) }).map(String.init)
    where w.count >= 2 && !stopwoorden.contains(w) && gezien.insert(w).inserted { uit.append(w) }
    return uit
  }

  /// FTS5-vraag: termen met OR; vanaf 4 letters ook als begin van een woord ("huur" vindt "huurovereenkomst").
  static func ftsVraag(_ termen: [String], voorvoegsel: Bool = true) -> String {
    termen.map { voorvoegsel && $0.count >= 4 ? "\"\($0)\"*" : "\"\($0)\"" }.joined(separator: " OR ")
  }

  // MARK: index

  enum Methode: String, CaseIterable { case woorden, vector, samen }

  struct Treffer: Sendable {
    var stuk: Int64, pad: String, pagina: Int, kop: String, tekst: String
    var score: Double      // RRF (samen), -bm25 (woorden) of cosinus (vector)
    var cosinus: Float     // altijd: hoe dicht het stuk bij de vraag ligt
  }

  struct Verslag: Sendable {
    var gelezen = 0, ongewijzigd = 0, verwijderd = 0, stukken = 0
    var overgeslagen: [String: Int] = [:]   // reden → aantal
    var seconden = 0.0, leesSeconden = 0.0, inbedSeconden = 0.0
    /// Bestanden in iCloud Drive die nog niet op dit apparaat stonden: Melo vroeg Apple ze op te halen (13 nov). De volgende
    /// ronde leest ze; de app plant die ronde zelf (MijnMappenStand op de iPhone).
    var uitICloud = 0
  }

  /// iCloud Drive (13 nov 2026: "Bestanden en iCloud Drive"): een gekozen map in iCloud Drive kan bestanden hebben die
  /// alleen in iCloud staan. Die vraagt Melo aan Apple (gewone iCloud-sync van iOS of macOS, niet via Kamelo); lezen gebeurt
  /// in een volgende ronde, als ze er zijn. Hooguit `maxUitICloud` per ronde, zodat een hele iCloud Drive niet in één keer
  /// je opslag vult, en alleen soorten die Melo kan lezen, tot 20 MB.
  static let maxUitICloud = 200
  /// Een plekhouder uit iCloud (".Naam.pdf.icloud") → de echte naam (Naam.pdf), of nil.
  static func iCloudNaam(_ url: URL) -> URL? {
    let n = url.lastPathComponent
    guard n.hasPrefix("."), n.hasSuffix(".icloud"), n.count > 8 else { return nil }
    return url.deletingLastPathComponent().appending(path: String(n.dropFirst().dropLast(7)))
  }
  /// Van de app zelf, direct in de Melo-map (ICloudRegels.vanDeApp): de koppelcode van WhatsApp, de Debug-proef, uitvoer van
  /// een meetrun. Op de iPhone is de Melo-map de hoofdmap van Documents (MeloMap.wortel). Niet in een map die je zelf koos.
  static func intern(_ url: URL, meloMap: URL?) -> Bool {
    guard let meloMap else { return false }
    var wortel = meloMap.standardizedFileURL.path
    while wortel.count > 1, wortel.hasSuffix("/") { wortel.removeLast() }
    return url.deletingLastPathComponent().standardizedFileURL.path == wortel && ICloudRegels.vanDeApp(url.lastPathComponent)
  }

  /// Staat dit bestand al op het apparaat? Niet-iCloud: altijd ja.
  static func opApparaat(_ url: URL) -> Bool {
    guard let w = try? url.resourceValues(forKeys: [.isUbiquitousItemKey, .ubiquitousItemDownloadingStatusKey]),
          w.isUbiquitousItem == true else { return true }
    return w.ubiquitousItemDownloadingStatus == .current
  }
  /// Lezen met NSFileCoordinator als het een iCloud-bestand is (anders kan iCloud het tijdens het lezen vervangen).
  static func leesGecoordineerd(_ url: URL) async -> [Pagina]? {
    guard (try? url.resourceValues(forKeys: [.isUbiquitousItemKey]))?.isUbiquitousItem == true else { return await lees(url) }
    var kopie: URL?
    var fout: NSError?
    NSFileCoordinator().coordinate(readingItemAt: url, options: [.withoutChanges], error: &fout) { u in
      // Een kopie in tmp, zodat het lezen (ook async, pdf met Vision) buiten de coördinatie kan.
      let doel = FileManager.default.temporaryDirectory.appending(path: "mijnmappen-\(UUID().uuidString)-\(u.lastPathComponent)")
      if (try? FileManager.default.copyItem(at: u, to: doel)) != nil { kopie = doel }
    }
    guard let kopie else { return nil }
    defer { try? FileManager.default.removeItem(at: kopie) }
    return await lees(kopie)
  }

  struct BestandInfo: Sendable { var pad: String, gewijzigd: Date, grootte: Int, soort: String }

  struct Stand: Sendable {
    var bestanden = 0, stukken = 0, bytes = 0
    var overgeslagen: [(pad: String, reden: String)] = []
  }

  /// Eén SQLite-bestand met bestanden, stukken (tekst + Float16-vector) en een FTS5-woordenindex. Een actor: de app werkt
  /// hem bij op de achtergrond terwijl een gesprek erin zoekt.
  /// Met `sleutel` (die van Over jou, Geheugen.swift) staat de tekst van elk stuk versleuteld (AES-GCM). De woordenindex is
  /// contentless (FTS5 content=''): hij bewaart welke woorden waar staan, niet de tekst. De vectoren zijn niet versleuteld.
  actor Index {
    let pad: URL
    /// nil: alleen woorden (iPhones met minder dan 8 GB: geen EmbeddingGemma).
    let inbed: Inbedder?
    private let sleutel: SymmetricKey?
    private nonisolated(unsafe) var db: OpaquePointer?   // ook in deinit (Swift 6, iPhone)
    private var vectoren: [Float] = [], ids: [Int64] = []   // alle stukken in het geheugen, voor de cosinus
    private var vectorenVers = false
    /// Hoe zwaar de woordenlijst telt in de RRF (de vectorlijst telt 1).
    var woordGewicht = 1.0
    func zet(woordGewicht g: Double) { woordGewicht = g }
    static let versie = "2"

    init(pad: URL, inbed: Inbedder?, sleutel: SymmetricKey? = nil) throws {
      self.pad = pad; self.inbed = inbed; self.sleutel = sleutel
      var d: OpaquePointer?
      guard sqlite3_open_v2(pad.path, &d, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX, nil) == SQLITE_OK else {
        throw NSError(domain: "MijnMappen", code: 1)
      }
      db = d
      try Self.maak(d, versleuteld: sleutel != nil)
    }
    deinit { sqlite3_close(db) }

    /// Tabellen maken; een oud schema of een andere versleuteling (sleutel erbij of weg): alles opnieuw.
    private static func maak(_ db: OpaquePointer?, versleuteld: Bool) throws {
      func voer(_ s: String) throws {
        guard sqlite3_exec(db, s, nil, nil, nil) == SQLITE_OK else {
          throw NSError(domain: "MijnMappen", code: 2, userInfo: [NSLocalizedDescriptionKey: String(cString: sqlite3_errmsg(db))])
        }
      }
      try voer("PRAGMA journal_mode=WAL; PRAGMA foreign_keys=ON; CREATE TABLE IF NOT EXISTS meta(sleutel TEXT PRIMARY KEY, waarde TEXT);")
      var st: OpaquePointer?, oud: [String: String] = [:]
      if sqlite3_prepare_v2(db, "SELECT sleutel, waarde FROM meta", -1, &st, nil) == SQLITE_OK {
        while sqlite3_step(st) == SQLITE_ROW { oud[String(cString: sqlite3_column_text(st, 0))] = String(cString: sqlite3_column_text(st, 1)) }
      }
      sqlite3_finalize(st)
      let wil = ["versie": versie, "versleuteld": versleuteld ? "1" : "0"]
      if oud != wil {
        try voer("DROP TABLE IF EXISTS woorden; DROP TABLE IF EXISTS stukken; DROP TABLE IF EXISTS bestanden; DELETE FROM meta;")
        try voer("INSERT INTO meta VALUES('versie', '\(versie)'), ('versleuteld', '\(wil["versleuteld"]!)');")
      }
      try voer("""
      CREATE TABLE IF NOT EXISTS bestanden(id INTEGER PRIMARY KEY, pad TEXT UNIQUE NOT NULL, gewijzigd REAL, grootte INTEGER, soort TEXT);
      CREATE TABLE IF NOT EXISTS stukken(id INTEGER PRIMARY KEY, bestand INTEGER NOT NULL REFERENCES bestanden(id) ON DELETE CASCADE,
        pagina INTEGER, kop BLOB, tekst BLOB, vector BLOB);
      CREATE INDEX IF NOT EXISTS stukken_bestand ON stukken(bestand);
      CREATE VIRTUAL TABLE IF NOT EXISTS woorden USING fts5(tekst, naam, content='', contentless_delete=1, tokenize='unicode61 remove_diacritics 2');
      """)
    }

    // MARK: sqlite-hulp
    private static let tijdelijk = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
    private func voer(_ sql: String) throws {
      guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else {
        throw NSError(domain: "MijnMappen", code: 2, userInfo: [NSLocalizedDescriptionKey: String(cString: sqlite3_errmsg(db))])
      }
    }
    private func rijen(_ sql: String, _ args: [Any?] = [], _ elk: (OpaquePointer) -> Void) {
      var st: OpaquePointer?
      guard sqlite3_prepare_v2(db, sql, -1, &st, nil) == SQLITE_OK, let st else { return }
      defer { sqlite3_finalize(st) }
      for (i, a) in args.enumerated() {
        let n = Int32(i + 1)
        switch a {
        case let s as String: sqlite3_bind_text(st, n, s, -1, Self.tijdelijk)
        case let x as Int: sqlite3_bind_int64(st, n, Int64(x))
        case let x as Int64: sqlite3_bind_int64(st, n, x)
        case let x as Double: sqlite3_bind_double(st, n, x)
        case let d as Data: _ = d.withUnsafeBytes { sqlite3_bind_blob(st, n, $0.baseAddress, Int32(d.count), Self.tijdelijk) }
        default: sqlite3_bind_null(st, n)
        }
      }
      while sqlite3_step(st) == SQLITE_ROW { elk(st) }
    }
    private func zet(_ sql: String, _ args: [Any?] = []) { rijen(sql, args) { _ in } }
    private static func tekst(_ st: OpaquePointer, _ i: Int32) -> String { sqlite3_column_text(st, i).map { String(cString: $0) } ?? "" }
    private static func blob(_ st: OpaquePointer, _ i: Int32) -> Data {
      guard let b = sqlite3_column_blob(st, i) else { return Data() }
      return Data(bytes: b, count: Int(sqlite3_column_bytes(st, i)))
    }
    /// Tekst naar de schijf: versleuteld met de sleutel, anders gewoon UTF-8.
    private func dicht(_ s: String) -> Data {
      guard let sleutel, let d = try? AES.GCM.seal(Data(s.utf8), using: sleutel).combined else { return Data(s.utf8) }
      return d
    }
    private func open(_ d: Data) -> String {
      guard let sleutel else { return String(decoding: d, as: UTF8.self) }
      guard let doos = try? AES.GCM.SealedBox(combined: d), let o = try? AES.GCM.open(doos, using: sleutel) else { return "" }
      return String(decoding: o, as: UTF8.self)
    }

    // MARK: bijwerken

    /// Leest alles in `mappen` dat nieuw of veranderd is (datum + grootte), haalt weg wat er niet meer is: in deze mappen
    /// verdwenen, of uit een map die niet meer in de lijst staat.
    func werkBij(mappen: [URL], voortgang: @Sendable (String) -> Void = { _ in }) async -> Verslag {
      var v = Verslag()
      let begin = Date()
      var bekend: [String: (Double, Int)] = [:]
      let wortels = mappen.map { $0.standardizedFileURL.path }
      rijen("SELECT pad, gewijzigd, grootte FROM bestanden") { st in bekend[Self.tekst(st, 0)] = (sqlite3_column_double(st, 1), Int(sqlite3_column_int64(st, 2))) }
      var gezien = Set<String>()
      var wachtrij: [Wacht] = []
      let sleutels: [URLResourceKey] = [.isRegularFileKey, .contentModificationDateKey, .fileSizeKey]
      let meloMap = MeloMap.wortel
      for map in mappen {
        // Zonder .skipsHiddenFiles: zo zien we de plekhouders van iCloud (".Naam.pdf.icloud"); andere verborgen bestanden
        // en mappen slaan we hieronder zelf over.
        let e = FileManager.default.enumerator(at: map, includingPropertiesForKeys: sleutels, options: [.skipsPackageDescendants])
        var alles: [URL] = []
        while let u = e?.nextObject() as? URL {
          if MijnMappen.intern(u, meloMap: meloMap) { e?.skipDescendants(); continue }
          guard u.lastPathComponent.hasPrefix(".") else { alles.append(u); continue }
          if MijnMappen.iCloudNaam(u) != nil { alles.append(u) } else if (try? u.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true { e?.skipDescendants() }
        }
        alles.sort { $0.path < $1.path }
        for url in alles {
          if Task.isCancelled { break }
          // Alleen in iCloud: Apple vragen het op te halen, en de echte naam als gezien tellen (dan blijft wat al gelezen was).
          if let echt = MijnMappen.iCloudNaam(url) ?? (MijnMappen.opApparaat(url) ? nil : url) {
            gezien.insert(echt.standardizedFileURL.path)
            if MijnMappen.soort(echt) != nil, ((try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0) <= maxGrootte,
               v.uitICloud < MijnMappen.maxUitICloud, (try? FileManager.default.startDownloadingUbiquitousItem(at: echt)) != nil {
              v.uitICloud += 1
            }
            continue
          }
          guard let w = try? url.resourceValues(forKeys: Set(sleutels)), w.isRegularFile == true else { continue }
          let p = url.standardizedFileURL.path, datum = w.contentModificationDate?.timeIntervalSince1970 ?? 0, grootte = w.fileSize ?? 0
          guard gezien.insert(p).inserted else { continue }
          if let b = bekend[p], b.0 == datum, b.1 == grootte { v.ongewijzigd += 1; continue }
          var reden: String? = nil, stukken: [Stuk] = []
          let soort = MijnMappen.soort(url)
          if soort == nil { reden = url.pathExtension.isEmpty ? "zonder extensie" : url.pathExtension.lowercased() }
          else if grootte > maxGrootte { reden = "groter dan 20 MB" }
          else {
            let t0 = Date()
            let paginas = await MijnMappen.leesGecoordineerd(url)
            v.leesSeconden += Date().timeIntervalSince(t0)
            stukken = paginas.map { knip($0) } ?? []
            if paginas == nil { reden = "onleesbaar" } else if stukken.isEmpty { reden = "leeg" }
          }
          if let reden { v.overgeslagen[reden, default: 0] += 1 } else { v.gelezen += 1 }
          voortgang(url.lastPathComponent)
          wachtrij.append(Wacht(pad: p, gewijzigd: datum, grootte: grootte, soort: reden == nil ? soort! : "overgeslagen: " + reden!, stukken: stukken))
          if wachtrij.reduce(0, { $0 + $1.stukken.count }) >= 128 { await bewaar(&wachtrij, &v) }
        }
      }
      await bewaar(&wachtrij, &v)
      if Task.isCancelled { v.seconden = Date().timeIntervalSince(begin); return v }
      // Weg wat er niet meer is, of buiten de gekozen mappen valt. Losse stukken (los://…, Mijn papieren) beheert werkBijLos.
      // Ook wat al gelezen was maar van de app zelf is (MijnMappen.intern), zoals moeilijk-meting.txt van vóór 15 nov.
      let weg = bekend.keys.filter { p in p.hasPrefix("/") && !gezien.contains(p) }
        .filter { p in MijnMappen.intern(URL(fileURLWithPath: p), meloMap: meloMap)
          || !wortels.contains { p == $0 || p.hasPrefix($0 + "/") } || !FileManager.default.fileExists(atPath: p) }
      if !weg.isEmpty {
        try? voer("BEGIN")
        for p in weg { verwijder(p) }
        try? voer("COMMIT")
        v.verwijderd = weg.count; vectorenVers = false
      }
      v.seconden = Date().timeIntervalSince(begin)
      return v
    }
    func werkBij(map: URL) async -> Verslag { await werkBij(mappen: [map]) }

    struct Wacht { var pad: String, gewijzigd: Double, grootte: Int, soort: String, stukken: [Stuk] }

    /// Teksten die geen bestand zijn (Mijn papieren op de iPhone): sleutel "los://<bron>/<id>/<naam>", met een datum om te zien
    /// of ze veranderden. Wat niet meer in `items` staat (met dit voorvoegsel) gaat eruit.
    func werkBijLos(voorvoegsel: String, _ items: [(sleutel: String, gewijzigd: Double, paginas: [Pagina])]) async -> Verslag {
      var v = Verslag()
      var bekend: [String: Double] = [:]
      rijen("SELECT pad, gewijzigd FROM bestanden WHERE pad LIKE ?", [voorvoegsel + "%"]) { st in bekend[Self.tekst(st, 0)] = sqlite3_column_double(st, 1) }
      var wachtrij: [Wacht] = []
      for x in items {
        if bekend[x.sleutel] == x.gewijzigd { v.ongewijzigd += 1; continue }
        let s = knip(x.paginas)
        wachtrij.append(Wacht(pad: x.sleutel, gewijzigd: x.gewijzigd, grootte: 0, soort: "los", stukken: s))
        v.gelezen += 1
      }
      await bewaar(&wachtrij, &v)
      let nu = Set(items.map(\.sleutel))
      let weg = bekend.keys.filter { !nu.contains($0) }
      if !weg.isEmpty { try? voer("BEGIN"); for p in weg { verwijder(p) }; try? voer("COMMIT"); v.verwijderd = weg.count; vectorenVers = false }
      return v
    }

    private func verwijder(_ p: String) {
      zet("DELETE FROM woorden WHERE rowid IN (SELECT s.id FROM stukken s JOIN bestanden b ON b.id = s.bestand WHERE b.pad = ?)", [p])
      zet("DELETE FROM bestanden WHERE pad = ?", [p])   // stukken gaan mee (ON DELETE CASCADE)
    }

    /// Alles weg (opnieuw opbouwen).
    func wis() {
      try? voer("BEGIN; DELETE FROM woorden; DELETE FROM stukken; DELETE FROM bestanden; COMMIT; VACUUM;")
      vectorenVers = false
    }

    /// Vectoren voor alle stukken in de wachtrij (gesorteerd op lengte, in batches van 16), dan alles in één transactie.
    private func bewaar(_ wachtrij: inout [Wacht], _ v: inout Verslag) async {
      guard !wachtrij.isEmpty else { return }
      var zinnen: [(i: Int, j: Int, zin: String)] = []
      for (i, b) in wachtrij.enumerated() {
        let naam = URL(fileURLWithPath: b.pad).deletingPathExtension().lastPathComponent
        for (j, s) in b.stukken.enumerated() { zinnen.append((i, j, documentZin(naam, s.tekst))) }
      }
      zinnen.sort { $0.zin.count < $1.zin.count }
      var vec: [[[Float]]] = wachtrij.map { Array(repeating: [], count: $0.stukken.count) }
      let t0 = Date()
      for begin in stride(from: 0, to: inbed == nil ? 0 : zinnen.count, by: 16) {
        let deel = Array(zinnen[begin..<min(begin + 16, zinnen.count)])
        let uit = await inbed!(deel.map(\.zin))
        for (k, z) in deel.enumerated() where k < uit.count { vec[z.i][z.j] = kort(uit[k]) }
      }
      v.inbedSeconden += Date().timeIntervalSince(t0)
      try? voer("BEGIN")
      for (i, b) in wachtrij.enumerated() {
        verwijder(b.pad)
        // Lukte de vector van een stuk niet (MLX-fout, inbed gaf niets): gewijzigd 0, dan leest de volgende ronde dit bestand opnieuw.
        let mist = inbed != nil && vec[i].contains { $0.count != dimensies }
        zet("INSERT INTO bestanden(pad, gewijzigd, grootte, soort) VALUES(?,?,?,?)", [b.pad, mist ? 0 : b.gewijzigd, b.grootte, b.soort])
        let id = sqlite3_last_insert_rowid(db)
        let naam = URL(fileURLWithPath: b.pad).deletingPathExtension().lastPathComponent
        // Zonder inbedder geen vector (alleen woorden); met inbedder alleen stukken waarvan de vector lukte.
        for (j, s) in b.stukken.enumerated() where inbed == nil || vec[i][j].count == dimensies {
          zet("INSERT INTO stukken(bestand, pagina, kop, tekst, vector) VALUES(?,?,?,?,?)", [id, s.pagina, dicht(s.kop), dicht(s.tekst), vec[i][j].isEmpty ? nil : half(vec[i][j])])
          zet("INSERT INTO woorden(rowid, tekst, naam) VALUES(?,?,?)", [sqlite3_last_insert_rowid(db), s.tekst, naam])
          v.stukken += 1
        }
      }
      try? voer("COMMIT")
      wachtrij.removeAll(); vectorenVers = false
    }

    // MARK: stand

    var aantalStukken: Int { var n = 0; rijen("SELECT count(*) FROM stukken") { n = Int(sqlite3_column_int64($0, 0)) }; return n }

    func stand() -> Stand {
      var s = Stand()
      rijen("SELECT count(*) FROM bestanden WHERE soort NOT LIKE 'overgeslagen%'") { s.bestanden = Int(sqlite3_column_int64($0, 0)) }
      s.stukken = aantalStukken
      rijen("SELECT pad, soort FROM bestanden WHERE soort LIKE 'overgeslagen%' ORDER BY pad") { st in
        s.overgeslagen.append((Self.tekst(st, 0), String(Self.tekst(st, 1).dropFirst("overgeslagen: ".count))))
      }
      for p in [pad.path, pad.path + "-wal", pad.path + "-shm"] {
        s.bytes += (try? FileManager.default.attributesOfItem(atPath: p)[.size] as? Int) ?? 0
      }
      return s
    }

    // MARK: zoeken

    private func laadVectoren() {
      guard !vectorenVers else { return }
      var v: [Float] = [], i: [Int64] = []
      v.reserveCapacity(aantalStukken * dimensies)
      var rij = [Float](repeating: 0, count: dimensies)
      rijen("SELECT id, vector FROM stukken ORDER BY id") { st in
        guard sqlite3_column_bytes(st, 1) == Int32(dimensies * 2) else { return }
        let d = Self.blob(st, 1)
        rij.withUnsafeMutableBufferPointer { MijnMappen.vol(d, naar: $0.baseAddress!, aantal: dimensies) }
        v += rij; i.append(sqlite3_column_int64(st, 0))
      }
      vectoren = v; ids = i; vectorenVers = true
    }

    /// Cosinus van de vraag met elk stuk (vectoren zijn genormaliseerd: een matrix-vectorproduct).
    private func cosinussen(_ q: [Float]) -> [Float] {
      laadVectoren()
      var uit = [Float](repeating: 0, count: ids.count)
      guard !ids.isEmpty else { return uit }
      vDSP_mmul(vectoren, 1, q, 1, &uit, 1, vDSP_Length(ids.count), 1, vDSP_Length(dimensies))
      return uit
    }

    /// Woorden (BM25) en betekenis (cosinus) los, elk de beste 50; samen = Reciprocal Rank Fusion (k = 60).
    /// `binnen`: alleen bestanden onder deze paden (nil = alles).
    func zoek(_ vraag: String, methode: Methode = .samen, top: Int = 8, voorvoegsel: Bool = true, binnen: [String]? = nil) async -> [Treffer] {
      let lijst = 50
      var toegestaan: Set<Int64>? = nil
      if let binnen {
        var s = Set<Int64>()
        rijen("SELECT s.id, b.pad FROM stukken s JOIN bestanden b ON b.id = s.bestand") { st in
          let p = Self.tekst(st, 1)
          if binnen.contains(where: { p == $0 || p.hasPrefix($0 + "/") }) { s.insert(sqlite3_column_int64(st, 0)) }
        }
        toegestaan = s
      }
      var woord: [(Int64, Double)] = []
      if methode != .vector {
        let t = termen(vraag)
        if !t.isEmpty {
          rijen("SELECT rowid, bm25(woorden, 1.0, 2.0) AS s FROM woorden WHERE woorden MATCH ? ORDER BY s LIMIT \(lijst * 4)",
                [ftsVraag(t, voorvoegsel: voorvoegsel)]) { st in
            let id = sqlite3_column_int64(st, 0)
            if toegestaan?.contains(id) ?? true, woord.count < lijst { woord.append((id, -sqlite3_column_double(st, 1))) }
          }
        }
      }
      var cos: [Int64: Float] = [:]
      var vector: [(Int64, Double)] = []
      let q = inbed == nil ? nil : await inbed!([vraagZin(vraag)]).first.map(kort)
      if let q {
        let c = cosinussen(q)
        for (k, id) in ids.enumerated() { cos[id] = c[k] }
        if methode != .woorden {
          vector = c.indices.filter { toegestaan?.contains(ids[$0]) ?? true }.sorted { c[$0] > c[$1] }.prefix(lijst).map { (ids[$0], Double(c[$0])) }
        }
      }
      var score: [Int64: Double] = [:]
      switch methode {
      case .woorden: for (id, s) in woord { score[id] = s }
      case .vector: for (id, s) in vector { score[id] = s }
      case .samen:
        for (r, (id, _)) in woord.enumerated() { score[id, default: 0] += woordGewicht / Double(60 + r + 1) }
        for (r, (id, _)) in vector.enumerated() { score[id, default: 0] += 1 / Double(60 + r + 1) }
      }
      let beste = score.sorted { $0.value > $1.value }.prefix(top)
      var uit: [Treffer] = []
      for (id, s) in beste {
        rijen("SELECT b.pad, s.pagina, s.kop, s.tekst FROM stukken s JOIN bestanden b ON b.id = s.bestand WHERE s.id = ?", [id]) { st in
          uit.append(Treffer(stuk: id, pad: Self.tekst(st, 0), pagina: Int(sqlite3_column_int(st, 1)), kop: open(Self.blob(st, 2)),
                             tekst: open(Self.blob(st, 3)), score: s, cosinus: cos[id] ?? 0))
        }
      }
      return uit
    }

    /// Per bestand de beste score uit de treffers, beste eerst.
    static func perBestand(_ t: [Treffer]) -> [(pad: String, score: Double, cosinus: Float)] {
      var beste: [String: (Double, Float)] = [:]
      for x in t {
        let b = beste[x.pad] ?? (-.infinity, -1)
        beste[x.pad] = (max(b.0, x.score), max(b.1, x.cosinus))
      }
      return beste.map { ($0.key, $0.value.0, $0.value.1) }.sorted { $0.score > $1.score }
    }

    // MARK: voor de tools

    /// Bestanden in de index (niet de overgeslagen), met een filter op naam (stukje, zonder hoofdletters/accenten), soort
    /// (pdf, docx, …) en jaar (in de naam of de datum van het bestand). Nieuwste eerst.
    func vind(naam: String? = nil, soort: String? = nil, jaar: Int? = nil, binnen: [String]? = nil, max: Int = 20) -> [BestandInfo] {
      var uit: [BestandInfo] = []
      let n = naam.map { $0.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).lowercased() }
      let woorden = n.map { MijnMappen.termen($0) } ?? []
      rijen("SELECT pad, gewijzigd, grootte, soort FROM bestanden WHERE soort NOT LIKE 'overgeslagen%' ORDER BY gewijzigd DESC") { st in
        let p = Self.tekst(st, 0), datum = Date(timeIntervalSince1970: sqlite3_column_double(st, 1)), s = Self.tekst(st, 3)
        if let binnen, !binnen.contains(where: { p == $0 || p.hasPrefix($0 + "/") }) { return }
        let bestandsnaam = (p as NSString).lastPathComponent.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).lowercased()
        if !woorden.isEmpty, !woorden.allSatisfy({ bestandsnaam.contains($0) || p.lowercased().contains($0) }) { return }
        if let soort, !soort.isEmpty, s != soort.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ".")) { return }
        if let jaar {
          let j = Calendar.current.component(.year, from: datum)
          let onder = binnen?.first(where: { p.hasPrefix($0 + "/") }).map { String(p.dropFirst($0.count)) } ?? bestandsnaam
          if j != jaar && !onder.contains(String(jaar)) { return }
        }
        if uit.count < max { uit.append(BestandInfo(pad: p, gewijzigd: datum, grootte: Int(sqlite3_column_int64(st, 2)), soort: s)) }
      }
      return uit
    }

    /// Alle bestanden (ook de overgeslagen), voor toon_map.
    func alle() -> [BestandInfo] {
      var uit: [BestandInfo] = []
      rijen("SELECT pad, gewijzigd, grootte, soort FROM bestanden ORDER BY pad") { st in
        uit.append(BestandInfo(pad: Self.tekst(st, 0), gewijzigd: Date(timeIntervalSince1970: sqlite3_column_double(st, 1)),
                               grootte: Int(sqlite3_column_int64(st, 2)), soort: Self.tekst(st, 3)))
      }
      return uit
    }
  }
}
