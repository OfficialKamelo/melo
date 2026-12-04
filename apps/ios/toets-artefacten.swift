// Toetst welke antwoorden een artefact worden (Gedeeld/Artefacten.swift): brieven, lijstjes en opzetten wel, gewone
// antwoorden niet. Draait op deze Mac, zonder simulator: sh toets-artefacten.sh
import Foundation

@main struct ToetsArtefacten {
  nonisolated(unsafe) static var goed = 0, fout = 0
  static func check(_ ok: Bool, _ naam: String) { if ok { goed += 1; print("✓ " + naam) } else { fout += 1; print("✗ " + naam) } }
  static func soort(_ vraag: String, _ antwoord: String) -> Artefact.Soort? { Artefacten.soort(vraag: Herkenning.naarEngels(vraag), antwoord: antwoord) }

  static func main() {
    let brief = "Beste meneer De Vries,\n\nHierbij wil ik u laten weten dat ik volgende week niet kan komen. Kunnen we de afspraak verzetten naar een andere dag?\n\nMet vriendelijke groet,\nRobin"
    let mail = "**Onderwerp: Afspraak verzetten**\n\nHoi Sanne,\n\nIk kan donderdag helaas niet. Zullen we het naar volgende week verschuiven? Laat maar weten wat jou uitkomt.\n\nGroet, Robin"
    let lijst = "Hier is je lijst:\n• Eieren\n• Kaas\n• Brood\n• Melk"
    let opzet = "**Dia 1: Waarom Melo**\n• Alles op je iPhone\n**Dia 2: Wat het doet**\n• Klusjes"
    let tips = "Een paar tips:\n• Ga op vaste tijden slapen\n• Geen schermen voor het slapen\n• Niet te laat koffie"

    check(soort("Schrijf een brief aan meneer De Vries dat ik niet kan komen", brief) == .tekst, "brief wordt een tekst")
    check(soort("Kun je een mail aan Sanne schrijven om de afspraak te verzetten?", mail) == .tekst, "mail wordt een tekst")
    check(Artefacten.titel("Mail aan Sanne", soort: .tekst, tekst: mail) == "Afspraak verzetten", "titel uit Onderwerp:")
    check(soort("Maak een boodschappenlijst voor pannenkoeken", lijst) == .lijst, "boodschappenlijst wordt een lijst")
    check(soort("Make a packing list for a weekend away", "• Toothbrush\n• Charger\n• Jacket") == .lijst, "Engels: paklijst")
    check(soort("Maak een presentatie over Melo", opzet) == .opzet, "presentatie wordt een opzet")
    check(soort("Schrijf een kort bericht aan Sanne dat ik later kom", "Hoi Sanne, ik kom later.") == .tekst, "kort appje is ook een tekst")
    check(soort("Hoe kan ik beter slapen?", tips) == nil, "tips zijn geen artefact")
    check(soort("Hoe laat is het in Tokio?", "Het is daar nu 23:10.") == nil, "kort antwoord is geen artefact")
    check(soort("Schrijf een bericht aan mijn baas", "Wat wil je hem precies laten weten?") == nil, "tegenvraag is geen tekst")
    check(soort("Maak een lijst", "Waarvan wil je een lijst?") == nil, "lijst zonder punten telt niet")
    let recept = "Zo maak je **Lasagne** (4 personen). Tik op de kaart voor de stappen.\n\n**Boodschappen voor Lasagne**\n• 500 g gehakt\n• 1 ui\n• 250 g lasagnebladen\n• 400 g tomatenblokjes"
    check(soort("Hoe maak ik lasagne?", recept) == .lijst, "recept met boodschappen wordt een lijst")
    check(Artefacten.titel("Lasagne", soort: .lijst, tekst: recept) == "Boodschappen voor Lasagne", "titel uit de boodschappenkop")

    let id = UUID(), nu = Date()
    let bron = Artefacten.Bron(id: id, datum: nu, titel: "Boodschappen", regels: [(true, "Maak een boodschappenlijst voor pannenkoeken"), (false, lijst), (true, "Dank je"), (false, "Graag gedaan!")])
    let a = Artefacten.uit([bron])
    check(a.count == 1 && a.first?.soort == .lijst && a.first?.titel == "Boodschappen", "uit een gesprek: één lijst met de titel van het gesprek")
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
