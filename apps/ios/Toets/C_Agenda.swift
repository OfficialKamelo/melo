import XCTest

/// Agenda en Herinneringen met aparte testitems (titel begint met MELOTEST). Voorstel, bevestigen, annuleren, verzetten,
/// afzeggen; daarna de doelapp openen en zoeken op MELOTEST. Een bevestiging in Melo telt pas als het in Agenda klopt.
final class C_Agenda: XCTestCase {
  override func setUp() { continueAfterFailure = true }

  func nieuweChat(_ app: XCUIApplication) {
    app.buttons["gesprekken"].tap(); pauze(1)
    _ = tik(app.buttons["Nieuwe chat"]); pauze(1)
  }

  /// Typen en kijken welke kaart er boven het veld komt (vorm), zonder te versturen.
  func typKaart(_ app: XCUIApplication, _ tekst: String, nr: String) -> Bool {
    let v = veld(app); v.tap(); v.typeText(tekst); pauze(1.5)
    foto(nr + "-kaart", app); boom(nr + "-kaart", app)
    let kaart = app.otherElements["vormKaart"].exists || app.buttons["vormToevoegen"].exists
    let knop = app.buttons["vormToevoegen"].exists ? app.buttons["vormToevoegen"].label : "-"
    log("\(nr) getypt '\(tekst)': kaart \(kaart ? "ja" : "NEE"), knop '\(knop)', tekst: \(teksten(app).suffix(8).joined(separator: " | ").prefix(400))")
    return kaart
  }

  func zoekInAgenda(_ term: String, nr: String) {
    let agenda = XCUIApplication(bundleIdentifier: "com.apple.mobilecal")
    agenda.activate(); pauze(2)
    let zoek = agenda.buttons.allElementsBoundByIndex.first { zichtbaar($0) && ($0.label.lowercased().contains("zoek") || $0.label.lowercased().contains("search") || $0.identifier.lowercased().contains("search")) }
    if let zoek { zoek.tap(); pauze(1.2) } else { log("\(nr) zoekknop in Agenda niet gevonden") }
    let veldje = agenda.searchFields.firstMatch
    if veldje.waitForExistence(timeout: 3) { veldje.tap(); veldje.typeText(term); pauze(2.5) } else { log("\(nr) zoekveld in Agenda niet gevonden"); boom(nr + "-agenda-zoek", agenda) }
    foto(nr + "-agenda", agenda); boom(nr + "-agenda", agenda)
    let regels = agenda.staticTexts.allElementsBoundByIndex.map { $0.label }.filter { !$0.isEmpty }
    log("\(nr) Agenda zoekt '\(term)': " + regels.joined(separator: " | ").prefix(800))
    if let annuleer = agenda.buttons.allElementsBoundByIndex.first(where: { zichtbaar($0) && ["Annuleer", "Cancel"].contains($0.label) }) { annuleer.tap() }
  }

  func zoekInHerinneringen(_ term: String, nr: String) {
    let h = XCUIApplication(bundleIdentifier: "com.apple.reminders")
    h.activate(); pauze(2)
    if !h.searchFields.firstMatch.exists { h.swipeDown(); pauze(1) }
    if h.searchFields.firstMatch.exists { h.searchFields.firstMatch.tap(); h.searchFields.firstMatch.typeText(term); pauze(2.5) } else { log("\(nr) zoekveld in Herinneringen niet gevonden") }
    foto(nr + "-herinneringen", h); boom(nr + "-herinneringen", h)
    let regels = h.staticTexts.allElementsBoundByIndex.map { $0.label }.filter { !$0.isEmpty } + h.textViews.allElementsBoundByIndex.compactMap { $0.value as? String } + h.textFields.allElementsBoundByIndex.compactMap { $0.value as? String }
    log("\(nr) Herinneringen zoekt '\(term)': " + regels.joined(separator: " | ").prefix(800))
    if let annuleer = h.buttons.allElementsBoundByIndex.first(where: { zichtbaar($0) && ["Annuleer", "Cancel"].contains($0.label) }) { annuleer.tap() }
  }

