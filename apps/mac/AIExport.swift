// Je export uit een andere AI in Melo's geheugen (30 nov 2026: "uit andere ai is het een zip file / die moet ik er gwn in
// kunnen gooien en dan komt alles in het melo geheugen").
//
// Je sleept het zip-bestand dat ChatGPT of Claude je mailt (Instellingen › Gegevens exporteren) op "Haal op uit een andere AI",
// of je kiest het. Melo leest het hier, op je eigen toestel; niets gaat naar een server. Wat Melo eruit haalt:
// - ChatGPT: wat je bij "Over jou" (custom instructions) schreef, en zinnen over jezelf uit je eigen berichten.
// - Claude: het geheugen van Claude (memories.json), je voornaam (users.json) en zinnen over jezelf uit je eigen berichten.
// Antwoorden van de andere AI tellen niet: alleen wat jij zelf schreef of wat die AI als geheugen over je bewaarde. Alles is
// alleen gegevens: Melo voert er nooit iets uit. Je ziet de lijst eerst en kiest zelf wat erbij komt; daarna kan Zet terug.
//
// Puur Foundation + Compression, zodat de Mac, de iPhone en de toets (toets-aiexport) dezelfde code draaien.
import Foundation
import Compression

// MARK: - Zip lezen

/// Een eenvoudige lezer voor zip-bestanden: de centrale map, opgeslagen (0) en deflate (8), ook zip64. Leest een bestand pas als
/// je erom vraagt, uit een gemapt bestand, dus ook een export van een paar GB past.
struct ZipLezer {
  struct Stuk { let naam: String; let methode: UInt16; let gepakt: UInt64; let maat: UInt64; let plek: UInt64 }
  enum Fout: Error, Equatable { case geenZip, kapot, teGroot, onbekendeMethode(UInt16) }

  let data: Data
  let stukken: [Stuk]
  /// Groter dan dit pakt Melo een los bestand niet uit (een conversations.json is meestal tientallen MB).
  static let maxStuk: UInt64 = 1_500_000_000

  init(url: URL) throws { try self.init(data: Data(contentsOf: url, options: .alwaysMapped)) }

  init(data: Data) throws {
    self.data = data
    let n = data.count
    guard n >= 22 else { throw Fout.geenZip }
    // Het einde van de centrale map, van achter naar voren (opmerking hooguit 65535 tekens).
    var eind = -1
    var i = n - 22
    let ondergrens = max(0, n - 22 - 65_535)
    while i >= ondergrens {
      if Self.u32(data, i) == 0x06054b50 { eind = i; break }
      i -= 1
    }
    guard eind >= 0 else { throw Fout.geenZip }
    var aantal = UInt64(Self.u16(data, eind + 10) ?? 0)
    var mapPlek = UInt64(Self.u32(data, eind + 16) ?? 0)
    if mapPlek == 0xFFFF_FFFF || aantal == 0xFFFF, eind >= 20, Self.u32(data, eind - 20) == 0x07064b50,
       let z = Self.u64(data, eind - 20 + 8), z < UInt64(n), Self.u32(data, Int(z)) == 0x06064b50 {
      aantal = Self.u64(data, Int(z) + 32) ?? aantal
      mapPlek = Self.u64(data, Int(z) + 48) ?? mapPlek
    }
    guard mapPlek < UInt64(n) else { throw Fout.kapot }
    var p = Int(mapPlek)
    var uit: [Stuk] = []
    var k: UInt64 = 0
    while k < aantal, Self.u32(data, p) == 0x02014b50 {
      guard let methode = Self.u16(data, p + 10), let g32 = Self.u32(data, p + 20), let m32 = Self.u32(data, p + 24),
            let nl = Self.u16(data, p + 28), let el = Self.u16(data, p + 30), let cl = Self.u16(data, p + 32),
            let o32 = Self.u32(data, p + 42), p + 46 + Int(nl) + Int(el) <= n else { throw Fout.kapot }
      let naamData = data.subdata(in: (data.startIndex + p + 46)..<(data.startIndex + p + 46 + Int(nl)))
      let naam = String(data: naamData, encoding: .utf8) ?? String(decoding: naamData, as: UTF8.self)
      var gepakt = UInt64(g32), maat = UInt64(m32), plek = UInt64(o32)
      // Zip64: de echte maten staan in het extra veld 0x0001, in deze volgorde en alleen voor wat 0xFFFFFFFF is.
      var e = p + 46 + Int(nl)
      let eEind = e + Int(el)
      while e + 4 <= eEind {
        guard let id = Self.u16(data, e), let len = Self.u16(data, e + 2) else { break }
        if id == 0x0001 {
          var q = e + 4
          if m32 == 0xFFFF_FFFF, let v = Self.u64(data, q) { maat = v; q += 8 }
          if g32 == 0xFFFF_FFFF, let v = Self.u64(data, q) { gepakt = v; q += 8 }
          if o32 == 0xFFFF_FFFF, let v = Self.u64(data, q) { plek = v }
        }
        e += 4 + Int(len)
      }
      uit.append(Stuk(naam: naam, methode: methode, gepakt: gepakt, maat: maat, plek: plek))
      p = eEind + Int(cl)
      k += 1
    }
    stukken = uit
  }

