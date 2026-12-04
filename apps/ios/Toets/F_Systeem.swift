import XCTest

/// Toegankelijkheid (audit), donker, grote tekst, Engels, Over jou met een fictieve voorkeur, toetsenbord en deelmenu.
final class F_Systeem: XCTestCase {
  override func setUp() { continueAfterFailure = true }
  override func tearDown() { XCUIDevice.shared.appearance = .light }

  func nieuweChat(_ app: XCUIApplication) { app.buttons["gesprekken"].tap(); pauze(1); _ = tik(app.buttons["Nieuwe chat"]); pauze(1) }

  /// Apple's toegankelijkheidsaudit op het startscherm, de zijbalk, Instellingen en een gesprek.
  func test1Audit() {
    let app = melo
    vers(app)
    var problemen: [String] = []
    func audit(_ waar: String) {
      do {
        try app.performAccessibilityAudit { issue in
          problemen.append("\(waar): \(issue.auditType) – \(issue.compactDescription) – \(issue.element?.label ?? issue.element?.identifier ?? "?")")
          return true   // wel noteren, niet laten falen
        }
      } catch { problemen.append("\(waar): audit kon niet draaien: \(error)") }
    }
    audit("start")
    vraag(app, "MELOTEST: noem twee kleuren.", nr: "F1-vraag")
    audit("gesprek")
    app.buttons["gesprekken"].tap(); pauze(1); audit("zijbalk")
    _ = tik(app.buttons["Instellingen"]); pauze(1.2); audit("instellingen")
    log("F1 audit: \(problemen.count) punten\n" + problemen.joined(separator: "\n"))
  }

  func test2Donker() {
    XCUIDevice.shared.appearance = .dark
    let app = melo
    vers(app)
    foto("F2-donker-start", app)
    vraag(app, "MELOTEST donker: wat is 3 + 4?", nr: "F2-donker-antwoord")
    app.buttons["gesprekken"].tap(); pauze(1); foto("F2-donker-zijbalk", app)
    _ = tik(app.buttons["Instellingen"]); pauze(1.2); foto("F2-donker-instellingen", app)
    XCUIDevice.shared.appearance = .light
  }

  /// Grootste toegankelijke tekstgrootte: afgekapte tekst, knoppen achter het toetsenbord.
  func test3GroteTekst() {
    let app = melo
    app.terminate()
    app.launchArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXL"]
    app.launch(); _ = wacht(30) { zichtbaar(self.veld(app)) }
    foto("F3-groot-start", app); boom("F3-groot-start", app)
    veld(app).tap(); pauze(1); foto("F3-groot-toetsenbord", app)
    log("F3 met toetsenbord: Verstuur zichtbaar \(zichtbaar(app.buttons["Verstuur"].firstMatch)), golf zichtbaar \(zichtbaar(app.buttons["gesprekStart"]))")
    veld(app).typeText("MELOTEST groot: noem de vier seizoenen.")
    app.buttons["Verstuur"].firstMatch.tap(); pauze(12)
    foto("F3-groot-antwoord", app)
    app.buttons["gesprekken"].tap(); pauze(1); foto("F3-groot-zijbalk", app)
    _ = tik(app.buttons["Instellingen"]); pauze(1.2); foto("F3-groot-instellingen", app); boom("F3-groot-instellingen", app)
    app.launchArguments = []
  }

  func test4Engels() {
    let app = melo
    app.terminate()
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    app.launch(); _ = wacht(30) { zichtbaar(self.veld(app)) }
    foto("F4-engels-start", app); boom("F4-engels-start", app)
    vraag(app, "MELOTEST: what's the weather like for a picnic, in general terms?", nr: "F4-engels-1")
    app.launchArguments = []
  }

