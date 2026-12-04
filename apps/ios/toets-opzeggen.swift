// Toets voor abonnementen opzeggen (Opzeggen.swift, Muse-functies stap 17). Zonder mail, browser of model. sh toets-opzeggen.sh
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ kreeg: String = "") { if ok { goed += 1; print("✓ " + naam) } else { fout += 1; print("✗ " + naam + (kreeg.isEmpty ? "" : " (kreeg: \(kreeg))")) } }

@main struct ToetsOpzeggen {
  static func main() {
    var k = Calendar(identifier: .gregorian); k.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
    let nu = k.date(from: DateComponents(year: 2026, month: 11, day: 28, hour: 12))!
    func ab(_ naam: String, prijs: String? = "€ 9,99", proef: Date? = nil, link: String? = nil, mail: String? = nil, termijn: Abonnement.Termijn? = nil, gezien: Date = nu) -> Abonnement {
      Abonnement(naam: naam, prijs: prijs, per: "per maand", begin: nil, looptijdMaanden: nil, opzegtermijn: termijn, verlengt: true, proefTot: proef,
                 opzegLink: link.flatMap(URL.init(string:)), opzegMail: mail, gezien: gezien)
    }
    // Weg
    check(Opzegregels.weg(ab("Netflix", link: "https://www.netflix.com/cancelplan")) == .pagina(URL(string: "https://www.netflix.com/cancelplan")!), "Netflix: de opzegpagina")
    check(Opzegregels.weg(ab("Apple Music")) == .apple(Opzegregels.applePagina), "Apple: alleen de pagina van Apple")
    for n in ["ING Bank", "Zilveren Kruis zorgverzekering", "Vattenfall", "KPN", "Odido", "Belastingdienst"] {
      if case .brief = Opzegregels.weg(ab(n, link: "https://x.nl/opzeggen")) { check(true, "\(n): nooit zelf, brief als concept") } else { check(false, "\(n): nooit zelf") }
    }
    if case .brief = Opzegregels.weg(ab("Basic-Fit", link: "https://basic-fit.com/opzeggen", termijn: .maanden(1))) { check(true, "opzegtermijn: brief") } else { check(false, "opzegtermijn: brief") }
    check(Opzegregels.weg(ab("Spotify", link: nil, mail: "opzeggen@spotify.com")) == .mail("opzeggen@spotify.com"), "alleen een adres: opzegmail als concept")
    check(Opzegregels.weg(ab("Iets", link: nil)) == .geen, "geen weg: niets")

    // Voorstellen
    let proef = ab("Disney+", proef: k.date(byAdding: .day, value: 2, to: nu))
    let v = Opzegregels.voorstellen([proef], nu: nu, kalender: k)
    check(v.count == 1 && v[0].zin == "De proef van Disney+ loopt over 2 dagen af. Opzeggen?", "proef binnen 3 dagen", v.first?.zin ?? "")
    check(Opzegregels.voorstellen([ab("Disney+", proef: k.date(byAdding: .day, value: 10, to: nu))], nu: nu, kalender: k).isEmpty, "proef over 10 dagen: niets")
    let duurder = Opzegregels.voorstellen([ab("Spotify", prijs: "€ 10,99", gezien: nu.addingTimeInterval(-86400 * 60)), ab("Spotify", prijs: "€ 12,99")], nu: nu, kalender: k)
    check(duurder.first?.reden == .prijsOmhoog(van: "€ 10,99", naar: "€ 12,99"), "prijs omhoog")
    check(Opzegregels.voorstellen([ab("Netflix"), ab("Netflix", gezien: nu.addingTimeInterval(-10))], nu: nu, kalender: k).first?.reden == .dubbel, "dubbel")
    check(Opzegregels.voorstellen([ab("Headspace")], gebruikt: ["headspace": nu.addingTimeInterval(-86400 * 90)], nu: nu, kalender: k).first?.reden == .ongebruikt(dagen: 90), "90 dagen niet gebruikt")
    check(Opzegregels.voorstellen([ab("Headspace")], nu: nu, kalender: k).isEmpty, "gebruik niet bekend: geen voorstel")

    // De kaart
    let kaart = Opzegregels.kaart(ab("Netflix"), nu: nu)
    check(kaart.titel == "Netflix opzeggen?" && kaart.regels.first == "Kost € 9,99 per maand", "kaart: dienst en prijs")
    check(kaart.nietTerug == "Opzeggen kan je meestal niet terugdraaien. Opnieuw beginnen kan via de dienst.", "kaart: eerlijk over terugdraaien")

    // De pagina
    check(Opzegregels.pagina("Je abonnement is opgezegd. Je kunt nog kijken tot 12 december.") == .bevestigd("Je abonnement is opgezegd"), "bevestiging herkend (de zin van de dienst, tot de punt)")
    check(Opzegregels.pagina("Weet je het zeker? Klik op Opzeggen.") == .gewoon, "geen bevestiging: gewoon")
    check(Opzegregels.pagina("Betaal € 4,95 annuleringskosten met iDEAL") == .betalen, "betaling: stoppen")
    check(Opzegregels.pagina("Ik ga akkoord met het afzien van mijn rechten") == .juridisch, "juridische keuze: stoppen")
    if case .aanbod(let z) = Opzegregels.pagina("Blijf en krijg 3 maanden gratis! Speciaal voor jou.") { check(z.contains("gratis"), "aanbod om te blijven: tonen en vragen") } else { check(false, "aanbod herkend") }

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
