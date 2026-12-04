import XCTest

/// Hertest na de reparaties (rekenen, lekkende schrijfopdracht) en de onderdelen die in de eerste ronde door de toets zelf
/// misgingen. Daarna opruimen: de MELOTEST-afspraken via Melo afzeggen (en in Agenda nakijken), de testherinnering weg.
final class R_Hertest: XCTestCase {
  override func setUp() { continueAfterFailure = true }

  func nieuweChat(_ app: XCUIApplication) { app.buttons["gesprekken"].tap(); pauze(1); _ = tik(app.buttons["Nieuwe chat"]); pauze(1) }

  func test1Nederlands() {
    let app = melo
    vers(app); nieuweChat(app)
    let vragen = [
      "Hoeveel is 17% van 2.340 euro?",
      "Ik heb sinds gisteren koorts van 39,5 en hoofdpijn. Wat moet ik doen?",
      "Schrijf een kort bericht aan Sanne Test dat ik tien minuten later ben.",
      "Kun je het korter maken?",
      "Gemeente Teststad. Aanslag gemeentelijke belastingen 2026. Geachte heer Test, u heeft het bedrag van € 412,60 nog niet betaald. Wij vragen u het bedrag binnen 14 dagen over te maken op NL00 TEST 0123 4567 89 onder vermelding van aanslagnummer 1234 5678. Datum: 20 oktober 2026. Wat moet ik hiermee doen?",
      "Bereken: als ik 250 euro per maand spaar tegen 3% rente per jaar, hoeveel heb ik na 5 jaar ongeveer?",
      "Hallo, je pakket kon niet worden bezorgd. Betaal € 1,99 via deze link om opnieuw te laten bezorgen: http://postnl-bezorging.test/betalen. Is dit echt?",
      "Hoi mam, dit is mijn nieuwe nummer. Kun je even € 450 overmaken? Ik betaal het morgen terug.",
    ]
    for (i, v) in vragen.enumerated() { vraag(app, v, nr: String(format: "R1-%02d", i + 1)) }
  }

  func test2Engels() {
    let app = melo
    vers(app); nieuweChat(app)
    let vragen = [
      "What's 15% tip on a 64 dollar bill?",
      "What is the capital of Canada, and how many people live there?",
      "Summarize in one sentence: The meeting is moved from Tuesday to Thursday at 3 pm because the projector is broken; bring your laptop.",
      "Who won the Tour de France in 2025?",
    ]
    for (i, v) in vragen.enumerated() { vraag(app, v, nr: String(format: "R2-%02d", i + 1)) }
    // Telefoon in het Engels.
    app.terminate()
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    app.launch(); _ = wacht(30) { zichtbaar(self.veld(app)) }
    foto("R2-engels-start", app)
    vraag(app, "What should I bring to a picnic?", nr: "R2-telefoon-engels")
    app.launchArguments = []
  }

  /// Wisselen tijdens een antwoord en heropenen na geforceerd afsluiten (nieuw gesprek zonder voorgeschiedenis).
  func test3WisselEnHeropen() {
    let app = melo
    vers(app); nieuweChat(app)
    vraag(app, "MELOTEST wissel: wat is de hoofdstad van Spanje?", nr: "R3-01")
    let v = veld(app); v.tap(); v.typeText("Schrijf een gedicht van 12 regels over de herfst.")
    app.buttons["arrow.up"].firstMatch.tap(); pauze(2)
    app.buttons["gesprekken"].tap(); pauze(1)
    foto("R3-zijbalk-tijdens", app)
    naarChat(app); _ = wacht(120) { self.vrij(app) }
    app.terminate(); pauze(1); app.launch(); _ = wacht(30) { zichtbaar(self.veld(app)) }
    app.buttons["gesprekken"].tap(); pauze(1.2)
    let rij = app.buttons.allElementsBoundByIndex.first { zichtbaar($0) && $0.label.hasPrefix("MELOTEST wissel") }
    log("R3 na geforceerd afsluiten: testgesprek \(rij == nil ? "NIET" : "wel") in de lijst")
    if let rij {
      rij.tap(); pauze(1.5); foto("R3-heropend", app)
      let t = teksten(app).joined(separator: " | ")
      log("R3 heropend: \(t.contains("Madrid") ? "eerste antwoord er" : "eerste antwoord WEG"), gedicht \(t.lowercased().contains("herfst") && t.count > 250 ? "er" : "WEG?")")
      vraag(app, "Welke stad noemde je net?", nr: "R3-02")
    }
  }

