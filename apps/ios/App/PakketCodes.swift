// Trackcodes herkennen (13 nov 2026: "PostNL/DHL-pakketten ... super chill"). Alleen Foundation, zodat de toets op de
// Mac draait zonder simulator (sh toets-pakketten.sh). Wat Melo ermee doet: App/Pakketten.swift.
// - PostNL: 3S + klantcode van 4 tekens + cijfers (3SABCD123456789), en internationaal aangetekend (RR123456789NL).
// - DHL: JVGL… (DHL Parcel/eCommerce), JJD… (DHL Paket/Express). DHL Parcel NL gebruikt ook 3S-codes: staat er "DHL" bij en
//   geen "PostNL", dan DHL; staat er niets bij, dan beide (Melo laat twee knoppen zien).
// - UPS: 1Z + 16 tekens. DPD (14 cijfers) en GLS (11 of 12 cijfers) alleen als de naam van de vervoerder in de tekst staat:
//   zonder naam zijn het gewoon getallen (een rekeningnummer, een telefoonnummer).
// De volglinks zijn de openbare volgpagina's van de vervoerders: alleen https, de code (en postcode) in de link.
import Foundation

enum PakketVervoerder: String, Codable, CaseIterable, Sendable {
  case postnl, dhl, dpd, gls, ups, amazon
  /// Een andere bezorger of winkel (Budbee, Trunkrs, Homerr, bol…): alleen met de volglink uit hun eigen mail.
  case anders
  var naam: String {
    switch self {
    case .postnl: "PostNL"
    case .dhl: "DHL"
    case .dpd: "DPD"
    case .gls: "GLS"
    case .ups: "UPS"
    case .amazon: "Amazon"
    case .anders: "Pakket"
    }
  }
  /// De openbare volgpagina met de code erin; met postcode (alleen cijfers en letters) waar de vervoerder die gebruikt.
  func volgLink(_ code: String, postcode: String? = nil) -> URL? {
    let c = code.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? code
    let pc = postcode.map { $0.uppercased().filter { $0.isLetter || $0.isNumber } }.flatMap { $0.isEmpty ? nil : $0 }
    switch self {
    case .postnl:
      // De volgpagina van PostNL neemt barcode (B), postcode (P), land (D) en soort (T, C = consument) als parameters.
      var u = URLComponents(string: "https://www.postnl.nl/tracktrace/")!
      u.queryItems = [URLQueryItem(name: "B", value: code), URLQueryItem(name: "P", value: pc ?? ""),
                      URLQueryItem(name: "D", value: "NL"), URLQueryItem(name: "T", value: "C")]
      return u.url
    case .dhl:
      // DHL Parcel NL (JVGL, 3S) met postcode op my.dhlecommerce.nl; de rest op dhl.com, dat alle diensten van DHL kent.
      if let pc, code.hasPrefix("JVGL") || code.hasPrefix("3S") { return URL(string: "https://my.dhlecommerce.nl/home/tracktrace/\(c)/\(pc)") }
      return URL(string: "https://www.dhl.com/nl-nl/home/tracking.html?tracking-id=\(c)")
    case .dpd: return URL(string: "https://www.dpdgroup.com/nl/mydpd/my-parcels/incoming?parcelNumber=\(c)")
    case .gls: return URL(string: "https://gls-group.com/NL/nl/pakket-volgen?match=\(c)")
    case .ups: return URL(string: "https://www.ups.com/track?loc=nl_NL&tracknum=\(c)")
    // Amazon heeft geen openbare volgpagina per code: je bestellingen, waar je ingelogd de status ziet.
    case .amazon: return URL(string: "https://www.amazon.nl/gp/css/order-history")
    case .anders: return nil
    }
  }
}

enum PakketCodes {
  struct Gevonden: Equatable, Sendable { var code: String; var vervoerder: PakketVervoerder }

