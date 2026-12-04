// Hulp voor de toets op de echte iPhone (5 nov): screenshots en de schermboom als bijlage, wachten, en een logboek.
// Nooit: Gegevens wissen, Vergeet alles, echte berichten, bellen, betalen of iets in de echte agenda zetten. Op een kaart
// tikt de toets alleen "Niet doen" of "Nee".
import XCTest

/// Woorden waar de toets nooit op tikt.
enum MeloDenkt { static let tekst = "Even goed nadenken…" }

let verboden = ["wis", "vergeet", "verwijder", "uitlog", "log uit", "afmeld", "koop", "abonneer", "betaal", "herstel aankopen",
                "bel ", "bellen", "verstuur", "zet erin", "ja,", "koppel", "ontkoppel", "reset", "delete", "erase"]

/// Echt op het scherm en aan te tikken (isHittable gooit een fout bij elementen buiten beeld).
func zichtbaar(_ e: XCUIElement) -> Bool {
  guard e.exists else { return false }
  let f = e.frame
  return f.width > 1 && f.height > 1 && f.midX > 0 && f.midX < 430 && f.midY > 0 && f.midY < 930
}

func magTikken(_ e: XCUIElement) -> Bool {
  let l = (e.label + " " + e.identifier).lowercased()
  return !verboden.contains { l.contains($0) }
}

extension XCTestCase {
  /// De app zoals hij op de iPhone staat (release-build, geen startargumenten).
  var melo: XCUIApplication { XCUIApplication(bundleIdentifier: "eu.kamelo.melo") }

  func foto(_ naam: String, _ app: XCUIApplication) {
    let a = XCTAttachment(screenshot: app.screenshot())
    a.name = naam; a.lifetime = .keepAlways; add(a)
  }

  func boom(_ naam: String, _ app: XCUIApplication) {
    let a = XCTAttachment(string: app.debugDescription)
    a.name = naam + ".boom"; a.lifetime = .keepAlways; add(a)
  }

  func log(_ regel: String) {
    print("[Toets] " + regel)
    let a = XCTAttachment(string: regel)
    a.name = "log"; a.lifetime = .keepAlways; add(a)
  }

  @discardableResult
  func wacht(_ max: Double, _ ok: () -> Bool) -> Double? {
    let begin = Date()
    while Date().timeIntervalSince(begin) < max {
      if ok() { return Date().timeIntervalSince(begin) }
      RunLoop.current.run(until: Date().addingTimeInterval(0.25))
    }
    return ok() ? Date().timeIntervalSince(begin) : nil
  }

  func pauze(_ s: Double) { RunLoop.current.run(until: Date().addingTimeInterval(s)) }

  func s(_ t: Double?) -> String { t.map { String(format: "%.1f s", $0) } ?? "NIET" }

  /// Leeft de app nog (geen crash)?
  func leeft(_ app: XCUIApplication, _ waar: String) {
    if app.state != .runningForeground {
      log("CRASH of weg na \(waar): state=\(app.state.rawValue)")
      XCTFail("app niet meer op de voorgrond na \(waar)")
      app.activate(); pauze(2)
    }
  }

  func veld(_ app: XCUIApplication) -> XCUIElement {
    app.textFields["veld"].exists ? app.textFields["veld"] : app.textViews["veld"]
  }

  /// Start de app vers en wacht op het invoerveld. Geeft de tijd tot het veld er is.
  @discardableResult
  func vers(_ app: XCUIApplication) -> Double? {
    app.terminate()
    let begin = Date()
    app.launch()
    let t = wacht(60) { zichtbaar(self.veld(app)) && self.veld(app).isEnabled }
    return t == nil ? nil : Date().timeIntervalSince(begin)
  }

