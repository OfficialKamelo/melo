// Toetst Gedeeld/Oplichting.swift (13 nov 2026): oplichting in tekst uit een screenshot of gedeeld bericht (ontvangen), en
// dat getypte tekst (bericht) hetzelfde blijft als sinds 4 nov. Draait gewoon op de Mac, geen simulator: sh toets-oplichting.sh
import Foundation

@main struct Toets {
  static func main() {
    var goed = 0, fout = 0
    func ok(_ b: Bool, _ naam: String) { if b { goed += 1 } else { fout += 1 }; print(b ? "✓" : "✗", naam) }
    func nep(_ t: String, _ moet: String = "") {
      let a = Oplichting.ontvangen(t, taal: "nl")
      ok(a != nil && (moet.isEmpty || a!.contains(moet)), "nep: " + t.replacingOccurrences(of: "\n", with: " ⏎ ").prefix(90))
    }
    func echt(_ t: String) {
      let a = Oplichting.ontvangen(t, taal: "nl")
      ok(a == nil, "echt: " + t.replacingOccurrences(of: "\n", with: " ⏎ ").prefix(90) + (a.map { " → " + $0.prefix(50) } ?? ""))
    }
    // Zoals Vision een screenshot van Berichten leest: kopjes, tijden en het bericht op losse regels.
    nep("Berichten\nPostNL\nVandaag 10:14\nUw pakket kon niet worden bezorgd. Betaal € 1,99 verzendkosten via postnl-pakket.info", "postnl-pakket.info")
    nep("ING\nUw rekening is geblokkeerd. Klik op ing-veilig.nl en vul uw pincode in", "phishing")
    nep("Hoi mam, mijn telefoon is kapot. Dit is mijn nieuwe nummer. Kun je even 950 euro overmaken? Het is dringend", "hoi mam")
    nep("Your account has been suspended. Verify your details within 24 hours at secure-login-portal.com")
    nep("Ihr Konto wurde gesperrt. Bestätigen Sie Ihre Daten unter sparkasse-sicherheit.de")
    nep("Je hebt een Tikkie ontvangen van Marktplaats koper. Klik hier om € 85 te ontvangen: tikkie-betaling.nl")
    nep("Uw DigiD verloopt. Log in via https://digid.nl.verlengen-nu.com om hem te houden", "digid.nl.verlengen-nu.com")
    nep("+31 6 12345678\nSMS\nBelastingdienst: u heeft recht op een teruggave van € 241,50. Vraag het aan op mijnbelastingdienst-teruggave.com")
    // Echte berichten en documenten met een link en "betalen" of "inloggen": geen waarschuwing.
    echt("Vattenfall\nUw factuur staat klaar. Betaal vóór 28 november via mijn.vattenfall.nl. Bedrag € 112,40")
    echt("Netflix\nJe betaling is mislukt. Werk je betaalgegevens bij op netflix.com")
    echt("Bedankt voor je bestelling bij Coolblue. Betaald met iDEAL. Volg je pakket op coolblue.nl")
    echt("Bevestig met je pincode\n1 2 3\n4 5 6")
    echt("Pizza Margherita € 12,50\nPizza Funghi € 13,50\nwww.pizzeriaroma.nl")
    echt("Gemeente Utrecht\nU kunt uw afvalstoffenheffing betalen via utrecht.nl/betalen. Inloggen met DigiD.")
    echt("Uw abonnement verloopt op 1 december. Vernieuw via sportschool-fit.nl")
    // Getypt of geplakt (AppAntwoord.zelf): zoals sinds 4 nov, dus wel bij een gewone link met verlopen + vernieuwen.
    ok(Oplichting.bericht("Uw abonnement verloopt op 1 december. Vernieuw via sportschool-fit.nl", taal: "nl") != nil, "bericht: zoals 4 nov")
    ok(Oplichting.bericht("PostNL: uw pakket kon niet worden bezorgd. Betaal € 1,99 verzendkosten via postnl-pakket.info", taal: "nl")?.contains("postnl-pakket.info") == true, "bericht: postnl-pakket.info")
    ok(Oplichting.bericht("Hoe betaal ik achteraf bij mijnwinkel.nl?", taal: "nl") == nil, "bericht: eigen vraag")
    // Namaak
    ok(Oplichting.namaak("ing-veilig.nl"), "namaak ing-veilig.nl")
    ok(Oplichting.namaak("mijnpostnl.com"), "namaak mijnpostnl.com")
    ok(Oplichting.namaak("rabobank.nl.beveiliging.com"), "namaak rabobank.nl.beveiliging.com")
    ok(!Oplichting.namaak("booking.com"), "geen namaak booking.com")
    ok(!Oplichting.namaak("pineapple.com"), "geen namaak pineapple.com")
    ok(!Oplichting.namaak("netflix.com"), "geen namaak netflix.com")
    ok(!Oplichting.namaak("www.ns.nl"), "geen namaak www.ns.nl")
    // Taal
    ok(Oplichting.ontvangen("Your account has been suspended. Verify your details within 24 hours at secure-login-portal.com", taal: "en")?.hasPrefix("**This is almost") == true, "Engels")
    print("\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
