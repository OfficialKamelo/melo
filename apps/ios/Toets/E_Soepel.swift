import XCTest

/// Hoe soepel: koude start (XCTApplicationLaunchMetric), haperingen bij scrollen in een lange chat, geheugen en CPU over
/// tien vragen, en de tijd tussen een tik op versturen en je eigen bericht in beeld.
final class E_Soepel: XCTestCase {
  override func setUp() { continueAfterFailure = true }

  func test1KoudeStart() {
    let app = melo
    let opties = XCTMeasureOptions(); opties.iterationCount = 5
    measure(metrics: [XCTApplicationLaunchMetric(waitUntilResponsive: true)], options: opties) {
      app.terminate(); app.launch()
    }
  }

  /// Een lange chat opbouwen (12 vragen), dan scrollen met de haperingmeting.
  func test2LangeChatScrollen() {
    let app = melo
    vers(app)
    app.buttons["gesprekken"].tap(); pauze(1); _ = tik(app.buttons["Nieuwe chat"]); pauze(1)
    var tikNaarBeeld: [Double] = []
    for i in 1...12 {
      let v = veld(app); v.tap()
      let tekst = "MELOTEST lang \(i): noem \(i + 2) groenten met één zin uitleg per groente."
      v.typeText(tekst)
      let t0 = Date(); app.buttons["Verstuur"].firstMatch.tap()
      if let t = wacht(5, { app.staticTexts[tekst].exists }) { tikNaarBeeld.append(t) }
      _ = Date().timeIntervalSince(t0)
      _ = wacht(90) { app.buttons["Verstuur"].firstMatch.exists && !(app.otherElements["Melo denkt na"].exists) && self.zichtbaar2(app) }
      pauze(1.5)
      leeft(app, "lange chat \(i)")
    }
    log("E2 tik op versturen tot je bericht in beeld: " + tikNaarBeeld.map { String(format: "%.2f", $0) }.joined(separator: ", ") + " s")
    let opties = XCTMeasureOptions(); opties.iterationCount = 3; opties.invocationOptions = [.manuallyStop]
    measure(metrics: [XCTOSSignpostMetric.scrollingAndDecelerationMetric], options: opties) {
      app.swipeDown(velocity: .fast); app.swipeDown(velocity: .fast); app.swipeUp(velocity: .fast); app.swipeUp(velocity: .fast)
      stopMeasuring()
    }
    foto("E2-lange-chat", app)
  }
  private func zichtbaar2(_ app: XCUIApplication) -> Bool { true }

  /// Geheugen en CPU over tien korte vragen (oplopend geheugen = lek).
  func test3GeheugenTienVragen() {
    let app = melo
    vers(app)
    app.buttons["gesprekken"].tap(); pauze(1); _ = tik(app.buttons["Nieuwe chat"]); pauze(1)
    let opties = XCTMeasureOptions(); opties.iterationCount = 5
    var n = 0
    measure(metrics: [XCTMemoryMetric(application: app), XCTCPUMetric(application: app)], options: opties) {
      n += 1
      vraag(app, "MELOTEST geheugen \(n): wat is \(n) keer 7?", nr: "E3-\(n)")
      vraag(app, "En \(n) keer 13?", nr: "E3-\(n)b")
    }
  }
}
