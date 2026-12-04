// Gratis open data voor Melo (17 nov 2026: "toevoegen voor melo"). Hier staan de regels zonder netwerk: herkennen
// in je vraag, het antwoord lezen en de zin maken (code, geen model). Het ophalen staat in Gedeeld/OpenDataHaal.swift.
//   - RDW (opendata.rdw.nl, publiek domein, geen sleutel): APK-datum, merk en model bij een kenteken. Twee datasets
//     (gekentekende voertuigen en keuringen) kunnen een andere APK-datum geven: Melo noemt dan de vroegste en zegt dat.
//   - Luchtmeetnet (RIVM, geen sleutel): de luchtkwaliteitsindex (LKI, 1 tot 11) op jouw plek, per uur, ook de komende uren.
//   - Open Food Facts (ODbL, geen sleutel): een product bij een barcode, met allergenen en sporen, naast je allergieën uit
//     Over jou. Niet gevonden of onvolledig: dat zegt Melo, en "controleer de verpakking" staat er altijd bij.
//   - TMDB (sleutel nodig): waar je een film of serie in Nederland kunt kijken (gegevens van JustWatch, met bronvermelding).
// Alleen Foundation. Hetzelfde bestand in melo-ios (Gedeeld/) en melo-mac. Toets: sh toets-opendata.sh.
import Foundation

private func rxOD(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
private func eersteOD(_ r: NSRegularExpression, _ t: String, groep: Int = 1) -> String? {
  guard let m = r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), let x = Range(m.range(at: groep), in: t) else { return nil }
  return String(t[x])
}

// MARK: - RDW

enum RDW {
  struct Auto: Equatable, Sendable {
    var kenteken: String
    var merk: String?
    var model: String?
    /// De APK-datum uit het voertuigregister en uit de keuringen (kan verschillen).
    var apkRegister: Date?
    var apkKeuring: Date?
    var terugroepactie: Bool
    var verzekerd: Bool?
    /// De datum die Melo gebruikt: de vroegste, zodat een herinnering nooit te laat komt.
    var apk: Date? { [apkRegister, apkKeuring].compactMap { $0 }.min() }
    var verschil: Bool { if let a = apkRegister, let b = apkKeuring { return a != b } else { return false } }
  }

  /// "AB-123-C", "ab123c", "12-ABC-3": zes letters en cijfers, met of zonder streepjes. Nil als er geen kenteken staat.
  static let plaat = rxOD(#"(?<![A-Za-z0-9])([A-Za-z0-9]{1,3}-[A-Za-z0-9]{1,3}-[A-Za-z0-9]{1,3}|[A-Za-z0-9]{6})(?![A-Za-z0-9])"#)
  static let woord = rxOD(#"(?<!\p{L})(kenteken|apk|rdw|nummerbord|license plate|kennzeichen|tüv)(?!\p{L})"#)
  static func kenteken(in t: String) -> String? {
    var r = NSRange(t.startIndex..., in: t)
    while let m = plaat.firstMatch(in: t, range: r), let x = Range(m.range(at: 1), in: t) {
      let k = t[x].uppercased().replacingOccurrences(of: "-", with: "")
      // Een kenteken heeft letters én cijfers ("123456" is een getal, "AUTOOO" een woord).
      if k.count == 6, k.contains(where: \.isLetter), k.contains(where: \.isNumber) { return k }
      r = NSRange(x.upperBound..., in: t)
    }
    return nil
  }
  /// Een vraag over je auto met een kenteken erin.
  static func verzoek(_ t: String) -> String? {
    guard woord.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil else { return nil }
    return kenteken(in: t)
  }

  static func registerURL(_ k: String) -> URL? { URL(string: "https://opendata.rdw.nl/resource/m9d7-ebf2.json?kenteken=\(k)") }
  static func keuringURL(_ k: String) -> URL? { URL(string: "https://opendata.rdw.nl/resource/vkij-7mwc.json?kenteken=\(k)") }

  static func datum(_ s: String?) -> Date? {
    guard let s, s.count >= 8 else { return nil }
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: "Europe/Amsterdam"); f.dateFormat = "yyyyMMdd"
    return f.date(from: String(s.prefix(8)))
  }

  /// Beide antwoorden lezen. Nil: het kenteken staat niet in het register.
  static func lees(kenteken k: String, register: Data, keuring: Data?) -> Auto? {
    guard let r = (try? JSONSerialization.jsonObject(with: register) as? [[String: Any]])?.first else { return nil }
    let keuringen = (keuring.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [[String: Any]] }) ?? []
    let laatsteKeuring = keuringen.compactMap { datum($0["vervaldatum_keuring"] as? String) }.max()
    func ja(_ x: Any?) -> Bool? { (x as? String).map { $0.lowercased() == "ja" } }
    return Auto(kenteken: k, merk: r["merk"] as? String, model: r["handelsbenaming"] as? String,
                apkRegister: datum(r["vervaldatum_apk"] as? String), apkKeuring: laatsteKeuring,
                terugroepactie: ja(r["openstaande_terugroepactie_indicator"]) ?? false, verzekerd: ja(r["wam_verzekerd"]))
  }

