// Meting (2 dec 2026: "lange tekst in Melo plakken maakt het laggy"): hoe lang het werk op de hoofddraad duurt dat de
// invoerbalk (App/Chat.swift InvoerVeld) bij één wijziging van het veld doet, met 1k, 10k, 50k en 100k tekens.
// Twee gevallen: plakken (leeg → lange tekst) en één letter erbij typen achter een lange tekst.
// Draaien: sh meet-plakken.sh (in een eigen simulator, -O zoals Release).
// Vóór 2 dec (alles meteen op de hoofddraad), per toets: 1k 43 ms, 10k 399 ms, 50k 1.988 ms, 100k 3.899 ms; waarvan de
// zorgcheck (MeloRegels.zorgNodig) 36 / 382 / 1.886 / 3.666 ms, de kaart 4 / 14 / 57 / 109 ms, NS 1 / 6 / 31 / 60 ms.
import Foundation

@main struct Meet {
  static func voorbeeld(_ n: Int) -> String {
    let alinea = """
    Artikel 4. Huurprijs en betaling. De huurder betaalt vóór de eerste dag van elke maand een huurprijs van € 1.250,00 \
    op rekening van de verhuurder. Bij te late betaling is de huurder na een schriftelijke aanmaning de wettelijke rente \
    verschuldigd. Afspraken over onderhoud staan in de bijlage; de verhuurder laat de cv-ketel elk jaar in oktober nakijken.

    """
    var s = ""
    var i = 0
    while s.utf16.count < n { i += 1; s += "\(i). " + alinea }
    return String(s.prefix(n))
  }

  static func ms(_ blok: () -> Void, keer: Int = 3) -> Double {
    var beste = Double.infinity
    for _ in 0..<keer {
      let t0 = DispatchTime.now().uptimeNanoseconds
      blok()
      beste = min(beste, Double(DispatchTime.now().uptimeNanoseconds - t0) / 1e6)
    }
    return beste
  }

  /// Wat InvoerVeld.onChange(of: veld.tekst) nu op de hoofddraad doet (sinds 2 dec): VeldTekst.merk (zonder UIPasteboard), de
  /// kaart via Invoerrust (lange tekst: alleen plannen), plus `leeg` voor de knop.
  @MainActor static func perWijziging(oud: String, nieuw: String, stand: VormStand) {
    var h = Veldinvoer()
    let wit = Invoerrust.leeg(nieuw)
    if wit || Startpoort.geplakt(oud: oud, nieuw: nieuw) != nil { h.wijzig(oud: oud, nieuw: nieuw) }
    stand.tekst(nieuw, uit: false, uitBij: geenKaart)
    _ = Invoerrust.leeg(nieuw)
  }
  /// VeldTekst.geenKaart uit App/Chat.swift (NS hier als kopie, alsof NS aan staat).
  static let geenKaart: @Sendable (String) -> Bool = { MeloRegels.zorgNodig($0) || Wekker.gaatOver($0) || nsGaatVoor($0) }
  /// NS.gaatVoor uit App/Chat.swift (staat daar in een extensie; hier zonder ConnectorDienst, alsof NS aan staat).
  static func nsGaatVoor(_ t: String) -> Bool {
    guard Reizen.herken(t) == nil, !Vormen.wilErin(t), NSKopie.reis(t) else { return false }
    return true
  }

  @MainActor static func main() async {
    setvbuf(stdout, nil, _IONBF, 0)
    print("lengte\tplakken hoofddraad (ms)\ttypen hoofddraad (ms)\tklaar op de achtergrond na plakken (ms)")
    for n in [1_000, 10_000, 50_000, 100_000] {
      let t = voorbeeld(n)
      let stand = VormStand()
      let plak = ms { perWijziging(oud: "", nieuw: t, stand: stand) }
      let typ = ms { perWijziging(oud: t, nieuw: t + "a", stand: stand) }
      let t0 = DispatchTime.now().uptimeNanoseconds
      perWijziging(oud: "", nieuw: t + "b", stand: stand)
      await stand.rust()
      let achter = Double(DispatchTime.now().uptimeNanoseconds - t0) / 1e6
      print(String(format: "%d\t%.2f\t%.2f\t%.0f", n, plak, typ, achter))
    }
  }
}