  /// De inhoud van één bestand in de zip.
  func lees(_ s: Stuk) throws -> Data {
    guard s.maat <= Self.maxStuk, s.gepakt <= Self.maxStuk else { throw Fout.teGroot }
    let n = data.count
    // Eerst controleren, dan pas omzetten: een vals zip64-veld (plek 2^63) liet Int() crashen (toets-aiexport, 30 nov).
    guard s.plek < UInt64(n) else { throw Fout.kapot }
    let p = Int(s.plek)
    guard Self.u32(data, p) == 0x04034b50, let nl = Self.u16(data, p + 26), let el = Self.u16(data, p + 28) else { throw Fout.kapot }
    let begin = p + 30 + Int(nl) + Int(el)
    guard begin <= n, UInt64(n - begin) >= s.gepakt else { throw Fout.kapot }
    let ruw = data.subdata(in: (data.startIndex + begin)..<(data.startIndex + begin + Int(s.gepakt)))
    switch s.methode {
    case 0: return ruw
    case 8:
      if s.maat == 0 { return Data() }
      // Eén byte ruimte extra: komt er meer uit dan de zip zegt, dan klopt de maat niet en is het bestand kapot.
      var uit = Data(count: Int(s.maat) + 1)
      let gelukt = uit.withUnsafeMutableBytes { d in
        ruw.withUnsafeBytes { b in
          compression_decode_buffer(d.bindMemory(to: UInt8.self).baseAddress!, Int(s.maat) + 1,
                                    b.bindMemory(to: UInt8.self).baseAddress!, ruw.count, nil, COMPRESSION_ZLIB)
        }
      }
      guard gelukt == Int(s.maat) else { throw Fout.kapot }
      uit.removeLast()
      return uit
    default: throw Fout.onbekendeMethode(s.methode)
    }
  }

  // Kleine getallen, little-endian, nooit buiten de data.
  static func u16(_ d: Data, _ i: Int) -> UInt16? {
    guard i >= 0, i + 2 <= d.count else { return nil }
    let b = d.startIndex + i
    return UInt16(d[b]) | UInt16(d[b + 1]) << 8
  }
  static func u32(_ d: Data, _ i: Int) -> UInt32? {
    guard i >= 0, i + 4 <= d.count else { return nil }
    let b = d.startIndex + i
    return UInt32(d[b]) | UInt32(d[b + 1]) << 8 | UInt32(d[b + 2]) << 16 | UInt32(d[b + 3]) << 24
  }
  static func u64(_ d: Data, _ i: Int) -> UInt64? {
    guard let a = u32(d, i), let b = u32(d, i + 4) else { return nil }
    return UInt64(a) | UInt64(b) << 32
  }
}

// MARK: - Wat erin staat

enum AIExport {
  enum Bron: String, Equatable, Sendable {
    case chatgpt = "ChatGPT", claude = "Claude", gemini = "Gemini", grok = "Grok", copilot = "Copilot", perplexity = "Perplexity",
         lechat = "Le Chat", deepseek = "DeepSeek", meta = "Meta AI", onbekend = ""
    /// Uit de namen van de bestanden (30 nov: "van elke AI moet gwn werken").
    static func raad(_ paden: [String]) -> Bron {
      let p = paden.joined(separator: " ").lowercased()
      for (w, b) in [("gemini", Bron.gemini), ("bard", .gemini), ("grok", .grok), ("copilot", .copilot), ("perplexity", .perplexity),
                     ("mistral", .lechat), ("le chat", .lechat), ("lechat", .lechat), ("deepseek", .deepseek), ("meta ai", .meta),
                     ("claude", .claude), ("chatgpt", .chatgpt), ("openai", .chatgpt)] where p.contains(w) { return b }
      return .onbekend
    }
  }

  struct Vondst: Equatable, Sendable {
    var bron: Bron = .onbekend
    var naam: String?
    var feiten: [String] = []
    var gesprekken = 0
    /// Hoeveel van je eigen berichten Melo las.
    var berichten = 0
  }

  enum Fout: Error, Equatable { case geenExport, teGroot, kapot }

  /// Hooguit zoveel feiten uit één export: Over jou blijft overzichtelijk.
  static let maxFeiten = 300

