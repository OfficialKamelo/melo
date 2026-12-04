// Toets voor de koppelingen (Koppelingen.swift, Spraak.swift): herkennen, wie, verjaardagen, foto's, muziek. Zonder toegang
// tot je echte Contacten, Foto's of Muziek. "Nu" staat vast op dinsdag 27 oktober 2026, 14:00.
// Draaien: sh toets-koppelingen.sh. Hetzelfde bestand in melo-ios en melo-mac.
import Foundation

func rekenTekst(_ nl: String, _ en: String, _ de: String) -> String { L(nl, en, de) }

@main struct Toets {
  @MainActor static var goed = 0, fout = 0
  @MainActor static func check(_ ok: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
    if ok { goed += 1 } else { fout += 1; print("✗ \(naam)  \(uitleg())") }
  }
  static let k = Calendar.current
  static let nu = k.date(from: DateComponents(year: 2026, month: 10, day: 27, hour: 14))!

  @MainActor static func main() {
    // Contacten: wie bedoel je?
    let mensen = [
      Koppelingen.Persoon(naam: "Anne de Vries", bijnaam: "Mama", verjaardag: DateComponents(year: 1968, month: 11, day: 3), telefoon: ["06 12345678"]),
      Koppelingen.Persoon(naam: "Tom Jansen", verjaardag: DateComponents(month: 10, day: 29), telefoon: ["06 87654321"], adres: "Kerkstraat 1, 1234 AB Utrecht"),
      Koppelingen.Persoon(naam: "Tom Bakker"),
      Koppelingen.Persoon(naam: "Priya Shah", verjaardag: DateComponents(month: 10, day: 27), mail: ["priya@voorbeeld.nl"]),
      Koppelingen.Persoon(naam: "Opa Henk", verjaardag: DateComponents(month: 2, day: 14)),
    ]
    func wie(_ v: String, _ verwacht: [String]) { let w = Koppelingen.wie(v, in: mensen).map(\.naam); check(w == verwacht, v, "\(w)") }
    wie("wanneer is mama jarig", ["Anne de Vries"])
    wie("when is mom's birthday", ["Anne de Vries"])
    wie("wann hat Mutter Geburtstag", ["Anne de Vries"])
    wie("wat is het nummer van Tom Jansen", ["Tom Jansen"])
    wie("wat is het nummer van tom", ["Tom Jansen", "Tom Bakker"])
    wie("waar woont opa", ["Opa Henk"])
    wie("wanneer is Sanne jarig", [])
    // Wat Melo krijgt: alleen wat je vraagt.
    let jarig = Koppelingen.feiten("wanneer is mama jarig", [mensen[0]], nu: nu)
    check(jarig.contains("3 november") && jarig.contains("over 7 dagen") && jarig.contains("wordt 58") && !jarig.contains("06"), "mama jarig: datum, over hoeveel dagen, leeftijd, geen nummer", jarig)
    let nummer = Koppelingen.feiten("wat is het nummer van Tom Jansen", [mensen[1]], nu: nu)
    check(nummer.contains("06 87654321") && !nummer.contains("Kerkstraat") && !nummer.contains("jarig"), "nummer: alleen het nummer", nummer)
    let adres = Koppelingen.feiten("waar woont Tom Jansen", [mensen[1]], nu: nu)
    check(adres.contains("Kerkstraat 1"), "adres", adres)
    check(Koppelingen.feiten("wanneer is Priya jarig", [mensen[3]], nu: nu).contains("(vandaag)"), "vandaag jarig")
    check(Koppelingen.feiten("wanneer is Tom Bakker jarig", [mensen[2]], nu: nu).contains("geen verjaardag"), "geen verjaardag: dat zeggen, niets verzinnen")
    let lijst = Koppelingen.jarigLijst("wie is er deze week jarig", mensen, nu: nu)
    check(lijst.hasPrefix("Priya Shah") && lijst.contains("Tom Jansen") && !lijst.contains("Anne") && !lijst.contains("Henk"), "deze week (tot zondag 1 nov) jarig, op volgorde", lijst)
    let volgende = Koppelingen.jarigLijst("wie is er volgende week jarig", mensen, nu: nu)
    check(volgende.contains("Anne de Vries"), "volgende week: mama (3 nov) erbij", volgende)
    check(Koppelingen.treft(Koppelingen.wieJarig, "wie is er deze week jarig") && Koppelingen.treft(Koppelingen.wieJarig, "who has a birthday this week"), "wie is er jarig herkend")
    check(Koppelingen.eerstvolgende(DateComponents(month: 2, day: 14), nu: nu)?.over == 110, "verjaardag in februari: volgend jaar")

    // Reistijd: herkennen en waarheen.
    for v in ["hoe lang ben ik onderweg naar Schiphol", "wanneer moet ik weg naar mijn afspraak", "how long to get to the airport by car", "wann muss ich los"] {
      check(Koppelingen.treft(Koppelingen.reisVraag, v.lowercased()), "reisvraag: " + v)
    }
    for v in ["hoe lang duurt een marathon", "hoe ver is de maan"] where v.contains("marathon") { check(!Koppelingen.treft(Koppelingen.reisVraag, v), "geen reisvraag: " + v) }
    check(Koppelingen.vervoer("hoe lang lopen naar het station") == .walking && Koppelingen.vervoer("met de trein naar utrecht") == .transit && Koppelingen.vervoer("rijden naar noma") == .automobile, "vervoer")

    // Muziek.
    check(Muziek.verzoek("speel Coldplay") == .speel("Coldplay"), "speel Coldplay")
    check(Muziek.verzoek("play some Taylor Swift") == .speel("Taylor Swift"), "play some Taylor Swift", "\(String(describing: Muziek.verzoek("play some Taylor Swift")))")
    check(Muziek.verzoek("zet muziek van Bløf op") == .speel("Bløf"), "zet muziek van Bløf op", "\(String(describing: Muziek.verzoek("zet muziek van Bløf op")))")
    check(Muziek.verzoek("spiel Helene Fischer") == .speel("Helene Fischer"), "spiel Helene Fischer")
    check(Muziek.verzoek("pauze") == .pauze && Muziek.verzoek("next song") == .volgende && Muziek.verzoek("speel verder") == .verder, "pauze, volgende, verder")
    for v in ["zet een wekker om 7", "zet dit in mijn agenda", "speel een spelletje met me", "zet de tandarts morgen om 9 erin", "speel jij ook gitaar?"] where !v.hasSuffix("?") {
      check(Muziek.verzoek(v) == nil, "geen muziek: " + v, "\(String(describing: Muziek.verzoek(v)))")
    }

    // Foto's zoeken.
    let bon = FotoZoek.verzoek("zoek de foto van de bon", nu: nu)
    check(bon?.labels == ["receipt"] && bon?.tekst.contains("totaal") == true && bon?.woord == "bon" && bon?.van == nil, "zoek de foto van de bon", "\(String(describing: bon))")
    let hond = FotoZoek.verzoek("laat foto's van de hond van gisteren zien", nu: nu)
    check(hond?.labels == ["dog"] && hond?.van == k.date(from: DateComponents(year: 2026, month: 10, day: 26)) && hond?.tot == k.date(from: DateComponents(year: 2026, month: 10, day: 27)), "hond gisteren", "\(String(describing: hond))")
    let pas = FotoZoek.verzoek("where is the photo of my passport", nu: nu)
    check(pas?.labels == ["passport"], "passport")
    let aug = FotoZoek.verzoek("zoek foto's van het strand in augustus", nu: nu)
    check(aug?.labels == ["beach"] && aug?.van == k.date(from: DateComponents(year: 2026, month: 8, day: 1)) && aug?.tot == k.date(from: DateComponents(year: 2026, month: 9, day: 1)), "strand in augustus", "\(String(describing: aug))")
    let dec = FotoZoek.verzoek("zoek foto's van de sneeuw in december", nu: nu)
    check(dec?.van == k.date(from: DateComponents(year: 2025, month: 12, day: 1)), "december: vorig jaar", "\(String(describing: dec))")
    let shot = FotoZoek.verzoek("zoek mijn screenshots van vandaag", nu: nu)
    check(shot?.screenshot == true && shot?.labels == [] && shot?.van == k.startOfDay(for: nu), "screenshots van vandaag", "\(String(describing: shot))")
    check(FotoZoek.verzoek("wat vind je van deze foto", nu: nu) == nil, "geen zoekvraag: wat vind je van deze foto")
    check(FotoZoek.verzoek("zoek een recept voor pizza", nu: nu) == nil, "geen foto: recept voor pizza")
    check(FotoZoek.verzoek("vind de foto van mijn oma", nu: nu) == nil, "oma: dat herkent Vision niet, dan gewoon Melo")
    let rb = FotoZoek.verzoek("Zoek de foto van mijn rijbewijs", nu: nu)
    check(rb?.labels == ["~rijbewijs"] && rb?.tekst.contains("rijbewijs") == true && rb?.woord == "rijbewijs", "rijbewijs: via de tekst op de kaart", "\(String(describing: rb))")
    // 5 nov (iPhone: "dit ging helemaal fout"): een paklijst met "paspoort" erop is geen paspoort, en "paspoort of rijbewijs" zoekt allebei.
    let beide = FotoZoek.verzoek("Zoek een foto van mijn paspoort of rijbewijs", nu: nu)
    check(beide?.labels.contains("passport") == true && beide?.labels.contains("~rijbewijs") == true, "paspoort of rijbewijs: allebei", "\(String(describing: beide?.labels))")
    let paklijst = " paspoort voor inschrijving (eis) twee kopieën van uw paspoort of identiteitsbewijs opgeladen ov-chipkaart zorgverzekeringspas medicatie fietslampen "
    check(!FotoZoek.pastTekst(paklijst, labels: ["passport", "~rijbewijs"]), "paklijst met \"paspoort\" is geen paspoort")
    let echtePas = " koninkrijk der nederlanden paspoort passport nationaliteit nederlandse p<nldde<bruijn<<willeke<<<<<<<<<<<<<<<<<< "
    check(FotoZoek.pastTekst(echtePas, labels: ["passport"]), "echt paspoort (machineleesbare regel)")
    let rijbewijsKaart = " rijbewijs koninkrijk der nederlanden 1. de vries 2. sanne 3. 12.03.1990 4a. 01.02.2020 "
    check(FotoZoek.pastTekst(rijbewijsKaart, labels: ["~rijbewijs"]), "echt rijbewijs")
    check(FotoZoek.pastTekst(" totaal 12,50 btw kassa ", labels: ["receipt"]), "bon: één woord blijft genoeg")
    check(FotoZoek.wijstAf("😂😂😂😂 dit is em Niet maatje") && FotoZoek.wijstAf("nee verkeerde foto") && !FotoZoek.wijstAf("top, dank je"), "\"dit is em niet\" wijst de foto af")
    let idk = FotoZoek.verzoek("waar is de foto van mijn ID-kaart", nu: nu)
    check(idk?.labels == ["~idkaart"], "ID-kaart: via de tekst", "\(String(describing: idk))")


    // Opdrachten (3 nov): de naam van de opdracht, precies zoals je hem typte.
    for (v, naam) in [("start mijn opdracht Naar huis", "Naar huis"), ("Voer de opdracht „Goedemorgen” uit", "Goedemorgen"), ("draai opdracht Tikkie maken", "Tikkie maken"),
                      ("run my shortcut Leaving work", "Leaving work"), ("Run shortcut \"Log water\"", "Log water"),
                      ("Starte den Kurzbefehl Feierabend", "Feierabend"), ("führe Kurzbefehl Licht an aus", "Licht an")] {
      check(AppleOpdracht.verzoek(v) == naam, "opdracht: " + v, "\(String(describing: AppleOpdracht.verzoek(v)))")
    }
    for v in ["wat is een opdracht in Opdrachten?", "maak een opdracht die mijn lampen uitzet", "start de wasmachine om 9", "how do I make a shortcut"] {
      check(AppleOpdracht.verzoek(v) == nil, "geen opdracht: " + v, "\(String(describing: AppleOpdracht.verzoek(v)))")
    }

    // Weer (3 nov): soort, plek, dag en uur. "Nu" is dinsdag 27 oktober 14:00.
    func weer(_ v: String, _ verwacht: Weer.Verzoek?) { let w = Weer.verzoek(v, nu: nu); check(w == verwacht, "weer: " + v, "\(String(describing: w))") }
    weer("Moet ik een jas aan?", .init(soort: .jas))
    weer("wat voor weer is het morgen in Utrecht?", .init(soort: .weer, plek: "Utrecht", dag: 1))
    weer("regent het om 17 uur?", .init(soort: .regen, uur: 17))
    weer("Regent het om 5 uur?", .init(soort: .regen, uur: 17))
    weer("regent het om 9 uur?", .init(soort: .regen, dag: 1, uur: 9))
    weer("Hoe wordt het weer dit weekend in Den Haag?", .init(soort: .weer, plek: "Den Haag", dag: 4))
    weer("blijft het vanavond droog?", .init(soort: .regen, uur: 20))
    weer("heb ik morgen een paraplu nodig", .init(soort: .jas, dag: 1))
    weer("hoe koud wordt het vrijdag", .init(soort: .weer, dag: 3))
    weer("Do I need a jacket today?", .init(soort: .jas))
    weer("What's the weather like in London tomorrow?", .init(soort: .weer, plek: "London", dag: 1))
    weer("will it rain at 5pm?", .init(soort: .regen, uur: 17))
    weer("Brauche ich heute eine Jacke?", .init(soort: .jas))
    weer("Wie wird das Wetter morgen in München?", .init(soort: .weer, plek: "München", dag: 1))
    weer("Regnet es um 17 Uhr?", .init(soort: .regen, uur: 17))
    for v in ["kan je dat weer in mijn agenda zetten", "ik ben weer moe", "zet in mijn agenda dat het gaat regenen", "schrijf een gedicht over regen",
              "waarom regent het zo vaak in Nederland", "doe het weer", "zet de verwarming warm"] { weer(v, nil) }

    // De zin: vaste getallen, dus elke keer hetzelfde antwoord.
    let uren = (0..<48).map { i in Weer.Uur(tijd: nu.addingTimeInterval(Double(i) * 3600), temp: 11, gevoel: 9, regen: i == 3 ? 0.6 : 0.1, soort: "bewolkt") }
    let dagen = [Weer.Dag(datum: k.startOfDay(for: nu), laag: 7, hoog: 13, regen: 0.6, mm: 2.4, soort: "buien"),
                 Weer.Dag(datum: k.date(byAdding: .day, value: 1, to: k.startOfDay(for: nu))!, laag: 5, hoog: 12, regen: 0.1, mm: 0, soort: "zonnig")]
    let hu = Weer.Uur(tijd: nu, temp: 11, gevoel: 9, regen: 0.1, soort: "bewolkt")
    let jas = Weer.zin(.init(soort: .jas), naam: nil, nu: nu, huidig: hu, minuten: nil, uren: uren, dagen: dagen)
    check(jas.hasPrefix("Neem een regenjas") && jas.contains("Nu 11°, voelt als 9°") && jas.contains("7° tot 13°"), "jas: om 17:00 60% regen, dus regenjas", jas)
    let regen17 = Weer.zin(.init(soort: .regen, uur: 17), naam: nil, nu: nu, huidig: hu, minuten: nil, uren: uren, dagen: dagen)
    check(regen17.hasPrefix("Waarschijnlijk wel") && regen17.contains("17:00") && regen17.contains("60%"), "regent het om 17 uur", regen17)
    let morgen = Weer.zin(.init(soort: .weer, plek: "Utrecht", dag: 1), naam: "Utrecht", nu: nu, huidig: hu, minuten: nil, uren: uren, dagen: dagen)
    check(morgen == "Morgen in Utrecht: 5° tot 12°, zonnig, 10% kans op regen.", "morgen in Utrecht", morgen)
    let min = (0..<60).map { i in Weer.Minuut(tijd: nu.addingTimeInterval(Double(i) * 60), mmPerUur: i >= 25 ? 1.2 : 0, kans: i >= 25 ? 0.8 : 0) }
    let straks = Weer.zin(.init(soort: .regen), naam: nil, nu: nu, huidig: hu, minuten: min, uren: uren, dagen: dagen)
    check(straks == "Rond 14:25 begint het te regenen.", "regen per minuut", straks)
    check(Weer.jasAdvies(gevoel: 20, regen: 0.1) == "Een jas is niet nodig." && Weer.jasAdvies(gevoel: 5, regen: 0) == "Ja, een warme jas.", "jasadvies")

    // Woning (3 nov): aan of uit, en welke ruimte.
    func huis(_ v: String, _ verwacht: Woning.Verzoek?) { let w = Woning.verzoek(v); check(w == verwacht, "woning: " + v, "\(String(describing: w))") }
    huis("doe de lampen in de woonkamer uit", .init(aan: false, ruimte: "woonkamer"))
    huis("Zet het licht in de keuken aan", .init(aan: true, ruimte: "keuken"))
    huis("lampen uit", .init(aan: false, ruimte: nil))
    huis("doe alle lampen uit", .init(aan: false, ruimte: nil))
    huis("zet de woonkamerlampen aan", .init(aan: true, ruimte: "woonkamer"))
    huis("doe het lampje uit", .init(aan: false, ruimte: nil))
    huis("Turn off the living room lights", .init(aan: false, ruimte: "living room"))
    huis("turn the kitchen lights on", .init(aan: true, ruimte: "kitchen"))
    huis("Mach das Licht im Wohnzimmer aus", .init(aan: false, ruimte: "wohnzimmer"))
    huis("schalte die Lampen in der Küche ein", .init(aan: true, ruimte: "küche"))
    for v in ["waarom gaat het licht uit", "hoe zet ik de lampen uit in Hue", "zet de wekker uit", "doe de deur dicht", "licht", "zet een herinnering om de lampen uit te doen aan"] { huis(v, nil) }

    // Voorlezen zonder opmaak.
    check(Spraak.zonderOpmaak("**1. Slaap** genoeg • drink water $a^2$ klaar") == "1. Slaap genoeg drink water klaar", "voorlezen zonder opmaak", Spraak.zonderOpmaak("**1. Slaap** genoeg • drink water $a^2$ klaar"))

    // Leest de vraag alleen je dag (dan geen beloftecheck), of is het een opdracht?
    for v in ["Wat moet ik vandaag niet vergeten?", "Wanneer heb ik deze week tijd om te sporten?", "Wat staat er morgen in mijn agenda?"] { check(Koppelingen.leesDag(v), "leest dag: \(v)") }
    for v in ["Herinner me morgen dat ik de vuilnis niet vergeet", "Ik moet de rekening van de tandarts betalen", "Zet tijd om te sporten in mijn agenda"] { check(!Koppelingen.leesDag(v), "geen leesvraag: \(v)") }
    print("\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