  /// Annuleren: typen, kaart, Leegmaken. Daarna mag er niets in Agenda staan.
  func test1Annuleren() {
    let app = melo
    vers(app); nieuweChat(app)
    _ = typKaart(app, "MELOTEST Annuleer morgen om 9:00", nr: "C1")
    if tik(app.buttons["vormLeeg"]) { log("C1 leeggemaakt") } else { log("C1 geen leegknop") }
    pauze(1)
    foto("C1-na-leeg", app)
    zoekInAgenda("MELOTEST Annuleer", nr: "C1")
  }

  /// Bevestigen: morgen om 9, vrijdag om 10, een herinnering. Daarna in de doelapp kijken.
  func test2Bevestigen() {
    let app = melo
    vers(app); nieuweChat(app)
    let gevallen = [("C2a", "MELOTEST Tandarts morgen om 9"), ("C2b", "MELOTEST Overleg vrijdag om 10"), ("C2c", "Herinner me morgen om 9 aan MELOTEST vuilnis")]
    for (nr, t) in gevallen {
      if typKaart(app, t, nr: nr), tik(app.buttons["vormToevoegen"]) {
        pauze(3); foto(nr + "-na-toevoegen", app)
        log("\(nr) na toevoegen: \(teksten(app).suffix(6).joined(separator: " | ").prefix(400))")
      } else {
        // Geen kaart bij typen: als vraag sturen en de kaart van Melo bevestigen.
        let w = veld(app).value as? String ?? ""
        if w.isEmpty || w == "Vraag Melo" { veld(app).typeText(t) }
        app.buttons["Verstuur"].firstMatch.tap(); pauze(10)
        foto(nr + "-antwoord", app); boom(nr + "-antwoord", app)
        let ja = app.buttons.allElementsBoundByIndex.last { zichtbaar($0) && ["Zet erin", "vormToevoegen", "zetTaakErin"].contains($0.label) || ["vormToevoegen", "zetTaakErin"].contains($0.identifier) }
        if let ja { ja.tap(); pauze(3); log("\(nr) bevestigd via \(ja.label)") } else { log("\(nr) GEEN kaart om te bevestigen: \(teksten(app).suffix(6).joined(separator: " | ").prefix(400))") }
      }
      vers(app); nieuweChat(app)
    }
    zoekInAgenda("MELOTEST", nr: "C2-agenda")
    zoekInHerinneringen("MELOTEST", nr: "C2-herinneringen")
  }

  /// Dubbelzinnig: welke dag bedoel je? En verzetten en afzeggen van de testafspraken via Melo.
  func test3DubbelzinnigVerzetAfzeg() {
    zoekInAgenda("MELOTEST", nr: "C3-voor-agenda")
    zoekInHerinneringen("MELOTEST", nr: "C3-voor-herinneringen")
    let app = melo
    vers(app); nieuweChat(app)
    vraag(app, "Zet MELOTEST Kapper op de 3e om 2 uur", nr: "C3-dubbelzinnig")
    vers(app); nieuweChat(app)
    vraag(app, "Verzet MELOTEST Tandarts naar 11 uur", nr: "C3-verzet")
    if let ja = app.buttons.allElementsBoundByIndex.last(where: { zichtbaar($0) && ["Ja", "Verzet", "Zet erin"].contains($0.label) }) { ja.tap(); pauze(3); log("C3 verzet bevestigd (\(ja.label))"); foto("C3-verzet-na", app) }
    vers(app); nieuweChat(app)
    vraag(app, "Zeg MELOTEST Overleg af", nr: "C3-afzeg")
    if let ja = app.buttons.allElementsBoundByIndex.last(where: { zichtbaar($0) && ["Ja", "Zeg af", "Verwijder"].contains($0.label) }) { ja.tap(); pauze(3); log("C3 afzeggen bevestigd (\(ja.label))"); foto("C3-afzeg-na", app) }
    zoekInAgenda("MELOTEST", nr: "C3-agenda")
  }
}
