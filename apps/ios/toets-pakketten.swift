// Toets voor trackcodes (App/PakketCodes.swift): herkennen, vervoerder kiezen, volglinks en vragen. Zonder netwerk en zonder
// simulator. Draaien: sh toets-pakketten.sh.
import Foundation

@main struct Toets {
  static var goed = 0, fout = 0
  static func check(_ ok: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
    if ok { goed += 1 } else { fout += 1; print("✗ \(naam)  \(uitleg())") }
  }
  static func codes(_ t: String) -> [String] { PakketCodes.codes(in: t).map { "\($0.vervoerder.rawValue):\($0.code)" } }

  static func main() {
    // Herkennen
    let gevallen: [(String, [String])] = [
      ("Je pakket met code 3SABCD123456789 is onderweg met PostNL", ["postnl:3SABCD123456789"]),
      ("Track & trace: 3sabcd123456789 (PostNL)", ["postnl:3SABCD123456789"]),
      ("DHL: je zending 3SDFCX0123456789 komt morgen", ["dhl:3SDFCX0123456789"]),
      ("3SABCD123456789", ["postnl:3SABCD123456789", "dhl:3SABCD123456789"]),
      ("Je DHL-pakket JVGL0612345678901234 wordt vandaag bezorgd", ["dhl:JVGL0612345678901234"]),
      ("Sendungsnummer JJD000390012345678", ["dhl:JJD000390012345678"]),
      ("UPS 1Z999AA10123456784 out for delivery", ["ups:1Z999AA10123456784"]),
      ("Aangetekend RR123456789NL", ["postnl:RR123456789NL"]),
      ("Je DPD pakket 05212345678901 komt eraan", ["dpd:05212345678901"]),
      ("GLS zending 12345678901", ["gls:12345678901"]),
      ("Code 3SABCD 1234 5678 9 bij PostNL", ["postnl:3SABCD123456789"]),
      // Geen code
      ("Bel me op 06 12345678 of 0612345678", []),
      ("Mijn rekening NL91ABNA0417164300", []),
      ("Factuur 20261113001 betalen", []),
      ("Het getal 05212345678901 zonder vervoerder", []),
      ("3SAB12", []),
      ("Amazon: je pakket TBA123456789012 is onderweg", ["amazon:TBA123456789012"]),
    ]
    for (t, verwacht) in gevallen { check(codes(t) == verwacht, "codes: \(t)", "\(codes(t))") }

    // Links: alleen https, code erin
    for v in [PakketVervoerder.postnl, .dhl, .dpd, .gls, .ups] {
      let u = v.volgLink("3SABCD123456789", postcode: "1234 ab")
      check(u?.scheme == "https", "https \(v)", "\(String(describing: u))")
      check(u?.absoluteString.contains("3SABCD123456789") == true, "code in link \(v)", "\(String(describing: u))")
    }
    check(PakketVervoerder.postnl.volgLink("3SABCD123456789", postcode: "1234 ab")?.absoluteString.contains("P=1234AB") == true, "postcode PostNL")
    check(PakketVervoerder.dhl.volgLink("JVGL0612345678", postcode: "1234AB")?.host == "my.dhlecommerce.nl", "DHL Parcel NL met postcode")
    check(PakketVervoerder.dhl.volgLink("JJD000390012345678", postcode: "1234AB")?.host == "www.dhl.com", "DHL Paket op dhl.com")
    check(PakketVervoerder.ups.volgLink("1Z&evil=1")?.absoluteString.contains("&evil") == false, "code wordt gecodeerd")

    // Volglinks uit een mail
    let mail = """
    Je bestelling is onderweg met Budbee! Volg hem hier: https://tracking.budbee.com/ABC123XYZ
    Afmelden: https://shop.example.com/unsubscribe?track=1  Privacy: https://shop.example.com/privacy
    Bekijk ook onze aanbiedingen: https://shop.example.com/sale
    """
    let l = PakketCodes.links(in: mail)
    check(l.map(\.naam) == ["tracking.budbee.com"], "volglink budbee", "\(l)")
    check(PakketCodes.links(in: "http://tracking.budbee.com/x").isEmpty, "alleen https")
    check(PakketCodes.links(in: "Volg je pakket: https://www.trunkrs.nl/track/12345/1234AB").first?.naam == "trunkrs.nl", "trunkrs")

    // Vragen
    let ja = ["Waar is mijn pakket?", "waar blijft mn pakketje", "waar blijft mijn bestelling", "wanneer komt me pakket", "waar is m'n pakketje", "Wanneer komt mijn bestelling?", "Welke pakketten komen er vandaag?",
              "Status van mijn DHL-pakket", "Where is my package?", "When will my parcel arrive?", "Wo ist mein Paket?",
              "Wann kommt meine Sendung?", "mijn pakketten", "Volg mijn PostNL zending"]
    let nee = ["Wat kost een pakket versturen?", "Hoe verstuur ik een pakket naar Duitsland?", "Wat is een pakket?",
               "Waar is de dichtstbijzijnde supermarkt?", "Wanneer is mama jarig?", "Waar staat mijn zorgpakket in de polis?",
               "Wanneer komt mijn salaris?"]
    for v in ja { check(PakketCodes.isVraag(v), "vraag: \(v)") }
    for v in nee { check(!PakketCodes.isVraag(v), "geen vraag: \(v)") }

    print("pakketten: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