  /// Een zip of een losse .json uit ChatGPT of Claude.
  /// `voortgang` (1 dec, import met voortgang): (gesprekken gelezen, gesprekken in totaal), af en toe, vanaf de achtergrond.
  static func lees(url: URL, voortgang: (@Sendable (Int, Int) -> Void)? = nil) throws -> Vondst {
    if tekstSoorten.contains(url.pathExtension.lowercased()) {
      let d = try Data(contentsOf: url, options: .alwaysMapped)
      return try lees(bestanden: [url.lastPathComponent: d], voortgang: voortgang)
    }
    let zip: ZipLezer
    do { zip = try ZipLezer(url: url) } catch { throw Fout.geenExport }
    var bestanden: [String: Data] = [:]
    // Google Takeout met meer dan Gemini (Keep, Mail, Foto's): alleen de mappen van Gemini (of Bard) lezen.
    let alleGemini = zip.stukken.filter { $0.naam.lowercased().contains("takeout/") }.isEmpty ? nil
      : zip.stukken.filter { let n = $0.naam.lowercased(); return n.contains("gemini") || n.contains("bard") }
    for s in (alleGemini ?? zip.stukken) where telt(s.naam) {
      do { bestanden[s.naam] = try zip.lees(s) }
      catch ZipLezer.Fout.teGroot { throw Fout.teGroot }
      catch { continue }
    }
    return try lees(bestanden: bestanden, voortgang: voortgang)
  }

  /// Bestanden met tekst die Melo leest. Geen foto's, audio of video.
  static let tekstSoorten: Set<String> = ["json", "md", "markdown", "txt", "html", "htm", "csv"]

  /// Welke bestanden uit de zip Melo leest: alle tekst (gesprekken, geheugen, je naam), uit elke AI. Geen foto's of audio.
  static func telt(_ pad: String) -> Bool {
    let n = (pad as NSString).lastPathComponent.lowercased()
    guard !n.hasPrefix("._"), !pad.contains("__MACOSX"), !pad.hasSuffix("/") else { return false }
    return tekstSoorten.contains((n as NSString).pathExtension)
  }

  static func lees(bestanden: [String: Data], voortgang: (@Sendable (Int, Int) -> Void)? = nil) throws -> Vondst {
    var v = Vondst()
    var eigen: [String] = []      // jouw berichten, oudste eerst
    var geheugen: [String] = []   // wat de andere AI over je bewaarde of wat jij bij "Over jou" schreef
    var herkend = false
    var regels: [String] = []     // losse regels uit een geheugenbestand (.md, .txt), elk een feit
    for (pad, d) in bestanden.sorted(by: { $0.key < $1.key }) {
      let n = (pad as NSString).lastPathComponent.lowercased()
      let soort = (n as NSString).pathExtension
      if soort != "json" {
        let tekst = String(decoding: d, as: UTF8.self)
        switch soort {
        case "html", "htm":
          let (zelf, gezien) = html(tekst)
          if !zelf.isEmpty { herkend = true; eigen += zelf; v.gesprekken += gezien }
        case "csv":
          let r = tekst.components(separatedBy: .newlines).filter { !$0.isEmpty }
          if !r.isEmpty { herkend = true; eigen += r }
        default:
          let (zelf, feiten) = platteTekst(tekst)
          if !zelf.isEmpty || !feiten.isEmpty { herkend = true; eigen += zelf; regels += feiten }
        }
        continue
      }
      guard let o = try? JSONSerialization.jsonObject(with: d, options: [.fragmentsAllowed]) else { continue }
      if n.hasPrefix("conversations"), let lijst = o as? [[String: Any]],
         lijst.contains(where: { $0["mapping"] != nil || $0["chat_messages"] != nil }) {
        for (i, g) in lijst.enumerated() {
          if i % 50 == 0 || i == lijst.count - 1 { voortgang?(i + 1, lijst.count) }
          if let mapping = g["mapping"] as? [String: Any] {
            herkend = true; v.gesprekken += 1
            v.bron = mapping.values.contains { (($0 as? [String: Any])?["message"] as? [String: Any])?["fragments"] != nil } ? .deepseek : .chatgpt
            let (berichten, over) = chatgpt(mapping)
            eigen += berichten; geheugen += over
          } else if let msgs = g["chat_messages"] as? [[String: Any]] {
            herkend = true; v.bron = .claude; v.gesprekken += 1
            for m in msgs where (m["sender"] as? String) == "human" {
              if let t = claudeTekst(m), !t.isEmpty { eigen.append(t) }
            }
          }
        }
      } else if n.hasPrefix("memories") {
        herkend = true; if v.bron == .onbekend { v.bron = .claude }
        geheugen += teksten(o)
      } else if n == "users.json", let lijst = o as? [[String: Any]], let vol = lijst.first?["full_name"] as? String {
        let voor = vol.split(separator: " ").first.map(String.init) ?? ""
        if !voor.isEmpty, voor.count <= 40, !heeftMail(voor) { v.naam = voor }
      } else {
        // Elke andere AI (Gemini, Grok, Copilot, Perplexity, Le Chat, DeepSeek …): zoek in de JSON naar berichten van jou en
        // naar wat de AI als geheugen over je bewaarde.
        var z = Zoeker()
        z.zoek(o, diepte: 0)
        if !z.eigen.isEmpty || !z.geheugen.isEmpty { herkend = true; eigen += z.eigen; geheugen += z.geheugen; v.gesprekken += z.gesprekken }
      }
    }
    guard herkend else { throw Fout.geenExport }
    if v.bron == .onbekend { v.bron = Bron.raad(Array(bestanden.keys)) }
    v.berichten = eigen.count
    // Eerst wat de andere AI al als geheugen had (dat is al samengevat), dan zinnen uit je eigen berichten.
    var feiten: [String] = [], gezien = Set<String>()
    func zet(_ f: String) {
      let k = sleutel(f)
      guard !k.isEmpty, !isPad(f), !f.contains("/Users/"), !heeftMail(f), !isInleiding(f), !isGeheim(f), gezien.insert(k).inserted, feiten.count < maxFeiten else { return }
      feiten.append(f)
    }
    for blok in geheugen {
      let r = Overnemen.lees(zonderKopjes(blok))
      if v.naam == nil, let n = r.naam, !heeftMail(n) { v.naam = n }
      // Een kopje als "Work context" is geen feit: minstens drie woorden.
      r.feiten.filter { $0.split(separator: " ").count >= 3 }.forEach(zet)
    }
    for r in regels {
      let o = Overnemen.lees(r)
      if v.naam == nil, let n = o.naam, !heeftMail(n) { v.naam = n.split(separator: " ").first.map(String.init) }
      o.feiten.filter { $0.split(separator: " ").count >= 2 }.forEach(zet)
    }
    zelfFeiten(uit: eigen).forEach(zet)
    v.feiten = feiten
    return v
  }

