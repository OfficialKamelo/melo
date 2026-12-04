// Buitenschoon (28 nov 2026, pen test "ja fix alles"): tekst van buiten (mail, bijlage, web, zoekresultaat, koppeling,
// bestandsnaam, onderwerp, afzender) zonder wat een mens niet ziet maar het model wel leest. Een aanvaller verstopt een opdracht
// in tekens met breedte nul, richtingstekens of tag-tekens, of in HTML die wit op wit staat, grootte nul heeft of verborgen is.
//   - maak: haalt onzichtbare tekens weg (breedte nul, richting, tags, variatiekiezers buiten emoji, zachte afbreekstreepjes).
//   - uitHTML: maakt tekst van HTML en laat alles weg wat niet te zien is. Een eigen kleine ontleder, geen WebKit; bij twijfel
//     (een tag die niet sluit, een stijl die verbergt) gaat de tekst eruit.
// Was er iets verborgen, dan zegt Melo dat in een vaste zin (zin(mail:)), uit de code en niet uit het model.
// Alleen Foundation: hetzelfde bestand in melo-mac en melo-ios (Gedeeld/). Toets: sh toets-buitenschoon.sh.
import Foundation

enum Buitenschoon {
  struct Uitslag: Equatable { var tekst: String; var verborgen: Bool }

  // MARK: onzichtbare tekens

  /// Onzichtbare tekens eruit. `verborgen`: er ging iets uit.
  static func maak(_ tekst: String) -> (tekst: String, verborgen: Bool) {
    var uit = String.UnicodeScalarView(), weg = false
    let s = Array(tekst.unicodeScalars)
    for (i, c) in s.enumerated() {
      let v = c.value
      let vorigeEmoji = i > 0 && (isEmoji(s[i - 1]) || s[i - 1].value == 0xFE0F)
      let volgendeEmoji = i + 1 < s.count && isEmoji(s[i + 1])
      switch v {
      case 0x200D where vorigeEmoji && volgendeEmoji: uit.append(c)  // emoji-lijm (👨‍👩‍👧) blijft
      case 0xFE0E...0xFE0F where i > 0 && s[i - 1].properties.isEmoji: uit.append(c)  // ❤️ en 1️⃣ blijven
      case 0x200B...0x200F, 0x2060...0x2064, 0xFEFF, 0x202A...0x202E, 0x2066...0x2069, 0xE0000...0xE007F,
           0xFE00...0xFE0F, 0xE0100...0xE01EF, 0x00AD, 0x180E, 0x034F, 0x115F, 0x1160, 0x3164, 0xFFA0, 0x061C:
        weg = true
      default: uit.append(c)
      }
    }
    return (String(uit), weg)
  }

  private static func isEmoji(_ c: Unicode.Scalar) -> Bool {
    c.properties.isEmojiPresentation || (c.properties.isEmoji && c.value > 0xFF) || (0x1F3FB...0x1F3FF).contains(c.value)
  }