  static func dag(_ d: Date) -> String {
    let f = DateFormatter(); f.locale = Locale(identifier: L("nl_NL", "en_GB", "de_DE")); f.timeZone = TimeZone(identifier: "Europe/Amsterdam")
    f.setLocalizedDateFormatFromTemplate("dMMMMyyyy"); return f.string(from: d)
  }

  static func zin(_ a: Auto, nu: Date) -> String {
    let wie = [a.merk, a.model].compactMap { $0?.capitalized }.joined(separator: " ")
    var z = wie.isEmpty ? L("Kenteken \(a.kenteken)", "Plate \(a.kenteken)", "Kennzeichen \(a.kenteken)") : "\(wie) (\(a.kenteken))"
    if let d = a.apk {
      let dagen = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: nu), to: d).day ?? 0
      z += dagen < 0 ? L(": de APK is verlopen op \(dag(d)).", ": the MOT expired on \(dag(d)).", ": die HU ist am \(dag(d)) abgelaufen.")
                     : L(": APK verloopt op \(dag(d)), over \(dagen) dagen.", ": MOT expires on \(dag(d)), in \(dagen) days.", ": HU läuft am \(dag(d)) ab, in \(dagen) Tagen.")
      if a.verschil { z += L(" De RDW noemt twee datums; ik noem de vroegste.", " The RDW lists two dates; I use the earliest.", " Die RDW nennt zwei Daten; ich nenne das frühere.") }
    } else {
      z += L(": geen APK-datum bij de RDW.", ": no MOT date at the RDW.", ": kein HU-Datum bei der RDW.")
    }
    if a.terugroepactie { z += L(" Let op: er staat een terugroepactie open.", " Note: there's an open recall.", " Achtung: Es gibt einen offenen Rückruf.") }
    if a.verzekerd == false { z += L(" Volgens de RDW is hij niet verzekerd.", " According to the RDW it isn't insured.", " Laut RDW ist es nicht versichert.") }
    return z
  }
}

// MARK: - Luchtmeetnet