  /// ChatGPT: jouw berichten (author.role == user) op volgorde van tijd, en wat je bij "Over jou" schreef.
  private static func chatgpt(_ mapping: [String: Any]) -> (berichten: [(String)], over: [String]) {
    var met: [(Double, String)] = [], over: [String] = []
    for case let knoop as [String: Any] in mapping.values {
      guard let m = knoop["message"] as? [String: Any] else { continue }
      // DeepSeek: dezelfde mapping, maar message.fragments met type REQUEST (jij) en RESPONSE (de AI).
      if let fr = m["fragments"] as? [[String: Any]] {
        let t = fr.filter { ($0["type"] as? String)?.uppercased() == "REQUEST" }.compactMap { $0["content"] as? String }.joined(separator: "\n")
        if !t.isEmpty { met.append((0, t)) }
        continue
      }
      guard let c = m["content"] as? [String: Any] else { continue }
      let rol = (m["author"] as? [String: Any])?["role"] as? String
      if (c["content_type"] as? String) == "user_editable_context" {
        if let p = c["user_profile"] as? String, !p.isEmpty { over.append(zonderInleiding(p)) }
        continue
      }
      guard rol == "user" else { continue }
      if let meta = m["metadata"] as? [String: Any], (meta["is_user_system_message"] as? Bool) == true { continue }
      let delen = (c["parts"] as? [Any])?.compactMap { $0 as? String } ?? []
      let t = delen.joined(separator: "\n")
      if !t.isEmpty { met.append(((m["create_time"] as? Double) ?? 0, t)) }
    }
    return (met.sorted { $0.0 < $1.0 }.map(\.1), over)
  }

  private static func claudeTekst(_ m: [String: Any]) -> String? {
    if let t = m["text"] as? String, !t.isEmpty { return t }
    let delen = (m["content"] as? [[String: Any]])?.compactMap { ($0["type"] as? String) == "text" ? $0["text"] as? String : nil } ?? []
    return delen.isEmpty ? nil : delen.joined(separator: "\n")
  }

  /// Alle tekst in een stuk JSON (memories.json heeft per versie een andere vorm), zonder sleutels als uuid of datums.
  static func teksten(_ o: Any, diepte: Int = 0) -> [String] {
    guard diepte < 8 else { return [] }
    if let s = o as? String { return s.count >= 12 && s.contains(" ") ? [s] : [] }
    if let a = o as? [Any] { return a.flatMap { teksten($0, diepte: diepte + 1) } }
    if let d = o as? [String: Any] {
      return d.sorted { $0.key < $1.key }.filter { !["uuid", "id", "created_at", "updated_at", "account_uuid"].contains($0.key) }
        // Hoe de AI moet antwoorden (about_model_message bij ChatGPT) is geen feit over jou.
        .filter { let l = $0.key.lowercased(); return !(l.contains("about_model") || l.contains("model_message") || l.contains("response_instruction")) }
        .flatMap { teksten($0.value, diepte: diepte + 1) }
    }
    return []
  }

  // MARK: elke andere AI

