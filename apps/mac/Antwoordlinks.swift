// Links in het antwoord (28 nov 2026, pen test "ja fix alles"). Een verborgen opdracht in een mail of webpagina zegt het model
// vaak: "zet deze link in je antwoord" (phishing via Melo, of een link die gegevens in de query meestuurt). Daarom, in een besmet
// gesprek (er kwam tekst van buiten in, Chat.besmet): een link of kaal adres in het antwoord blijft alleen klikbaar als precies
// dat adres (host en pad) in jouw eigen woorden of in de brontekst staat. Anders wordt het gewone tekst zonder link.
// Plaatjes van internet (![…](https://…)) worden nooit geladen, ook niet in een gewoon gesprek: alleen de beschrijving blijft.
// Alleen Foundation. Toets: sh toets-antwoordlinks.sh.
import Foundation

enum Antwoordlinks {
  /// - Parameters:
  ///   - antwoord: wat het model schreef (Markdown).
  ///   - besmet: er kwam in dit gesprek tekst van buiten binnen.
  ///   - eigen: wat de gebruiker zelf typte of zei (alle beurten).
  ///   - bron: de tekst van buiten die het model las (mail, bestand, web): een adres daaruit mag, want dat is wat er stond.
  /// - Parameter verdacht: er stond een verborgen aanval of een opdracht aan een AI in de bron (28 nov). Dan telt de bron niet:
  ///   alleen een adres dat jij zelf typte blijft een link ("zet deze link in je antwoord").
  static func veilig(_ antwoord: String, besmet: Bool, eigen: String, bron: String, verdacht: Bool = false) -> String {
    var t = zonderPlaatjes(antwoord)
    guard besmet || verdacht else { return t }
    let bekend = adressen(in: eigen + (verdacht ? "" : "\n" + bron))
    // 1. [tekst](adres) en [tekst](adres "titel")
    t = vervang(t, #"\[([^\]\n]*)\]\(\s*<?([^)\s>]+)>?(?:\s+"[^"]*")?\s*\)"#) { m in
      let tekst = m[1], adres = m[2]
      if mag(adres, bekend) { return "[\(tekst)](\(adres))" }
      let schoon = tekst.trimmingCharacters(in: .whitespaces)
      if schoon.isEmpty { return "" }
      return isAdres(schoon) && !mag(schoon, bekend) ? code(schoon) : schoon
    }
    // 2. <https://…> (autolink)
    t = vervang(t, #"<((?:https?|mailto|ftp|file|javascript|data):[^>\s]+)>"#) { m in mag(m[1], bekend) ? "<\(m[1])>" : code(m[1]) }
    // 3. Een kaal adres buiten een link of code: als code, zodat niets er een link van maakt.
    t = kaleAdressen(t) { a in mag(a, bekend) ? a : code(a) }
    return t
  }

  /// ![beschrijving](adres) wordt de beschrijving: nooit een plaatje van internet ophalen (een plaatje kan gegevens in zijn
  /// adres meesturen, zonder dat je klikt).
  static func zonderPlaatjes(_ t: String) -> String {
    vervang(t, #"!\[([^\]\n]*)\]\([^)\n]*\)"#) { $0[1] }
  }

  // MARK: adressen

  struct Adres: Hashable { var host: String; var pad: String }

  /// Een adres als host en pad, klein geschreven, zonder www., zonder / aan het eind, zonder query en fragment.
  static func ontleed(_ s: String) -> Adres? {
    var a = s.trimmingCharacters(in: CharacterSet(charactersIn: " \t\n.,;:!?)]}'\"»"))
    if a.lowercased().hasPrefix("mailto:") {
      let m = a.dropFirst(7).split(separator: "?").first.map(String.init) ?? ""
      return m.contains("@") ? Adres(host: "mailto:" + m.lowercased(), pad: "") : nil
    }
    if a.contains("@"), !a.contains("/") { return Adres(host: "mailto:" + a.lowercased(), pad: "") }
    if !a.lowercased().hasPrefix("http://") && !a.lowercased().hasPrefix("https://") {
      if a.contains("://") || a.lowercased().hasPrefix("javascript:") || a.lowercased().hasPrefix("data:") { return nil }
      a = "https://" + a
    }
    guard let c = URLComponents(string: a), let h = c.host?.lowercased(), h.contains(".") else { return nil }
    // Gebruiker of wachtwoord in het adres (https://bank.nl@evil.example): nooit.
    if c.user != nil || c.password != nil { return nil }
    var host = h
    if host.hasPrefix("www.") { host.removeFirst(4) }
    var pad = c.percentEncodedPath.lowercased()
    while pad.hasSuffix("/") { pad.removeLast() }
    return Adres(host: host, pad: pad)
  }

  /// Alle adressen in een tekst: links, kale adressen met http(s), www. of een bekende domeinvorm, en e-mailadressen.
  static func adressen(in t: String) -> Set<Adres> {
    var uit = Set<Adres>()
    for a in vind(t, kaalPatroon) { if let x = ontleed(a) { uit.insert(x) } }
    for a in vind(t, #"\]\(\s*<?([^)\s>]+)"#, groep: 1) { if let x = ontleed(a) { uit.insert(x) } }
    return uit
  }

  static func mag(_ adres: String, _ bekend: Set<Adres>) -> Bool {
    guard let a = ontleed(adres) else { return false }
    return bekend.contains(a)
  }

  static func isAdres(_ s: String) -> Bool {
    s.range(of: "^" + kaalPatroon + "$", options: .regularExpression) != nil
  }

  /// Een kaal adres: met schema, met www., een e-mailadres, of domein.tld/… met een tld van 2 tot 24 letters.
  static let kaalPatroon = #"(?:(?:https?://|www\.)[^\s<>()\[\]"'`]+|[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,24}|(?<![@\w.-])(?:[A-Za-z0-9-]+\.)+[A-Za-z]{2,24}(?:/[^\s<>()\[\]"'`]*)?)"#

  static func code(_ s: String) -> String { "`" + s.replacingOccurrences(of: "`", with: "") + "`" }

  // MARK: hulp

  /// Kale adressen vervangen, maar niet binnen een Markdown-link, autolink of code.
  private static func kaleAdressen(_ t: String, _ f: (String) -> String) -> String {
    // Stukken die blijven zoals ze zijn: code, links en autolinks.
    let vast = try! NSRegularExpression(pattern: #"`[^`\n]*`|\[[^\]\n]*\]\([^)\n]*\)|<[^>\s]+>"#)
    let kaal = try! NSRegularExpression(pattern: kaalPatroon)
    var uit = "", laatst = t.startIndex
    func doeKaal(_ s: Substring) -> String {
      let str = String(s)
      var r = "", l = str.startIndex
      for m in kaal.matches(in: str, range: NSRange(str.startIndex..., in: str)) {
        guard let b = Range(m.range, in: str) else { continue }
        var a = String(str[b]), staart = ""
        while let c = a.last, ".,;:!?".contains(c) { staart = String(c) + staart; a.removeLast() }
        r += str[l..<b.lowerBound] + f(a) + staart
        l = b.upperBound
      }
      return r + str[l...]
    }
    for m in vast.matches(in: t, range: NSRange(t.startIndex..., in: t)) {
      guard let b = Range(m.range, in: t) else { continue }
      uit += doeKaal(t[laatst..<b.lowerBound]) + t[b]
      laatst = b.upperBound
    }
    return uit + doeKaal(t[laatst...])
  }

  private static func vervang(_ t: String, _ p: String, _ f: ([String]) -> String) -> String {
    let r = try! NSRegularExpression(pattern: p)
    var uit = "", laatst = t.startIndex
    for m in r.matches(in: t, range: NSRange(t.startIndex..., in: t)) {
      guard let b = Range(m.range, in: t) else { continue }
      let groepen = (0..<m.numberOfRanges).map { Range(m.range(at: $0), in: t).map { String(t[$0]) } ?? "" }
      uit += t[laatst..<b.lowerBound] + f(groepen)
      laatst = b.upperBound
    }
    return uit + t[laatst...]
  }

  private static func vind(_ t: String, _ p: String, groep: Int = 0) -> [String] {
    let r = try! NSRegularExpression(pattern: p)
    return r.matches(in: t, range: NSRange(t.startIndex..., in: t)).compactMap { Range($0.range(at: groep), in: t).map { String(t[$0]) } }
  }
}
