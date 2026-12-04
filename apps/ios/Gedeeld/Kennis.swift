// Nagekeken kennis bij een vraag (22 okt 2026: "dit moet echt beter", de inhoud). Het kleine model van Apple weet
// weinig en verzint tips ("ga elke avond om 22.00 naar bed" bij nachtdiensten). Dezelfde feitenkaartjes als de extensie
// (KAMELO/chat/kennis.js, één bron voor extensie, iPhone en Mac): per onderwerp korte, nagekeken feiten met een bron
// (Thuisarts.nl, Rijksoverheid, universiteiten). Die gaan met de vraag mee, en een zin die een kaartje tegenspreekt wordt
// na het antwoord vervangen door de juiste zin. Alles op het apparaat, met JavaScriptCore; geen netwerk.
// Hetzelfde bestand in Melo voor iPhone (Gedeeld/Kennis.swift) en Melo voor Mac (Kennis.swift).
import Foundation
import JavaScriptCore

@MainActor enum Kennis {
  /// Waar kennis.js staat: in de app in de bundel (project.yml neemt ../../chat/kennis.js mee); een toets zet zelf een pad.
  static var bestand: URL? = Bundle.main.url(forResource: "kennis", withExtension: "js")

  private static var context: JSContext?
  private static func js() -> JSContext? {
    if let context { return context }
    guard let url = bestand, let code = try? String(contentsOf: url, encoding: .utf8), let c = JSContext() else { return nil }
    c.evaluateScript(code)
    c.evaluateScript("function zonderKaartje(a, id) { return a.filter(function (k) { return k.id !== id; }); }")
    guard c.objectForKeyedSubscript("KameloKennis")?.isUndefined == false else { return nil }
    context = c
    return c
  }

  /// De kaartjes bij deze vraag. Vraag je Melo een presentatie te máken, dan niet het kaartje met tips voor het geven ervan:
  /// daarvan kwam de slotvraag "Waar gaat je presentatie over…?" onder een presentatie die er al stond (simulator 31 okt).
  private static func kaartjes(_ k: JSValue, _ vraag: String) -> JSValue? {
    guard let a = k.invokeMethod("find", withArguments: [vraag]) else { return nil }
    guard Schrijfstijl.wilPresentatie(vraag), let f = k.context.objectForKeyedSubscript("zonderKaartje"), !f.isUndefined else { return a }
    return f.call(withArguments: [a, "presentatie"])
  }

  /// De feiten die bij deze vraag horen, als zin voor de AI (Engels, zoals in de extensie), of "". De tips vertaalt de AI naar
  /// de taal van de vraag, anders die van de app (`app`: "nl", "en", "de").
  static func hint(_ vraag: String, app: String) -> String {
    guard let k = js()?.objectForKeyedSubscript("KameloKennis"),
          let kaartjes = kaartjes(k, vraag),
          let h = k.invokeMethod("hint", withArguments: [kaartjes, Beeld.taal(van: vraag) ?? app, vraag])?.toString(), h != "undefined" else { return "" }
    return h.isEmpty ? "" : "\n\n(" + h.trimmingCharacters(in: .whitespaces) + ")"
  }

  /// De nagekeken bron van het best passende kaartje (Rijksoverheid, europa.eu, Juridisch Loket …), voor "hoe vraag ik dit
  /// aan?" na een vraag over dat onderwerp (31 okt: "dat melo me gwn naar de goede pagina stuurt"). Nil: geen kaartje.
  static func bron(_ vraag: String) -> URL? {
    // Alleen het veld bron: het hele kaartje omzetten mislukt op de reguliere expressie (keys) erin.
    guard let k = js()?.objectForKeyedSubscript("KameloKennis"), let kaartjes = k.invokeMethod("find", withArguments: [vraag]) else { return nil }
    let n = Int(kaartjes.forProperty("length")?.toInt32() ?? 0)
    for i in 0..<n {
      if let s = kaartjes.atIndex(i)?.forProperty("bron")?.toString(), let url = URL(string: s), url.scheme == "https" { return url }
    }
    return nil
  }

  /// Zinnen die een kaartje tegenspreken, vervangen door de juiste zin; eindigt een advies niet met een vraag, dan komt de
  /// gerichte slotvraag van het kaartje eronder. In de taal van de vraag ("nl", "en", "de"), anders die van de app.
  static func nagekeken(_ antwoord: String, vraag: String, taal: String) -> String {
    guard let k = js()?.objectForKeyedSubscript("KameloKennis"),
          let kaartjes = kaartjes(k, vraag), kaartjes.toArray()?.isEmpty == false else { return antwoord }
    let taal = Beeld.taal(van: vraag) ?? taal
    var t = antwoord
    if let fout = k.invokeMethod("wrongs", withArguments: [t, kaartjes]), fout.toArray()?.isEmpty == false,
       let goed = k.invokeMethod("correct", withArguments: [t, fout, taal])?.toString() { t = goed }
    if let af = k.invokeMethod("close", withArguments: [t, kaartjes, taal])?.toString(), af != "undefined" { t = af }
    return t
  }
}