  /// Loopt door JSON van een onbekende AI. Een bericht van jou herkent hij aan role/author/sender/from/speaker/type = user,
  /// human, me of request, of aan een sleutel als prompt of query. Geheugen aan sleutels als memory, user_profile, about_me,
  /// custom_instructions of bio. Gemini (Google Takeout, MyActivity.json): "Prompted …" in de titel.
  struct Zoeker {
    var eigen: [String] = [], geheugen: [String] = [], gesprekken = 0
    private var stappen = 0
    static let wie: Set<String> = ["user", "human", "me", "request", "usermessage", "user_message"]
    static let nietJij: Set<String> = ["assistant", "ai", "bot", "model", "system", "tool", "tool_use", "tool_result", "function", "response",
                                       "developer", "gemini", "grok", "copilot", "claude", "chatgpt", "agent"]
    static let tekstSleutels = ["content", "text", "message", "parts", "body", "value", "fragments"]
    static let vraagSleutels: Set<String> = ["prompt", "query", "question", "user_message", "usermessage", "user_input", "input"]
    static let geheugenSleutels = ["memor", "user_profile", "about_me", "about_user", "aboutme", "custom_instruction", "personalization", "bio"]

    mutating func zoek(_ o: Any, diepte: Int) {
      stappen += 1
      guard diepte < 14, stappen < 2_000_000 else { return }
      if let a = o as? [Any] { a.forEach { zoek($0, diepte: diepte + 1) }; return }
      guard let d = o as? [String: Any] else { return }
      if d["messages"] != nil || d["chat_messages"] != nil || d["mapping"] != nil || d["responses"] != nil { gesprekken += 1 }
      // Gemini in Google Takeout: {"header": "Gemini Apps", "title": "Prompted …"}
      if let h = d["header"] as? String, ["gemini", "bard"].contains(where: { h.lowercased().contains($0) }), let t = d["title"] as? String {
        if let p = AIExport.zonderPrompted(t) { eigen.append(p); gesprekken += 1 }
        return
      }
      let rol = [d["role"], (d["author"] as? [String: Any])?["role"], d["author"], d["sender"], d["from"], d["speaker"], d["type"]]
        .compactMap { ($0 as? String)?.lowercased() }
      if rol.contains(where: Self.wie.contains) {
        for k in Self.tekstSleutels { if let t = d[k], let s = Self.tekst(t), !s.isEmpty { eigen.append(s); break } }
        return
      }
      // Een bericht van de AI, een tool of het systeem: daarin niet verder zoeken (een tool-aanroep met "query" is niet van jou).
      if rol.contains(where: Self.nietJij.contains) { return }
      for (k, w) in d {
        let l = k.lowercased()
        if Self.vraagSleutels.contains(l), let s = w as? String, !s.isEmpty { eigen.append(s); continue }
        if l.contains("about_model") || l.contains("model_message") || l.contains("response_instruction") { continue }   // hoe de AI moet antwoorden
        if Self.geheugenSleutels.contains(where: { l.contains($0) }) {
          let t = AIExport.teksten(w)
          if !t.isEmpty { geheugen += t; continue }
        }
        zoek(w, diepte: diepte + 1)
      }
    }
    /// Tekst uit een string, een lijst van strings of van {text: …}.
    static func tekst(_ o: Any) -> String? {
      if let s = o as? String { return s }
      if let a = o as? [Any] {
        let delen = a.compactMap { ($0 as? String) ?? (($0 as? [String: Any])?["text"] as? String) ?? (($0 as? [String: Any])?["content"] as? String) }
        return delen.isEmpty ? nil : delen.joined(separator: "\n")
      }
      if let d = o as? [String: Any] { return (d["text"] as? String) ?? (d["parts"]).flatMap(tekst) }
      return nil
    }
  }

