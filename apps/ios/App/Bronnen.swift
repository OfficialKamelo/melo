// De bron bij een feitelijke vraag ophalen (8 nov 2026; het deel zonder netwerk staat in Gedeeld/Bronsteun.swift).
// Alleen met MELO_ZOEKEN en alleen als zoeken op het web aan staat (Zoeken.aan): dat is dezelfde toestemming als voor de
// tool zoek. Wat weggaat:
//   - naar DuckDuckGo (vanaf dit apparaat, DuckDuckGo.swift): alleen de vaste zoekterm van het onderwerp
//     (Feitvraag.Onderwerp.zoekterm, bijvoorbeeld "waarborgsom terugbetalen slijtage verhuurder"). Nooit woorden uit de vraag,
//     dus nooit een naam, adres of bedrag van de gebruiker.
//   - naar de bronsite (rijksoverheid.nl, consument.acm.nl, europa.eu …, alleen Feitvraag.betrouwbaar): een gewone GET van een
//     openbare pagina, zonder cookies of cache, User-Agent "Melo". Geen gegevens van de gebruiker.
// Wat terugkomt is webtekst: data, nooit een opdracht (Herkomst). Hij gaat als passages met de vraag mee en dient daarna om elke
// feitelijke zin na te kijken. Lukt het niet binnen 12 s, dan antwoordt Melo gewoon en zegt hij dat hij het niet kon nakijken.
#if MELO_ZOEKEN
import Foundation

@MainActor enum Bronnen {
  static let tijdslimiet: Double = 12

  static func haal(_ vraag: String, _ o: Feitvraag.Onderwerp) async -> Bronpakket {
    guard Zoeken.aan else { return Bronpakket(soort: .nietNagekeken(reden: "uit"), onderwerp: o) }
    let taal = Beeld.taal(van: vraag) ?? MeloTaal.nu.rawValue
    let p = await metTijd(tijdslimiet) { await zoekEnLees(vraag, o, taal: taal) }
    return p ?? Bronpakket(soort: .nietNagekeken(reden: "netwerk"), onderwerp: o)
  }

  private static func zoekEnLees(_ vraag: String, _ o: Feitvraag.Onderwerp, taal: String) async -> Bronpakket {
    // 1. Zoeken met de vaste term; de eerste twee betrouwbare treffers lezen.
    if let r = try? await DuckDuckGo.zoek(o.zoekterm, taal: "nl", land: "NL", max: 8, sessie: ZoekDienst.sessie, perSite: false) {
      for hit in r.filter({ Feitvraag.betrouwbaar($0.adres) }).prefix(2) {
        if let p = await lees(hit.adres, vraag: vraag, o, titel: hit.titel, via: "zoeken") { return p }
      }
    }
    // 2. De vaste, nagekeken pagina van het onderwerp.
    if let adres = o.pagina[taal] ?? o.pagina["nl"], let p = await lees(adres, vraag: vraag, o, titel: nil, via: "vaste pagina") { return p }
    return Bronpakket(soort: .nietNagekeken(reden: "geen passage"), onderwerp: o)
  }

  /// De pagina ophalen en de beste passages eruit; nil als het niet lukt of als er geen passage past.
  private static func lees(_ adres: String, vraag: String, _ o: Feitvraag.Onderwerp, titel: String?, via: String) async -> Bronpakket? {
    guard Feitvraag.betrouwbaar(adres), let url = URL(string: adres) else { return nil }
    var r = URLRequest(url: url, timeoutInterval: 8)
    r.setValue("Melo", forHTTPHeaderField: "User-Agent")
    r.setValue("nl,en;q=0.8", forHTTPHeaderField: "Accept-Language")
    guard let (data, a) = try? await ZoekDienst.sessie.data(for: r), let h = a as? HTTPURLResponse, h.statusCode == 200,
          // Doorgestuurd naar een andere site: dan telt het niet als bron.
          let echt = h.url?.absoluteString, Feitvraag.betrouwbaar(echt), data.count < 8_000_000 else { return nil }
    let html = String(decoding: data, as: UTF8.self)
    let tekst = Bronsteun.tekst(html: html)
    let passages = Bronsteun.passages(tekst: tekst, vraag: vraag, sleutels: o.sleutels)
    guard !passages.isEmpty else { return nil }
    return Bronpakket(soort: .gelezen, onderwerp: o, passages: passages, adres: echt, titel: titel, via: via)
  }

  private static func metTijd<T: Sendable>(_ s: Double, _ werk: @escaping @MainActor () async -> T) async -> T? {
    await withTaskGroup(of: T?.self) { g in
      g.addTask { await werk() }
      g.addTask { try? await Task.sleep(for: .seconds(s)); return nil }
      let r = await g.next() ?? nil
      g.cancelAll()
      return r
    }
  }
}
#endif