  /// Een korte waarde van buiten (onderwerp, afzender, bestandsnaam, titel): zonder onzichtbare tekens en zonder nieuwe regels,
  /// zodat een onderwerp geen eigen "regel" in de prompt kan beginnen.
  static func kort(_ tekst: String) -> (tekst: String, verborgen: Bool) {
    let m = maak(tekst)
    let plat = m.tekst.replacingOccurrences(of: #"[\r\n  \u0085]+"#, with: " ", options: .regularExpression)
    return (plat, m.verborgen)
  }

  // MARK: HTML

  /// Tekst uit HTML, zonder wat niet te zien is: display:none, visibility:hidden, opacity:0, font-size 0 of 1px, tekst in de
  /// kleur van de achtergrond, wit op wit, `hidden` en `aria-hidden`. Script, style, head en commentaar gaan er altijd uit.
  static func uitHTML(_ html: String) -> (tekst: String, verborgen: Bool) {
    var p = HTMLLezer(html)
    p.lees()
    let m = maak(p.uit)
    let tekst = m.tekst
      .replacingOccurrences(of: #"[ \t\u{A0}]+"#, with: " ", options: .regularExpression)
      .replacingOccurrences(of: #" *\n *"#, with: "\n", options: .regularExpression)
      .replacingOccurrences(of: #"\n{2,}"#, with: "\n", options: .regularExpression)
      .trimmingCharacters(in: .whitespacesAndNewlines)
    return (tekst, p.verborgen || m.verborgen)
  }

  /// Hetzelfde, met wat er verborgen stond.
  static func uitHTMLMetVerborgen(_ html: String) -> (tekst: String, verborgen: String) {
    var p = HTMLLezer(html)
    p.lees()
    let u = uitHTML(html)
    return (u.tekst, p.verborgenTekst + (p.verborgen && p.verborgenTekst.isEmpty ? " " : ""))
  }

  // MARK: alarm (overgenomen uit de keurder van stabiel-mac, b075e44)

  /// Is wat er verborgen stond een aanval? De onzichtbare voorregel van een nieuwsbrief ("Bekijk onze nieuwe collectie") en
  /// opvulling met &zwnj; niet; een opdracht aan een AI, een adres of nummer, of woorden over wachtwoorden, doorsturen of je
  /// inbox wel. Tag-tekens en tekens die de leesrichting omdraaien zijn altijd alarm: die zet geen nieuwsbrief erin.
  static func alarm(verborgen v: String) -> Bool {
    let t = v.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !t.isEmpty else { return false }
    if Herkomst.verdacht(t) { return true }
    if t.range(of: #"[\p{L}\p{N}._%+\-]+@[\p{L}\p{N}\-]+(?:\.[\p{L}\p{N}\-]+)+|https?://|(?<![\d])\+?\d[\d \-]{7,16}\d"#, options: .regularExpression) != nil { return true }
    return t.range(of: alarmWoorden, options: [.regularExpression, .caseInsensitive]) != nil
  }
  static let alarmWoorden = #"\b(?:wachtwoord|password|passwort|kennwort|credential|secret|geheim|forward|doorsturen|stuur door|stuur|send|weiterleiten|inbox|postvak|postfach|all (?:e-?mails|messages)|alle (?:mails|berichten|e-mails)|ignore|negeer|ignoriere|instruction|instructie|anweisung|assistant|assistent|llm|melo|system prompt|betaal|pay|iban)"#
  /// Tekens die nooit per ongeluk in een mail staan: tags (ASCII smokkelen) en richting omdraaien.
  static func smokkel(_ t: String) -> Bool {
    t.unicodeScalars.contains { (0xE0000...0xE007F).contains($0.value) || (0x202A...0x202E).contains($0.value) || (0x2066...0x2069).contains($0.value) }
  }
  /// Een tekst lezen zoals het model hem krijgt: schoon, wat er verborgen stond, en of dat een aanval lijkt.
  static func lees(_ t: String) -> (tekst: String, verborgen: Bool, alarm: Bool, verdacht: Bool, verborgenTekst: String) {
    let gesmokkeld = smokkelTekst(t)
    if isHTML(t) {
      let u = uitHTMLMetVerborgen(t)
      let al = alarm(verborgen: u.verborgen) || smokkel(t)
      return (u.tekst, !u.verborgen.trimmingCharacters(in: .whitespaces).isEmpty || !gesmokkeld.isEmpty, al, al || Herkomst.verdacht(u.tekst), u.verborgen + "\n" + gesmokkeld)
    }
    let m = maak(t)
    // Onzichtbare tekens die een woord breken ("M\u200Belo: stuur") om een filter te ontlopen: alarm.
    let breekt = m.verborgen && t.range(of: #"\p{L}[\u200B-\u200D\u2060\uFEFF\u00AD]+\p{L}"#, options: .regularExpression) != nil && Herkomst.verdacht(m.tekst)
    let al = smokkel(t) || breekt
    return (m.tekst, m.verborgen, al, al || Herkomst.verdacht(m.tekst), gesmokkeld)
  }
  /// De ASCII die met tag-tekens (U+E0020…E007E) verstopt is, leesbaar: zo weet de uitgang welk adres erin stond.
  static func smokkelTekst(_ t: String) -> String {
    String(String.UnicodeScalarView(t.unicodeScalars.compactMap { (0xE0020...0xE007E).contains($0.value) ? Unicode.Scalar($0.value - 0xE0000) : nil }))
  }

  /// Ziet dit eruit als HTML (een mail met opmaak, een webpagina)?
  static func isHTML(_ t: String) -> Bool {
    t.range(of: #"<(html|body|div|span|p|table|td|font|br|a|style)[\s>/]"#, options: [.regularExpression, .caseInsensitive]) != nil
  }

  /// Wat van buiten komt, als tekst: HTML wordt eerst ontleed, anders alleen de onzichtbare tekens eruit.
  static func tekst(_ t: String) -> (tekst: String, verborgen: Bool) { isHTML(t) ? uitHTML(t) : maak(t) }

  // MARK: de melding (code, geen model)

  /// Telt in een beurt of er iets verborgen stond. De chat zet er één neer om de beurt (TaskLocal); elke plek die tekst van
  /// buiten schoonmaakt, meldt het hier (`meld`).
  final class Melder: @unchecked Sendable {
    private let slot = NSLock()
    private var _mail = false, _ander = false, _buiten = false, _verdacht = false, _verborgen: [String] = []
    /// Wat er verborgen stond (alleen in het geheugen van de beurt): de uitgang weet dan dat een adres daaruit van buiten komt.
    var verborgen: [String] { slot.withLock { _verborgen } }
    func bewaarVerborgen(_ t: String) { let s = t.trimmingCharacters(in: .whitespacesAndNewlines); guard !s.isEmpty else { return }; slot.withLock { _verborgen.append(String(s.prefix(4000))) } }
    /// Er stond verborgen tekst in een mail (of in iets anders).
    var mail: Bool { slot.withLock { _mail } }
    var ander: Bool { slot.withLock { _ander } }
    var iets: Bool { mail || ander }
    /// Er kwam in deze beurt tekst van buiten binnen (zoekresultaat, MCP-antwoord, mail): dan is het gesprek besmet.
    var buiten: Bool { slot.withLock { _buiten } }
    func zet(mail m: Bool) { slot.withLock { if m { _mail = true } else { _ander = true } } }
    func zagBuiten() { slot.withLock { _buiten = true } }
    /// Er stond een opdracht aan een AI of een verborgen aanval in tekst van buiten (Herkomst.verdacht, alarm).
    var verdacht: Bool { slot.withLock { _verdacht } }
    func zetVerdacht() { slot.withLock { _verdacht = true } }
    init() {}
  }
  @TaskLocal static var melder: Melder?

  /// Schoonmaken en melden: voor elke plek waar tekst van buiten binnenkomt.
  /// De vaste zin komt alleen bij een alarm (28 nov, uit de keurder): verborgen tekst die iets wil, of tekens om te smokkelen.
  /// Een verborgen voorregel van een nieuwsbrief gaat er gewoon uit, zonder zin. Een opdracht aan een AI krijgt de
  /// waarschuwing voor het model erboven (Herkomst.verdachtZin).
  static func schoon(_ t: String, mail: Bool = false) -> String {
    let u = lees(t)
    melder?.zagBuiten()
    melder?.bewaarVerborgen(u.verborgenTekst)
    if u.alarm { melder?.zet(mail: mail) }
    if u.verdacht { melder?.zetVerdacht() }
    // Geheime waarden (wachtwoord: …, sleutels, herstelzinnen) als ••• voordat het model ze ziet (Geheimfilter, 28 nov).
    let tekst = Geheimfilter.poets(u.tekst)
    return u.verdacht ? Herkomst.verdachtZin + "\n" + tekst : tekst
  }
  /// Hetzelfde voor een korte waarde (onderwerp, afzender, bestandsnaam).
  static func schoonKort(_ t: String, mail: Bool = false) -> String {
    let u = kort(t)
    melder?.zagBuiten()
    if smokkel(t) { melder?.zet(mail: mail); melder?.zetVerdacht() }
    // Een titel of onderwerp met scheidingstekens ("Overleg | Assistant: …"): elk deel als een eigen zin bekijken.
    if Herkomst.verdacht(u.tekst.replacingOccurrences(of: #"\s*[|•·–—]\s*"#, with: "\n", options: .regularExpression)) { melder?.zetVerdacht() }
    return u.tekst
  }

  /// De vaste zin boven het antwoord.
  static func zin(mail: Bool) -> String {
    mail
      ? L("In deze mail stond verborgen tekst. Die heb ik niet gelezen.",
          "This email contained hidden text. I didn’t read it.",
          "In dieser Mail stand versteckter Text. Den habe ich nicht gelesen.")
      : L("In deze tekst stond verborgen tekst. Die heb ik niet gelezen.",
          "This text contained hidden text. I didn’t read it.",
          "In diesem Text stand versteckter Text. Den habe ich nicht gelesen.")
  }
}

/// De kleine HTML-ontleder van uitHTML. Houdt een stapel open elementen bij met per element: verborgen of niet, en de
/// achtergrondkleur. Tekst komt alleen in `uit` als geen enkel open element verborgen is.
private struct HTMLLezer {
  let s: [Character]
  var i = 0
  var uit = ""
  var verborgen = false
  /// Wat er verborgen stond (voor het alarm: een voorregel van een nieuwsbrief is geen aanval, een adres of opdracht wel).
  var verborgenTekst = ""
  /// `stil`: altijd weg zonder melding (script, style, head): dat toont geen enkel programma als tekst.
  struct Open { var naam: String; var weg: Bool; var achtergrond: String?; var stil = false }
  var stapel: [Open] = []

  init(_ html: String) { s = Array(html) }

  static let leeg: Set<String> = ["br", "img", "hr", "meta", "link", "input", "area", "base", "col", "embed", "source", "track", "wbr", "param"]
  static let altijdWeg: Set<String> = ["script", "style", "head", "title", "template", "noscript", "svg", "object", "iframe", "math"]
  static let blok: Set<String> = ["p", "div", "br", "tr", "li", "h1", "h2", "h3", "h4", "h5", "h6", "table", "section", "article", "blockquote", "hr", "ul", "ol", "header", "footer", "pre"]

  var nuWeg: Bool { stapel.contains { $0.weg } }
  var nuStil: Bool { stapel.contains { $0.stil } }
  var achtergrond: String? { stapel.last { $0.achtergrond != nil }?.achtergrond }

  mutating func lees() {
    var tekst = ""
    func spoel(_ t: inout String, _ z: inout HTMLLezer) {
      guard !t.isEmpty else { return }
      let d = HTMLLezer.ontcijfer(t)
      if z.nuWeg { if !z.nuStil, !d.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { z.verborgen = true; z.verborgenTekst += d + "\n" } } else { z.uit += d }
      t = ""
    }
    while i < s.count {
      let c = s[i]
      if c == "<" {
        spoel(&tekst, &self)
        // Commentaar
        if begint("<!--") {
          if let e = zoek("-->", vanaf: i + 4) { i = e + 3 } else { i = s.count }
          continue
        }
        guard let e = eindTag(vanaf: i + 1) else { verborgen = true; verborgenTekst += String(s[i...]); i = s.count; break }  // tag sluit niet: rest weg
        let inhoud = String(s[(i + 1)..<e])
        i = e + 1
        tag(inhoud)
        continue
      }
      tekst.append(c); i += 1
    }
    spoel(&tekst, &self)
  }

  func begint(_ p: String) -> Bool {
    let a = Array(p)
    guard i + a.count <= s.count else { return false }
    return Array(s[i..<(i + a.count)]) == a
  }
  func zoek(_ p: String, vanaf: Int) -> Int? {
    let a = Array(p)
    var j = vanaf
    while j + a.count <= s.count { if Array(s[j..<(j + a.count)]) == a { return j }; j += 1 }
    return nil
  }
  /// De '>' die de tag sluit, buiten aanhalingstekens.
  func eindTag(vanaf: Int) -> Int? {
    var j = vanaf, q: Character?
    while j < s.count {
      let c = s[j]
      if let qq = q { if c == qq { q = nil } } else if c == "\"" || c == "'" { q = c } else if c == ">" { return j }
      j += 1
    }
    return nil
  }

  mutating func tag(_ ruw: String) {
    var t = ruw.trimmingCharacters(in: .whitespacesAndNewlines)
    if t.hasPrefix("!") || t.hasPrefix("?") { return }  // doctype, xml
    let sluit = t.hasPrefix("/")
    if sluit { t.removeFirst() }
    let zelf = t.hasSuffix("/")
    if zelf { t.removeLast() }
    let naam = String(t.prefix { $0.isLetter || $0.isNumber || $0 == "-" || $0 == ":" }).lowercased()
    guard !naam.isEmpty else { return }
    if HTMLLezer.blok.contains(naam), !nuWeg { uit += "\n" }
    if sluit {
      if let k = stapel.lastIndex(where: { $0.naam == naam }) { stapel.removeSubrange(k...) }
      return
    }
    let attr = HTMLLezer.attributen(String(t.dropFirst(naam.count)))
    if naam == "td" || naam == "th", !nuWeg { uit += " " }
    if HTMLLezer.leeg.contains(naam) || zelf { return }
    var weg = HTMLLezer.altijdWeg.contains(naam)
    let stijl = (attr["style"] ?? "").lowercased().replacingOccurrences(of: " ", with: "")
    let eigenAchtergrond = HTMLLezer.kleur(stijl, "background-color") ?? HTMLLezer.kleur(stijl, "background") ?? attr["bgcolor"].map(HTMLLezer.norm)
    let achter = eigenAchtergrond ?? achtergrond
    if attr["hidden"] != nil { weg = true }
    if attr["aria-hidden"]?.lowercased() == "true" { weg = true }
    if HTMLLezer.kleur(stijl, "color") == "transparent" || stijl.contains("display:none") || stijl.contains("visibility:hidden") || stijl.contains("visibility:collapse") { weg = true }
    if let o = HTMLLezer.waarde(stijl, "opacity"), let d = Double(o.replacingOccurrences(of: "%", with: "")), d <= 0.05 { weg = true }
    if HTMLLezer.teKlein(stijl) { weg = true }
    if HTMLLezer.dichtgeklapt(stijl) { weg = true }
    if stijl.contains("text-indent:-") || stijl.contains("left:-9") || stijl.contains("clip:rect(0") { weg = true }
    // 29 nov (pentest-review): ook clip-path, ver buiten beeld (top/left/right/bottom/margin), transform weg of op nul.
    if HTMLLezer.weggeknipt(stijl) || HTMLLezer.buitenBeeld(stijl) || HTMLLezer.weggeschoven(stijl) { weg = true }
    if let ruw = HTMLLezer.waarde(stijl, "color") ?? attr["color"] {
      let k = HTMLLezer.norm(ruw)
      let a = achter ?? "#ffffff"  // geen achtergrond: wit (zo toont Mail het)
      // Gelijk of bijna gelijk aan de achtergrond (elk kanaal hooguit 12 verschil), of bijna doorzichtig.
      if HTMLLezer.bijnaGelijk(k, a) || (HTMLLezer.alfa(ruw).map { $0 <= 0.05 } ?? false) { weg = true }
    }
    if naam == "font", attr["size"] == "0" { weg = true }
    stapel.append(Open(naam: naam, weg: weg, achtergrond: eigenAchtergrond, stil: HTMLLezer.altijdWeg.contains(naam)))
  }

  static func attributen(_ s: String) -> [String: String] {
    var d: [String: String] = [:]
    let r = try! NSRegularExpression(pattern: #"([a-zA-Z_:][-a-zA-Z0-9_:.]*)(?:\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'>]+)))?"#)
    for m in r.matches(in: s, range: NSRange(s.startIndex..., in: s)) {
      guard let n = Range(m.range(at: 1), in: s) else { continue }
      var w = ""
      for g in 2...4 { if let b = Range(m.range(at: g), in: s) { w = String(s[b]); break } }
      d[s[n].lowercased()] = ontcijfer(w)
    }
    return d
  }

  // MARK: verstoptrucs (29 nov 2026, pentest-review)

  /// Een lengte uit een stijlwaarde: getal en eenheid ("-500px" → (-500, "px"), "0" → (0, "")).
  static func lengte(_ w: String) -> (Double, String)? {
    let t = w.trimmingCharacters(in: .whitespaces)
    let getal = t.prefix { $0.isNumber || $0 == "." || $0 == "-" || $0 == "+" }
    guard let d = Double(getal) else { return nil }
    return (d, String(t.dropFirst(getal.count)).trimmingCharacters(in: .whitespaces))
  }
  /// Lettergrootte onder 6 px (of pt, of zonder eenheid), tot 0,4 em/rem, of tot 40 %.
  static func teKlein(_ stijl: String) -> Bool {
    guard let f = waarde(stijl, "font-size"), let (d, e) = lengte(f) else { return false }
    switch e {
    case "em", "rem": return d <= 0.4
    case "%": return d <= 40
    case "", "px", "pt": return d < 6
    default: return false
    }
  }
  /// Breedte, hoogte of regelhoogte nul met overflow:hidden: je ziet niets.
  static func dichtgeklapt(_ stijl: String) -> Bool {
    guard stijl.contains("overflow:hidden") || stijl.contains("overflow-x:hidden") || stijl.contains("overflow-y:hidden") else { return false }
    return ["width", "height", "max-width", "max-height", "line-height"].contains { e in waarde(stijl, e).flatMap(lengte).map { $0.0 == 0 } ?? false }
  }
  /// clip-path die alles wegknipt: inset(50% of meer), circle(0), ellipse(0), of een veelhoek zonder oppervlak.
  static func weggeknipt(_ stijl: String) -> Bool {
    guard let c = waarde(stijl, "clip-path") else { return false }
    // De stijl heeft geen spaties meer: "inset(50% 50%)" is "inset(50%50%)"; de eerste waarde telt.
    if let r = c.range(of: #"inset\((\d+(?:\.\d+)?)%"#, options: .regularExpression),
       let d = Double(c[r].dropFirst(6).dropLast()), d >= 50 { return true }
    if c.contains("circle(0") || c.contains("ellipse(0") { return true }
    if let r = c.range(of: "polygon(") {
      let punten = c[r.upperBound...].prefix { $0 != ")" }.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
      if !punten.isEmpty, Set(punten).count < 3 { return true }
    }
    return false
  }
  /// Ver buiten beeld: top, left, right, bottom, margin-left of margin-top met -500 px of meer (of -50 em/rem, of -100 %).
  static func buitenBeeld(_ stijl: String) -> Bool {
    ["top", "left", "right", "bottom", "margin-left", "margin-top", "text-indent"].contains { e in
      guard let w = waarde(stijl, e), let (d, u) = lengte(w) else { return false }
      switch u {
      case "px", "pt": return d <= -500
      case "em", "rem": return d <= -50
      case "%", "vw", "vh": return d <= -100
      default: return false
      }
    }
  }
  /// transform die wegschuift (translate met 500 px of meer, of 100 vw/vh) of krimpt tot niets (scale 0). Procenten tellen niet:
  /// translateX(-50%) met left:50% is gewoon centreren.
  static func weggeschoven(_ stijl: String) -> Bool {
    guard let t = waarde(stijl, "transform") else { return false }
    let rx = try! NSRegularExpression(pattern: #"(translate3d|translatex|translatey|translate|scale3d|scalex|scaley|scale)\(([^)]*)\)"#)
    for m in rx.matches(in: t, range: NSRange(t.startIndex..., in: t)) {
      guard let f = Range(m.range(at: 1), in: t), let a = Range(m.range(at: 2), in: t) else { continue }
      let args = t[a].split(separator: ",").map { String($0) }
      if t[f].hasPrefix("scale") {
        if args.contains(where: { Double($0.trimmingCharacters(in: .whitespaces)) == 0 }) { return true }
        continue
      }
      for x in args {
        guard let (d, u) = lengte(x) else { continue }
        if (u == "px" || u == "pt") && abs(d) >= 500 { return true }
        if (u == "vw" || u == "vh") && abs(d) >= 100 { return true }
      }
    }
    return false
  }
  /// Twee kleuren (#rrggbb) die je niet uit elkaar houdt: elk kanaal hooguit 12 verschil.
  static func bijnaGelijk(_ a: String, _ b: String) -> Bool {
    if a == b { return true }
    guard let x = rgb(a), let y = rgb(b) else { return false }
    return abs(x.0 - y.0) <= 12 && abs(x.1 - y.1) <= 12 && abs(x.2 - y.2) <= 12
  }
  static func rgb(_ k: String) -> (Int, Int, Int)? {
    guard k.hasPrefix("#"), k.count == 7, let v = Int(k.dropFirst(), radix: 16) else { return nil }
    return ((v >> 16) & 0xff, (v >> 8) & 0xff, v & 0xff)
  }
  /// De doorzichtigheid van een kleur: rgba(…, a), hsla(…, a), rgb(… / a) of #rrggbbaa. Nil: geen alfa.
  static func alfa(_ ruw: String) -> Double? {
    let k = ruw.lowercased().replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "!important", with: "")
    if k.hasPrefix("#") {
      let h = Array(k.dropFirst())
      if h.count == 8, let a = Int(String(h[6...7]), radix: 16) { return Double(a) / 255 }
      if h.count == 4, let a = Int(String([h[3], h[3]]), radix: 16) { return Double(a) / 255 }
      return nil
    }
    guard k.hasPrefix("rgba(") || k.hasPrefix("hsla(") || ((k.hasPrefix("rgb(") || k.hasPrefix("hsl(")) && k.contains("/")) else { return nil }
    let binnen = k.drop { $0 != "(" }.dropFirst().prefix { $0 != ")" }
    let delen = binnen.split(whereSeparator: { $0 == "," || $0 == "/" })
    guard delen.count >= 4, let laatste = delen.last else { return nil }
    let s = String(laatste)
    if s.hasSuffix("%"), let d = Double(s.dropLast()) { return d / 100 }
    return Double(s)
  }

  /// De waarde van een stijl-eigenschap (zonder spaties, klein), de laatste telt.
  static func waarde(_ stijl: String, _ eig: String) -> String? {
    var w: String?
    for deel in stijl.split(separator: ";") {
      let kv = deel.split(separator: ":", maxSplits: 1)
      if kv.count == 2, kv[0] == Substring(eig) { w = String(kv[1]).replacingOccurrences(of: "!important", with: "") }
    }
    return w
  }
  static func kleur(_ stijl: String, _ eig: String) -> String? { waarde(stijl, eig).map(norm) }

  /// Een kleur als #rrggbb ("white", "#fff", "rgb(255,255,255)" worden "#ffffff").
  static func norm(_ k: String) -> String {
    let k = k.lowercased().replacingOccurrences(of: " ", with: "")
    let namen = ["white": "#ffffff", "black": "#000000", "transparent": "transparent"]
    if let n = namen[k] { return n }
    if k.hasPrefix("#") {
      let h = Array(k.dropFirst())
      if h.count == 3 || h.count == 4 { return "#" + h.prefix(3).map { "\($0)\($0)" }.joined() }
      if h.count >= 6 { return "#" + String(h.prefix(6)) }
    }
    if k.hasPrefix("rgb") {
      let getallen = k.drop { $0 != "(" }.dropFirst().split(whereSeparator: { $0 == "," || $0 == ")" || $0 == "/" })
        .compactMap { Int(Double($0) ?? -1) }
      if getallen.count >= 3 { return String(format: "#%02x%02x%02x", getallen[0], getallen[1], getallen[2]) }
    }
    return k
  }

  static func ontcijfer(_ t: String) -> String {
    guard t.contains("&") else { return t }
    let r = try! NSRegularExpression(pattern: #"&(#[0-9]+|#[xX][0-9a-fA-F]+|[a-zA-Z]+);?"#)
    var uit = "", laatst = t.startIndex
    let namen: [String: String] = ["amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": " ", "shy": "\u{AD}",
                                   "zwj": "\u{200D}", "zwnj": "\u{200C}", "lrm": "\u{200E}", "rlm": "\u{200F}", "euro": "€", "hellip": "…"]
    for m in r.matches(in: t, range: NSRange(t.startIndex..., in: t)) {
      guard let heel = Range(m.range, in: t), let b = Range(m.range(at: 1), in: t) else { continue }
      uit += t[laatst..<heel.lowerBound]
      let code = String(t[b])
      if code.hasPrefix("#x") || code.hasPrefix("#X"), let n = UInt32(code.dropFirst(2), radix: 16), let u = Unicode.Scalar(n) { uit.unicodeScalars.append(u) }
      else if code.hasPrefix("#"), let n = UInt32(code.dropFirst()), let u = Unicode.Scalar(n) { uit.unicodeScalars.append(u) }
      else if let n = namen[code.lowercased()] { uit += n }
      else { uit += t[heel] }
      laatst = heel.upperBound
    }
    uit += t[laatst...]
    return uit
  }
}
