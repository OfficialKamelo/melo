import XCTest

/// Alleen de items die de toets zelf maakte (titel met MELOTEST): weg uit Agenda en Herinneringen. Niets anders.
final class S_Opruimen: XCTestCase {
  override func setUp() { continueAfterFailure = true }

  /// Op de detailpagina van een MELOTEST-afspraak: Verwijder activiteit, dan bevestigen in het blad.
  func verwijderHier(_ agenda: XCUIApplication) -> String? {
    let titel = teksten(agenda).first { $0.hasPrefix("MELOTEST") || $0.hasPrefix("Zeg MELOTEST") }
    guard let titel, titel.contains("MELOTEST") else { return nil }
    let knop = agenda.buttons["delete-event-button"].firstMatch
    guard zichtbaar(knop) else { return nil }
    knop.tap(); pauze(1.2)
    boom("S1-bevestig", agenda)
    // Het blad "Weet je zeker…": knop delete-alert-button.
    let ja = agenda.buttons["delete-alert-button"].firstMatch
    guard ja.waitForExistence(timeout: 3) else { log("S1 bevestigknop niet gevonden"); return nil }
    ja.tap()
    pauze(1.5)
    return titel
  }

  func test1Agenda() {
    let agenda = XCUIApplication(bundleIdentifier: "com.apple.mobilecal")
    for ronde in 1...9 {
      agenda.terminate(); agenda.activate(); pauze(2)
      if let t = verwijderHier(agenda) { log("S1 verwijderd: \(t)"); continue }
      // Terug naar de maand en zoeken.
      for _ in 0..<3 where !zichtbaar(agenda.buttons["searchbar-button"]) && zichtbaar(agenda.buttons["BackButton"]) { agenda.buttons["BackButton"].tap(); pauze(1) }
      if zichtbaar(agenda.buttons["searchbar-button"]) { agenda.buttons["searchbar-button"].tap() }
      _ = wacht(6) { agenda.searchFields.allElementsBoundByIndex.contains(where: { zichtbaar($0) }) }
      guard let veldje = agenda.searchFields.allElementsBoundByIndex.first(where: { zichtbaar($0) }) else { log("S1 geen zoekveld (ronde \(ronde))"); foto("S1-geen-zoekveld", agenda); boom("S1-agenda", agenda); return }
      veldje.tap(); veldje.typeText("MELOTEST"); pauze(2.5)
      let treffer = agenda.cells.allElementsBoundByIndex.first { zichtbaar($0) && $0.label.contains("MELOTEST") }
      guard let treffer else { log("S1 ronde \(ronde): geen MELOTEST-items meer in Agenda"); foto("S1-agenda-leeg", agenda); return }
      treffer.tap(); pauze(1.5)
      if let t = verwijderHier(agenda) { log("S1 verwijderd: \(t)") } else { log("S1 kon niet verwijderen"); foto("S1-item", agenda); boom("S1-item", agenda); return }
    }
  }

  func test2Herinneringen() {
    let h = XCUIApplication(bundleIdentifier: "com.apple.reminders")
    h.activate(); pauze(2)
    if zichtbaar(h.buttons["Ga door"]) { h.buttons["Ga door"].tap(); pauze(1.5) }
    for _ in 0..<3 {
      guard let snap = try? h.snapshot() else { return }
      var ids: [String] = []
      func loop(_ e: XCUIElementSnapshot) {
        if e.elementType == .cell, (e.label + " " + String(describing: e.value ?? "")).contains("MELOTEST") || e.children.contains(where: { ($0.label + " " + String(describing: $0.value ?? "")).contains("MELOTEST") }) { ids.append(e.identifier) }
        for c in e.children { loop(c) }
      }
      loop(snap)
      guard let id = ids.first else { log("S2 geen MELOTEST-herinnering meer in beeld"); foto("S2-leeg", h); return }
      let c = h.cells[id]
      c.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5)).press(forDuration: 0.05, thenDragTo: c.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.5))); pauze(1)
      if let weg = h.buttons.allElementsBoundByIndex.first(where: { b in zichtbaar(b) && ["verwijder", "delete", "trash"].contains(where: { w in b.label.lowercased().contains(w) || b.identifier.lowercased().contains(w) }) }) { weg.tap(); pauze(1); log("S2 herinnering verwijderd") }
      else { log("S2 geen verwijderknop: " + h.buttons.allElementsBoundByIndex.filter { zichtbaar($0) }.map { $0.label }.joined(separator: ", ")); foto("S2-vegen", h); return }
    }
  }
}
