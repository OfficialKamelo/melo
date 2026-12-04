// Toets voor reserveren op de eigen site van het restaurant (17 nov 2026): wat telt als bevestigd, wat als aanvraag, wat nooit;
// welke sites het venster mag openen. Het invulscript zelf: node toets-reserveersite.mjs (in Chrome, met nagebootste sites).
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ extra: @autoclosure () -> String = "") { if ok { goed += 1 } else { fout += 1; print("✗ \(naam) \(extra())") } }

@main struct ToetsReserveersite {
  static func main() {
    let b = Reserveerbewijs.lees
    // Bevestigd
    for t in ["Je reservering is bevestigd! Reserveringsnummer: R-48213. Tot vrijdag.",
              "Bedankt voor je reservering bij Troef.",
              "Your reservation has been confirmed. Confirmation number: AB12CD",
              "Thank you for your booking", "Vielen Dank für Ihre Reservierung", "Uw reservering is succesvol geplaatst"] {
      check(b(t, nil).stand == .bevestigd, "bevestigd: \(t)")
    }
    check(b("Je reservering is bevestigd! Reserveringsnummer: R-48213.", nil).referentie == "R-48213", "referentie gelezen")
    check(b("Booking confirmed. Booking reference: XK92-7741", nil).referentie == "XK92-7741", "booking reference gelezen")
    // Nooit bevestigd
    for t in ["Bevestig je reservering", "Reserveer een tafel. Datum, tijd, personen. Bevestig", "Je reservering is nog niet bevestigd",
              "Reservering mislukt, probeer het opnieuw", "Helaas, we zijn volgeboekt op deze datum", "Confirm your reservation",
              "Is uw reservering bevestigd? Kijk in uw mail.", ""] {
      check(b(t, nil).stand != .bevestigd, "niet bevestigd: \(t)")
    }
    // Aanvraag: verstuurd, restaurant bevestigt later.
    for t in ["Bedankt! Je aanvraag is ontvangen. We bevestigen je reservering zo snel mogelijk per mail.",
              "Your request has been sent. Pending confirmation by the restaurant."] {
      check(b(t, nil).stand == .aanvraag, "aanvraag: \(t)")
    }
    // De beginpagina telt nooit, ook als er "bedankt voor je reservering" in een recensie staat.
    let start = "Welkom bij Troef. 'Bedankt voor je reservering, het was heerlijk' - Sanne"
    check(b(start, start).stand == .niets, "beginpagina telt niet")

    // Domeinen
    let s = URL(string: "https://www.troef.nl/reserveren")!
    check(Reserveerdomein.mag(URL(string: "https://troef.nl/bedankt")!, start: s), "zelfde site mag")
    check(Reserveerdomein.mag(URL(string: "https://bookings.zenchef.com/results?rid=1")!, start: s), "Zenchef mag")
    check(!Reserveerdomein.mag(URL(string: "https://evil.example.com/")!, start: s), "andere site niet")
    check(!Reserveerdomein.mag(URL(string: "http://www.troef.nl/")!, start: s), "geen http")
    check(!Reserveerdomein.mag(URL(string: "https://troef.nl.evil.com/")!, start: s), "troef.nl.evil.com niet")
    check(Reserveerdomein.basis("shop.x.co.uk") == "x.co.uk", "co.uk")

    // Het script noemt de waarden en klikt nergens op.
    var k = Calendar(identifier: .gregorian); k.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
    let js = Reserveerinvul.script(datum: k.date(from: DateComponents(year: 2026, month: 11, day: 20)), tijd: "19:00", personen: 2, tijdzone: k.timeZone)
    check(js.contains("\"2026-11-20\"") && js.contains("\"19:00\"") && js.contains("personen: \"2\""), "script: datum, tijd, personen")
    check(!js.contains(".click(") && !js.contains("submit()"), "script klikt nergens op")
    // Zenchef: restaurant-ID op hun site, en plek uit het overzicht (echt overzicht van hun demorestaurant, december 2026).
    check(Zenchef.rid(inHTML: #"<a href="https://bookings.zenchef.com/results?rid=354312&pax=2">Reserveer</a>"#) == "354312", "rid uit een link")
    check(Zenchef.rid(inHTML: #"<script src="https://sdk.zenchef.com/v1/sdk.min.js"></script><div class="zc-widget-config" data-restaurant="x" data-restaurant-id="rpid_ABC12"></div>"#) != nil, "rid uit de widget")
    check(Zenchef.rid(inHTML: "<html><body>Bel ons voor een tafel</body></html>") == nil, "geen Zenchef: nil")
    let demo = try! Data(contentsOf: URL(fileURLWithPath: "Toets/zenchef-demo.json"))
    check(Zenchef.stand(demo, dag: "2026-12-04", personen: 2, uur: 19) == .plek(dienst: "Dinner"), "demo 4 dec 19:00 voor 2: plek (diner)", "\(Zenchef.stand(demo, dag: "2026-12-04", personen: 2, uur: 19))")
    check(Zenchef.stand(demo, dag: "2026-12-04", personen: 2, uur: 12) == .plek(dienst: "Lunch"), "demo 4 dec 12:00: lunch")
    check(Zenchef.stand(demo, dag: "2026-12-04", personen: 11, uur: 19) != .plek(dienst: "Dinner"), "11 personen: geen plek (kan tot 10)")
    check(Zenchef.stand(demo, dag: "2027-01-01", personen: 2, uur: 19) == .onbekend, "dag niet in het overzicht: onbekend")
    check(Zenchef.stand(demo, dag: "2026-12-04", personen: 2, uur: 19, nu: "2026-12-04 23:00:00") == .teLaat, "na het laatste moment: te laat")
    let vol = Data(#"[{"date":"2026-11-20","isOpen":true,"bookable_to":"2026-11-20 22:00:00","shifts":[{"name":"Lunch","possible_guests":[1,2,3,4],"closed":false},{"name":"Diner","possible_guests":[1],"waitlist_possible_guests":[1,2],"closed":false}]},{"date":"2026-11-21","isOpen":true,"shifts":[{"name":"Diner","possible_guests":[1,2,3],"closed":false}]},{"date":"2026-11-22","isOpen":false,"shifts":[]}]"#.utf8)
    check(Zenchef.stand(vol, dag: "2026-11-20", personen: 2, uur: 19) == .vol(dienst: "Diner", wachtlijst: true), "diner vol voor 2, wachtlijst")
    check(Zenchef.stand(vol, dag: "2026-11-20", personen: 2, uur: 12).heeftPlek, "lunch wel plek")
    check(Zenchef.stand(vol, dag: "2026-11-22", personen: 2, uur: 19) == .dicht, "dicht")
    check(Zenchef.anderePlek(vol, vanaf: "2026-11-20", personen: 2, uur: 19) == ["2026-11-21"], "andere dag met plek")
    let zinVol = Zenchef.zin(.vol(dienst: "Diner", wachtlijst: false), dag: "vrijdag 20 november", personen: 2) ?? ""
    check(zinVol.contains("Bel"), "vol: zin noemt bellen", zinVol)
    check(Zenchef.zin(.plek(dienst: "Diner"), dag: "vrijdag", personen: 2).map { !$0.contains("19:00 is vrij") } == true, "plek: nooit '19:00 is vrij'")
    check(Zenchef.link(rid: "354312", dag: "2026-11-20", personen: 2, tijd: "19:00")?.absoluteString == "https://bookings.zenchef.com/results?rid=354312&pax=2&day=2026-11-20&slot=19:00&lang=nl", "link met keuze")
    print("toets-reserveersite: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
