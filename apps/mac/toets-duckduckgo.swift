// Toets voor DuckDuckGo.swift: lezen van een nagemaakte pagina (advertentie, doorstuurlink, entiteiten, dubbele site) en
// de zoekterm in het verzoek. Met -live ook echt zoeken in nl, en en de (netwerk, een paar seconden).
// sh toets-duckduckgo.sh [-live]
import Foundation

struct ZoekResultaat: Codable, Equatable, Hashable { let titel: String, adres: String, tekst: String }

@main enum ToetsDuckDuckGo {
  static var goed = 0, fout = 0
  static func check(_ ok: Bool, _ naam: String) { if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam)") } }

  static func resultaat(_ href: String, _ titel: String, _ tekst: String, ad: Bool = false) -> String {
    """
    <div class="result results_links results_links_deep web-result \(ad ? "result--ad" : "")">
      <h2 class="result__title"><a rel="nofollow" class="result__a" href="\(href)">\(titel)</a></h2>
      <a class="result__snippet" href="\(href)">\(tekst)</a>
    </div>
    """
  }

  static func main() async {
    let pagina = "<html><body>"
      + resultaat("https://duckduckgo.com/y.js?ad_domain=viator.com&amp;u3=x", "Boek tickets", "Advertentie", ad: true)
      + resultaat("https://www.rijksmuseum.nl/nl/bezoek", "Openingstijden &amp; prijzen - <b>Rijksmuseum</b>", "Je bent elke dag welkom tussen 9 en 17 uur, ook op feestdagen. Caf&#233; &#x27;t Hart.")
      + resultaat("https://www.rijksmuseum.nl/nl/anders", "Nog een pagina van het Rijksmuseum", "Zelfde site.")
      + resultaat("//duckduckgo.com/l/?uddg=https%3A%2F%2Fnl.wikipedia.org%2Fwiki%2FRijksmuseum&amp;rut=abc", "Rijksmuseum - Wikipedia", "Het Rijksmuseum is een museum.")
      + resultaat("https://www.iamsterdam.com/rijksmuseum", "Rijksmuseum | I amsterdam", "Tips.")
      + resultaat("https://www.vierde.nl", "Vierde", "Komt er niet meer bij.")
      + "</body></html>"
    let r = DuckDuckGo.lees(pagina, max: 3)
    check(r.count == 3, "hooguit drie resultaten (\(r.count))")
    check(!r.contains { $0.adres.contains("y.js") || $0.titel == "Boek tickets" }, "advertentie overgeslagen")
    check(r.first?.titel == "Openingstijden & prijzen - Rijksmuseum", "titel zonder tags en met & (\(r.first?.titel ?? "-"))")
    check(r.first?.tekst.contains("Café 't Hart") == true, "tekst met é en ' (\(r.first?.tekst ?? "-"))")
    check(r.filter { $0.adres.contains("rijksmuseum.nl") }.count == 1, "één resultaat per site")
    check(r.contains { $0.adres == "https://nl.wikipedia.org/wiki/Rijksmuseum" }, "doorstuurlink wordt het echte adres")
    check(!r.contains { $0.adres.contains("vierde.nl") }, "vierde valt af")
    check(DuckDuckGo.lees("<html>geen resultaten</html>").isEmpty, "lege pagina: niets")
    check(DuckDuckGo.echtAdres("javascript:alert(1)") == nil && DuckDuckGo.echtAdres("//duckduckgo.com/l/?uddg=javascript%3Aalert(1)") == nil, "geen javascript:-adressen")

    let v = DuckDuckGo.verzoek("a&b=c+d ë", taal: "nl", land: "NL")
    let body = String(data: v.httpBody ?? Data(), encoding: .utf8) ?? ""
    let terug = URLComponents(string: "x:?" + body)?.queryItems?.first { $0.name == "q" }?.value
    check(terug == "a&b=c+d ë", "zoekterm komt heel aan (\(terug ?? "-")), body \(body)")
    check(body.contains("kl=nl-nl") && v.value(forHTTPHeaderField: "User-Agent") == "Melo" && v.value(forHTTPHeaderField: "Cookie") == nil, "regio, User-Agent Melo, geen cookie")
    check(DuckDuckGo.regio(taal: "en", land: "US") == "us-en" && DuckDuckGo.regio(taal: "de", land: "JP") == "de-de" && DuckDuckGo.regio(taal: "en", land: "JP") == "wt-wt", "regio per land en taal")

    if CommandLine.arguments.contains("-live") {
      let c = URLSessionConfiguration.ephemeral
      c.httpCookieStorage = nil; c.httpShouldSetCookies = false; c.urlCache = nil; c.timeoutIntervalForRequest = 12
      let sessie = URLSession(configuration: c)
      for (term, taal, land) in [("openingstijden rijksmuseum", "nl", "NL"), ("weather amsterdam tomorrow", "en", "US"), ("Öffnungszeiten Kölner Dom", "de", "DE"),
                                 ("dienstapotheek utrecht zondag", "nl", "NL"), ("prijs ns dagkaart", "nl", "NL")] {
        do {
          let r = try await DuckDuckGo.zoek(term, taal: taal, land: land, max: 3, sessie: sessie)
          check(r.count >= 2 && r.allSatisfy { $0.adres.hasPrefix("http") && !$0.adres.contains("duckduckgo.com") && !$0.titel.isEmpty },
                "live \(taal): \(term) → \(r.map { URL(string: $0.adres)?.host ?? "?" }.joined(separator: ", "))")
        } catch { check(false, "live \(taal): \(term) → fout \(error)") }
        try? await Task.sleep(for: .seconds(1))
      }
    }
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