/// Kopie van de regels van NS.herken (Gedeeld/Connectors.swift; dat bestand bouwt niet los): alleen om de tijd te meten.
enum NSKopie {
  static let trein = try! NSRegularExpression(pattern: #"\b(trein|treinen|treintje|ns|spoor|perron|intercity|sprinter|vertrek|vertrekt|vertrekken|vertrektijden|station|overstap|overstappen|train|trains|platform|departures?|zug|züge|bahn|abfahrt)\b"#, options: [.caseInsensitive])
  static let reisRx = try! NSRegularExpression(pattern: #"\b(?:van|vanaf|vanuit|from|von)\s+(?:station\s+)?(.+?)\s+(?:naar|to|nach)\s+(?:station\s+)?(.+?)(?=\s+(?:om|rond|at|um|morgen|vandaag|vanavond|vanmiddag|tomorrow|today|heute|welke|wat|hoe|wanneer|en|which|what|how|when|and|welchen|wann|overmorgen|maandag|dinsdag|woensdag|donderdag|vrijdag|zaterdag|zondag|monday|tuesday|wednesday|thursday|friday|saturday|sunday|montag|dienstag|mittwoch|donnerstag|freitag|samstag|sonntag|half|kwart)\b|\s*[?.!,]|\s*$)"#, options: [.caseInsensitive])
  static let kortRx = try! NSRegularExpression(pattern: #"^\s*(?:trein|treinen|train|trains|zug)\s+(?:(?!(?:naar|van|vanaf|to|from|nach|von|rijden|rijdt|rijdt|gaan|gaat|niet|gemist|vertraagd|uitgevallen|kwijt|op|om|is|zijn|en|of|missed|late|delayed|cancelled|canceled|not|fällt|fahren)\b)([\p{L}'.]+)\s+(?!(?:naar|van|vanaf|to|from|nach|von|rijden|rijdt|rijdt|gaan|gaat|niet|gemist|vertraagd|uitgevallen|kwijt|op|om|is|zijn|en|of|missed|late|delayed|cancelled|canceled|not|fällt|fahren)\b)([\p{L}'.]+)|(?=.*\s(?:-|→|>)\s)([\p{L}'. ]+?)\s+(?:-|→|>)\s+([\p{L}'. ]+?))\s*\??\s*$"#, options: [.caseInsensitive])
  static let hoeKom = try! NSRegularExpression(pattern: #"\b(hoe kom ik|reis|reizen|reisadvies|how do i get|journey|wie komme ich)\b"#, options: [.caseInsensitive])
  static let vertrekRx = try! NSRegularExpression(pattern: #"\b(?:vanaf|vanuit|uit|in|op|bij|from|at|ab|von)\s+(?:station\s+)?((?-i:\p{Lu})[\p{L}.'-]*(?:\s+(?-i:\p{Lu})[\p{L}.'-]*)*)"#, options: [.caseInsensitive])
  static let storing = try! NSRegularExpression(pattern: #"\b(storing|storingen|werkzaamheden|vertraging|vertragingen|uitval|valt uit|rijdt niet|rijden niet|disruptions?|delays?|engineering works|störung|störungen|bauarbeiten|verspätung)\b"#, options: [.caseInsensitive])
  static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }
  /// Zelfde volgorde als NS.herken: alleen of er een reis uit komt.
  static func reis(_ t: String) -> Bool {
    let treinwoord = treft(trein, t)
    if reisRx.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil, treinwoord || treft(hoeKom, t) { return true }
    if kortRx.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil { return true }
    guard treinwoord else { return false }
    _ = vertrekRx.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)); _ = treft(storing, t)
    return false
  }
}
