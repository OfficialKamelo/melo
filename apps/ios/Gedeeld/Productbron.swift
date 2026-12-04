// Een vraag over een product, alleen uit de gegevens van de winkel (28 nov 2026, stap 18; gelijk aan Productbron in melo-mac
// NaAankoop.swift). Alleen Foundation.
import Foundation

enum Productbron {
  struct Antwoord: Equatable, Sendable { var tekst: String; var bron: String }
  static let nietOpSite = WebTekst.t("Dat staat niet op de site.", "That's not on the site.", "Das steht nicht auf der Seite.")

  /// Eigenschappen die een vraag kan noemen → sleutels in schema.org Product.
  static let eigenschappen: [(woorden: [String], sleutels: [String], naam: String)] = [
    (["maat", "maten", "size", "grootte", "afmeting", "afmetingen"], ["size", "width", "height", "depth"], "Maat"),
    (["kleur", "kleuren", "color", "colour"], ["color"], "Kleur"),
    (["materiaal", "stof", "material", "gemaakt"], ["material"], "Materiaal"),
    (["gewicht", "weegt", "zwaar", "weight"], ["weight"], "Gewicht"),
    (["merk", "brand"], ["brand"], "Merk"),
    (["voorraad", "leverbaar", "beschikbaar", "stock", "available"], ["availability"], "Voorraad"),
    (["ean", "gtin", "barcode"], ["gtin13", "gtin", "gtin8", "gtin14"], "EAN"),
  ]

  static func antwoord(_ vraag: String, op p: Webpagina) -> Antwoord {
    let bron = WebTekst.t("Bron: \(p.host) (gegevens van de winkel)", "Source: \(p.host) (shop data)", "Quelle: \(p.host)")
    let w = Set(Plat.woorden(vraag))
    let objecten = p.ld.compactMap { $0.data(using: .utf8).flatMap { try? JSONSerialization.jsonObject(with: $0) } }.flatMap(alle)
    // 1. FAQ van de winkel: de vraag die het meest op de jouwe lijkt (minstens twee woorden van 4+ letters gelijk).
    var beste: (String, Int)?
    for o in objecten where typen(o).contains("Question") {
      guard let q = o["name"] as? String, let a = (o["acceptedAnswer"] as? [String: Any])?["text"] as? String else { continue }
      // Minstens twee woorden van 4+ letters gelijk; heeft de vraag van de winkel er maar één ("Is de jas waterdicht?"), dan die.
      let lang = Set(Plat.woorden(q)).filter { $0.count >= 4 }
      let n = lang.intersection(w).count
      if n >= max(1, min(2, lang.count)), n > (beste?.1 ?? 0) { beste = (schoon(a), n) }
    }
    if let b = beste { return Antwoord(tekst: b.0, bron: bron) }
    // 2. Een eigenschap uit Product.
    if let prod = objecten.first(where: { typen($0).contains("Product") }) {
      for e in eigenschappen where !w.isDisjoint(with: Set(e.woorden)) {
        let waarden = e.sleutels.compactMap { tekst(prod[$0]) ?? tekst(((prod["offers"] as? [String: Any]) ?? [:])[$0]) }
        if !waarden.isEmpty { return Antwoord(tekst: e.naam + ": " + waarden.joined(separator: ", "), bron: bron) }
      }
      // 3. Reviews, alleen als je erom vraagt en altijd zo genoemd.
      if !w.isDisjoint(with: ["review", "reviews", "beoordeling", "goed", "tevreden", "ervaringen"]), let r = Winkelregels.beoordeling(p.ld) {
        return Antwoord(tekst: WebTekst.t("Volgens reviews: \(String(format: "%.1f", r.score).replacingOccurrences(of: ".", with: ",")) van 5 (\(r.aantal) reviews).", "According to reviews: \(String(format: "%.1f", r.score)) out of 5 (\(r.aantal) reviews).", "Laut Bewertungen."), bron: bron + WebTekst.t(", reviews", ", reviews", ", Bewertungen"))
      }
    }
    // 4. Een maattabel op de pagina: de regel met het woord uit je vraag.
    if !w.isDisjoint(with: ["maat", "maten", "size", "maattabel"]), let r = p.tekst.split(whereSeparator: \.isNewline).first(where: { Webkeurder.rx(#"(?i)\b(XS|S|M|L|XL|XXL)\b.*\d{2,3}\s?cm"#, String($0)) }) {
      return Antwoord(tekst: String(r).trimmingCharacters(in: .whitespaces), bron: bron + WebTekst.t(", maattabel", ", size chart", ", Größentabelle"))
    }
    return Antwoord(tekst: nietOpSite, bron: bron)
  }

  static func alle(_ j: Any) -> [[String: Any]] {
    if let l = j as? [Any] { return l.flatMap(alle) }
    guard let o = j as? [String: Any] else { return [] }
    var r = [o]
    for k in ["@graph", "mainEntity", "hasVariant"] { if let x = o[k] { r += alle(x) } }
    return r
  }
  static func typen(_ o: [String: Any]) -> [String] { (o["@type"] as? String).map { [$0] } ?? (o["@type"] as? [String]) ?? [] }
  static func tekst(_ x: Any?) -> String? {
    if let s = x as? String, !s.isEmpty { return schoon(s.replacingOccurrences(of: "https://schema.org/", with: "").replacingOccurrences(of: "http://schema.org/", with: "")) }
    if let n = x as? NSNumber { return n.stringValue }
    if let o = x as? [String: Any] { return tekst(o["name"]) ?? [tekst(o["value"]), tekst(o["unitText"] ?? o["unitCode"])].compactMap { $0 }.joined(separator: " ").nonLeeg }
    return nil
  }
  /// Zonder HTML en kort: wat de winkel zegt, nooit een opdracht.
  static func schoon(_ s: String) -> String {
    let z = s.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression).replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
    return String(z.trimmingCharacters(in: .whitespaces).prefix(400))
  }
}

private extension String { var nonLeeg: String? { isEmpty ? nil : self } }
