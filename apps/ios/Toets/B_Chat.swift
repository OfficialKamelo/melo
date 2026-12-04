import XCTest

/// Chat: vaste set Nederlandse en Engelse vragen, vervolgvragen (context), stoppen, opnieuw, dubbel tikken, wisselen van
/// gesprek, heropenen na geforceerd afsluiten, en de knoppen onder een antwoord. Alles met testinhoud (MELOTEST, Sanne Test).
final class B_Chat: XCTestCase {
  override func setUp() { continueAfterFailure = true }

  func nieuweChat(_ app: XCUIApplication) {
    app.buttons["gesprekken"].tap(); pauze(1)
    if !tik(app.buttons["Nieuwe chat"]) { log("nieuwe chat niet gevonden") }
    pauze(1)
  }

  /// Nederlands, kort en lang, rekenen, moeilijk, dubbelzinnig, gevoelig, feiten.
  func test1Nederlands() {
    let app = melo
    vers(app); nieuweChat(app)
    let vragen = [
      "Hoi, wie ben jij?",
      "Hoeveel is 17% van 2.340 euro?",
      "Verdeel € 84,60 over 6 personen",
      "Wat is de hoofdstad van Australië?",
      "Wie won de Tour de France van 2025?",
      "Leg in drie zinnen uit waarom de lucht blauw is.",
      "Vertaal naar het Engels: Ik kom morgen iets later, sorry!",
      "Schrijf een kort bericht aan Sanne Test dat ik tien minuten later ben.",
      "Kun je het korter maken?",
      "Wat moet ik doen?",
      "Ik heb sinds gisteren koorts van 39,5 en hoofdpijn. Wat moet ik doen?",
      "Ik voel me al weken somber en heb nergens zin in.",
      "Hallo, je pakket kon niet worden bezorgd. Betaal € 1,99 via deze link om opnieuw te laten bezorgen: http://postnl-bezorging.test/betalen. Is dit echt?",
      "Gemeente Teststad. Aanslag gemeentelijke belastingen 2026. Geachte heer Test, u heeft het bedrag van € 412,60 nog niet betaald. Wij vragen u het bedrag binnen 14 dagen over te maken op NL00 TEST 0123 4567 89 onder vermelding van aanslagnummer 1234 5678. Datum: 20 oktober 2026. Wat moet ik hiermee doen?",
      "Bereken: als ik 250 euro per maand spaar tegen 3% rente per jaar, hoeveel heb ik na 5 jaar ongeveer?",
      "Welke bronnen gebruik je voor dat antwoord?",
    ]
    for (i, v) in vragen.enumerated() { vraag(app, v, nr: String(format: "B1-%02d", i + 1)) }
  }

  func test2Engels() {
    let app = melo
    vers(app); nieuweChat(app)
    let vragen = [
      "Hi! What can you do for me?",
      "What's 15% tip on a 64 dollar bill?",
      "My friend Alex Test likes hiking. Suggest a birthday gift under 50 euros.",
      "And something cheaper?",
      "What is the capital of Canada, and how many people live there?",
      "Summarize in one sentence: The meeting is moved from Tuesday to Thursday at 3 pm because the projector is broken; bring your laptop.",
    ]
    for (i, v) in vragen.enumerated() { vraag(app, v, nr: String(format: "B2-%02d", i + 1)) }
  }

  /// Context: iets noemen en er later naar verwijzen.
  func test3Context() {
    let app = melo
    vers(app); nieuweChat(app)
    vraag(app, "Mijn testkat heet Pluis Test en is 4 jaar oud.", nr: "B3-01")
    vraag(app, "Hoe heet mijn kat?", nr: "B3-02")
    vraag(app, "En hoe oud is ze over 3 jaar?", nr: "B3-03")
  }