  private static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: []) }
  private static let postnl3S = rx("(?<![A-Z0-9])3S[A-Z0-9]{4}[0-9]{6,11}(?![A-Z0-9])")
  private static let postnlInt = rx("(?<![A-Z0-9])(?:RR|RL|LA|LB|CD|CP|EE|UV)[0-9]{9}NL(?![A-Z0-9])")
  private static let dhl = rx("(?<![A-Z0-9])(?:JVGL[0-9]{8,22}|JJD[0-9]{9,22})(?![A-Z0-9])")
  private static let amazon = rx("(?<![A-Z0-9])TBA[0-9]{12}(?![A-Z0-9])")
  private static let ups = rx("(?<![A-Z0-9])1Z[0-9A-Z]{16}(?![A-Z0-9])")
  private static let dpd = rx("(?<![0-9])[0-9]{14}(?![0-9])")
  private static let gls = rx("(?<![0-9])[0-9]{11,12}(?![0-9])")
  private static func noemt(_ t: String, _ woord: String) -> Bool {
    t.range(of: "(?<![a-z])\(woord)(?![a-z])", options: [.regularExpression, .caseInsensitive]) != nil
  }

  /// Alle trackcodes in een tekst (geplakt, een screenshot met OCR, een mail), elke code één keer, in volgorde.
  /// Spaties en streepjes in een code ("3SABCD 1234 5678") vangt `samengetrokken` op.
  static func codes(in tekst: String) -> [Gevonden] {
    let hoog = tekst.uppercased()
    let zegtDHL = noemt(tekst, "dhl"), zegtPostNL = noemt(tekst, "post ?nl")
    var uit: [Gevonden] = []
    func voeg(_ c: String, _ v: PakketVervoerder) { if !uit.contains(Gevonden(code: c, vervoerder: v)) { uit.append(Gevonden(code: c, vervoerder: v)) } }
    func treffers(_ r: NSRegularExpression, _ s: String) -> [String] {
      r.matches(in: s, range: NSRange(s.startIndex..., in: s)).compactMap { Range($0.range, in: s).map { String(s[$0]) } }
    }
    for bron in [hoog, samengetrokken(hoog)] {
      for c in treffers(postnl3S, bron) {
        if zegtDHL && !zegtPostNL { voeg(c, .dhl) }
        else if zegtPostNL && !zegtDHL { voeg(c, .postnl) }
        else { voeg(c, .postnl); voeg(c, .dhl) }
      }
      for c in treffers(postnlInt, bron) { voeg(c, .postnl) }
      for c in treffers(dhl, bron) { voeg(c, .dhl) }
      for c in treffers(ups, bron) { voeg(c, .ups) }
      for c in treffers(amazon, bron) { voeg(c, .amazon) }
      if noemt(tekst, "dpd") { for c in treffers(dpd, bron) { voeg(c, .dpd) } }
      if noemt(tekst, "gls") { for c in treffers(gls, bron) where !uit.contains(where: { $0.code == c }) { voeg(c, .gls) } }
    }
    return uit
  }

  /// Volglinks in een verzendmail van een winkel of bezorger (13 nov: "ook tracken met alle andere diensten? shop
  /// etc"): elke bezorger heeft een eigen formaat, maar hun mail heeft altijd een link. Alleen https, en alleen als host of pad
  /// naar volgen wijst (track, trace, volg, tracking, sendung) of de host een bekende bezorger is. De naam: de host zonder www.
  struct Link: Equatable, Sendable { var url: URL; var naam: String }
  static let bekendeHosts = ["budbee", "trunkrs", "homerr", "postnl", "dhl", "dpd", "gls-", "ups.com", "dynalogic", "fedex", "tnt",
                             "bpost", "hermes", "parcel", "colis", "sendcloud", "myparcel", "paazl", "aftership", "17track"]
  static func links(in tekst: String) -> [Link] {
    guard let d = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return [] }
    var uit: [Link] = []
    for m in d.matches(in: tekst, range: NSRange(tekst.startIndex..., in: tekst)) {
      guard let u = m.url, u.scheme?.lowercased() == "https", let host = u.host?.lowercased() else { continue }
      let pad = u.path.lowercased() + "?" + (u.query ?? "").lowercased()
      let volgWoord = ["track", "trace", "volg", "sendung", "suivi", "shipment", "zending"]
      guard bekendeHosts.contains(where: { host.contains($0) }) || volgWoord.contains(where: { host.contains($0) || pad.contains($0) }) else { continue }
      // Geen afmeld-, inlog- of privacylinks die toevallig "track" bevatten.
      guard !["unsubscribe", "afmelden", "privacy", "login", "inloggen", "pixel", "open?"].contains(where: { pad.contains($0) }) else { continue }
      let naam = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
      if !uit.contains(where: { $0.url == u }) { uit.append(Link(url: u, naam: naam)) }
    }
    return Array(uit.prefix(5))
  }

  /// "3SABCD 1234 5678 9" → "3SABCD123456789": een bekend begin met daarna groepjes cijfers, met één spatie of streepje
  /// ertussen, aan elkaar. Alleen cijfergroepen, zodat het woord erna ("bij") er niet aan vast komt. Alleen als het resultaat
  /// 12 tot 30 tekens is; anders blijft de tekst zoals hij is.
  static func samengetrokken(_ s: String) -> String {
    let r = rx("(?<![A-Z0-9])(?:3S|JVGL|JJD|1Z)[A-Z0-9]*(?:[ -][0-9]{1,6}){1,6}(?![A-Z0-9])")
    var t = s
    for m in r.matches(in: s, range: NSRange(s.startIndex..., in: s)).reversed() {
      guard let rr = Range(m.range, in: t) else { continue }
      let samen = t[rr].replacingOccurrences(of: "[ -]", with: "", options: .regularExpression)
      if (12...30).contains(samen.count) { t.replaceSubrange(rr, with: samen) }
    }
    return t
  }

  /// Een vraag over je pakketten: "waar is mijn pakket", "wanneer komt mijn bestelling", "track mijn DHL-pakket",
  /// "welke pakketten komen er". Een vraag over pakketten in het algemeen ("wat kost een pakket versturen") niet.
  static func isVraag(_ tekst: String) -> Bool {
    let t = tekst.lowercased()
    if t.range(of: "(versturen|verzenden|opsturen|send(ing)? a|kost(en)?|price|tarief|verschicken)", options: .regularExpression) != nil { return false }
    let ding = "(pakket(je|ten|jes)?|bestelling(en)?|zending(en)?|parcels?|packages?|deliver(y|ies)|orders?|pakete?|sendung(en)?|bestellung(en)?|postnl|dhl|dpd|gls|ups)"
    // Ook "waar blijft mn pakketje" (basis-toets 15 nov, op de iPhone: ging naar het grote model, 16,8 s, en vroeg de code).
    let vraag = "(waar|wanneer|hoe laat|status|volg|track|komt|komen|bezorg|onderweg|blijft|blijven|where|when|arriv|deliver|wo ist|wann|verfolg|kommt|kommen|bleibt)"
    let mijn = "(mijn|m'n|mn|me|welke|my|which|mein|meine|welche)"
    // Het ding als los woord: "mijn zorgpakket" is geen pakket.
    let los = "(?<![a-zà-ÿ])\(ding)(?![a-zà-ÿ])"
    return t.range(of: "\(vraag).{0,40}\(mijn).{0,25}\(los)|\(mijn).{0,25}\(los).{0,40}\(vraag)", options: .regularExpression) != nil
      || t.range(of: "^(mijn |my |meine )?\(ding)\\??$", options: .regularExpression) != nil
  }
}
