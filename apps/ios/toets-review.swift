// Toets voor de reparaties uit de review van 29 okt (sh toets-review.sh): wat Melo zelf maakt geeft geen agendakaart en
// geen zoekkaart (MeloRegels.maakIets), aanwijzingen van de app komen nooit in beeld (zonderAanwijzingen), en een rekenvraag
// met geld krijgt de aanwijzing voor de tool reken (Rekenen.aanwijzing).
import Foundation

@main @MainActor struct Toets {
  static var fout = 0, goed = 0
  static func check(_ ok: Bool, _ naam: String) {
    if ok { goed += 1; print("  ✓ \(naam)") } else { fout += 1; print("  ✗ \(naam)") }
  }
  static func main() {
    for t in ["Schrijf een kort appje aan mijn baas dat ik morgen ziek ben", "Maak het wat formeler", "Vertaal het naar het Engels",
              "Maak er een boodschappenlijst van voor 2 personen", "Can you translate this", "Schreib eine Nachricht an meinen Chef", "vat dit samen"] {
      check(MeloRegels.maakIets(t), "maakt iets: \(t)")
    }
    for t in ["Zet morgen om 10 tandarts in mijn agenda", "Wat staat er morgen?", "Maak een afspraak met Noor vrijdag", "Herinner me morgen aan de huur", "Ik slaap slecht", "maak het 21:00"] {
      check(!MeloRegels.maakIets(t), "geen maakvraag: \(t)")
    }
    let lek = "Morgen staat er:\n* 10:00–12:00 Gezinswandeling\n(De app las je agenda op dit apparaat. Je hebt dus toegang: gebruik dit, zeg niet dat je geen toegang hebt, en noem alleen wat hier staat.\nAgenda (dag 1 = morgen). Gebruik dit om een tijd te kiezen.)"
    check(MeloRegels.zonderAanwijzingen(lek) == "Morgen staat er:\n* 10:00–12:00 Gezinswandeling", "agenda-aanwijzing eraf")
    check(MeloRegels.zonderAanwijzingen("Klopt. (Aanwijzing voor Melo: gebruik meteen de tool plan.)") == "Klopt.", "aanwijzing midden in de tekst eraf")
    check(MeloRegels.zonderAanwijzingen("(Achtergrond van de gebruiker zelf: Robin)") == MeloRegels.geenAntwoord, "alleen een aanwijzing: de eerlijke zin")
    for t in ["De tandarts (bij de kerk) zit om de hoek.", "Je verdient (netto) 2.800 euro.", "Gebruik (bijvoorbeeld) een timer.", MeloRegels.geenAntwoord] {
      check(MeloRegels.zonderAanwijzingen(t) == t, "gewone haakjes blijven: \(t.prefix(40))")
    }
    let lek2 = "Agenda (dag 0 = vandaag). Gebruik dit om een tijd te kiezen; noem geen afspraken die niet nodig zijn.\ndag 0 (donderdag 29 okt): bezet 09:00–17:00 Werk, 18:30–19:30 Etentje met Sam; vrij 19:30–22:00)\nEr staat vandaag in je agenda:\n* 09:00–17:00 Werk"
    check(MeloRegels.zonderAanwijzingen(lek2) == "Er staat vandaag in je agenda:\n* 09:00–17:00 Werk", "agenda-aanwijzing zonder haakje eraf, antwoord blijft")
    check(MeloRegels.zonderAanwijzingen("Dag 1 (maandag): hardlopen\nDag 2 (dinsdag): rust") == "Dag 1 (maandag): hardlopen\nDag 2 (dinsdag): rust", "een schema met Dag 1 blijft")
    check(MeloRegels.zonderAanwijzingen("Agenda (dag 1 = morgen). Gebruik dit om een tijd te kiezen.\ndag 1 (vrijdag 30 okt): vrij") == MeloRegels.geenAntwoord, "alleen agenda-aanwijzing: de eerlijke zin")
    for t in ["hi melo", "Hoi", "hallo!", "Goedemorgen", "hey melo", "bedankt", "dank je wel", "thanks"] { check(MeloRegels.vasteGroet(t) != nil, "vaste groet: \(t)") }
    for t in ["hoi, wat staat er morgen?", "hallo ik heb een vraag", "Hz niet?", "ok"] { check(MeloRegels.vasteGroet(t) == nil, "geen vaste groet: \(t)") }
    check(Rekenen.aanwijzing("Ik verdien 2.800 euro netto en mijn huur is 1.150. Hoeveel houd ik per week over?") != nil, "geldvraag krijgt rekenaanwijzing")
    check(Rekenen.aanwijzing("Wat is er gebeurd op 14 maart?") == nil, "geen rekenaanwijzing bij een datum")
    check(Rekenen.aanwijzing("Hoe gaat het?") == nil, "geen rekenaanwijzing zonder getal")
    check(MeloRegels.instructiesApp.contains("kort en vriendelijk") || MeloRegels.instructiesApp.contains("briefly and kindly"), "toon bij een groet in de instructies")
    print("\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
