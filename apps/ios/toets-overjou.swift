// Toets: Over jou-vragen die de app zelf beantwoordt (Gedeeld/OverJouVragen.swift, 8 nov). Zonder model.
//   sh toets-overjou.sh
import Foundation

@main struct ToetsOverJou {
  static func main() {
    var goed = 0, fout = 0
    func kijk(_ ok: Bool, _ naam: String) { if ok { goed += 1; print("✓", naam) } else { fout += 1; print("✗", naam) } }
    let feiten = ["Mijn lievelingsfruit is mango.", "Mijn dochter heet Noor.", "Ik woon in Breda.", "Ik heb een kat, Pluis."]

    // Woordvolgorde van "Onthoud dat mijn … is"
    kijk(OverJouVragen.woordvolgorde("Mijn lievelingsfruit mango is.") == "Mijn lievelingsfruit is mango.", "woordvolgorde: mijn X Y is")
    kijk(OverJouVragen.woordvolgorde("Mijn dochter Noor heet.") == "Mijn dochter heet Noor.", "woordvolgorde: heet")
    kijk(OverJouVragen.woordvolgorde("Mijn dochter heet Noor.") == "Mijn dochter heet Noor.", "goede zin blijft")
    kijk(OverJouVragen.woordvolgorde("Ik woon in Breda.") == "Ik woon in Breda.", "ik-zin blijft")

    // Herinneren
    for (v, moet) in [("Wat is mijn lievelingsfruit?", "mango"), ("Hoe heet mijn dochter?", "Noor"), ("What's my favourite fruit?", ""),
                      ("Weet je nog wat mijn lievelingsfruit is?", ""), ("Wie heißt meine Tochter?", "")] {
      let a = OverJouVragen.antwoord(v, feiten: feiten)
      kijk(moet.isEmpty || a?.contains(moet) == true, "herinner: \(v) → \(a ?? "-")")
    }
    kijk(OverJouVragen.antwoord("Wat is mijn lievelingsfruit?", feiten: feiten)?.contains("Pluis") == false, "geen kat bij een vraag over fruit")
    kijk(OverJouVragen.antwoord("Wat is mijn pincode?", feiten: feiten) == nil, "onbekend onderwerp: naar het model")
    kijk(OverJouVragen.antwoord("Wat is de hoofdstad van Frankrijk?", feiten: feiten) == nil, "geen vraag over mij")
    kijk(OverJouVragen.antwoord("Wat is mijn afspraak morgen?", feiten: feiten) == nil, "agenda is geen Over jou")

    // Vergeten
    kijk(OverJouVragen.teVergeten("Vergeet mijn lievelingsfruit") == "mijn lievelingsfruit", "vergeet: onderwerp")
    kijk(OverJouVragen.feiten(over: "mijn lievelingsfruit", in: feiten) == ["Mijn lievelingsfruit is mango."], "vergeet: alleen het fruit")
    kijk(OverJouVragen.feiten(over: "dat ik in Breda woon", in: feiten) == ["Ik woon in Breda."], "vergeet: woonplaats")
    kijk(OverJouVragen.teVergeten("Vergeet alles") == nil, "vergeet alles: via de knop in Over jou")
    kijk(OverJouVragen.teVergeten("Forget my favourite fruit") == "my favourite fruit", "forget (Engels)")
    kijk(OverJouVragen.teVergeten("Vergiss meine Tochter") == "meine Tochter", "vergiss (Duits)")
    kijk(OverJouVragen.teVergeten("Ik vergeet steeds mijn sleutels") == nil, "een zin met 'vergeet' erin is geen opdracht")
    kijk(OverJouVragen.feiten(over: "mijn pincode", in: feiten).isEmpty, "niets gevonden")
    kijk(OverJouVragen.teVergeten("Vergeet het maar") == nil && OverJouVragen.teVergeten("forget about it") == nil && OverJouVragen.teVergeten("vergeet deze vraag") == nil, "\"vergeet het maar\" is geen opdracht")

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