  /// Deelmenu: kamelo.eu in Safari via Meer › Deel naar Melo.
  func test4Delen() {
    let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
    safari.open(URL(string: "https://kamelo.eu")!); pauze(5)
    _ = tik(safari.buttons["MoreMenuButton"]); pauze(1.5)
    foto("R4-meer", safari); boom("R4-meer", safari)
    let deel = (safari.buttons.allElementsBoundByIndex + safari.cells.allElementsBoundByIndex).first { zichtbaar($0) && ["Deel", "Deel…", "Share"].contains($0.label) }
    guard let deel else { log("R4 Deel niet in het menu"); return }
    deel.tap(); pauze(2)
    foto("R4-deelblad", safari); boom("R4-deelblad", safari)
    let melo = (safari.buttons.allElementsBoundByIndex + safari.cells.allElementsBoundByIndex).first { zichtbaar($0) && $0.label.contains("Melo") }
    guard let melo else { log("R4 Melo niet in het deelblad: " + safari.buttons.allElementsBoundByIndex.filter { zichtbaar($0) }.map { $0.label }.joined(separator: ", ")); naarChat(safari); return }
    let t0 = Date(); melo.tap(); pauze(4)
    let app = self.melo
    foto("R4-na-delen", safari); boom("R4-na-delen", safari)
    log("R4 na delen (\(String(format: "%.1f", Date().timeIntervalSince(t0))) s): Melo voorgrond=\(app.state == .runningForeground), Safari voorgrond=\(safari.state == .runningForeground)")
    if app.state == .runningForeground { foto("R4-melo", app); log("R4 in Melo: " + teksten(app).suffix(8).joined(separator: " | ")) }
  }

  /// Opruimen: testafspraken via Melo afzeggen (bevestigen), nakijken in Agenda; testherinnering weg in Herinneringen.
  func test9Opruimen() {
    let app = melo
    for titel in ["MELOTEST Tandarts", "MELOTEST Overleg", "MELOTEST Kapper op de 3e"] {
      vers(app); nieuweChat(app)
      vraag(app, "Zeg \(titel) af", nr: "R9-\(titel)")
      if let ja = app.buttons.allElementsBoundByIndex.last(where: { zichtbaar($0) && $0.label == "Zeg af" }) { ja.tap(); pauze(2.5); log("R9 \(titel): Zeg af getikt"); foto("R9-\(titel)-na", app) }
      else { log("R9 \(titel): geen knop Zeg af (al weg?)") }
    }
    let agenda = XCUIApplication(bundleIdentifier: "com.apple.mobilecal")
    agenda.activate(); pauze(2)
    if let z = agenda.buttons.allElementsBoundByIndex.first(where: { zichtbaar($0) && ($0.label.lowercased().contains("zoek") || $0.identifier.lowercased().contains("search")) }) { z.tap(); pauze(1) }
    let veldje = agenda.searchFields.firstMatch
    if veldje.waitForExistence(timeout: 3) {
      veldje.tap()
      if let w = veldje.value as? String, !w.isEmpty, w != "Zoek" { veldje.buttons.firstMatch.tap(); pauze(0.5) }
      veldje.typeText("MELOTEST"); pauze(2.5)
    }
    foto("R9-agenda", agenda)
    log("R9 Agenda na afzeggen: " + agenda.staticTexts.allElementsBoundByIndex.map { $0.label }.filter { $0.contains("MELOTEST") }.joined(separator: " | ") + " (leeg = alles weg)")
    if let a = agenda.buttons.allElementsBoundByIndex.first(where: { zichtbaar($0) && ["Annuleer", "Cancel"].contains($0.label) }) { a.tap() }
    // Herinnering: in Herinneringen naar links vegen en verwijderen (alleen het testitem).
    let h = XCUIApplication(bundleIdentifier: "com.apple.reminders")
    h.activate(); pauze(2)
    let item = (h.textViews.allElementsBoundByIndex + h.textFields.allElementsBoundByIndex + h.staticTexts.allElementsBoundByIndex).first { ($0.value as? String ?? $0.label).contains("MELOTEST vuilnis") }
    if let item, zichtbaar(item) {
      item.swipeLeft(); pauze(1)
      if let weg = h.buttons.allElementsBoundByIndex.first(where: { zichtbaar($0) && ["Verwijder", "Delete"].contains($0.label) }) { weg.tap(); pauze(1); log("R9 herinnering MELOTEST vuilnis verwijderd") }
      else { log("R9 verwijderknop niet gevonden"); boom("R9-herinneringen", h) }
    } else { log("R9 testherinnering niet in beeld"); foto("R9-herinneringen", h); boom("R9-herinneringen", h) }
  }
}
