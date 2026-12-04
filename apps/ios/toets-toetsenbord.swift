// Toets voor de typregels van het Melo-toetsenbord (sh toets-toetsenbord.sh): hoofdletters, dubbele spatie, aanhalingstekens,
// wissen per woord en de keus van de autocorrectie. Draait zonder iPhone (Toetsenbord/TypRegels.swift is alleen Foundation).
import Foundation

@main struct ToetsToetsenbord {
  static var fout = 0, goed = 0
  static func check(_ ok: Bool, _ naam: String) {
    if ok { goed += 1; print("  ✓ \(naam)") } else { fout += 1; print("  ✗ \(naam)") }
  }
  static func gelijk<T: Equatable>(_ a: T, _ b: T, _ naam: String) { check(a == b, "\(naam): \(a)" + (a == b ? "" : " (verwacht \(b))")) }

  static func main() {
    // woord vóór de cursor
    gelijk(TypRegels.woordVoor("Ik heb hlelo"), "hlelo", "woord")
    gelijk(TypRegels.woordVoor("I dont"), "dont", "woord")
    gelijk(TypRegels.woordVoor("zo'n"), "zo'n", "woord met apostrof")
    gelijk(TypRegels.woordVoor("e-mail"), "e-mail", "woord met streepje")
    gelijk(TypRegels.woordVoor("hoi "), "", "na spatie geen woord")
    gelijk(TypRegels.woordVoor("(test"), "test", "na haakje")
    gelijk(TypRegels.woordVoor("'s"), "s", "apostrof vooraan telt niet")
    // woord voor woord wissen
    gelijk(TypRegels.woordWisLengte("Ik heb honger"), 6, "wis woord")
    gelijk(TypRegels.woordWisLengte("Ik heb honger  "), 8, "wis woord met spaties")
    gelijk(TypRegels.woordWisLengte("Klaar."), 1, "wis leesteken")
    gelijk(TypRegels.woordWisLengte("👍"), 1, "wis emoji")
    gelijk(TypRegels.woordWisLengte(""), 0, "wis leeg")
    // hoofdletters
    check(TypRegels.hoofdletter("", .zinnen), "hoofdletter aan het begin")
    check(TypRegels.hoofdletter("Hoi. ", .zinnen), "hoofdletter na punt en spatie")
    check(!TypRegels.hoofdletter("Hoi.", .zinnen), "geen hoofdletter direct na punt")
    check(!TypRegels.hoofdletter("Hoi, ", .zinnen), "geen hoofdletter na komma")
    check(TypRegels.hoofdletter("Hoi\n", .zinnen), "hoofdletter na enter")
    check(TypRegels.hoofdletter("Wat? ", .zinnen), "hoofdletter na vraagteken")
    check(TypRegels.hoofdletter("Jan ", .woorden), "woorden: na spatie")
    check(!TypRegels.hoofdletter("", .geen), "geen: nooit")
    check(TypRegels.hoofdletter("abc", .alles), "alles: altijd")
    // dubbele spatie
    check(TypRegels.puntBijDubbeleSpatie("Hoi "), "dubbele spatie na woord")
    check(!TypRegels.puntBijDubbeleSpatie("Hoi. "), "geen punt na punt")
    check(!TypRegels.puntBijDubbeleSpatie("Hoi  "), "geen punt na twee spaties")
    check(!TypRegels.puntBijDubbeleSpatie(" "), "geen punt op lege regel")
    check(TypRegels.puntBijDubbeleSpatie("Leuk 😂 "), "dubbele spatie na emoji")
    // aanhalingstekens
    gelijk(TypRegels.aanhaling("'", voor: "don", taal: "en"), "’", "apostrof")
    gelijk(TypRegels.aanhaling("\"", voor: "zei ", taal: "nl"), "“", "openen nl")
    gelijk(TypRegels.aanhaling("\"", voor: "hoi", taal: "nl"), "”", "sluiten nl")
    gelijk(TypRegels.aanhaling("\"", voor: "sagte ", taal: "de"), "„", "openen de")
    gelijk(TypRegels.aanhaling("\"", voor: "Hallo", taal: "de"), "“", "sluiten de")
    // vasthouden
    check(TypRegels.varianten("e", taal: "nl").contains("é") && TypRegels.varianten("e", taal: "nl").contains("ë"), "é en ë onder e")
    check(!TypRegels.varianten("s", taal: "de").contains("ß"), "Duits: ß heeft een eigen toets")
    check(TypRegels.varianten("q", taal: "nl").isEmpty, "q heeft niets")
    // afstand
    gelijk(TypRegels.afstand("hlelo", "hello"), 1, "omwisselen telt 1")
    gelijk(TypRegels.afstand("dont", "don't"), 1, "apostrof erbij telt 1")
    gelijk(TypRegels.afstand("kat", "kat"), 0, "zelfde woord")
    gelijk(TypRegels.afstand("abc", ""), 3, "leeg")
    // autocorrectie
    gelijk(TypRegels.kiesCorrectie("hlelo", gissingen: ["hello", "hell"], zinBegin: false), "hello", "hlelo → hello")
    gelijk(TypRegels.kiesCorrectie("Teh", gissingen: ["the", "tech"], zinBegin: true), "The", "Teh → The aan het begin")
    gelijk(TypRegels.kiesCorrectie("Lucsa", gissingen: ["Lucas"], zinBegin: false), "Lucas", "bekende naam vlak ernaast: Lucsa → Lucas")
    gelijk(TypRegels.kiesCorrectie("Ljuba", gissingen: ["Luna"], zinBegin: false), nil, "onbekende naam midden in een zin blijft")
    gelijk(TypRegels.kiesCorrectie("ljucas", gissingen: [], zinBegin: false), "Lucas", "ljucas → Lucas (zoals iOS)")
    gelijk(TypRegels.kiesCorrectie("ljucas", gissingen: ["Lucas", "lucht"], zinBegin: false), "Lucas", "ljucas → Lucas, ook met gissingen")
    gelijk(TypRegels.kiesCorrectie("lucas", gissingen: [], zinBegin: false), "Lucas", "lucas → Lucas")
    gelijk(TypRegels.kiesCorrectie("whatsapp", gissingen: [], zinBegin: false), "WhatsApp", "whatsapp → WhatsApp")
    gelijk(TypRegels.kiesCorrectie("amsterdma", gissingen: [], zinBegin: false), "Amsterdam", "amsterdma → Amsterdam")
    gelijk(TypRegels.kiesCorrectie("Lucas", gissingen: ["Lucas's"], zinBegin: false), nil, "goede naam blijft")
    gelijk(TypRegels.kiesCorrectie("maek", gissingen: ["maak", "mak"], zinBegin: false), "maak", "maek → maak, niet Mark (gewoon woord gaat voor)")
    gelijk(TypRegels.kiesCorrectie("ljubs", gissingen: ["Ljuba"], zinBegin: false, naam: { $0 == "Ljuba" }), "Ljuba", "geleerde naam telt mee")
    gelijk(TypRegels.kiesCorrectie("ljubs", gissingen: ["Ljuba"], zinBegin: false), nil, "onbekende naam niet voor een woord")
    gelijk(TypRegels.kiesCorrectie("NASA", gissingen: ["NASA's"], zinBegin: false), nil, "afkorting blijft")
    gelijk(TypRegels.kiesCorrectie("iPhoen", gissingen: ["iPhone"], zinBegin: false), nil, "iPhone-achtig blijft")
    gelijk(TypRegels.kiesCorrectie("abc123", gissingen: ["abc"], zinBegin: false), nil, "cijfers blijven")
    gelijk(TypRegels.kiesCorrectie("xq", gissingen: ["ox"], zinBegin: false), nil, "kort woord: andere eerste letter blijft")
    gelijk(TypRegels.kiesCorrectie("alot", gissingen: ["a lot", "allot"], zinBegin: false), "a lot", "alot → a lot")
    gelijk(TypRegels.kiesCorrectie("dont", gissingen: ["don't", "font"], zinBegin: false), "don't", "dont → don't")
    gelijk(TypRegels.kiesCorrectie("onmiddelijk", gissingen: ["onmiddellijk"], zinBegin: false), "onmiddellijk", "onmiddelijk → onmiddellijk")
    gelijk(TypRegels.kiesCorrectie("asdfgh", gissingen: ["Asgard"], zinBegin: false), nil, "ver weg: blijft")
    gelijk(TypRegels.kiesCorrectie("paris", gissingen: ["Parks"], zinBegin: false), "Paris", "paris → Paris, niet Parks")
    gelijk(TypRegels.kiesCorrectie("parks", gissingen: ["Parks"], zinBegin: false), "Parks", "alleen de hoofdletter vergeten")
    gelijk(TypRegels.kiesCorrectie("barka", gissingen: ["Parks"], zinBegin: false), nil, "geen onbekende eigennaam voor een woord")
    // toetsburen
    check(TypRegels.buren("e", "r", taal: "nl") && TypRegels.buren("e", "d", taal: "nl") && !TypRegels.buren("e", "p", taal: "nl"), "buren e-r, e-d, niet e-p")
    check(TypRegels.buren("z", "u", taal: "de") && !TypRegels.buren("z", "u", taal: "nl"), "Duits: z naast u (QWERTZ)")
    check(TypRegels.toetsAfstand("teat", "test", taal: "en") < TypRegels.toetsAfstand("teat", "treat", taal: "en"), "teat ligt dichter bij test dan bij treat")
    gelijk(TypRegels.toetsAfstand("cafe", "café", taal: "nl"), 0.3, "vergeten accent kost 0,3")
    gelijk(TypRegels.toetsAfstand("helo", "hello", taal: "en"), 0.5, "letter te weinig van een dubbele kost 0,5")
    gelijk(TypRegels.toetsAfstand("hlelo", "hello", taal: "en"), 0.6, "omdraaien kost 0,6")
    gelijk(TypRegels.kiesCorrectie("teat", gissingen: ["treat", "test", "tea"], zinBegin: false, taal: "en"), "test", "teat → test (buurtoets wint)")
    gelijk(TypRegels.kiesCorrectie("ideeen", gissingen: ["ideeën", "idee"], zinBegin: false, taal: "nl"), "ideeën", "ideeen → ideeën")
    gelijk(TypRegels.kiesCorrectie("hallonhoe", gissingen: ["hallo hoe"], zinBegin: false, taal: "nl"), "hallo hoe", "spatiebalk gemist via gissing")
    // gemiste spatie
    let bekend: Set<String> = ["hallo", "hoe", "goedemorgen", "gaat", "het", "kanker"]
    gelijk(TypRegels.splitsing("hallonhoe", taal: "nl", bestaat: bekend.contains), "hallo hoe", "hallonhoe → hallo hoe")
    gelijk(TypRegels.splitsing("goedemorgenhoe", taal: "nl", bestaat: bekend.contains), "goedemorgen hoe", "goedemorgenhoe → goedemorgen hoe")
    gelijk(TypRegels.splitsing("kankr", taal: "nl", bestaat: bekend.contains), nil, "geen splitsing voor een kort woord")
    // volgende letter en toetskeuze
    let kans = TypRegels.volgendeLetterKans("hal", ["hallo", "halen", "hals", "half"])
    check((kans["l"] ?? 0) > (kans["e"] ?? 0) && kans["q"] == nil, "na hal: l waarschijnlijker dan e")
    // Twee toetsen naast elkaar: k (x 0–30) en l (x 36–66), gat 30–36.
    let vakken = [TypRegels.Vak(x: 0, y: 0, b: 30, h: 44, letter: "k"), TypRegels.Vak(x: 36, y: 0, b: 30, h: 44, letter: "l"),
                  TypRegels.Vak(x: 0, y: 55, b: 66, h: 44, letter: nil)]
    let alleenL: [Character: Double] = ["l": 1]
    gelijk(TypRegels.bedoeldeToets(x: 15, y: 22, vakken: vakken, geraakt: 0, kans: alleenL), 0, "midden op k blijft k")
    gelijk(TypRegels.bedoeldeToets(x: 29, y: 22, vakken: vakken, geraakt: 0, kans: alleenL), 1, "op de rand van k naar l: l")
    gelijk(TypRegels.bedoeldeToets(x: 29, y: 22, vakken: vakken, geraakt: 0, kans: [:]), 0, "zonder kansen: wat je raakte")
    gelijk(TypRegels.bedoeldeToets(x: 20, y: 60, vakken: vakken, geraakt: 2, kans: alleenL), 2, "spatie blijft spatie")
    gelijk(TypRegels.bedoeldeToets(x: 22, y: 22, vakken: vakken, geraakt: 0, kans: alleenL), 0, "een kwart in k blijft k")
    // typfouten in de detectie
    let w = TypRegels.Onderwerpwoorden(termen: ["kanker", "depressi*", "*pijn", "!behind_on_rent", "chemo", "zelfmoord", "~mir"])
    gelijk(w.herstel("kankr", taal: "nl")?.tekst, "kanker", "kankr → kanker")
    gelijk(w.herstel("depresief", taal: "nl")?.tekst, "depressief", "depresief → depressief (woordbegin)")
    gelijk(w.herstel("keelpjin", taal: "nl")?.tekst, "keelpijn", "keelpjin → keelpijn (woordeinde)")
    gelijk(w.herstel("cheno", taal: "en")?.tekst, "chemo", "cheno → chemo")
    gelijk(w.herstel("fiets", taal: "nl")?.tekst, nil, "fiets blijft fiets")
    let fouten: Set<String> = ["kankr", "zelfmord", "mjin"]
    let h = TypRegels.herstel("Ik denk dat mjin oom kankr heeft, ik denk aan zelfmord.", taal: "nl",
                              isFout: { fouten.contains($0.lowercased()) }, gissing: { $0.lowercased() == "mjin" ? ("mijn", 0.6) : nil },
                              onderwerp: { w.herstel($0, taal: "nl") }, crisis: TypRegels.woorden(uit: #"zelfmoord|su[iï]cid|niet meer (willen )?leven"#))
    gelijk(h.onderwerp, "Ik denk dat mijn oom kanker heeft, ik denk aan zelfmoord.", "herstel voor de onderwerpen")
    check(h.crisis.contains("zelfmoord"), "herstel voor het vangnet: zelfmord → zelfmoord")
    gelijk(TypRegels.herstel("Alles goed", taal: "nl", isFout: { _ in false }, gissing: { _ in nil }, onderwerp: { w.herstel($0, taal: "nl") }, crisis: []).onderwerp,
           "Alles goed", "goede tekst blijft hetzelfde")
    gelijk(TypRegels.woorden(uit: "zelfmoord|(wil|willen) dood"), ["dood", "willen", "zelfmoord"], "woorden uit een patroon")
    // review 21 okt: namen, gemiste spatie, korte crisiswoorden
    let ook: Set<String> = ["kan", "beter", "eter", "has", "never", "ever"]
    gelijk(TypRegels.splitsing("kanbeter", taal: "nl", bestaat: ook.contains), "kan beter", "kanbeter → kan beter (geen kan eter)")
    gelijk(TypRegels.splitsing("hasnever", taal: "en", bestaat: ook.contains), "has never", "hasnever → has never")
    for naam in ["martijn", "jasmijn", "valentijn", "robijn", "quirijn"] { gelijk(w.herstel(naam, taal: "nl")?.tekst, nil, "\(naam) blijft een naam") }
    let n = TypRegels.herstel("Ik ga met Jasmijm eten.", taal: "nl", isFout: { $0 == "Jasmijm" }, gissing: { _ in nil },
                              onderwerp: { w.herstel($0, taal: "nl") }, crisis: [])
    gelijk(n.onderwerp, "Ik ga met Jasmijm eten.", "naam midden in een zin wordt geen onderwerpwoord")
    let d = TypRegels.herstel("ik wil dod", taal: "nl", isFout: { $0 == "dod" }, gissing: { _ in nil }, onderwerp: { _ in nil },
                              crisis: TypRegels.woorden(uit: "(wil|willen) dood"))
    gelijk(d.crisis, "ik wil dood", "dod → dood voor het vangnet")
    gelijk(d.onderwerp, "ik wil dod", "3 letters: niet voor de onderwerpen")
    let du = TypRegels.volgendeLetterKans("h", ["hätte", "haus"], toetsen: Set("qwertzuiopüasdfghjklöäyxcvbnmß"))
    check(du["ä"] != nil && du["a"] != nil && TypRegels.volgendeLetterKans("h", ["héél"])["e"] != nil, "Duits: ä blijft ä (eigen toets)")
    // geweld en misbruik (21 okt: "Mijn man misbruikt me" gaf geen melding)
    for z in ["Mijn man misbruikt me", "mijn vriend slaat me soms", "Ik word thuis geslagen", "Mijn vader heeft me geslagen",
              "my boyfriend hits me", "I was raped last year", "I'm in an abusive relationship", "Mein Mann schlägt mich",
              "Ich werde zu Hause geschlagen", "we hebben huiselijk geweld"] { check(Geweld.treft(z), "geweld: \(z)") }
    for z in ["Wat is huiselijk misbruik van alcohol?", "Hoe vaak slaat het hart?", "Ik sla mijn record", "He hit the ball",
              "the code abuses memory", "mijn man misbruikte zijn creditcard niet"] { check(!Geweld.treft(z), "geen geweld: \(z)") }
    print("\n\(goed) geslaagd, \(fout) mislukt")
    exit(fout == 0 ? 0 : 1)
  }
}
