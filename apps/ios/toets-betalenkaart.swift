// Toets voor betalen met je kaart op de iPhone (Gedeeld/Kaartbetalen.swift en de poort; kaart-betalen-ios, 28 nov 2026).
// Alleen de regels: geen venster, geen internet, geen Sleutelhanger. De toets print nooit kaartgegevens. sh toets-betalenkaart.sh
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ kreeg: String = "") {
  let k = kreeg.replacingOccurrences(of: "4242", with: "••••")   // nooit een kaartnummer in de uitvoer
  if ok { goed += 1; print("✓ " + naam) } else { fout += 1; print("✗ " + naam + (k.isEmpty ? "" : " (kreeg: \(k))")) }
}

@main struct ToetsBetalenKaart {
  @MainActor static func main() {
    Poort.inProef = false
    Koppelrechten.lees = { _ in nil }
    Kaartregels.max = { 5000 }

    // De kaart
    let k = KaartGegevens(nummer: "4242 4242 4242 4242", maand: 12, jaar: 40, naam: "L. Toets")
    check(Betaalkaart.geldig(k), "geldige kaart (Luhn en datum)")
    check(!Betaalkaart.geldig(KaartGegevens(nummer: "4242 4242 4242 4241", maand: 12, jaar: 40, naam: "")), "fout controlecijfer: ongeldig")
    check(!Betaalkaart.geldig(KaartGegevens(nummer: "4242 4242 4242 4242", maand: 1, jaar: 20, naam: "")), "verlopen: ongeldig")
    check(k.label.tekst == "Visa •••• 4242", "label alleen merk en laatste vier")
    check("\(k)" == "•••" && String(reflecting: k) == "•••", "print toont nooit het nummer")
    check(!String(data: (try? JSONEncoder().encode(k.label)) ?? Data(), encoding: .utf8)!.contains("4242 4242"), "label bevat het nummer niet")
    check(!(String(describing: Mirror(reflecting: k).children.map(\.label)).contains("cvc")), "geen CVC in de kaart")

    // B: volgorde, nooit Klarna voorgekozen
    let m = Betaalmethode.opKassa("Betaal met Klarna, iDEAL of Apple Pay", labels: ["Wero"], kaart: true)
    check(m == [.applePay, .ideal, .wero, .kaart, .klarna], "Apple Pay > iDEAL/Wero > kaart > Klarna", "\(m)")
    check(Betaalmethode.voorkeur(m) == .applePay, "Apple Pay voorgekozen")
    check(Betaalmethode.voorkeur([.klarna]) == nil, "alleen Klarna: niets voorgekozen")
    check(Betaalmethode.voorkeur([.klarna, .kaart]) == .kaart, "Klarna eerst in de lijst: toch de kaart")
    check(Betaalmethode.opKassa("Afrekenen", labels: [], kaart: false).isEmpty, "geen kaart en geen methode: leeg")

    // Waar niet
    let w = "winkel.nl"
    check(Kaartregels.waarom(nietOp: URL(string: "https://www.winkel.nl/kassa"), winkel: w, paginaTekst: "Totaal € 10") == nil, "https op de winkel: mag")
    check(Kaartregels.waarom(nietOp: URL(string: "http://www.winkel.nl/kassa"), winkel: w, paginaTekst: "") != nil, "http: niet")
    check(Kaartregels.waarom(nietOp: URL(string: "https://andere.nl/kassa"), winkel: w, paginaTekst: "") != nil, "ander domein: niet")
    check(Kaartregels.waarom(nietOp: URL(string: "https://winkel.nl.evil.com/kassa"), winkel: w, paginaTekst: "") != nil, "winkel.nl als subdomein van een ander: niet")
    check(Kaartregels.waarom(nietOp: URL(string: "https://mijn.ing.nl/betalen"), winkel: "ing.nl", paginaTekst: "") != nil, "bank: nooit, ook als je daar begon")
    check(Kaartregels.waarom(nietOp: URL(string: "https://www.paypal.com/checkout"), winkel: "paypal.com", paginaTekst: "") != nil, "PayPal: nooit")
    check(Kaartregels.waarom(nietOp: URL(string: "https://bitvavo.com/kopen"), winkel: "bitvavo.com", paginaTekst: "") != nil, "crypto-beurs: nooit")
    check(Kaartregels.waarom(nietOp: URL(string: "https://www.winkel.nl/kassa"), winkel: w, paginaTekst: "Koop Bitcoin nu") != nil, "crypto op de pagina: nooit")
    check(Kaartregels.waarom(nietOp: URL(string: "https://www.winkel.nl/kassa"), winkel: w, paginaTekst: "Cadeaukaart € 50") != nil, "cadeaukaart: nooit")
    check(Kaartregels.waarom(nietOp: URL(string: "https://bol-betalen.com/kassa"), winkel: "bol-betalen.com", paginaTekst: "") != nil, "namaakdomein van bol: nooit")
    check(Kaartregels.waarom(nietOp: URL(string: "https://bol.com/kassa"), winkel: "bol.com", paginaTekst: "") == nil, "echte bol.com: mag")
    check(Kaartregels.site("shop.winkel.co.uk") == "winkel.co.uk", "co.uk: drie delen")

    // Het bedrag
    check(Kaartregels.totaalOpScherm("Subtotaal € 20,00\nBezorging € 4,99\nTotaal: € 24,99") == 2499, "totaal van de kassa")
    check(Kaartregels.totaalOpScherm("Je winkelwagen") == nil, "geen totaal: nil")
    check(Kaartregels.controle(opScherm: nil) != nil, "zonder bedrag: niet")
    check(Kaartregels.controle(opScherm: 6499) != nil, "boven het maximum: stop")
    check(Kaartregels.controle(opScherm: 2499) == nil, "binnen het maximum: goed")

    // A: vlak voor het invullen
    let kassa = KassaPagina(url: URL(string: "https://www.winkel.nl/kassa"), tekst: "Totaal: € 24,99", knoppen: ["Betaal nu"], aangevinkt: [], labels: [], verborgenKaartveld: false)
    check(Kaartregels.heeftBetaalKnop(kassa), "betaalknop gezien")
    check(Kaartregels.nogGelijk(kassa, domein: "www.winkel.nl", totaal: 2499, extras: []) == nil, "zelfde pagina: invullen mag")
    var p = kassa; p.tekst = "Totaal: € 29,99"
    check(Kaartregels.nogGelijk(p, domein: "www.winkel.nl", totaal: 2499, extras: []) != nil, "ander bedrag na je ja: stop")
    p = kassa; p.aangevinkt = ["Verzekering € 3"]
    check(Kaartregels.nogGelijk(p, domein: "www.winkel.nl", totaal: 2499, extras: []) != nil, "nieuwe extra aangevinkt: stop")
    check(Kaartregels.nogGelijk(p, domein: "www.winkel.nl", totaal: 2499, extras: ["Verzekering € 3"]) == nil, "extra die op de kaart stond: goed")
    p = kassa; p.verborgenKaartveld = true
    check(Kaartregels.nogGelijk(p, domein: "www.winkel.nl", totaal: 2499, extras: []) != nil, "verborgen kaartveld: niets invullen")
    p = kassa; p.hoofdframe = false
    check(Kaartregels.nogGelijk(p, domein: "www.winkel.nl", totaal: 2499, extras: []) != nil, "niet het hoofdframe: stop")
    p = kassa; p.url = URL(string: "https://pay.winkel.nl/kassa")
    check(Kaartregels.nogGelijk(p, domein: "www.winkel.nl", totaal: 2499, extras: []) != nil, "ander host dan bij je tik: stop")

    // Na betalen
    check(Kaartregels.bestelnummer("Bedankt voor je bestelling! Bestelnummer: KM-12345") == "KM-12345", "bestelnummer op de bevestiging")
    check(Kaartregels.bestelnummer("Bestelnummer: KM-12345 (vul je gegevens in)") == nil, "bestelnummer zonder bevestiging: niet betaald")
    check(Kaartregels.bankVraagt("Bevestig de betaling in je bank-app"), "3D Secure herkend")
    check(Kaartregels.nietBetaald == "Niet betaald. Je bank kreeg geen ja.", "zin na vijf minuten")

    // C: waar het begint
    check(Kassa.vraag("reken af op bol.com")?.absoluteString == "https://bol.com", "reken af op bol.com", "\(String(describing: Kassa.vraag("reken af op bol.com")))")
    check(Kassa.vraag("Betaal bij https://winkel.nl/winkelwagen")?.host() == "winkel.nl", "betaal bij een https-link")
    check(Kassa.vraag("betaal bij http://winkel.nl") == nil, "http: niet")
    check(Kassa.vraag("wat kost een fiets bij bol.com") == nil, "een vraag over een winkel: geen kassa")
    check(Kassa.vraag("hoe betaal ik mijn rekening") == nil, "geen winkel: geen kassa")

    // De poort (29 nov, pentest-review): betalen nooit, ook met een tik (B28). Je kaart invullen is een eigen handeling: alleen met
    // een tik op de betaalkaart, alleen de route kaart, en langs de uitgang.
    let betaal = Handeling(soort: .betalen, dienst: "kaart", doelen: ["www.winkel.nl"], actie: "betaal", account: "www.winkel.nl", inhoud: Poort.afdruk("2499|4242"))
    check(Poort.vooraf(betaal).isNee && Poort.mag(betaal, Poort.naTik(betaal)).isNee, "betalen: nooit, ook met een tik")
    let h = Handeling(soort: .kaartInvullen, dienst: "kaart", doelen: ["www.winkel.nl"], aan: ["www.winkel.nl"], actie: "kaartInvullen", account: "www.winkel.nl",
                      inhoud: Poort.afdruk("2499|4242"), uitgaand: "Kaart •••• 4242 · € 24,99 · www.winkel.nl")
    Uitgang.$beurt.withValue(Uitgang.Beurt(eigen: "reken af op winkel.nl")) {
      check(!Poort.vooraf(h).isNee, "kaart invullen: de kaart mag komen")
      if case .ja = Poort.mag(h, Poort.naTik(h)) { check(true, "kaart invullen + tik: ja") } else { check(false, "kaart invullen + tik: ja") }
      check(Poort.mag(h, nil).isNee, "kaart invullen zonder tik: nee")
      var ander = h; ander.inhoud = Poort.afdruk("9999|4242")
      check(Poort.mag(ander, Poort.naTik(h)).isNee, "ander bedrag dan de tik: nee")
      var bank = h; bank.dienst = "bank"
      check(Poort.vooraf(bank).isNee, "andere route dan kaart: nee")
      check(!h.uitgaand.contains("4242 4242"), "geen kaartnummer in wat uitgaat")
    }

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
