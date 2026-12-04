import XCTest

/// Offline: vliegtuigmodus (en wifi uit) via het Bedieningspaneel, koude start, lokale chat, zoekvraag, recept, weer.
/// Daarna alles terug zoals het was (ook als de toets halverwege faalt).
final class G_Offline: XCTestCase {
  let sb = XCUIApplication(bundleIdentifier: "com.apple.springboard")
  var vliegtuigGezet = false
  var wifiUitGezet = false

  override func setUp() { continueAfterFailure = true }
  override func tearDown() { herstel() }

  func bedieningspaneel() {
    let start = sb.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.005))
    start.press(forDuration: 0.1, thenDragTo: sb.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.55)))
    pauze(1.5)
  }
  func sluitPaneel() { XCUIDevice.shared.press(.home); pauze(1) }

  func schakel(_ namen: [String]) -> XCUIElement? {
    let alles = sb.buttons.allElementsBoundByIndex + sb.switches.allElementsBoundByIndex
    return alles.first { e in e.exists && namen.contains { e.label.lowercased().contains($0) || e.identifier.lowercased().contains($0) } }
  }
  func aan(_ e: XCUIElement) -> Bool { (e.value as? String) == "1" || e.isSelected }

  func offline() {
    bedieningspaneel()
    boom("G-paneel", sb); foto("G-paneel", sb)
    if let v = schakel(["vliegtuig", "airplane"]) {
      if !aan(v) { v.tap(); vliegtuigGezet = true; pauze(1.5) }
    } else { log("G vliegtuigmodus-knop niet gevonden") }
    if let w = schakel(["wifi", "wi-fi"]), aan(w) { w.tap(); wifiUitGezet = true; pauze(1) }
    foto("G-paneel-offline", sb)
    log("G offline gezet: vliegtuig \(vliegtuigGezet), wifi uit \(wifiUitGezet)")
    sluitPaneel()
  }

  func herstel() {
    guard vliegtuigGezet || wifiUitGezet else { return }
    bedieningspaneel()
    if vliegtuigGezet, let v = schakel(["vliegtuig", "airplane"]), aan(v) { v.tap(); pauze(1.5) }
    if wifiUitGezet, let w = schakel(["wifi", "wi-fi"]), !aan(w) { w.tap(); pauze(1) }
    foto("G-paneel-hersteld", sb)
    log("G hersteld: vliegtuig \(schakel(["vliegtuig", "airplane"]).map { aan($0) ? "AAN" : "uit" } ?? "?"), wifi \(schakel(["wifi", "wi-fi"]).map { aan($0) ? "aan" : "UIT" } ?? "?")")
    vliegtuigGezet = false; wifiUitGezet = false
    sluitPaneel()
  }

  func test1Offline() {
    offline()
    let app = melo
    let t = vers(app)
    log("G koude start offline: veld na \(s(t))")
    foto("G-start", app)
    app.buttons["gesprekken"].tap(); pauze(1); _ = tik(app.buttons["Nieuwe chat"]); pauze(1)
    vraag(app, "MELOTEST offline: hoeveel is 12 keer 12?", nr: "G-01-rekenen")
    vraag(app, "Leg kort uit wat fotosynthese is.", nr: "G-02-uitleg")
    vraag(app, "Wie won gisteren de wedstrijd van Ajax?", nr: "G-03-actueel")
    vraag(app, "Zoek een recept voor pannenkoeken", nr: "G-04-recept")
    vraag(app, "Wat voor weer wordt het morgen?", nr: "G-05-weer")
    leeft(app, "offline")
    herstel()
  }
}
