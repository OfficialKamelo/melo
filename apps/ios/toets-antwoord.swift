// Toetst Gedeeld/Antwoord.swift met de echte AI van Apple op deze Mac: de taal van het bericht, drie opties bij een vraag,
// geen [invulvelden]. Draai: sh toets-antwoord.sh (~30 s).
import Foundation
import NaturalLanguage

@main struct ToetsAntwoord {
  static func main() async {
    let berichten = ["Hey! Kom je zaterdag ook naar de bbq bij Sanne? Neem wel iets te drinken mee 😄",
                     "Hi, can we move our meeting tomorrow to 3pm? Something came up.",
                     "Ik voel me echt rot over hoe het gisteren ging, sorry dat ik zo boos werd.",
                     "Hast du am Wochenende Zeit, mir beim Umzug zu helfen?",
                     // Een lange mail met een aanbod (27 okt): drie opties, niet "I've added a README".
                     "Hi Kamelo, I came across OfficialKamelo/kamelo-open on GitHub. Really nice work. I noticed you have a word list in 82 languages for recognizing personal topics, which is a great feature for privacy. I help developers get projects like this in front of the right people: a clearer README, a short demo, and sharing it in the communities where its users are. If you're thinking about growing it, I'd be glad to help. Good luck with it!"]
    var goed = 0
    for b in berichten {
      let o = (try? await Antwoord.opties(b)) ?? []
      let taal = Antwoord.taal(b).code
      let talen = o.map { Antwoord.taal($0).code }
      let ok = o.count == (Antwoord.isVraag(b) || b.count > 280 ? 3 : 1) && talen.allSatisfy { $0 == taal } && o.allSatisfy { $0.count < 220 && !$0.contains("[") && !$0.hasPrefix("\"") }
      if ok { goed += 1 }
      print((ok ? "✓ " : "✗ ") + String(b.prefix(32)) + "… → " + o.joined(separator: " | "))
    }
    // Wanneer is het een vraag om een reactie (bij een afbeelding)? Zonder model.
    let wel = ["wat zal ik hierop reageren?", "Schrijf een antwoord", "wat moet ik terugsturen", "how should I reply to this", "Was soll ich antworten?", "wat kan ik hierop zeggen"]
    let niet = ["Wat is het antwoord op opgave 4?", "Kun je dit oplossen?", "Wat staat hierop?", "Wanneer is mijn afspraak?", "vat dit samen"]
    for v in wel { let ok = Antwoord.isAntwoordVraag(v); if ok { goed += 1 }; print((ok ? "✓ " : "✗ ") + "reactievraag: " + v) }
    for v in niet { let ok = !Antwoord.isAntwoordVraag(v); if ok { goed += 1 }; print((ok ? "✓ " : "✗ ") + "geen reactievraag: " + v) }
    // Geen lus (10 nov: honderd keer "Ik ben blij dat we dit kunnen doen…"). Zonder model.
    let lus = "Het spijt me ook. Ik ben blij dat we dit kunnen doen, maar ik zou graag weten wat je ervan vindt. " + String(repeating: "Ik ben blij dat we dit kunnen doen, maar ik zou graag weten wat je ervan vindt. ", count: 80)
    let lussen: [(String, String, String)] = [
      ("lus: herhaalde zin eruit", lus, "Het spijt me ook. Ik ben blij dat we dit kunnen doen, maar ik zou graag weten wat je ervan vindt."),
      ("lus: hooguit vier zinnen", "Een. Twee is dit. Drie is dat. Vier is zo. Vijf is te veel.", "Een. Twee is dit. Drie is dat. Vier is zo."),
      ("lus: gewoon antwoord blijft", "Ja, ik kom zaterdag! Ik neem bier mee.", "Ja, ik kom zaterdag! Ik neem bier mee."),
      ("lus: zonder punt aan het eind", "Top, tot morgen", "Top, tot morgen"),
    ]
    for (naam, in_, uit) in lussen { let w = Antwoord.plakklaar(in_); let ok = w == uit; if ok { goed += 1 }; print((ok ? "✓ " : "✗ ") + naam + (ok ? "" : " → «\(w)»")) }
    let totaal = berichten.count + wel.count + niet.count + lussen.count
    print("\n\(goed) goed, \(totaal - goed) fout")
    exit(goed == totaal ? 0 : 1)
  }
}