  /// Over jou: een fictieve voorkeur, gebruikt in een nieuwe chat, dan vergeten.
  func test5OverJou() {
    let app = melo
    vers(app); nieuweChat(app)
    vraag(app, "Onthoud dat mijn lievelingsfruit MELOTEST-kiwano is.", nr: "F5-onthoud")
    vers(app); nieuweChat(app)
    vraag(app, "Wat is mijn lievelingsfruit?", nr: "F5-nieuwe-chat")
    app.terminate(); vers(app); nieuweChat(app)
    vraag(app, "Welk fruit vind ik het lekkerst?", nr: "F5-na-herstart")
    vraag(app, "Vergeet mijn lievelingsfruit.", nr: "F5-vergeet")
    vers(app); nieuweChat(app)
    vraag(app, "Wat is mijn lievelingsfruit?", nr: "F5-na-vergeten")
    // Het scherm Over jou (kan Face ID vragen). Sinds 11 nov alleen in Instellingen.
    app.buttons["gesprekken"].tap(); pauze(1)
    if tik(app.buttons["Instellingen"]) { pauze(1.5) }
    if tik(app.buttons["overJou"]) { pauze(2.5); foto("F5-over-jou", app); boom("F5-over-jou", app) }
  }

  /// Melo-toetsenbord in Safari's adresbalk (er wordt niets verstuurd of opgeslagen).
  func test6Toetsenbord() {
    let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
    safari.activate(); pauze(2)
    let adres = safari.textFields.allElementsBoundByIndex.first { zichtbaar($0) } ?? safari.buttons.allElementsBoundByIndex.first { zichtbaar($0) && ($0.identifier.contains("URL") || $0.label.lowercased().contains("adres") || $0.label.lowercased().contains("zoek")) }
    guard let adres else { log("F6 adresbalk niet gevonden"); foto("F6-safari", safari); boom("F6-safari", safari); return }
    adres.tap(); pauze(1.2)
    foto("F6-toetsenbord-0", safari); boom("F6-toetsenbord-0", safari)
    // Wissel naar het volgende toetsenbord tot Melo er staat (max 4 keer).
    for i in 1...4 {
      guard let wissel = safari.buttons.allElementsBoundByIndex.first(where: { zichtbaar($0) && ["Volgende toetsenbord", "Next keyboard", "Next Keyboard"].contains($0.label) }) else { log("F6 geen wisselknop"); break }
      wissel.tap(); pauze(1.2)
      foto("F6-toetsenbord-\(i)", safari); boom("F6-toetsenbord-\(i)", safari)
      let knoppen = safari.keyboards.firstMatch.buttons.allElementsBoundByIndex.prefix(40).map { $0.label }
      log("F6 toetsenbord \(i): \(knoppen.joined(separator: ","))")
    }
    if let annuleer = safari.buttons.allElementsBoundByIndex.first(where: { zichtbaar($0) && ["Annuleer", "Cancel"].contains($0.label) }) { annuleer.tap() }
  }

  /// Deelmenu: kamelo.eu in Safari delen met Melo.
  func test7Delen() {
    let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
    safari.open(URL(string: "https://kamelo.eu")!); pauze(5)
    let deel = safari.buttons.allElementsBoundByIndex.first { zichtbaar($0) && ["Deel", "Share", "Deel…"].contains($0.label) }
    guard let deel else { log("F7 deelknop niet gevonden"); foto("F7-safari", safari); boom("F7-safari", safari); return }
    deel.tap(); pauze(2)
    foto("F7-deelblad", safari); boom("F7-deelblad", safari)
    let melo = safari.buttons.allElementsBoundByIndex.first { zichtbaar($0) && $0.label.contains("Melo") } ?? safari.cells.allElementsBoundByIndex.first { zichtbaar($0) && $0.label.contains("Melo") }
    guard let melo else { log("F7 Melo niet in het deelblad: " + safari.buttons.allElementsBoundByIndex.filter { zichtbaar($0) }.map { $0.label }.joined(separator: ", ")); return }
    melo.tap(); pauze(4)
    foto("F7-na-delen", safari); boom("F7-na-delen", safari)
    let app = self.melo
    log("F7 na delen: Melo voorgrond=\(app.state == .runningForeground), Safari voorgrond=\(safari.state == .runningForeground)")
    if app.state == .runningForeground { foto("F7-melo", app); boom("F7-melo", app) }
  }
}
