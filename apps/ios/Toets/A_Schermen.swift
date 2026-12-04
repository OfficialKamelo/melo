import XCTest

/// Alle schermen openen en bedienen, zonder iets te veranderen of te wissen.
final class A_Schermen: XCTestCase {
  override func setUp() { continueAfterFailure = true }

  /// Koude start, drie keer: tijd tot het invoerveld bruikbaar is.
  func test1Opstarten() {
    let app = melo
    for i in 1...3 {
      let t = vers(app)
      log("koude start \(i): invoerveld bruikbaar na \(s(t))")
      if i == 1 { foto("A1-start", app); boom("A1-start", app) }
      pauze(1)
    }
    // Warme terugkeer: naar het beginscherm en terug.
    XCUIDevice.shared.press(.home); pauze(2)
    let begin = Date(); app.activate()
    let t = wacht(10) { zichtbaar(self.veld(app)) }
    log("terug uit de achtergrond: veld bruikbaar na \(s(t.map { _ in Date().timeIntervalSince(begin) }))")
    leeft(app, "terug uit achtergrond")
  }

  func test2Zijbalk() {
    let app = melo
    vers(app)
    let menu = app.buttons["gesprekken"]
    guard menu.waitForExistence(timeout: 5) else { log("A2: menuknop ontbreekt"); XCTFail("menu"); return }
    let t0 = Date(); menu.tap()
    let open = wacht(5) { zichtbaar(app.buttons["Nieuwe chat"]) }
    log("A2 zijbalk open na \(s(open.map { _ in Date().timeIntervalSince(t0) }))")
    foto("A2-zijbalk", app); boom("A2-zijbalk", app)
    let knoppen = app.buttons.allElementsBoundByIndex.filter { $0.exists && $0.frame.width > 1 && $0.frame.minX < 300 }.map { "\($0.identifier)|\($0.label)" }
    log("A2 knoppen in de zijbalk: " + knoppen.joined(separator: ", "))
    // Zoeken in gesprekken
    let zoek = app.buttons["Zoek in gesprekken"]
    if tik(zoek) {
      pauze(1)
      if let v = app.searchFields.allElementsBoundByIndex.first(where: { zichtbaar($0) }) ?? app.textFields.allElementsBoundByIndex.first(where: { zichtbaar($0) && $0.identifier != "veld" }) {
        v.tap(); v.typeText("MELOTEST")
      } else { log("A2 zoekveld niet gevonden") }
      pauze(1.2)
      foto("A2-zoek", app); boom("A2-zoek", app)
      naarChat(app)
    }
    leeft(app, "zijbalk")
  }

  func test3Instellingen() {
    let app = melo
    vers(app)
    app.buttons["gesprekken"].tap(); pauze(1)
    let inst = app.buttons["Instellingen"]
    guard inst.waitForExistence(timeout: 5) else { log("A3: Instellingen niet gevonden"); XCTFail("instellingen"); return }
    let t0 = Date(); inst.tap()
    let open = wacht(5) { app.scrollViews["instellingen"].exists }
    log("A3 Instellingen open na \(s(open.map { _ in Date().timeIntervalSince(t0) }))")
    // Sinds 9 nov één lijst zonder tabs: boven, midden en onder fotograferen, dan de rijen die alleen iets laten zien openen.
    for deel in 0..<3 {
      foto("A3-deel\(deel)", app); boom("A3-deel\(deel)", app)
      app.swipeUp(); pauze(0.8)
    }
    app.swipeDown(velocity: .fast); app.swipeDown(velocity: .fast); pauze(0.6)
    for id in ["overJou", "praatAchterkant", "thuisstation"] {
      let rij = app.buttons[id]
      if !zichtbaar(rij) { app.swipeUp(); pauze(0.6) }
      guard zichtbaar(rij) else { log("A3 \(id) niet zichtbaar"); continue }
      rij.tap(); pauze(2)
      foto("A3-\(id)", app); boom("A3-\(id)", app)
      leeft(app, "Instellingen \(id)")
      if app.state != .runningForeground { app.activate(); pauze(1.5) }
      if !zichtbaar(app.scrollViews["instellingen"]) {
        for naam in ["Klaar", "Sluit", "Annuleer", "Terug", "Instellingen"] {
          if let b = app.navigationBars.buttons.matching(identifier: naam).allElementsBoundByIndex.last(where: { zichtbaar($0) }) { b.tap(); pauze(0.8); break }
        }
      }
      if !zichtbaar(app.scrollViews["instellingen"]) { app.swipeDown(velocity: .fast); pauze(0.8) }
      if !app.scrollViews["instellingen"].exists { app.buttons["gesprekken"].tap(); pauze(0.8); app.buttons["Instellingen"].tap(); pauze(1) }
    }
    naarChat(app)
    leeft(app, "Instellingen")
  }

  func test4ProfielEnBel() {
    let app = melo
    vers(app)
    for id in ["zonderOverJou", "profiel"] where app.buttons[id].exists {
      app.buttons[id].tap(); pauze(2)
      foto("A4-\(id)", app); boom("A4-\(id)", app)
      leeft(app, id)
      if app.state != .runningForeground { app.activate(); pauze(1) }
      naarChat(app)
    }
    // Bijlage: alleen het menu bekijken.
    let bijlage = app.buttons["bijlage"]
    if bijlage.exists {
      bijlage.tap(); pauze(1.2)
      foto("A4-bijlage", app); boom("A4-bijlage", app)
      naarChat(app)
    }
    // Voorbeeldknoppen bekijken (niet versturen): wat staat er na een tik?
    for naam in ["Plan mijn week", "Lees een brief", "Maak een taak", "Schrijf een antwoord"] {
      let k = app.buttons[naam]
      guard k.exists else { log("A4 voorbeeld \(naam) niet gevonden"); continue }
      if !zichtbaar(k), tik(app.buttons["Plan mijn week"]) == false, zichtbaar(app.buttons["Lees een brief"]) { app.buttons["Lees een brief"].swipeLeft(); pauze(0.5) }
      guard zichtbaar(k) else { log("A4 voorbeeld \(naam) buiten beeld"); continue }
      k.tap(); pauze(1.5)
      foto("A4-voorbeeld-\(naam)", app); boom("A4-voorbeeld-\(naam)", app)
      log("A4 voorbeeld \(naam): veld='\(veld(app).value as? String ?? "")'")
      leeft(app, "voorbeeld \(naam)")
      vers(app)
    }
  }
}
