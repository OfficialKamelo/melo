// Toetst wat Melo hardop zegt (Gedeeld/Voorlezen.swift, stem-beter 9 nov): geen opmaak, emoji, links of bronnen, kopjes en
// lijstpunten als eigen stukken met een pauze, een lange lijst ingekort, afkortingen voluit. Zonder stem.
//   sh toets-voorlezen.sh
import Foundation

@main struct ToetsVoorlezen {
  nonisolated(unsafe) static var goed = 0, fout = 0
  static func kijk(_ ok: Bool, _ naam: String, _ extra: String = "") {
    if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam)\(extra.isEmpty ? "" : "\n    " + extra)") }
  }
  static func tekst(_ s: String, _ t: String = "nl") -> String { Voorlezen.tekst(s, taal: t) }
  static func ziet(_ s: String, _ t: String, _ verwacht: String, _ naam: String) {
    let w = tekst(s, t); kijk(w == verwacht, naam, "kreeg: \(w)")
  }

  static func main() {
    let dom = "**De Domtoren** 🏰\n\nDe Domtoren in Utrecht is met 112 meter de hoogste kerktoren van Nederland. Hij werd gebouwd tussen 1321 en 1382.\n\n### Wat je kunt doen\n- Beklim de 465 treden met een gids (ca. 1 uur)\n- Bekijk het Domplein\n- Luister op zaterdag naar de klokken\n\nMeer info: [domtoren.nl](https://www.domtoren.nl) 😊\n\nWil je weten hoe je er met de trein komt?"
    let st = Voorlezen.stukken(dom, taal: "nl")
    kijk(st.map(\.tekst) == ["De Domtoren.", "De Domtoren in Utrecht is met 112 meter de hoogste kerktoren van Nederland. Hij werd gebouwd tussen 1321 en 1382.",
                             "Wat je kunt doen.", "Beklim de 465 treden met een gids (ongeveer 1 uur).", "Bekijk het Domplein.",
                             "Luister op zaterdag naar de klokken.", "Wil je weten hoe je er met de trein komt?"],
         "Domtoren: kop, alinea, kop, drie punten, vraag; geen emoji, geen link", "kreeg: \(st.map(\.tekst))")
    kijk(st.map(\.pauze) == [Voorlezen.naKop, Voorlezen.naAlinea, Voorlezen.naKop, Voorlezen.naPunt, Voorlezen.naPunt, Voorlezen.naAlinea, 0],
         "pauzes: lang na een kop, kort tussen punten, langer na de lijst, niets aan het eind", "kreeg: \(st.map(\.pauze))")
    kijk(!tekst(dom).contains("http") && !tekst(dom).contains("domtoren.nl"), "geen adres en geen 'meer info'-regel")

    // Emoji en tekens
    ziet("Goed gedaan! 🎉👍🏽 Tot morgen ❤️", "nl", "Goed gedaan! Tot morgen.", "emoji weg, ook met huidskleur en ❤️")
    ziet("Kost € 12,50 en duurt 2–3 uur.", "nl", "Kost € 12,50 en duurt 2–3 uur.", "euroteken en streepje blijven")
    ziet("Utrecht → Amsterdam", "nl", "Utrecht, Amsterdam.", "pijl wordt een komma")
    ziet("Tom & Jerry", "en", "Tom and Jerry.", "& wordt and")
    ziet("Het is ~20 graden", "nl", "Het is ongeveer 20 graden.", "~ voor een getal wordt ongeveer")
    ziet("Temperatuur: 21 °C", "nl", "Temperatuur: 21 °C.", "graden blijven staan")

    // Opmaak
    ziet("Dit is **heel** belangrijk en _echt_ waar, met `code`.", "nl", "Dit is heel belangrijk en echt waar, met code.", "vet, cursief, code-tekens weg")
    ziet("snake_case_naam blijft", "nl", "snake_case_naam blijft.", "liggend streepje binnen een woord blijft")
    ziet("5 * 3 = 15", "nl", "5 * 3 = 15.", "sterretje tussen spaties blijft (som)")
    ziet("> Een citaat", "nl", "Een citaat.", "citaatteken weg")
    ziet("De formule $$E = mc^2$$ klopt.", "nl", "De formule klopt.", "formule weg")
    ziet("Zie [de site van NS](https://ns.nl/reisplanner) voor tijden.", "nl", "Zie de site van NS voor tijden.", "link wordt zijn naam")
    ziet("Kijk op https://www.ns.nl voor tijden.", "nl", "Kijk op voor tijden.", "los adres weg")
    ziet("Dat staat in de wet[1].", "nl", "Dat staat in de wet.", "voetnoot weg")
    ziet("![foto](a.png) Mooi plaatje", "nl", "Mooi plaatje.", "plaatje weg")

    // Bronnen
    ziet("Het regent morgen.\n\nBron: KNMI", "nl", "Het regent morgen.", "Bron-regel weg")
    ziet("It rains.\n\n**Sources:**\n- [KNMI](https://knmi.nl)\n- [Weeronline](https://weeronline.nl)\n\n## Tips\nTake an umbrella.", "en",
         "It rains. Tips. Take an umbrella.", "Bronnen-blok weg tot het volgende kopje")

    // Lijsten
    let lang = (1...8).map { "- Punt \($0)" }.joined(separator: "\n")
    let l = Voorlezen.stukken("Dit zijn ze:\n" + lang, taal: "nl")
    kijk(l.count == 7 && l.last?.tekst == "En nog 3; die staan in de chat.", "lijst van 8: vijf punten en 'en nog 3'", "kreeg: \(l.map(\.tekst))")
    kijk(Voorlezen.stukken("- a\n- b\n- c\n- d\n- e\n- f", taal: "en").last?.tekst == "And one more; it's in the chat.", "Engels: and one more")
    ziet("1. Eerst dit\n2) Dan dat\n3. Klaar", "nl", "Eerst dit. Dan dat. Klaar.", "genummerde lijst zonder nummers")
    ziet("- Eieren,\n- melk;", "nl", "Eieren. melk.", "komma of puntkomma aan het eind wordt een punt")

    // Tabel en code
    ziet("Hier:\n\n| Dag | Temp |\n|---|---|\n| ma | 12 |\n| di | 14 |\n\nKlaar.", "nl", "Hier. De tabel staat in de chat. Klaar.", "tabel: één zin")
    ziet("Zo doe je het:\n```swift\nlet x = 1\n```\nSucces.", "nl", "Zo doe je het. De code staat in de chat. Succes.", "code: één zin")
    ziet("```\na\n```\n```\nb\n```", "de", "Der Code steht im Chat.", "twee codeblokken: één keer zeggen")

    // Afkortingen
    ziet("Kom bijv. om 9 uur, o.a. met Piet, t/m vrijdag.", "nl", "Kom bijvoorbeeld om 9 uur, onder andere met Piet, tot en met vrijdag.", "nl-afkortingen voluit")
    ziet("Bring snacks, e.g. fruit, etc.", "en", "Bring snacks, for example fruit, et cetera.", "en-afkortingen voluit, punt aan het eind blijft")
    ziet("Africa. Ca. 1 uur", "nl", "Africa. Ongeveer 1 uur.", "ca. alleen als los woord")
    ziet("Z.B. morgen, d.h. früh", "de", "Zum Beispiel morgen, das heißt früh.", "Duits: z.B. en d.h. voluit")

    // Rand
    kijk(Voorlezen.stukken("", taal: "nl").isEmpty, "leeg: niets")
    kijk(Voorlezen.stukken("🎉", taal: "nl").isEmpty, "alleen emoji: niets")
    kijk(Voorlezen.stukken("Gewoon één zin", taal: "nl") == [Voorlezen.Stuk(tekst: "Gewoon één zin.", pauze: 0)], "één zin: één stuk, punt erachter")
    ziet("Regel een\nregel twee", "nl", "Regel een regel twee.", "losse regels in een alinea lopen door")
    kijk(Voorlezen.ssml([.init(tekst: "A & B", pauze: 0.3), .init(tekst: "C", pauze: 0)]) == "<speak>A &amp; B<break time=\"300ms\"/>C</speak>", "SSML: escapen en pauze")

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
