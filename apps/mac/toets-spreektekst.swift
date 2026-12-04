// Toetst de tekst die Supertonic krijgt (Gedeeld/Spreektekst.swift, stem-supertonic 10 nov): bedragen, datums, tijden,
// getallen, procenten, telefoonnummers, postcodes, IBAN en afkortingen in woorden, codes letter voor letter. Zonder stem.
//   sh toets-spreektekst.sh            de toets
//   sh toets-spreektekst.sh -json f    zet de zinnen uit f (JSON: [[naam, tekst, taal]]) om, voor de meting met Whisper
import Foundation

@main struct ToetsSpreektekst {
  nonisolated(unsafe) static var goed = 0, fout = 0
  static func ziet(_ s: String, _ verwacht: String, _ taal: String = "nl", _ naam: String? = nil) {
    let w = Spreektekst.maak(s, taal: taal)
    if w == verwacht { goed += 1; print("✓ \(naam ?? s)") } else { fout += 1; print("✗ \(naam ?? s)\n    kreeg:    \(w)\n    verwacht: \(verwacht)") }
  }

  static func main() {
    let a = CommandLine.arguments
    if a.count > 2, a[1] == "-json" {
      let rijen = try! JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: a[2]))) as! [[String]]
      let uit = rijen.map { [$0[0], Spreektekst.maak($0[1], taal: $0.count > 2 ? $0[2] : "nl")] }
      print(String(data: try! JSONSerialization.data(withJSONObject: uit, options: [.prettyPrinted, .withoutEscapingSlashes]), encoding: .utf8)!)
      return
    }

    // Getallen
    ziet("Hij is 56.", "Hij is zes en vijftig.")
    ziet("De toren is 112 meter hoog.", "De toren is honderd twaalf meter hoog.")
    ziet("Er wonen 17.900.000 mensen.", "Er wonen zeeventien miljoen negenhonderd duizend mensen.")
    ziet("Gebouwd tussen 1321 en 1382.", "Gebouwd tussen dertienhonderd een en twintig en dertienhonderd twee en tachtig.")
    ziet("Het is 3,5 keer zo groot.", "Het is drie komma vijf keer zo groot.")
    ziet("Het is 0,25 liter.", "Het is nul komma twee vijf liter.")
    ziet("Het kost 1.500 punten.", "Het kost vijftienhonderd punten.")
    ziet("Kenmerk 1234567890123.", "Kenmerk één, twee, drie. vier, vijf, zes. zeven, acht, negen. nul, één, twee, drie.")
    ziet("Je BSN is 123456782.", "Je bee-ess-enn, is één, twee, drie. vier, vijf, zes. zeven, acht, twee.")
    ziet("Je kenmerk is 4012 3456 7890 1234.", "Je kenmerk is vier, nul, één, twee. drie, vier, vijf, zes. zeven, acht, negen, nul. één, twee, drie, vier.")
    ziet("Pakket van PostNL.", "Pakket van Post enn-ell.")
    ziet("Bij ABN AMRO.", "Bij aa-bee-enn, amro.")
    ziet("De 81e keer.", "De eenentachtigste keer.")
    ziet("Factuur 2026-00481 moet weg.", "Factuur twee, nul, twee, zes. nul, nul. vier, acht, één, moet weg.")
    ziet("De trein van 08:17.", "De trein van acht uur zeeventien.")
    ziet("Het wordt -3 vannacht.", "Het wordt min drie vannacht.")
    ziet("In 2026 en 1999.", "In tweeduizend zes en twintig en negentienhonderd negen en negentig.")
    ziet("21 jaar", "een en twintig jaar")
    // Bedragen
    ziet("Je moet nog € 1.234,56 betalen aan de Belastingdienst.", "Je moet nog twaalfhonderd vier en dertig euro en zes en vijftig cent betalen aan de Belastingdienst.")
    ziet("Dat is €12,50.", "Dat is twaalf euro en vijftig cent.")
    ziet("Dat is € 5,-.", "Dat is vijf euro.")
    ziet("Het kost 1,99 euro.", "Het kost één euro en negen en negentig cent.")
    ziet("Nog €0,99.", "Nog negen en negentig cent.")
    ziet("Dat is € 84,60 per persoon.", "Dat is vier en tachtig euro en zestig cent per persoon.")
    // Procenten
    ziet("De btw is 21%.", "De bee-tee-wee, is een en twintig procent.")
    ziet("Rente 2,5 %.", "Rente twee komma vijf procent.")
    // Tijden en datums
    ziet("Het pakket komt vrijdag 14 november om half elf.", "Het pakket komt vrijdag veertien november om half elf.")
    ziet("De afspraak is om 10:30.", "De afspraak is om half elf.")
    ziet("Om 9.00 uur begint het.", "Om negen uur begint het.")
    ziet("Hij vertrekt om 14:45.", "Hij vertrekt om veertien uur vijf en veertig.")
    ziet("Tot 17 uur open.", "Tot zeeventien uur open.")
    ziet("Van 8:15 tot 12:45.", "Van kwart over acht tot kwart voor één.")
    ziet("Betalen voor 14-11-2026.", "Betalen voor veertien november tweeduizend zes en twintig.")
    ziet("Uiterlijk 3/12.", "Uiterlijk drie december.")
    ziet("Op 1 jan. begint het.", "Op één januari begint het.")
    ziet("Op 1e kerstdag.", "Op eerste kerstdag.")
    // Codes
    ziet("Maak het bedrag over naar NL91 ABNA 0417 1643 00.", "Maak het bedrag over naar enn-ell, negen, één. aa-bee-enn-aa. nul, vier, één, zeven. één, zes, vier, drie. nul, nul.")
    ziet("Bel 06-12345678.", "Bel nul, zes. één, twee, drie, vier. vijf, zes, zeven, acht.")
    ziet("Bel 020 123 4567.", "Bel nul, twee, nul. één, twee, drie. vier, vijf, zes, zeven.")
    ziet("Bel +31 6 12345678.", "Bel plus, drie, één. zes. één, twee, drie, vier. vijf, zes, zeven, acht.")
    ziet("Bel 0800-1234.", "Bel nul, acht, nul, nul. één, twee, drie, vier.")
    ziet("Postcode 3511 AB.", "Postcode drie, vijf, één, één, aa-bee.")
    ziet("Het CJIB vraagt nooit om je BSN via een link in een sms.", "Het see-jee-iie-bee, vraagt nooit om je bee-ess-enn, via een link in een ess-emm-ess.")
    ziet("Bel de GGD of de NS.", "Bel de gee-gee-dee, of de enn-ess.")
    ziet("DUO stuurt een brief.", "duo stuurt een brief.")
    ziet("Schrijf je in bij de KvK.", "Schrijf je in bij de kaa-vee-kaa.")
    ziet("Dat is OK.", "Dat is oké.")
    ziet("LET OP: niet betalen.", "Let Op: niet betalen.")
    ziet("Bel +31 20 794 0123.", "Bel plus, drie, één. twee, nul. zeven, negen, vier. nul, één, twee, drie.")
    ziet("Kenteken GZ-123-K.", "Kenteken gee-zett. één, twee, drie. kaa.")
    ziet("Factuur 2026-00481.", "Factuur twee, nul, twee, zes. nul, nul. vier, acht, één.")
    ziet("Btw-nummer NL123456789B01.", "Btw-nummer enn-ell. één, twee, drie. vier, vijf, zes. zeven, acht, negen. bee, nul, één.")
    ziet("Het KvK-nummer is 12345678.", "Het kaa-vee-kaa-nummer is één, twee, drie, vier. vijf, zes, zeven, acht.")
    ziet("Het duurt 2-3 uur.", "Het duurt twee-drie uur.")
    ziet("Stuur een e-mail.", "Stuur een e-mail.")
    // Eenheden
    ziet("Het is 20°C en 5 km.", "Het is twintig graden en vijf kilometer.")
    // Gewone zinnen blijven gelijk
    ziet("Goed dat je het vraagt. Zorgtoeslag is een bijdrage in de premie van je zorgverzekering.", "Goed dat je het vraagt. Zorgtoeslag is een bijdrage in de premie van je zorgverzekering.")
    ziet("Melo zet het in je agenda.", "Melo zet het in je agenda.")

    // Engels
    ziet("It costs $5.99.", "It costs five dollars and ninety nine cents.", "en")
    ziet("It costs €1,234.56.", "It costs one thousand two hundred and thirty four euros and fifty six cents.", "en", "en: euro met duizendtal")
    ziet("Meet me at 10:30.", "Meet me at ten thirty.", "en")
    ziet("On November 14, 2026.", "On November fourteenth, twenty twenty six.", "en")
    ziet("Call the IRS about 21%.", "Call the eye-ar-ess, about twenty one percent.", "en")
    // Duits
    ziet("Es kostet 12,50 €.", "Es kostet zwölf Euro und fünfzig Cent.", "de")
    ziet("Um 14:30 Uhr.", "Um vierzehn Uhr dreißig.", "de")
    ziet("Am 14.11.2026.", "Am vierzehnten November zweitausend sechsundzwanzig.", "de")
    ziet("Das sind 21 Leute.", "Das sind einundzwanzig Leute.", "de")

    let code = Spreektekst.heeftCode(Spreektekst.maak("Bel 06-12345678.", taal: "nl")), geen = Spreektekst.heeftCode(Spreektekst.maak("Ik kom om acht uur, twee of drie mensen.", taal: "nl"))
    if code && !geen { goed += 1; print("✓ heeftCode: telefoonnummer wel, gewone zin niet") } else { fout += 1; print("✗ heeftCode \(code) \(geen)") }
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
