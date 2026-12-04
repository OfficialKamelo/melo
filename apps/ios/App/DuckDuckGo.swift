// Zelf zoeken vanaf dit apparaat (27 okt 2026: "anders kost het me geld en nu is het gratis"; Brave via de relay
// alleen nog voor Melo Pro). De lichte HTML-pagina van DuckDuckGo, zoals een browser hem ophaalt: geen sleutel, geen relay,
// niets via Kamelo. DuckDuckGo ziet het IP-adres van dit apparaat, net als wanneer je zelf zoekt; de teksten zeggen dat.
// Alleen de zoekterm gaat mee, met de regio; geen cookies, geen cache, User-Agent "Melo". Advertenties slaan we over.
// Lukt het niet (geen verbinding, een controlepagina, geen resultaten), dan zoekt Zoeken.swift in Wikipedia.
// Hetzelfde bestand in Melo voor Mac (DuckDuckGo.swift) en Melo voor iPhone (App/DuckDuckGo.swift): pas ze samen aan.
// Toets: toets-duckduckgo.swift in melo-mac (lezen van een nagemaakte pagina; met -live echt zoeken).
#if os(macOS) || MELO_ZOEKEN
import Foundation

enum DuckDuckGo {
  static let adres = URL(string: "https://html.duckduckgo.com/html/")!
  enum Fout: Error { case controle, geenAntwoord }

  /// De regio voor DuckDuckGo ("nl-nl", "us-en"); onbekend land: wereldwijd in de taal van de app.
  static func regio(taal: String, land: String) -> String {
    let codes = ["NL": "nl-nl", "BE": taal == "fr" ? "be-fr" : "be-nl", "DE": "de-de", "AT": "at-de", "CH": "ch-de",
                 "US": "us-en", "GB": "uk-en", "IE": "ie-en", "FR": "fr-fr", "ES": "es-es"]
    if let c = codes[land.uppercased()] { return c }
    return ["nl": "nl-nl", "de": "de-de", "fr": "fr-fr", "es": "es-es"][taal] ?? "wt-wt"
  }

  static func verzoek(_ term: String, taal: String, land: String) -> URLRequest {
    var r = URLRequest(url: adres)
    r.httpMethod = "POST"
    var vorm = URLComponents()
    vorm.queryItems = [URLQueryItem(name: "q", value: term), URLQueryItem(name: "kl", value: regio(taal: taal, land: land))]
    r.httpBody = (vorm.percentEncodedQuery ?? "").replacingOccurrences(of: "+", with: "%2B").data(using: .utf8)
    r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
    r.setValue("Melo", forHTTPHeaderField: "User-Agent")
    r.setValue(taal, forHTTPHeaderField: "Accept-Language")
    return r
  }

  static func zoek(_ term: String, taal: String, land: String, max: Int, sessie: URLSession, perSite: Bool = true) async throws -> [ZoekResultaat] {
    let (data, a) = try await sessie.data(for: verzoek(term, taal: taal, land: land))
    guard (a as? HTTPURLResponse)?.statusCode == 200, let html = String(data: data, encoding: .utf8) else { throw Fout.geenAntwoord }
    let r = lees(html, max: max, perSite: perSite)
    if r.isEmpty && (html.contains("anomaly") || html.contains("challenge")) { throw Fout.controle }
    return r
  }

  // MARK: de pagina lezen

  /// De gewone resultaten uit de pagina, zonder advertenties, hooguit `max`, één per site (perSite: false bij een zoekterm
  /// met site:, zoals de recepten in Recepten.swift).
  static func lees(_ html: String, max: Int = 3, perSite: Bool = true) -> [ZoekResultaat] {
    var uit: [ZoekResultaat] = [], sites = Set<String>()
    for blok in html.components(separatedBy: "<div class=\"result results_links").dropFirst() {
      if blok.contains("result--ad") || blok.contains("y.js?ad_") { continue }
      guard let a = stuk(blok, na: "class=\"result__a\"", tot: "</a>"),
            let href = waarde(a, "href"), let adres = echtAdres(href) else { continue }
      let titel = platteTekst(a.components(separatedBy: ">").dropFirst().joined(separator: ">"))
      let tekst = stuk(blok, na: "class=\"result__snippet\"", tot: "</a>").map { platteTekst($0.components(separatedBy: ">").dropFirst().joined(separator: ">")) } ?? ""
      let site = URL(string: adres)?.host?.replacingOccurrences(of: "www.", with: "") ?? adres
      guard !titel.isEmpty, !perSite || !sites.contains(site) else { continue }
      sites.insert(site)
      uit.append(ZoekResultaat(titel: String(titel.prefix(120)), adres: adres, tekst: String(tekst.prefix(300))))
      if uit.count == max { break }
    }
    return uit
  }

  /// Het adres van de site zelf. DuckDuckGo zet er soms een doorstuurlink omheen (//duckduckgo.com/l/?uddg=…).
  static func echtAdres(_ href: String) -> String? {
    let h = entiteiten(href)
    if h.contains("duckduckgo.com/l/"), let c = URLComponents(string: h.hasPrefix("//") ? "https:" + h : h),
       let doel = c.queryItems?.first(where: { $0.name == "uddg" })?.value {
      return doel.hasPrefix("https://") || doel.hasPrefix("http://") ? doel : nil
    }
    guard h.hasPrefix("https://") || h.hasPrefix("http://"), !h.contains("duckduckgo.com/") else { return nil }
    return h
  }

  private static func stuk(_ s: String, na begin: String, tot eind: String) -> String? {
    guard let b = s.range(of: begin), let e = s.range(of: eind, range: b.upperBound..<s.endIndex) else { return nil }
    return String(s[b.upperBound..<e.lowerBound])
  }
  private static func waarde(_ s: String, _ naam: String) -> String? { stuk(s, na: naam + "=\"", tot: "\"") }

  static func platteTekst(_ s: String) -> String {
    let zonderTags = s.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
    return entiteiten(zonderTags).replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
  }
  static func entiteiten(_ s: String) -> String {
    var t = s
    for (a, b) in [("&quot;", "\""), ("&#x27;", "'"), ("&#39;", "'"), ("&lt;", "<"), ("&gt;", ">"), ("&nbsp;", " "), ("&amp;", "&")] { t = t.replacingOccurrences(of: a, with: b) }
    // Overige getal-entiteiten (&#233; &#xE9;).
    while let r = t.range(of: "&#(x[0-9a-fA-F]+|[0-9]+);", options: .regularExpression) {
      let code = t[r].dropFirst(2).dropLast()
      let n = code.hasPrefix("x") ? UInt32(code.dropFirst(), radix: 16) : UInt32(code)
      t.replaceSubrange(r, with: n.flatMap(Unicode.Scalar.init).map { String(Character($0)) } ?? "")
    }
    return t
  }
}
#endif
