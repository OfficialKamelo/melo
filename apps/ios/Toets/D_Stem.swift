import XCTest

/// Stem: het spraakgesprek (de golf) starten en stoppen, 10 rondes, snel tikken, toestemming geweigerd en weer toegestaan.
/// Sinds 10 nov is de losse microfoon weg uit de invoer; praten gaat via de golf (gesprekStart, stoppen met stopGesprek).
final class D_Stem: XCTestCase {
  override func setUp() { continueAfterFailure = true }

  func luistert(_ app: XCUIApplication) -> Bool { app.buttons["stopGesprek"].exists }
  func stop(_ app: XCUIApplication) { let s = app.buttons["stopGesprek"]; if s.exists { s.tap() } }
  /// Eén tik op de knop die er staat: de golf start het gesprek, daarna staat op die plek de stopknop (zoals de oude microfoon).
  func golfOfStop(_ app: XCUIApplication) {
    let start = app.buttons["gesprekStart"], s = app.buttons["stopGesprek"]
    if start.exists { start.tap() } else if s.exists { s.tap() }
  }
  /// Begin zonder lopend gesprek.
  func begin(_ app: XCUIApplication) { stop(app); _ = wacht(5) { !self.luistert(app) } }

  func test1Rondes() {
    let app = melo
    vers(app)
    let mic = app.buttons["gesprekStart"]
    guard mic.waitForExistence(timeout: 5) else { log("D1 geen golf"); XCTFail("golf"); return }
    var goed = 0
    for i in 1...10 {
      let t0 = Date(); mic.tap()
      let aan = wacht(20) { self.luistert(app) }
      if i == 1 { foto("D1-luistert", app) }
      pauze(2)
      if luistert(app) { stop(app) }
      let uit = wacht(5) { !self.luistert(app) }
      leeft(app, "mic ronde \(i)")
      let w = veld(app).value as? String ?? ""
      if aan != nil, uit != nil { goed += 1 }
      log("D1 ronde \(i): aan na \(s(aan.map { _ in Date().timeIntervalSince(t0) - 2 }))…, uit \(uit == nil ? "NIET" : "ja"), veld='\(w)', verstuurd? \(app.staticTexts.allElementsBoundByIndex.contains { $0.label == w && !w.isEmpty && w != "Vraag Melo" } ? "ja" : "nee")")
      pauze(0.6)
    }
    log("D1 \(goed) van 10 rondes aan en uit")
  }

  func test2SnelTikken() {
    let app = melo
    vers(app)
    begin(app)
    for burst in [6, 12] {
      for _ in 0..<burst { golfOfStop(app); pauze(0.12) }
      pauze(2)
      if luistert(app) { stop(app) }
      _ = wacht(5) { !self.luistert(app) }
      leeft(app, "snel tikken \(burst)")
      log("D2 \(burst) snelle tikken: app leeft, luistert=\(luistert(app))")
    }
    begin(app); golfOfStop(app); let aan = wacht(20) { self.luistert(app) }; pauze(1); if luistert(app) { stop(app) }
    log("D2 daarna gewone ronde: \(aan == nil ? "MISLUKT" : "werkt")")
    foto("D2-na", app)
  }

  /// Toestemming: terug naar "nog niet gevraagd", weigeren, melding bekijken; dan opnieuw en toestaan.
  func test3Toestemming() {
    let app = melo
    app.resetAuthorizationStatus(for: .microphone)
    vers(app)
    let sb = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    begin(app); golfOfStop(app); pauze(2)
    foto("D3-vraag", sb)
    let weiger = ["Niet toestaan", "Don’t Allow", "Don't Allow", "Sta niet toe"].map { sb.buttons[$0] }.first { $0.waitForExistence(timeout: 1) }   // per label: een volledige momentopname van het beginscherm faalde (10 nov)
    if let weiger { weiger.tap(); pauze(1.5); log("D3 geweigerd") } else { log("D3 geen toestemmingsvraag gezien: " + sb.buttons.allElementsBoundByIndex.filter { zichtbaar($0) }.map { $0.label }.joined(separator: ", ")) }
    foto("D3-na-weigeren", app); boom("D3-na-weigeren", app)
    log("D3 melding na weigeren: " + app.alerts.allElementsBoundByIndex.map { $0.label + " " + $0.staticTexts.allElementsBoundByIndex.map { $0.label }.joined(separator: " ") }.joined(separator: " / "))
    if let ok = app.alerts.buttons.allElementsBoundByIndex.first { ok.tap() }
    // Weer toestaan.
    app.resetAuthorizationStatus(for: .microphone)
    vers(app)
    begin(app); golfOfStop(app); pauze(2)
    let sta = ["Sta toe", "Allow", "Toestaan", "OK"].map { sb.buttons[$0] }.first { $0.waitForExistence(timeout: 1) }
    if let sta { sta.tap(); log("D3 weer toegestaan") } else { log("D3 tweede vraag niet gezien") }
    let aan = wacht(20) { self.luistert(app) }
    log("D3 na toestaan luistert: \(aan == nil ? "NEE" : "ja")")
    if luistert(app) { stop(app) }
  }
}
