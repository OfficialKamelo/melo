// Toets voor Gedeeld/OpenVraag.swift (13 nov): een kort antwoord op een vraag van de app wordt weer een hele vraag
// ("wat is het weer vandaag?" → "noem de plaats" → "in amsterdam"). Zuiver: geen model, geen netwerk. sh toets-openvraag.sh
import Foundation

@main struct ToetsOpenVraag {
  static var goed = 0, fout = 0
  static func check(_ ok: Bool, _ naam: String, _ kreeg: String? = nil) {
    if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam)" + (kreeg.map { "  → \($0)" } ?? "")) }
  }
  static func samen(_ vraag: String, _ antwoordApp: String, _ jij: String, minuten: Double = 1) -> String? {
    let nu = Date()
    let o = OpenVraag.uit(vraag: vraag, antwoord: antwoordApp, op: nu.addingTimeInterval(-minuten * 60))
    return OpenVraag.samenvoegen(open: o, antwoord: jij, nu: nu)
  }
  static func gelijk(_ vraag: String, _ app: String, _ jij: String, _ verwacht: String?, _ naam: String, minuten: Double = 1) {
    let k = samen(vraag, app, jij, minuten: minuten)
    check(k == verwacht, naam, k ?? "nil")
  }

  static func main() {
    // De vaste zinnen zoals de app ze zegt (Koppelingen Weer, Rit, reistijd, Contacten, Plannen, Taakmotor, Openingstijden).
    let weerNL = "Ik weet niet waar je bent: locatie staat uit. Zet het aan bij Instellingen › Privacy › Locatievoorzieningen, of noem de plaats."
    let weerEN = "I don’t know where you are: location is off. Turn it on in Settings › Privacy › Location Services, or name the place."
    let weerDE = "Ich weiß nicht, wo du bist: Ortung ist aus. Schalte sie in Einstellungen › Datenschutz › Ortungsdienste ein, oder nenne den Ort."
    let ritNL = "Ik weet niet waar je nu bent: locatie staat uit voor Melo. Noem de plek waar je vertrekt, of zet locatie aan bij Instellingen › Privacy › Locatievoorzieningen."
    let ritEN = "I don’t know where you are: location is off for Melo. Name the place you leave from, or turn on location in Settings › Privacy › Location Services."
    let doelNL = "Waar wil je naartoe? Noem de plek, of zet een plek bij je afspraak in Agenda."
    let doelEN = "Where do you want to go? Name the place, or add a location to your event in Calendar."
    let dagNL = "Welke dag bedoel je met „tandarts”? Zeg het bijvoorbeeld als morgen, vrijdag of 28 oktober, dan zet ik het klaar."
    let motorNL = "Welke dag en hoe laat moet het in je agenda?"
    let tijdNL = "Hoe laat moet het in je agenda?"
    let contactNL = "In je Contacten staan 2 mensen die Sanne heten: Sanne de Vries en Sanne Jansen. Welke bedoel je?"
    let contactEN = "There are 2 people called Sanne in your Contacts: Sanne de Vries and Sanne Jansen. Which one do you mean?"
    let winkelNL = "Ik vind jumbo niet in Kaarten. Hoe heet de winkel precies, en in welke plaats?"
    let plekNL = "Ik weet niet waar je bent. Zet in Instellingen › Melo de locatie aan, of noem de stad erbij."

    print("— Weer en plaats")
    gelijk("wat is het weer vandaag?", weerNL, "in amsterdam", "wat is het weer vandaag in amsterdam?", "weer nl: 'in amsterdam' (Robin's bug)")
    gelijk("wat is het weer vandaag?", weerNL, "Amsterdam", "wat is het weer vandaag in Amsterdam?", "weer nl: 'Amsterdam'")
    gelijk("Gaat het morgen regenen", weerNL, "ik ben in Utrecht", "Gaat het morgen regenen in Utrecht", "weer nl: 'ik ben in Utrecht'")
    gelijk("what's the weather today?", weerEN, "in London", "what's the weather today in London?", "weer en: 'in London'")
    gelijk("Will it rain tomorrow?", weerEN, "I'm in New York", "Will it rain tomorrow in New York?", "weer en: 'I'm in New York'")
    gelijk("Wie wird das Wetter heute?", weerDE, "in Berlin", "Wie wird das Wetter heute in Berlin?", "weer de: 'in Berlin'")
    gelijk("waar kan ik sushi eten?", plekNL, "Rotterdam", "waar kan ik sushi eten in Rotterdam?", "plekken nl: stad erbij")
    gelijk("tot hoe laat is de jumbo open?", winkelNL, "Utrecht", "tot hoe laat is de jumbo open in Utrecht?", "openingstijden: plaats")
    gelijk("tot hoe laat is de jumbo open?", winkelNL, "Jumbo Vleuten in Utrecht", "tot hoe laat is de jumbo open Jumbo Vleuten in Utrecht?", "openingstijden: naam en plaats, geen dubbel 'in'")

    print("— Route en plaats")
    gelijk("hoe lang fiets ik naar het Rijksmuseum?", ritNL, "Leidseplein", "hoe lang fiets ik naar het Rijksmuseum vanaf Leidseplein?", "rit nl: vertrekpunt")
    gelijk("how long to drive to Schiphol?", ritEN, "from Haarlem", "how long to drive to Schiphol from Haarlem?", "rit en: 'from Haarlem'")
    gelijk("hoe lang ben ik onderweg?", doelNL, "naar Utrecht Centraal", "hoe lang ben ik onderweg naar Utrecht Centraal?", "reistijd nl: waarheen")
    gelijk("when should I leave?", doelEN, "the airport", "when should I leave to the airport?", "reistijd en: waarheen")

    print("— Dag en tijd")
    gelijk("zet tandarts in mijn agenda", dagNL, "morgen", "zet tandarts in mijn agenda morgen", "plannen: welke dag → 'morgen'")
    gelijk("zet tandarts in mijn agenda", motorNL, "vrijdag om 3 uur", "zet tandarts in mijn agenda vrijdag om 3 uur", "takenmotor: dag en tijd")
    gelijk("herinner me aan de vuilnis morgen", tijdNL, "om 3 uur", "herinner me aan de vuilnis morgen om 3 uur", "takenmotor: hoe laat → 'om 3 uur'")
    gelijk("zet tandarts in mijn agenda", dagNL, "14:30", "zet tandarts in mijn agenda 14:30", "plannen: alleen een tijd")

    print("— Wie")
    gelijk("bel Sanne", contactNL, "Sanne de Vries", "bel Sanne de Vries", "contact nl: hele naam")
    gelijk("wat is het nummer van Sanne?", contactNL, "de Vries", "wat is het nummer van Sanne de Vries?", "contact nl: alleen achternaam")
    gelijk("call Sanne", contactEN, "Sanne Jansen", "call Sanne Jansen", "contact en: full name")
    gelijk("bel Sanne", contactNL, "Jansen", "bel Sanne Jansen", "contact nl: 'Jansen'")

    print("— Niet samenvoegen")
    gelijk("wat is het weer vandaag?", weerNL, "wat is de hoofdstad van Frankrijk?", nil, "nieuwe vraag na de open vraag")
    gelijk("wat is het weer vandaag?", weerNL, "zet een wekker om 7 uur", nil, "nieuwe opdracht na de open vraag")
    gelijk("what's the weather today?", weerEN, "how tall is the Eiffel tower", nil, "new question (en)")
    gelijk("wat is het weer vandaag?", weerNL, "in amsterdam", nil, "open vraag van 11 minuten geleden", minuten: 11)
    gelijk("wat is het weer vandaag?", weerNL, "in amsterdam", "wat is het weer vandaag in amsterdam?", "open vraag van 9 minuten geleden", minuten: 9)
    for w in ["ja", "nee", "bedankt", "Dank je wel!", "ok", "thanks", "nein"] {
      gelijk("wat is het weer vandaag?", weerNL, w, nil, "geen antwoord: '\(w)'")
    }
    gelijk("wat is het weer vandaag?", weerNL, "morgen", nil, "plaats gevraagd, 'morgen' is geen plaats")
    gelijk("wat is het weer vandaag?", weerNL, "ik wil eigenlijk weten wat ik vanavond moet koken", nil, "te lang voor een antwoord")
    gelijk("wat is het weer vandaag?", "Vandaag in Amsterdam: 12°, bewolkt.", "in utrecht", nil, "gewoon antwoord: geen open vraag")
    gelijk("bel Sanne", contactNL, "Piet", nil, "naam die niet past: geen vreemde zin")
    check(OpenVraag.samenvoegen(open: nil, antwoord: "in amsterdam") == nil, "zonder open vraag: niets")
    check(OpenVraag.uit(vraag: "wat is het weer vandaag?", antwoord: weerNL, op: Date())?.mist == .plaats, "weer: mist plaats")
    check(OpenVraag.uit(vraag: "x", antwoord: ritNL, op: Date())?.mist == .vertrek, "rit: mist vertrekpunt (niet plaats)")
    check(OpenVraag.uit(vraag: "x", antwoord: doelEN, op: Date())?.mist == .bestemming, "reistijd: mist bestemming")
    check(OpenVraag.uit(vraag: "x", antwoord: contactNL, op: Date())?.wie == "Sanne", "contact: de naam uit het antwoord")

    print("— Kort vervolg (context voor het model)")
    check(OpenVraag.isKort("in amsterdam") && OpenVraag.isKort("en morgen") && OpenVraag.isKort("En als we met 4 zijn"), "kort vervolg herkend")
    check(!OpenVraag.isKort("wat is het weer in Parijs?") && !OpenVraag.isKort("bedankt"), "vraag of bedankje is geen kort vervolg")

    // Review 15 nov: een sociaal woord is geen plaats of antwoord ("Weer morgen in haha?").
    for z in ["haha", "ok top", "bedankt melo", "👍"] { check(!OpenVraag.isKort(z), "\"\(z)\" is geen kort antwoord op een open vraag") }
    check(OpenVraag.isKort("Amsterdam") && OpenVraag.isKort("in utrecht"), "een plaats blijft een kort antwoord")
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