  /// Terug naar de chat: sluit bladen en menu's.
  func naarChat(_ app: XCUIApplication) {
    for _ in 0..<4 {
      if zichtbaar(veld(app)), app.keyboards.count == 0 || true, !blad(app) { return }
      for naam in ["Klaar", "Sluit", "Gereed", "Annuleer", "Close", "Done", "Cancel"] {
        let k = app.buttons.matching(identifier: naam).allElementsBoundByIndex.last { zichtbaar($0) }
        if let k { k.tap(); pauze(0.8); break }
      }
      if zichtbaar(veld(app)), app.keyboards.count == 0 || true, !blad(app) { return }
      app.swipeDown(velocity: .fast); pauze(0.6)
      if zichtbaar(veld(app)), app.keyboards.count == 0 || true, !blad(app) { return }
      app.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.45)).tap(); pauze(0.6)
    }
  }

  /// Staat er een blad of menu over de chat (Instellingen, Over jou, zijbalk)?
  func blad(_ app: XCUIApplication) -> Bool {
    app.scrollViews["instellingen"].exists || zichtbaar(app.buttons["Nieuwe chat"])
  }

  func tik(_ e: XCUIElement) -> Bool {
    guard zichtbaar(e) else { return false }
    e.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap(); return true
  }

  /// Alle teksten in één momentopname (tijdens het streamen veranderen de elementen; een opname is in één keer).
  func teksten(_ app: XCUIApplication) -> [String] {
    guard let snap = try? app.snapshot() else { return [] }
    var uit: [String] = []
    func loop(_ e: XCUIElementSnapshot) {
      if (e.elementType == .staticText || e.elementType == .textView) && !e.label.isEmpty { uit.append(e.label) }
      for c in e.children { loop(c) }
    }
    loop(snap)
    return uit
  }

  /// Knoppen in één momentopname: (label, identifier, frame, aan).
  func knoppen(_ app: XCUIApplication) -> [(label: String, id: String, frame: CGRect, aan: Bool)] {
    guard let snap = try? app.snapshot() else { return [] }
    var uit: [(String, String, CGRect, Bool)] = []
    func loop(_ e: XCUIElementSnapshot) {
      if e.elementType == .button && e.frame.width > 1 { uit.append((e.label, e.identifier, e.frame, e.isEnabled)) }
      for c in e.children { loop(c) }
    }
    loop(snap)
    return uit.map { (label: $0.0, id: $0.1, frame: $0.2, aan: $0.3) }
  }

  /// Typ een vraag, verstuur, wacht tot het antwoord stil staat. Logt tijd, nieuwe tekst en kaartknoppen.
  /// Een kaart: alleen "Niet doen"/"Nee" (of niets). Geeft het antwoord (nieuwe teksten) terug.
  /// Melo is vrij: geen stopknop, en de golf (leeg veld) of Versturen staat er. Tot 10 nov keek dit naar de losse microfoon,
  /// die toen uit de invoer ging.
  func vrij(_ app: XCUIApplication) -> Bool {
    !app.buttons["stopAntwoord"].exists && (app.buttons["gesprekStart"].exists || app.buttons["Verstuur"].firstMatch.exists)
  }

  /// Typ een vraag, verstuur (pijl, in elke taal), wacht tot Melo weer vrij is en de tekst stilstaat. Logt tijden en kaart.
  /// Een kaart: alleen "Niet doen"/"Nee"/"Niet zoeken". Geeft het nieuwe stuk tekst terug.
  @discardableResult
  func vraag(_ app: XCUIApplication, _ v: String, nr: String, max limiet: Double = 150, nee: Bool = true) -> String {
    _ = wacht(limiet) { self.vrij(app) }
    let voor = teksten(app)
    let vld = veld(app)
    guard vld.waitForExistence(timeout: 10) else { log("\(nr) GEEN VELD voor: \(v)"); return "" }
    vld.tap(); pauze(0.3)
    let t0 = Date()
    vld.typeText(v)
    let typen = Date().timeIntervalSince(t0)
    let begin = Date()
    let stuur = app.buttons["arrow.up"].firstMatch
    if stuur.exists, stuur.isEnabled { stuur.tap() } else { log("\(nr) verstuurknop uit; vraag niet verstuurd"); foto(nr + "-niet-verstuurd", app); return "" }
    var eerste: Double?, bezigGezien = false
    var laatste = "", stil = Date()
    while Date().timeIntervalSince(begin) < limiet {
      let alles = teksten(app)
      // Nieuw = alles na de laatste keer dat de vraag in beeld staat.
      let nu: [String]
      if let i = alles.lastIndex(where: { $0 == v }) { nu = Array(alles[(i + 1)...]) } else { nu = alles.filter { !voor.contains($0) } }
      let sig = nu.filter { $0 != MeloDenkt.tekst }.joined(separator: "\n")
      if !vrij(app) { bezigGezien = true }
      if !sig.isEmpty, eerste == nil { eerste = Date().timeIntervalSince(begin) }
      if sig != laatste { laatste = sig; stil = Date() }
      if vrij(app), bezigGezien || !sig.isEmpty, Date().timeIntervalSince(stil) > 1.5 { break }
      if app.state != .runningForeground { break }
      pauze(0.3)
    }
    let klaar = Date().timeIntervalSince(begin) - 1.5
    leeft(app, nr)
    let kaart = knoppen(app).filter { ["niet doen", "zet erin", "nee", "zoek", "niet zoeken", "ja", "start", "verzet", "zeg af"].contains($0.label.lowercased()) || $0.id.hasPrefix("vorm") || $0.id.hasPrefix("rit.") }.map { $0.label.isEmpty ? $0.id : $0.label }
    let antwoord = laatste.replacingOccurrences(of: "\n", with: " ⏎ ")
    log("\(nr) | typen \(String(format: "%.1f", typen)) s | eerste tekst \(s(eerste)) | klaar \(String(format: "%.1f", Swift.max(0, klaar))) s\(vrij(app) ? "" : " (NOG BEZIG)") | kaart: \(kaart.joined(separator: "/")) | V: \(v) | A: \(antwoord.isEmpty ? "(LEEG)" : String(antwoord.prefix(700)))")
    foto(nr, app)
    for naam in ["Niet doen", "Nee", "Niet zoeken"] where nee {
      if let k = app.buttons.matching(identifier: naam).allElementsBoundByIndex.last(where: { zichtbaar($0) }) { k.tap(); pauze(0.8); log("\(nr): tikte \(naam)"); break }
    }
    return laatste
  }
}