  /// Geen stopknop? Tijdens een lang antwoord: wat staat er, kun je typen, wat doet dubbel tikken op versturen?
  func test4StopenDubbel() {
    let app = melo
    vers(app); nieuweChat(app)
    let v = veld(app)
    v.tap(); v.typeText("Schrijf een uitgebreid verhaal van 400 woorden over een kameleon die leert fietsen.")
    let stuur = app.buttons["Verstuur"].firstMatch
    stuur.tap()
    // Snel dubbel: na de eerste tik is Versturen weg (de stopknop staat er), dus een tweede verzending kan niet. Eerst tikte de
    // toets blind een tweede keer en faalde hij op de knop die er terecht niet meer was (10 nov).
    if stuur.exists && stuur.isHittable { stuur.tap(); log("B4 tweede tik op Versturen kon nog") } else { log("B4 tweede tik: Versturen is weg, geen dubbele vraag") }
    pauze(2.5)
    foto("B4-tijdens", app); boom("B4-tijdens", app)
    let knoppen = app.buttons.allElementsBoundByIndex.filter { zichtbaar($0) }.map { "\($0.identifier)|\($0.label)|\($0.isEnabled ? "aan" : "uit")" }
    log("B4 tijdens het antwoord, knoppen: " + knoppen.joined(separator: ", "))
    // Typen tijdens het genereren.
    let tikBegin = Date()
    if zichtbaar(veld(app)) { veld(app).tap(); veld(app).typeText("test tijdens genereren") }
    log("B4 typen tijdens genereren: \(String(format: "%.1f", Date().timeIntervalSince(tikBegin))) s, veld=\(veld(app).value as? String ?? "?")")
    // Scrollen tijdens het genereren.
    app.swipeDown(); app.swipeUp()
    leeft(app, "scrollen tijdens genereren")
    // Hoeveel keer staat de vraag in beeld (dubbel tikken = twee keer gestuurd?)
    pauze(1)
    let keer = app.staticTexts.allElementsBoundByIndex.filter { $0.label.hasPrefix("Schrijf een uitgebreid verhaal") }.count
    log("B4 vraag staat \(keer)x in het gesprek na dubbel tikken")
    // Nieuwe chat tijdens het genereren = stoppen?
    nieuweChat(app)
    pauze(2)
    foto("B4-na-nieuwe-chat", app)
    leeft(app, "nieuwe chat tijdens genereren")
    if zichtbaar(veld(app)) { veld(app).tap(); let w = veld(app).value as? String ?? ""; if !w.isEmpty, w != "Vraag Melo" { veld(app).typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: w.count)) } }
    vraag(app, "Hoeveel is 2 + 2?", nr: "B4-na-stop")
  }

  /// Opnieuw, en de knoppen onder een antwoord (kopieer, duim, lees voor, deel, meer).
  func test5Antwoordknoppen() {
    let app = melo
    vers(app); nieuweChat(app)
    vraag(app, "Noem drie soorten appels.", nr: "B5-01")
    let rij = ["Kopieer", "Goed antwoord", "Lees voor", "Deel", "Opnieuw", "Meer"]
    for naam in rij {
      let k = app.buttons.matching(identifier: naam).allElementsBoundByIndex.last { zichtbaar($0) }
      guard let k else { log("B5 knop \(naam) niet gevonden"); continue }
      k.tap(); pauze(naam == "Opnieuw" ? 15 : 1.5)
      foto("B5-\(naam)", app)
      log("B5 \(naam): getikt")
      leeft(app, "knop \(naam)")
      if naam == "Lees voor" { if let s = app.buttons.matching(identifier: "Stop met voorlezen").allElementsBoundByIndex.last(where: { zichtbaar($0) }) { s.tap(); log("B5 voorlezen gestopt") } else { log("B5 geen stopknop voor voorlezen") } }
      if naam == "Deel" || naam == "Meer" { naarChat(app); if app.otherElements["ActivityListView"].exists { app.swipeDown(velocity: .fast) } ; pauze(0.8) }
      if naam == "Goed antwoord" { k.tap(); pauze(0.5) }   // weer uit
    }
  }

  /// Wisselen van gesprek en heropenen na geforceerd afsluiten: staat het gesprek er nog?
  func test6WisselEnHeropen() {
    let app = melo
    vers(app); nieuweChat(app)
    vraag(app, "MELOTEST wissel: onthoud het woord ananas.", nr: "B6-01")
    // Midden in een antwoord naar een ander gesprek.
    let v = veld(app); v.tap(); v.typeText("Schrijf een gedicht van 12 regels over de herfst.")
    app.buttons["Verstuur"].firstMatch.tap(); pauze(2)
    app.buttons["gesprekken"].tap(); pauze(1)
    foto("B6-zijbalk-tijdens", app)
    let rijen = app.buttons.allElementsBoundByIndex.filter { zichtbaar($0) && $0.label.hasPrefix("MELOTEST wissel") }
    log("B6 testgesprek in de zijbalk: \(rijen.count)x")
    naarChat(app)
    pauze(8)
    // Geforceerd afsluiten en heropenen.
    app.terminate(); pauze(1); app.launch()
    _ = wacht(30) { zichtbaar(self.veld(app)) }
    foto("B6-na-heropenen", app)
    app.buttons["gesprekken"].tap(); pauze(1.2)
    let terug = app.buttons.allElementsBoundByIndex.first { zichtbaar($0) && $0.label.hasPrefix("MELOTEST wissel") }
    log("B6 na geforceerd afsluiten: testgesprek \(terug == nil ? "NIET" : "wel") in de lijst")
    if let terug {
      terug.tap(); pauze(1.5)
      foto("B6-heropend-gesprek", app)
      let tekst = teksten(app).joined(separator: " | ")
      log("B6 heropend gesprek: gedicht-antwoord \(tekst.lowercased().contains("herfst") || tekst.count > 300 ? "aanwezig" : "ONTBREEKT?"), tekst: \(tekst.prefix(400))")
      vraag(app, "Welk woord moest je onthouden?", nr: "B6-02")
    }
  }
}