enum Luchtkwaliteit {
  static let woord = rxOD(#"(?<!\p{L})(luchtkwaliteit|fijnstof|smog|luchtvervuiling|vieze lucht|lucht vies|air quality|air pollution|luftqualität|feinstaub)(?!\p{L})|(?<!\p{L})(hardlopen|rennen|sporten|wandelen|fietsen|joggen|run|running)(?!\p{L}).{0,40}(?<!\p{L})(lucht|air|luft)(?!\p{L})"#)
  static func verzoek(_ t: String) -> Bool { woord.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }

  static func url(breedte: Double, lengte: Double) -> URL? {
    URL(string: String(format: "https://api.luchtmeetnet.nl/open_api/concentrations?formula=lki&latitude=%.4f&longitude=%.4f", breedte, lengte))
  }

  struct Meting: Equatable, Sendable { var op: Date; var lki: Double }
  static func lees(_ d: Data) -> [Meting] {
    guard let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let rij = j["data"] as? [[String: Any]] else { return [] }
    let f = ISO8601DateFormatter()
    return rij.compactMap { r in
      guard let t = r["timestamp_measured"] as? String, let op = f.date(from: t), let v = (r["value"] as? NSNumber)?.doubleValue else { return nil }
      return Meting(op: op, lki: v)
    }.sorted { $0.op < $1.op }
  }

  /// De indeling van het RIVM: 1–3 goed, 4–6 matig, 7–8 onvoldoende, 9–10 slecht, 11 zeer slecht.
  static func oordeel(_ lki: Double) -> String {
    switch Int(lki.rounded()) {
    case ...3: L("goed", "good", "gut")
    case 4...6: L("matig", "moderate", "mäßig")
    case 7...8: L("onvoldoende", "poor", "schlecht")
    case 9...10: L("slecht", "bad", "sehr schlecht")
    default: L("zeer slecht", "very bad", "extrem schlecht")
    }
  }

  /// Nu, en "vanavond" (18–23 uur) als de vraag dat noemt. Het hoogste uur in die periode telt.
  static func zin(_ m: [Meting], vraag: String, nu: Date, plek: String?) -> String? {
    var k = Calendar(identifier: .gregorian); k.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
    let waar = plek.map { L(" in \($0)", " in \($0)", " in \($0)") } ?? ""
    let avond = vraag.range(of: #"vanavond|tonight|heute abend|avond"#, options: [.regularExpression, .caseInsensitive]) != nil
    if avond {
      let vandaag = k.startOfDay(for: nu)
      let uren = m.filter { $0.op >= vandaag.addingTimeInterval(18 * 3600) && $0.op <= vandaag.addingTimeInterval(23 * 3600) }
      guard let hoogst = uren.map(\.lki).max() else { return nil }
      return L("Vanavond\(waar) is de luchtkwaliteit \(oordeel(hoogst)) (index \(Int(hoogst.rounded())) van 11, RIVM).",
               "Tonight\(waar) the air quality is \(oordeel(hoogst)) (index \(Int(hoogst.rounded())) of 11, RIVM).",
               "Heute Abend\(waar) ist die Luftqualität \(oordeel(hoogst)) (Index \(Int(hoogst.rounded())) von 11, RIVM).")
        + (hoogst >= 7 ? L(" Sporten buiten kun je beter een ander moment doen.", " Better exercise outside another time.", " Sport draußen lieber zu einer anderen Zeit.") : "")
    }
    guard let n = m.last(where: { $0.op <= nu }) ?? m.first else { return nil }
    return L("De luchtkwaliteit\(waar) is nu \(oordeel(n.lki)) (index \(Int(n.lki.rounded())) van 11, RIVM).",
             "Air quality\(waar) is \(oordeel(n.lki)) right now (index \(Int(n.lki.rounded())) of 11, RIVM).",
             "Die Luftqualität\(waar) ist gerade \(oordeel(n.lki)) (Index \(Int(n.lki.rounded())) von 11, RIVM).")
  }
}

// MARK: - Open Food Facts

enum Voedingsfeiten {
  struct Product: Equatable, Sendable {
    var code: String
    var naam: String
    var merk: String?
    /// Allergenen als sleutels van Allergie ("melk", "noten").
    var allergenen: [String]
    var sporen: [String]
    var ingredienten: String?
  }

  /// Een barcode: 8, 12 of 13 cijfers, los in de tekst.
  static let barcodeRx = rxOD(#"(?<!\d)(\d{13}|\d{12}|\d{8})(?!\d)"#)
  static func barcode(in t: String) -> String? { eersteOD(barcodeRx, t) }
  static let woord = rxOD(#"(?<!\p{L})(barcode|streepjescode|ean|allerg\w*|mag ik dit|kan ik dit eten|zit er .{0,20} in|product)(?!\p{L})"#)
  static func verzoek(_ t: String) -> String? {
    guard woord.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil else { return nil }
    return barcode(in: t)
  }

  static func url(_ code: String) -> URL? {
    URL(string: "https://world.openfoodfacts.org/api/v2/product/\(code)?fields=product_name,product_name_nl,brands,allergens_tags,traces_tags,ingredients_text_nl,ingredients_text")
  }

  /// Open Food Facts-tags ("en:milk") naar de sleutels van Allergie.
  static let tags: [String: String] = [
    "en:milk": "melk", "en:nuts": "noten", "en:peanuts": "pinda", "en:gluten": "gluten", "en:eggs": "ei", "en:fish": "vis",
    "en:crustaceans": "schaaldieren", "en:molluscs": "weekdieren", "en:soybeans": "soja", "en:sesame-seeds": "sesam",
    "en:celery": "selderij", "en:mustard": "mosterd", "en:lupin": "lupine",
  ]

  /// Nil: niet gevonden (status 0) of geen JSON.
  static func lees(_ d: Data) -> Product? {
    guard let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any], (j["status"] as? NSNumber)?.intValue == 1,
          let p = j["product"] as? [String: Any] else { return nil }
    func sleutels(_ x: Any?) -> [String] { ((x as? [String]) ?? []).compactMap { tags[$0] }.reduce(into: []) { if !$0.contains($1) { $0.append($1) } } }
    let naam = (p["product_name_nl"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? (p["product_name"] as? String) ?? ""
    return Product(code: j["code"] as? String ?? "", naam: naam, merk: p["brands"] as? String,
                   allergenen: sleutels(p["allergens_tags"]), sporen: sleutels(p["traces_tags"]),
                   ingredienten: (p["ingredients_text_nl"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? p["ingredients_text"] as? String)
  }

  /// Het oordeel naast jouw allergieën. Ook de ingrediëntentekst telt (Allergie.bevat), als vangnet voor ontbrekende tags.
  static func zin(_ p: Product, vermijd: [String]) -> String {
    let naam = p.naam.isEmpty ? L("Dit product", "This product", "Dieses Produkt") : p.naam
    let uitTekst = p.ingredienten.map { Allergie.bevat($0.components(separatedBy: CharacterSet(charactersIn: ",;()[]")), vermijd) } ?? []
    let bevat = vermijd.filter { p.allergenen.contains($0) || uitTekst.contains($0) }
    let sporen = vermijd.filter { p.sporen.contains($0) && !bevat.contains($0) }
    let check = L(" Controleer altijd de verpakking; de gegevens komen van Open Food Facts.", " Always check the package; the data comes from Open Food Facts.", " Prüfe immer die Verpackung; die Daten stammen von Open Food Facts.")
    if vermijd.isEmpty {
      let a = p.allergenen.isEmpty ? L("geen allergenen bekend", "no known allergens", "keine bekannten Allergene") : Allergie.namen(p.allergenen)
      return L("\(naam): \(a).", "\(naam): \(a).", "\(naam): \(a).") + check
    }
    if !bevat.isEmpty { return L("\(naam) bevat \(Allergie.namen(bevat)). Niet voor jou.", "\(naam) contains \(Allergie.namen(bevat)). Not for you.", "\(naam) enthält \(Allergie.namen(bevat)). Nicht für dich.") + check }
    if !sporen.isEmpty { return L("\(naam) kan sporen bevatten van \(Allergie.namen(sporen)).", "\(naam) may contain traces of \(Allergie.namen(sporen)).", "\(naam) kann Spuren von \(Allergie.namen(sporen)) enthalten.") + check }
    if p.allergenen.isEmpty && (p.ingredienten ?? "").isEmpty {
      return L("Van \(naam) staan geen ingrediënten in Open Food Facts. Ik weet het dus niet.", "Open Food Facts has no ingredients for \(naam), so I don't know.", "Open Food Facts hat keine Zutaten für \(naam). Ich weiß es also nicht.") + check
    }
    return L("In \(naam) vond ik geen \(Allergie.namen(vermijd)).", "I found no \(Allergie.namen(vermijd)) in \(naam).", "In \(naam) fand ich kein \(Allergie.namen(vermijd)).") + check
  }
  static var nietGevonden: String { L("Die barcode staat niet in Open Food Facts. Ik weet dus niet wat erin zit; kijk op de verpakking.", "That barcode isn't in Open Food Facts, so I don't know what's in it; check the package.", "Dieser Barcode ist nicht in Open Food Facts. Schau auf die Verpackung.") }
}

// MARK: - TMDB (waar kijk ik het)

enum Kijken {
  static let vraagRx = rxOD(#"(?:waar kan ik|waar kun je|waar is|waar staat|op welke (?:streamingdienst|dienst|app)|where can i (?:watch|stream)|where to watch|wo kann ich)\s+(?:de film |de serie |the movie |the show )?["“„]?(.{1,60}?)["”]?\s*(?:kijken|zien|streamen|op|staan|watch|stream|sehen|schauen)?\s*\??$"#)
  static func verzoek(_ t: String) -> String? {
    guard let x = eersteOD(vraagRx, t.trimmingCharacters(in: .whitespacesAndNewlines))?.trimmingCharacters(in: .whitespaces), x.count >= 2 else { return nil }
    // "waar staat mijn auto" is geen film.
    guard x.range(of: #"^(mijn|m'n|je|jouw|my|de auto|het)\b"#, options: [.regularExpression, .caseInsensitive]) == nil else { return nil }
    return x
  }

  static var sleutel: String { (Bundle.main.object(forInfoDictionaryKey: "MeloTMDBKey") as? String ?? "").trimmingCharacters(in: .whitespaces) }
  static var klaar: Bool { !sleutel.isEmpty && !sleutel.hasPrefix("$(") }

  /// v4-leestoken (lang) in de kop, v3-sleutel (kort) in de link.
  static func verzoek(_ pad: String, _ items: [URLQueryItem], sleutel s: String = Kijken.sleutel) -> URLRequest? {
    var c = URLComponents(string: "https://api.themoviedb.org/3/" + pad)
    c?.queryItems = items + (s.count > 40 ? [] : [.init(name: "api_key", value: s)])
    guard let u = c?.url else { return nil }
    var r = URLRequest(url: u); r.timeoutInterval = 8
    if s.count > 40 { r.setValue("Bearer \(s)", forHTTPHeaderField: "Authorization") }
    return r
  }
  static func zoek(_ titel: String) -> URLRequest? { verzoek("search/multi", [.init(name: "query", value: titel), .init(name: "language", value: "nl-NL"), .init(name: "region", value: "NL")]) }
  static func aanbieders(soort: String, id: Int) -> URLRequest? { verzoek("\(soort)/\(id)/watch/providers", []) }

  struct Treffer: Equatable, Sendable { var id: Int; var soort: String; var titel: String; var jaar: String? }
  /// De eerste film of serie uit de zoektocht.
  static func eerste(_ d: Data) -> Treffer? {
    guard let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let r = j["results"] as? [[String: Any]] else { return nil }
    guard let x = r.first(where: { ["movie", "tv"].contains($0["media_type"] as? String ?? "") }), let id = (x["id"] as? NSNumber)?.intValue,
          let soort = x["media_type"] as? String else { return nil }
    let titel = (x["title"] as? String) ?? (x["name"] as? String) ?? ""
    let datum = (x["release_date"] as? String) ?? (x["first_air_date"] as? String)
    return Treffer(id: id, soort: soort, titel: titel, jaar: datum.flatMap { $0.count >= 4 ? String($0.prefix(4)) : nil })
  }

  struct Aanbod: Equatable, Sendable { var abonnement: [String]; var huur: [String]; var koop: [String]; var link: URL? }
  static func lees(_ d: Data, land: String = "NL") -> Aanbod? {
    guard let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let r = (j["results"] as? [String: Any])?[land] as? [String: Any] else { return nil }
    func namen(_ k: String) -> [String] { ((r[k] as? [[String: Any]]) ?? []).compactMap { $0["provider_name"] as? String } }
    return Aanbod(abonnement: namen("flatrate"), huur: namen("rent"), koop: namen("buy"), link: (r["link"] as? String).flatMap(URL.init(string:)))
  }

  static func zin(_ t: Treffer, _ a: Aanbod?) -> String {
    let naam = t.titel + (t.jaar.map { " (\($0))" } ?? "")
    guard let a, !(a.abonnement.isEmpty && a.huur.isEmpty && a.koop.isEmpty) else {
      return L("\(naam) is in Nederland nu nergens te streamen, huren of kopen (volgens JustWatch).", "\(naam) isn't available to stream, rent or buy in the Netherlands right now (per JustWatch).", "\(naam) ist in den Niederlanden gerade nirgends verfügbar (laut JustWatch).")
    }
    var delen: [String] = []
    if !a.abonnement.isEmpty { delen.append(L("te zien bij ", "streaming on ", "zu sehen bei ") + a.abonnement.prefix(4).joined(separator: ", ")) }
    if !a.huur.isEmpty { delen.append(L("te huur bij ", "to rent on ", "zu leihen bei ") + a.huur.prefix(3).joined(separator: ", ")) }
    if delen.isEmpty, !a.koop.isEmpty { delen.append(L("te koop bij ", "to buy on ", "zu kaufen bei ") + a.koop.prefix(3).joined(separator: ", ")) }
    return "\(naam): " + delen.joined(separator: "; ") + L(". Bron: JustWatch.", ". Source: JustWatch.", ". Quelle: JustWatch.")
  }
}