  /// "Prompted wat is…" (Gemini in Takeout, in het Engels; in het Nederlands "Prompt gegeven:" e.d.) → je eigen vraag.
  static func zonderPrompted(_ t: String) -> String? {
    let s = t.replacingOccurrences(of: "\u{00A0}", with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    for b in ["Prompted ", "Prompt gegeven: ", "Prompt gegeven ", "Gevraagd: ", "Vroeg ", "Asked ", "Hat folgenden Prompt eingegeben: ", "Prompt: "]
      where s.hasPrefix(b) { return String(s.dropFirst(b.count)) }
    return nil
  }

  /// HTML (Gemini MyActivity.html, of een export als webpagina) als regels tekst. Staan er "Prompted …"-regels in, dan alleen die.
  static func html(_ h: String) -> (eigen: [String], gesprekken: Int) {
    var t = h
    for tag in ["<br>", "<br/>", "<br />", "</p>", "</div>", "</li>", "</tr>", "</h1>", "</h2>", "</h3>"] {
      t = t.replacingOccurrences(of: tag, with: "\n", options: .caseInsensitive)
    }
    t = t.replacingOccurrences(of: "<script[\\s\\S]*?</script>", with: "", options: [.regularExpression, .caseInsensitive])
    t = t.replacingOccurrences(of: "<style[\\s\\S]*?</style>", with: "", options: [.regularExpression, .caseInsensitive])
    t = t.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
    for (a, b) in [("&nbsp;", " "), ("&amp;", "&"), ("&quot;", "\""), ("&#39;", "'"), ("&apos;", "'"), ("&lt;", "<"), ("&gt;", ">")] {
      t = t.replacingOccurrences(of: a, with: b)
    }
    let r = t.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    let prompts = r.compactMap(zonderPrompted)
    return prompts.isEmpty ? (r, 0) : (prompts, prompts.count)
  }

  /// Een tekstbestand (.md, .txt). Een gesprek ("Jij: …", "User: …", "You: …") geeft jouw regels; anders is het een
  /// geheugenbestand (zoals de export van het geheugen van Claude: losse .md met regels over jou) en is elke regel een feit.
  static func platteTekst(_ t: String) -> (eigen: [String], regels: [String]) {
    let r = t.components(separatedBy: .newlines)
    let sprekers = ["user:", "you:", "jij:", "ik:", "human:", "me:", "du:", "vous:", "tú:", "### user", "## user", "**user**", "**you**"]
    let wieAnders = ["assistant:", "ai:", "chatgpt:", "claude:", "gemini:", "grok:", "copilot:", "bot:", "### assistant", "## assistant", "**assistant**"]
    let gesprek = r.contains { l in let x = l.trimmingCharacters(in: .whitespaces).lowercased(); return wieAnders.contains { x.hasPrefix($0) } }
    if gesprek {
      var uit: [String] = [], vanMij = false
      for l in r {
        let x = l.trimmingCharacters(in: .whitespaces), k = x.lowercased()
        if let s = sprekers.first(where: { k.hasPrefix($0) }) {
          vanMij = true
          let rest = String(x.dropFirst(s.count)).trimmingCharacters(in: CharacterSet(charactersIn: " *#:"))
          if !rest.isEmpty { uit.append(rest) }
        } else if wieAnders.contains(where: { k.hasPrefix($0) }) { vanMij = false }
        else if vanMij, !x.isEmpty { uit.append(x) }
      }
      return (uit, [])
    }
    // Geheugen: front matter (--- … ---) met description telt mee, name niet; kopjes (#) niet.
    var uit: [String] = [], inKop = false, eerste = true
    for l in r {
      let x = l.trimmingCharacters(in: .whitespaces)
      if x == "---", eerste || inKop { inKop.toggle(); eerste = false; continue }
      if !x.isEmpty { eerste = false }
      if inKop {
        if x.lowercased().hasPrefix("description:") {
          let w = x.dropFirst("description:".count).trimmingCharacters(in: CharacterSet(charactersIn: " \"'"))
          // "Read when he mentions …" is een aanwijzing voor de AI, geen feit over jou.
          let l = w.lowercased()
          if !w.isEmpty, !["read when", "use when", "load when", "lees als", "gebruik als"].contains(where: { l.hasPrefix($0) }) { uit.append(w) }
        }
        continue
      }
      guard !x.isEmpty, !x.hasPrefix("#") else { continue }
      // [[product-ideas]] (een link naar een ander bestand) wordt gewoon het woord.
      let schoon = x.replacingOccurrences(of: "[[", with: "").replacingOccurrences(of: "]]", with: "")
      // Een regel die doorloopt (begint met een kleine letter of een haakje, geen opsommingsteken): bij de vorige.
      let opsomming = ["- ", "* ", "• "].contains { schoon.hasPrefix($0) } || schoon.first?.isNumber == true
      if !opsomming, let f = schoon.first, f.isLowercase || ")](".contains(f), !uit.isEmpty { uit[uit.count - 1] += " " + schoon; continue }
      uit.append(schoon)
    }
    return ([], uit)
  }

  // MARK: zinnen over jezelf

  /// Begin van een zin over jezelf die blijft (wie je bent, waar je woont, wie bij je hoort).
  static let begin: [String] = [
    "ik ben ", "ik woon ", "ik werk ", "ik heet ", "mijn naam is ", "ik heb een ", "ik heb twee ", "ik heb drie ", "ik heb vier ",
    "ik studeer ", "ik eet geen ", "ik drink geen ", "ik hou van ", "ik houd van ", "ik speel ", "ik sport ", "ik zit op ", "ik rijd ",
    "mijn vrouw ", "mijn man ", "mijn vriendin ", "mijn vriend ", "mijn partner ", "mijn zus ", "mijn broer ", "mijn dochter ",
    "mijn zoon ", "mijn moeder ", "mijn vader ", "mijn hond ", "mijn kat ", "mijn bedrijf ", "mijn kinderen ",
    "i am ", "i'm ", "i’m ", "i live ", "i work ", "my name is ", "i have a ", "i have two ", "i have three ", "i study ",
    "i don't eat ", "i don’t eat ", "i love ", "i play ", "i run a ", "i own a ",
    "my wife ", "my husband ", "my girlfriend ", "my boyfriend ", "my partner ", "my sister ", "my brother ", "my daughter ",
    "my son ", "my mother ", "my mom ", "my father ", "my dad ", "my dog ", "my cat ", "my company ", "my kids ",
  ]
  /// Begint zo, maar gaat over nu of over een vraag, niet over jou.
  static let geenFeit: [String] = [
    "ik ben aan het", "ik ben benieuwd", "ik ben op zoek", "ik ben bezig", "ik ben niet zeker", "ik ben het niet", "ik ben er",
    "ik heb een vraag", "ik heb een probleem", "ik heb een fout", "ik heb een error", "ik heb een idee", "ik heb een tekst",
    "ik werk aan ", "ik werk nu ", "ik hou van je", "ik ben klaar", "ik ben het eens",
    "i am trying", "i'm trying", "i’m trying", "i am looking", "i'm looking", "i’m looking", "i'm not sure", "i’m not sure",
    "i am not sure", "i'm going to", "i’m going to", "i am going to", "i'm wondering", "i’m wondering", "i'm getting", "i’m getting",
    "i am getting", "i have a question", "i have a problem", "i have an error", "i have a file", "i'm working on", "i’m working on",
    "i am working on", "i'm sorry", "i’m sorry", "i'm done", "i’m done", "i'm sure", "i’m sure", "i'm confused", "i’m confused",
    "i love it", "i love this", "i love that", "i am using", "i'm using", "i’m using", "i'm writing", "i’m writing",
  ]

  /// Zinnen over jezelf uit je eigen berichten: korte, gewone zinnen die beginnen met wie je bent of wie bij je hoort. Geen
  /// vraag, geen link of code, niet uit een lange geplakte tekst. Vaker gezegd komt eerst, daarna het nieuwste.
  static func zelfFeiten(uit berichten: [String]) -> [String] {
    var tel: [String: (n: Int, laatst: Int, tekst: String)] = [:]
    for (i, b) in berichten.enumerated() where b.count <= 1500 {
      for z in zinnen(b) {
        let t = z.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "-•*\"“”'")))
        guard t.count >= 10, t.count <= 140, !t.contains("?"), !t.contains("http"), !t.contains("`"), !t.contains("{"),
              !t.contains("="), !isPad(t) else { continue }
        let l = t.lowercased()
        guard !heeftMail(t), begin.contains(where: { l.hasPrefix($0) }), !geenFeit.contains(where: { begintMetWoord(l, $0) }) else { continue }
        let k = sleutel(t)
        let oud = tel[k]
        tel[k] = ((oud?.n ?? 0) + 1, i, oud?.tekst ?? t)
      }
    }
    return tel.values.sorted { ($0.n, $0.laatst) > ($1.n, $1.laatst) }.map { schoonZin($0.tekst) }
      // Na het schoonmaken moet er meer staan dan alleen het begin ("Ik werk !." werd "Ik werk").
      .filter { z in let l = z.lowercased(); return z.count >= 10 && begin.contains { l.hasPrefix($0) && l.count > $0.count } }.prefix(maxFeiten).map { $0 }
  }

  /// Een bericht in zinnen: bij . ! ? gevolgd door een spatie of het eind, en bij nieuwe regels. "A.S.R." en "3.5" blijven heel;
  /// "St. Louis" ook (een kort woord met een hoofdletter voor de punt).
  static func zinnen(_ t: String) -> [String] {
    var uit: [String] = [], nu = ""
    let tekens = Array(t)
    for (i, c) in tekens.enumerated() {
      if c == "\n" || c == "\r" { if !nu.isEmpty { uit.append(nu) }; nu = ""; continue }
      nu.append(c)
      guard c == "." || c == "!" || c == "?" else { continue }
      let volgend = i + 1 < tekens.count ? tekens[i + 1] : " "
      guard volgend == " " || volgend == "\n" || volgend == "\r" else { continue }
      if c == ".", let woord = nu.dropLast().split(separator: " ").last, woord.first?.isUppercase == true, woord.count <= 3 || woord.contains(".") { continue }
      uit.append(nu); nu = ""
    }
    if !nu.isEmpty { uit.append(nu) }
    return uit
  }

  /// Met een hoofdletter en zonder punt aan het eind, zoals de andere feiten in Over jou.
  static func schoonZin(_ t: String) -> String {
    var s = t.trimmingCharacters(in: .whitespaces)
    while let l = s.last, ".! ".contains(l) { s.removeLast() }
    if let f = s.first { s = f.uppercased() + s.dropFirst() }
    return s
  }

  /// Begint `l` met `g` als hele woorden? "ik ben er" blokkeert dan "Ik ben ergotherapeut" niet meer (toets-aiexport, 30 nov).
  static func begintMetWoord(_ l: String, _ g: String) -> Bool {
    guard l.hasPrefix(g) else { return false }
    if g.hasSuffix(" ") || l.count == g.count { return true }
    let na = l[l.index(l.startIndex, offsetBy: g.count)]
    return !(na.isLetter || na.isNumber)
  }

  /// Een e-mailadres (ook half, door een zin die bij de punt stopte) hoort nooit in je geheugen.
  static func heeftMail(_ t: String) -> Bool {
    let tekens = Array(t)
    for (i, c) in tekens.enumerated() where c == "@" {
      if i > 0, i + 1 < tekens.count, tekens[i - 1].isLetter || tekens[i - 1].isNumber, tekens[i + 1].isLetter || tekens[i + 1].isNumber { return true }
    }
    return false
  }

  /// ChatGPT zet boven je "Over jou" een vaste uitleg voor het model en daarna "User profile:" met jouw tekst, soms tussen ```.
  static func zonderInleiding(_ p: String) -> String {
    var t = p
    if let r = t.range(of: "User profile:", options: .caseInsensitive) { t = String(t[r.upperBound...]) }
    return t.replacingOccurrences(of: "```", with: "\n")
  }

  /// Kopjes in het geheugen van Claude ("**Work context**", "Top of mind") zijn geen feiten.
  static let kopjes: Set<String> = ["work context", "personal context", "top of mind", "brief history", "recent months", "earlier context",
                                    "long-term background", "other instructions", "background", "preferences", "interests"]
  static func zonderKopjes(_ blok: String) -> String {
    blok.components(separatedBy: .newlines).filter { r in
      let t = r.trimmingCharacters(in: .whitespaces)
      let kaal = t.trimmingCharacters(in: CharacterSet(charactersIn: "*#_:- ")).lowercased()
      if kopjes.contains(kaal) { return false }
      if t.hasPrefix("**"), t.hasSuffix("**") || t.hasSuffix("**:"), !t.dropFirst(2).dropLast(2).contains("**") { return false }
      return true
    }.joined(separator: "\n")
  }

  /// Een wachtwoord, pincode of rekeningnummer hoort niet in je geheugen (een .txt met aantekeningen in de zip).
  static func isGeheim(_ t: String) -> Bool {
    let l = t.lowercased()
    // Delen van een woord zijn genoeg voor deze (niemand heeft ze in een gewoon woord).
    let delen = ["wachtwoord", "password", "passwort", "mot de passe", "contraseña", "pincode", "pin-code", "wifi-code", "api key", "api-key",
                 "apikey", "geheime code", "creditcard", "credit card", "rekeningnummer"]
    if delen.contains(where: { l.contains($0) }) { return true }
    // Deze alleen als heel woord ("Libanon", "Ibanez", "secretaresse" en "Tokenrade" blijven feiten).
    let heel = Set(l.split(whereSeparator: { !($0.isLetter || $0.isNumber) }).map(String.init))
    return !heel.isDisjoint(with: ["iban", "token", "tokens", "secret", "secrets", "bsn", "cvc", "pin", "wifi"]) && (l.contains(":") || l.rangeOfCharacter(from: .decimalDigits) != nil || heel.contains("iban") || heel.contains("bsn"))
  }

  /// De vaste inleiding van OpenAI boven "Over jou" in de export is geen feit over jou.
  static func isInleiding(_ t: String) -> Bool {
    let l = t.lowercased()
    return l.hasPrefix("the user provided the following information") || l.hasPrefix("the user provided the additional info")
      || l.hasPrefix("user profile:") || l.hasPrefix("this user profile is shown to you")
      || l.hasPrefix("before answering, quietly think") || l.hasPrefix("only acknowledge the profile") || l.hasPrefix("otherwise, don't acknowledge")
      || l.hasPrefix("otherwise, don’t acknowledge")
      || ["read when", "use when", "load when", "lees als", "gebruik als"].contains(where: { l.hasPrefix($0) })
  }

  /// Om dubbele te herkennen: kleine letters, alleen letters en cijfers.
  static func sleutel(_ t: String) -> String {
    String(t.lowercased().unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }.map(Character.init))
  }

  /// Een bestandspad is geen feit over jou (30 nov: een gesleept zip-bestand kwam als "/Users/…" in het geheugen).
  static func isPad(_ t: String) -> Bool {
    let s = t.trimmingCharacters(in: .whitespacesAndNewlines)
    if s.hasPrefix("file://") || s.hasPrefix("~/") { return true }
    if s.hasPrefix("/"), !s.contains(" ") || s.hasPrefix("/Users/") || s.hasPrefix("/var/") || s.hasPrefix("/private/") { return true }
    if s.count >= 3, s.dropFirst().hasPrefix(":\\") { return true }
    return false
  }

  /// Hoe een feit dat toch een pad is in de kaart staat: alleen de naam van het bestand.
  static func leesbaar(_ t: String) -> String {
    guard isPad(t) else { return t }
    let s = t.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "file://", with: "")
    let n = (s.removingPercentEncoding ?? s).split(whereSeparator: { $0 == "/" || $0 == "\\" }).last.map(String.init) ?? s
    return n.isEmpty ? t : n
  }
}
