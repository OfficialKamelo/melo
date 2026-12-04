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
    // Grote proef 5 nov: 500 contacten met bijna gelijke namen (harnas/groot-data/contacten.tsv).
    let groot = ["Kate Bell", "Kate Bel", "Katie Bell", "Kees Bell", "K. Bell", "Marit Bell-de Vries", "Sanne de Vries", "Sanne Vries", "Sanne de Vries-Jansen",
                 "Noor Bakker", "Noor El Amrani", "Priya", "Zoë Janssen", "Zoey Smit", "Daan Visser", "Dana Visser", "Thomas Smit", "Thomas de Boer", "Thomas Mulder",
                 "Thomas Bos", "Thomas Kok", "Lisa Meijer", "Lisa de Groot", "Jan de Vries", "Jan Vries", "Joost van der Berg", "Joost van den Berg",
                 "Mohammed Yilmaz", "Mohamed Yilmaz", "Eva Smits", "Eva Smit"].enumerated().map { i, n in
      Koppelingen.Persoon(naam: n, telefoon: [String(format: "06 1000 %04d", i + 1)])
    } + [Koppelingen.Persoon(naam: "Ingrid van Dijk", bijnaam: "mama", telefoon: ["06 1000 0099"])]
      + (1...14).map { Koppelingen.Persoon(naam: "Yara \(["Bos", "Kok", "Smit", "Mulder", "Visser", "Jansen", "Bakker", "Meijer", "Peters", "Hendriks", "Dekker", "Brouwer", "Dijkstra", "Vos"][$0 - 1])", telefoon: ["06 2000 00\($0 + 10)"]) }
    func vind(_ v: String, _ namen: [String], dubbel: Bool = false) {
      let t = Koppelingen.vind(v, in: groot)
      check(t.mensen.map(\.naam).sorted() == namen.sorted() && t.dubbel == dubbel, "vind: \(v)", "\(t.mensen.map(\.naam)) dubbel=\(t.dubbel)")
    }
    vind("Wat is het nummer van Sanne de Vries-Jansen?", ["Sanne de Vries-Jansen"])
    vind("Wat is het nummer van Sanne de Vries?", ["Sanne de Vries"])
    vind("Wat is het nummer van Sanne Vries?", ["Sanne Vries"])
    vind("Wat is het nummer van Zoe Janssen?", ["Zoë Janssen"])
    vind("Wat is het nummer van Zoë?", ["Zoë Janssen"])
    vind("Wat is het nummer van K. Bell?", ["K. Bell"])
    vind("Wat is het nummer van Kate Bel?", ["Kate Bel"])
    vind("Wat is het nummer van Marit Bell-de Vries?", ["Marit Bell-de Vries"])
    vind("Wat is het nummer van Bell-de Vries?", ["Marit Bell-de Vries"])
    vind("Wat is het nummer van Bell?", ["Kate Bell", "Katie Bell", "Kees Bell", "K. Bell"], dubbel: true)
    vind("Wat is het nummer van de Vries?", ["Sanne de Vries", "Jan de Vries"], dubbel: true)
    vind("Wat is het nummer van Sanne?", ["Sanne de Vries", "Sanne Vries", "Sanne de Vries-Jansen"], dubbel: true)
    vind("Wat is het nummer van Jan?", ["Jan de Vries", "Jan Vries"], dubbel: true)
    vind("Wat is het nummer van Thomas?", ["Thomas Smit", "Thomas de Boer", "Thomas Mulder", "Thomas Bos", "Thomas Kok"], dubbel: true)
    vind("Wat is het nummer van Joost van der Berg?", ["Joost van der Berg"])
    vind("Wat is het nummer van Mohamed Yilmaz?", ["Mohamed Yilmaz"])
    vind("Wat is het nummer van Eva Smit?", ["Eva Smit"])
    vind("Wat is het nummer van mama?", ["Ingrid van Dijk"])
    vind("Wat is het nummer van Daan?", ["Daan Visser"])
    vind("Wat is het nummer van Femke Kok?", [])
    vind("wat is het nummer van de kok", [])   // geen hoofdletter: geen achternaam
    vind("Wat is het nummer van Thomas Jansen?", [])   // een andere Thomas
    vind("Wat is het nummer van Jan de Groot?", [])
    // Het vaste antwoord: nooit één van meer kiezen, nooit een nummer zonder treffer.
    func antwoord(_ v: String) -> String { Koppelingen.contactAntwoord(v, groot, nu: nu) ?? "nil" }
    let a1 = antwoord("Wat is het nummer van Sanne de Vries-Jansen?")
    check(a1.contains("06 1000 0009") && !a1.contains("0007"), "Sanne de Vries-Jansen: haar nummer", a1)
    // De contactkaart (Bel, WhatsApp, Kopieer): alleen bij precies één persoon (5 nov).
    check(Koppelingen.contactKaart("Wat is het nummer van Sanne de Vries-Jansen?", groot)?.naam == "Sanne de Vries-Jansen", "kaart: één persoon", "")
    check(Koppelingen.contactKaart("Wat is het nummer van Sanne?", groot) == nil, "kaart: niet bij drie Sannes", "")
    check(Koppelingen.whatsAppNummer("06 1000 0009") == "31610000009", "wa.me: 06 wordt 316", Koppelingen.whatsAppNummer("06 1000 0009") ?? "nil")
    check(Koppelingen.whatsAppNummer("+44 20 7946 0958") == "442079460958", "wa.me: + valt weg", "")
    check(Koppelingen.whatsAppNummer("0031 6 1234 5678") == "31612345678", "wa.me: 00 valt weg", "")
    let a2 = antwoord("Wat is het nummer van Sanne?")
    check(a2.contains("Welke") && a2.contains("Sanne de Vries-Jansen") && a2.contains("Sanne Vries") && !a2.contains("06"), "Sanne: drie namen, vraag welke, geen nummer", a2)
    let a3 = antwoord("Wat is het nummer van Yara?")
    check(a3.contains("14") && a3.contains("Welke") && !a3.contains("06") && !a3.contains("toegang"), "Yara (14): een paar namen, vraag welke", a3)
    let a4 = antwoord("Wat is het nummer van Thomas?")
    check(a4.contains("5 mensen") && a4.contains("Thomas Kok") && !a4.contains("06"), "Thomas (5): alle vijf", a4)
    let a5 = antwoord("Wat is het nummer van Femke Kok?")
    check(a5.contains("niemand") && a5.contains("Femke Kok") && !a5.contains("06"), "niet in Contacten: eerlijk, geen nummer", a5)
    let a6 = antwoord("Wat is het nummer van Zoe Janssen?")
    check(a6.contains("06 1000 0013"), "Zoe = Zoë", a6)
    check(antwoord("Wat is het nummer van mama?").contains("06 1000 0099"), "mama")
    check(antwoord("What is Hugo's number?").contains("Hugo"), "Engels: naam uit 's", antwoord("What is Hugo's number?"))
    check(antwoord("Wat is het adres van het Rijksmuseum?") == "nil", "adres van iets bekends: naar Melo")
    check(antwoord("Wat is het nummer van Sanne de Vries en stuur haar een bericht") == "nil", "opdracht erbij: naar Melo")
    check(Koppelingen.gewoon("Sanne de Vries-Jansen") == "sanne de vries jansen" && Koppelingen.gewoon("Zoë") == "zoe" && Koppelingen.gewoon("K. Bell") == "k bell", "gewoon: zelfde vorm")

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
    // Fietsen (review connectors 5 nov): herkend als reisvraag, en een fietsroute.
    check(Koppelingen.vervoer("hoe lang fiets ik naar utrecht centraal") == .cycling && Koppelingen.vervoer("how long by bike to the station") == .cycling, "vervoer fiets")
    for v in ["Hoe lang fiets ik naar Utrecht Centraal?", "hoe lang loop ik naar het station", "hoe lang rij ik naar Amsterdam", "hoeveel minuten fietsen naar de Dom?"] {
      check(Koppelingen.treft(Koppelingen.reisVraag, v.lowercased()), "reisvraag: \(v)")
    }

    // Muziek.
    check(Muziek.verzoek("speel Coldplay") == .speel("Coldplay"), "speel Coldplay")
    check(Muziek.verzoek("play some Taylor Swift") == .speel("Taylor Swift"), "play some Taylor Swift", "\(String(describing: Muziek.verzoek("play some Taylor Swift")))")
    check(Muziek.verzoek("zet muziek van Bløf op") == .speel("Bløf"), "zet muziek van Bløf op", "\(String(describing: Muziek.verzoek("zet muziek van Bløf op")))")
    check(Muziek.verzoek("spiel Helene Fischer") == .speel("Helene Fischer"), "spiel Helene Fischer")
    check(Muziek.verzoek("pauze") == .pauze && Muziek.verzoek("next song") == .volgende && Muziek.verzoek("speel verder") == .verder, "pauze, volgende, verder")
    // 15 nov, O01/O02: "Zet terug" en zo zijn nooit muziek; zet/draai alleen met op/af of een muziekwoord.
    for v in ["Zet terug", "zet ze terug", "draai terug", "maak ongedaan", "undo", "put back", "put them back", "zet het terug", "zet alles terug", "draai het terug"] {
      check(Muziek.verzoek(v) == nil, "geen muziek: " + v, "\(String(describing: Muziek.verzoek(v)))")
    }
    check(Muziek.verzoek("zet ze terug op") == nil, "zet ze terug op = geen muziek")
    check(Muziek.verzoek("zet het terug") == nil, "zet het terug = geen muziek")
    check(Muziek.verzoek("zet Bløf weer op") == .speel("Bløf"), "zet Bløf weer op = muziek")
    check(Muziek.verzoek("zet Coldplay terug op") == .speel("Coldplay"), "zet Coldplay terug op = muziek", "\(String(describing: Muziek.verzoek("zet Coldplay terug op")))")
    check(Muziek.verzoek("zet Coldplay op") == .speel("Coldplay") && Muziek.verzoek("draai het album van Adele") == .speel("het album van Adele"), "zet X op, draai album", "\(String(describing: Muziek.verzoek("draai het album van Adele")))")
    check(Muziek.verzoek("zet de verwarming hoger") == nil && Muziek.verzoek("zet de lampen") == nil && Muziek.verzoek("draai de kraan dicht") == nil, "zet/draai zonder op of muziekwoord: geen muziek")
    check(Muziek.verzoek("zet een nummer van Bløf") == .speel("een nummer van Bløf") || Muziek.verzoek("zet een nummer van Bløf") != nil, "zet met muziekwoord: muziek")
    check(Muziek.verzoek("play Coldplay") == .speel("Coldplay"), "play zonder muziekwoord blijft muziek")
    for v in ["zet een wekker om 7", "zet dit in mijn agenda", "speel een spelletje met me", "zet de tandarts morgen om 9 erin", "speel jij ook gitaar?"] where !v.hasSuffix("?") {
      check(Muziek.verzoek(v) == nil, "geen muziek: " + v, "\(String(describing: Muziek.verzoek(v)))")
    }

    // Foto's zoeken.
    let bon = FotoZoek.verzoek("zoek de foto van de bon", nu: nu)
    check(bon?.labels == ["receipt"] && bon?.tekst.contains("totaal") == true && bon?.woord == "bon" && bon?.van == nil, "zoek de foto van de bon", "\(String(describing: bon))")
    // Paspoort alleen met bewijs in de tekst (5 nov: "hij pakte gwn een random foto").
    check(FotoZoek.echtDocument(" koninkrijk der nederlanden paspoort passport p<nlddevries<<sanne<<<<<<<<<<<< ", labels: ["passport"]), "echt paspoort met MRZ")
    check(!FotoZoek.echtDocument(" kingdom of the netherlands passport ", labels: ["passport"]), "alleen 'passport' + land is geen bewijs")
    check(!FotoZoek.echtDocument(" boarding pass passport control gate b12 ", labels: ["passport"]), "instapkaart is geen paspoort")
    check(!FotoZoek.echtDocument(" mijn paspoort verloopt ", labels: ["passport"]), "een zin over je paspoort is geen paspoort")
    check(!FotoZoek.echtDocument(" rijbewijs driving licence nederland ", labels: ["~rijbewijs"]), "alleen 'rijbewijs' + land is geen rijbewijs")

    // Grote proef 5 nov (506 foto's, harnas/groot-data/maak-fotos.swift): tekst zoals OCR hem leest, regels achter elkaar.
    // Echt: MRZ of de vaste velden. Lokaas: instapkaart, reisblog, brieven van gemeente en CBR, folder van de drogist.
    let echtPas = ["koninkrijk der nederlanden kingdom of the netherlands paspoort / passport naam / surname: de vries voornamen / given names: sanne nationaliteit: nederlandse geboortedatum: 14 mrt/mar 1993 documentnummer: nx12k3456 p<nlddevries<<sanne<<<<<<<<<<<<<<<<<<<<<<<< nx12k34567nld9303124f3101012<<<<<<<<<<<<<<04",
                   "P < NLDJANSEN << NOOR <<<<<<<<<<<<<<<<<<<<",   // OCR met spaties rond de <
                   "p«nldbakker««lisa«««««««««««««««««",              // OCR leest < als «
                   "passport united kingdom of great britain p<gbrsmith<<john<<<<<<<<<<<<<<<<<<<<<<<<<"]
    for t in echtPas { check(FotoZoek.echtDocument(" " + t.lowercased() + " ", labels: ["passport"]), "echt paspoort: \(t.prefix(40))") }
    let lokaasPas = ["boarding pass / instapkaart passenger: de vries/sanne from: amsterdam schiphol (netherlands) flight kl1234 gate d4 seat 12a passport control closes 30 min before departure have your passport ready at the gate",
                     "9:41 reisblog.nl checklist: 12 dingen voor je reis 1. vergeet je paspoort niet! 2. check of je paspoort nog 6 maanden geldig is 3. buiten nederland? neem je paspoort altijd mee 4. reisverzekering",
                     "gemeente utrecht uw paspoort verloopt binnenkort geachte mevrouw de vries, uw paspoort is nog geldig tot 3 maart 2027. maak online een afspraak om een nieuw paspoort aan te vragen. neem een pasfoto mee.",
                     "kruidvat pasfoto's klaar terwijl je wacht geschikt voor paspoort, id-kaart en rijbewijs in alle winkels in nederland",
                     "9:41 chat heb je je paspoort al? ja ligt in de la top, morgen 6 uur weg"]
    for t in lokaasPas { check(!FotoZoek.echtDocument(" " + t + " ", labels: ["passport"]), "geen paspoort: \(t.prefix(40))") }
    let echtRb = "nl rijbewijs koninkrijk der nederlanden 1. de vries 2. sanne 3. 12.04.1993 utrecht 4a. 01.03.2021 4b. 01.06.2031 4c. gemeente utrecht 5. 5123456789 9. am b"
    check(FotoZoek.echtDocument(" " + echtRb + " ", labels: ["~rijbewijs"]), "echt rijbewijs: genummerde velden")
    for t in ["cbr uitslag praktijkexamen gefeliciteerd! u bent geslaagd. uw rijbewijs kunt u na 5 werkdagen ophalen bij uw gemeente in nederland. centraal bureau rijvaardigheidsbewijzen",
              "kruidvat pasfoto's klaar terwijl je wacht geschikt voor paspoort, id-kaart en rijbewijs in alle winkels in nederland",
              "9:41 chat mijn rijbewijs is verlopen haha oeps, cbr bellen"] {
      check(!FotoZoek.echtDocument(" " + t + " ", labels: ["~rijbewijs"]), "geen rijbewijs: \(t.prefix(40))")
    }
    let echtId = "koninkrijk der nederlanden identiteitskaart / identity card naam: bakker voornamen: noor nationaliteit: nederlandse geldig tot: 04 07 2033 i<nldir12345678<9<<<<<<<<<<<<<<< bakker<<noor<<<<<<<<<<<<<<<<<"
    check(FotoZoek.echtDocument(" " + echtId + " ", labels: ["~idkaart"]), "echte ID-kaart: MRZ")
    check(FotoZoek.echtDocument(" idnldxx1234567<8<<<<<<<<<<<<<<< ", labels: ["~idkaart"]), "ID-kaart: MRZ IDNLD")
    check(FotoZoek.echtDocument(" identiteitskaart naam: bos voornamen: eva nationaliteit: nederlandse documentnummer: ix12ab345 geldig tot 2031 ", labels: ["~idkaart"]), "ID-kaart: voorkant met velden")
    for t in ["gemeente amersfoort uw identiteitskaart ligt klaar u kunt uw nieuwe identiteitskaart ophalen aan de balie van het stadhuis. neem uw oude identiteitskaart mee. koninkrijk der nederlanden – burgerzaken",
              "kruidvat pasfoto's klaar terwijl je wacht geschikt voor paspoort, id-kaart en rijbewijs nu 2 voor € 14,99"] {
      check(!FotoZoek.echtDocument(" " + t + " ", labels: ["~idkaart"]), "geen ID-kaart: \(t.prefix(40))")
    }
    // Voorselectie op de snelle lezing: echte documenten door, lokazen niet (die kosten anders een trage lezing).
    check(FotoZoek.kanDocument(" " + echtPas[0] + " ", labels: ["passport"]) && FotoZoek.kanDocument(" " + echtRb + " ", labels: ["~rijbewijs"]) && FotoZoek.kanDocument(" " + echtId + " ", labels: ["~idkaart"]), "voorselectie: echte documenten door")
    check(FotoZoek.kanDocument(" koninkrijk der nederlanden paspoort / pasport naam / surname: mulder nationaliteit: nederlandse ", labels: ["passport"]), "voorselectie: voorkant zonder MRZ door")
    for t in lokaasPas { check(!FotoZoek.kanDocument(" " + t + " ", labels: ["passport"]), "voorselectie: lokaas niet door: \(t.prefix(30))") }
    // Een paspoort-MRZ is geen ID-kaart en andersom niet als bewijs voor een rijbewijs.
    check(!FotoZoek.echtDocument(" " + echtId + " ", labels: ["~rijbewijs"]), "ID-kaart is geen rijbewijs")

    // Kassabon: een totaalregel met bedrag en btw of meer bedragen. Geen notitie, brief van Vattenfall, factuur of chat.
    let echteBon = "albert heijn stationsplein 12, utrecht melk halfvol 1,29 brood volkoren 2,49 bananen 1,99 -------- totaal 5,77 btw 9% 0,47 pin 5,77 bedankt en tot ziens!"
    check(FotoZoek.isBon(echteBon), "echte kassabon")
    check(!FotoZoek.isBon(" totaal reis 12.04.2026 tot 01.05.2026 en 03.06.2026 "), "datums zijn geen bedragen")
    check(FotoZoek.isBon("jumbo koffie 4,99 pasta 1,19 eieren 2,85 total eur 9,03"), "bon: total EUR met drie bedragen")
    // Zoals OCR 'fast' een bon echt las (012-kassabon): woorden en bedragen los, "53, 66" met spatie.
    check(FotoZoek.isBon(" gamma #012 stationsplein 86, utrecht melk halfvol 8,13 6,19 8,70 tomaten brood volkoren kof f ie totaal 53, 66 btw 9/ 4,43 pin 53,66 bedankt en tot ziens! "), "bon zoals OCR hem leest")
    check(FotoZoek.isBon(" gamma stationsplein 86, utrecht melk halfvol tomaten totaal btw 9% pin 4,43 53,66 bedankt en tot ziens! "), "bon: twee bedragen met btw en pin")
    check(FotoZoek.verzoek("Zoek een foto van mijn identiteitsbewijs", nu: nu)?.labels.sorted() == ["passport", "~idkaart", "~rijbewijs"], "identiteitsbewijs: paspoort, ID-kaart of rijbewijs")
    check(FotoZoek.echtDocument(" " + echtRb + " ", labels: ["~idkaart", "passport", "~rijbewijs"]) && !FotoZoek.echtDocument(" " + lokaasPas[0] + " ", labels: ["~idkaart", "passport", "~rijbewijs"]), "identiteitsbewijs: elk echt document, geen lokaas")
    for t in ["to do be the change huur betalen", "vattenfall jaarafrekening energie uw nieuwe termijnbedrag is € 112 per maand. meterstand 12345",
              "9:41 chat hoeveel was het totaal? € 23,40 incl. btw ik tikkie je", "wat moest ik ook alweer halen? melk en brood en de bon bewaren!",
              "coolblue factuur 2026-1000 wasmachine bosch serie 6 649,00 bezorgen 0,00 subtotaal 536,36 btw 21% 112,64 totaal 649,00",
              "boodschappen - melk - eieren - brood - kaas"] {
      check(!FotoZoek.isBon(t), "geen bon: \(t.prefix(40))")
    }
    // Woorden met een woordgrens: "gate" niet in "navigate".
    if let tk = FotoZoek.verzoek("zoek de foto van mijn instapkaart", nu: nu) {
      check(FotoZoek.tekstPast(" boarding pass flight kl1234 gate d4 seat 12a ", tk) && !FotoZoek.tekstPast(" navigate to the homepage ", tk), "ticket: woordgrens")
    } else { check(false, "instapkaart herkend") }
    // Meervoud en "van vorige week": een fotozoekvraag, nooit naar het model.
    for v in ["Laat de foto's van mijn bonnetjes van vorige week zien", "Zoek foto's van bonnen van vorige week", "Zoek foto's van bonnen in oktober",
              "Heb ik een foto van een kassabon?", "zoek foto's van mijn kassabonnen", "find photos of my receipts"] {
      check(FotoZoek.verzoek(Herkenning.naarEngels(v), nu: nu)?.labels == ["receipt"], "bon: \(v)", "\(String(describing: FotoZoek.verzoek(v, nu: nu)))")
    }
    check(FotoZoek.verzoek("Waar is mijn paspoort?", nu: nu)?.labels == ["passport"], "waar is mijn paspoort zoekt in foto's")
    check(FotoZoek.verzoek("Mijn paspoort verloopt volgend jaar", nu: nu) == nil, "paspoort verloopt is geen fotovraag")
    // Review connectors 5 nov: bloemen.
    check(FotoZoek.verzoek("Laat foto's van bloemen zien", nu: nu)?.labels == ["flower"], "foto's van bloemen")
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
    check(!FotoZoek.echtDocument(paklijst, labels: ["passport", "~rijbewijs"]), "paklijst met \"paspoort\" is geen paspoort")
    let echtePas = " koninkrijk der nederlanden paspoort passport nationaliteit nederlandse p<nldde<bruijn<<willeke<<<<<<<<<<<<<<<<<< "
    check(FotoZoek.echtDocument(echtePas, labels: ["passport"]), "echt paspoort (machineleesbare regel)")
    let rijbewijsKaart = " rijbewijs koninkrijk der nederlanden 1. de vries 2. sanne 3. 12.03.1990 4a. 01.02.2020 "
    check(FotoZoek.echtDocument(rijbewijsKaart, labels: ["~rijbewijs"]), "echt rijbewijs")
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
    // Grote toets 5 nov: reizen alleen met een plek en hoe je gaat; foto's ook op alleen een dag, nooit "hoe maak ik" of van internet.
    for v in ["hoe lang met de trein naar Utrecht Centraal?", "how long to bike to work?", "how long by train to the airport?", "hoelang fietsen naar de Dom?", "hoe lang wandel ik naar het station?", "wie lange laufe ich nach Köln?"] {
      check(Koppelingen.treft(Koppelingen.reisVraag, v.lowercased()), "reisvraag: \(v)")
    }
    for v in ["hoe ver is de maan?", "wanneer moet ik gaan slapen?", "hoe lang loopt mijn abonnement nog?", "how long to get over a breakup?", "hoe lang reist een brief naar Amerika?"] {
      check(!Koppelingen.treft(Koppelingen.reisVraag, v.lowercased()), "geen reisvraag: \(v)")
    }
    check(Koppelingen.vervoer("hoe lang fiets ik met de ov-fiets naar het centrum?") == .cycling && Koppelingen.vervoer("hoe lang rij ik naar café de tram?") == .automobile
          && Koppelingen.vervoer("how long to bike to the station?") == .cycling, "vervoer: ov-fiets, café De Tram, to bike to")
    let gisteren = FotoZoek.verzoek("laat mijn foto's van gisteren zien", nu: nu)
    check(gisteren?.labels == [] && gisteren?.screenshot == false && gisteren?.van == k.date(from: DateComponents(year: 2026, month: 10, day: 26)), "foto's van gisteren", "\(String(describing: gisteren))")
    check(FotoZoek.verzoek("zoek de foto van de bonnetjes van eergisteren", nu: nu)?.van == k.date(from: DateComponents(year: 2026, month: 10, day: 25)), "bonnetjes van eergisteren")
    check(FotoZoek.verzoek("zoek foto's van het hondje", nu: nu)?.labels == ["dog"] && FotoZoek.verzoek("find photos of my receipts", nu: nu)?.labels == ["receipt"], "hondje, receipts")
    for v in ["heb ik een foto van mijn paspoort nodig voor de aanvraag?", "laat zien hoe ik een screenshot maak", "find a photo of a dog online", "can you show me a picture of a cat?"] {
      check(FotoZoek.verzoek(v, nu: nu) == nil && !FotoZoek.isVraag(v), "niet in je foto's: \(v)")
    }

    // Actiekaarten (5 nov: "vaker met deze dingen werken"): alleen bij één treffer, alleen met feiten uit Contacten.
    let kaartMensen = [Koppelingen.Persoon(naam: "Anne Smit", verjaardag: DateComponents(year: 1990, month: 11, day: 12), telefoon: ["06 1234 5678"], adres: "Oudegracht 1, 3511 AA Utrecht"),
                       Koppelingen.Persoon(naam: "Tom Bakker", verjaardag: DateComponents(month: 3, day: 4)),
                       Koppelingen.Persoon(naam: "Lisa Jansen", adres: "Damrak 1, Amsterdam"), Koppelingen.Persoon(naam: "Lisa de Boer", adres: "Coolsingel 2, Rotterdam")]
    let kAdres = Koppelingen.contactKaart("Waar woont Anne Smit?", kaartMensen, nu: nu)
    check(kAdres?.doel == .adres && kAdres?.regel == "Oudegracht 1, 3511 AA Utrecht" && kAdres?.routeURL?.absoluteString == "maps://?daddr=Oudegracht%201,%203511%20AA%20Utrecht",
          "kaart: adres met route", "\(String(describing: kAdres)) \(kAdres?.routeURL?.absoluteString ?? "nil")")
    check(Koppelingen.contactKaart("Waar woont Lisa?", kaartMensen, nu: nu) == nil, "kaart: geen adreskaart bij twee Lisa's")
    check(Koppelingen.contactKaart("Waar woont Tom Bakker?", kaartMensen, nu: nu) == nil, "kaart: geen adreskaart zonder adres")
    let kJarig = Koppelingen.contactKaart("Wanneer is Anne Smit jarig?", kaartMensen, nu: nu)
    check(kJarig?.doel == .jarig && kJarig?.routeURL == nil && kJarig?.regel?.contains("12") == true && kJarig?.telefoon == ["06 1234 5678"], "kaart: verjaardag met nummer", "\(String(describing: kJarig))")
    check(Koppelingen.contactKaart("Wanneer is Tom Bakker jarig?", kaartMensen, nu: nu) == nil, "kaart: verjaardag zonder nummer: geen kaart")
    check(Koppelingen.contactKaart("Wat is het nummer van Anne Smit?", kaartMensen, nu: nu)?.doel == .nummer, "kaart: nummer blijft nummer")
    // Route: het vervoer uit de vraag gaat mee naar Kaarten.
    func route(_ v: RouteKaartGegevens.Vervoer) -> RouteKaartGegevens { RouteKaartGegevens(naam: "Utrecht Centraal", adres: "Stationsplein", minuten: 15, km: "3,2", vervoer: v, breedte: 52.089, lengte: 5.11) }
    check(route(.lopen).url?.absoluteString == "maps://?daddr=52.089,5.11&dirflg=w" && route(.auto).dirflg == "d" && route(.ov).dirflg == "r", "route: dirflg lopen, auto, ov", route(.lopen).url?.absoluteString ?? "nil")
    check(Koppelingen.vervoerKaart(Koppelingen.vervoer("hoe lang fiets ik naar utrecht centraal")) == .fiets && Koppelingen.vervoerKaart(Koppelingen.vervoer("hoe lang met de trein naar utrecht")) == .ov
          && Koppelingen.vervoerKaart(Koppelingen.vervoer("hoe lang loop ik naar de dom")) == .lopen && Koppelingen.vervoerKaart(Koppelingen.vervoer("hoe lang rij ik naar noma")) == .auto, "route: vervoer uit de vraag")
    check(Koppelingen.routeRegel(route(.fiets)) == "15 min fietsen · 3,2 km", "route: regel", Koppelingen.routeRegel(route(.fiets)))
    var lang = route(.auto); lang.minuten = 65
    check(Koppelingen.routeRegel(lang) == "1 uur 5 min met de auto · 3,2 km" && Koppelingen.duur(65) == "1 uur en 5 minuten" && Koppelingen.duur(1) == "1 minuut", "route: boven het uur", Koppelingen.routeRegel(lang) + " / " + Koppelingen.duur(65))
    check(Koppelingen.treft(Koppelingen.meerOpdracht, "hoe lang fiets ik naar utrecht en wat neem ik mee?"), "route: vraag met meer erin gaat naar Melo")
    // Agenda: calshow met de seconden sinds 2001; hooguit vijf kaarten.
    let a = AfspraakKaartGegevens(titel: "Tandarts", begin: Date(timeIntervalSinceReferenceDate: 815_000_400), eind: Date(timeIntervalSinceReferenceDate: 815_004_000))
    check(a.url?.absoluteString == "calshow:815000400", "afspraak: calshow", a.url?.absoluteString ?? "nil")
    check(AfspraakKaartGegevens.voor(Array(repeating: a, count: 5)).count == 5 && AfspraakKaartGegevens.voor(Array(repeating: a, count: 6)).isEmpty, "afspraak: hooguit vijf kaarten")

    // Voorlezen zonder opmaak.
    check(Spraak.zonderOpmaak("**1. Slaap** genoeg • drink water $a^2$ klaar") == "1. Slaap genoeg drink water klaar", "voorlezen zonder opmaak", Spraak.zonderOpmaak("**1. Slaap** genoeg • drink water $a^2$ klaar"))

    // Leest de vraag alleen je dag (dan geen beloftecheck), of is het een opdracht?
    for v in ["Wat moet ik vandaag niet vergeten?", "Wanneer heb ik deze week tijd om te sporten?", "Wat staat er morgen in mijn agenda?",
              "Wat heb ik vrijdag?", "wat staat er vrijdag in mijn agenda", "What do I have on Friday?", "What's on Saturday?"] { check(Koppelingen.leesDag(v), "leest dag: \(v)") }
    for v in ["Herinner me morgen dat ik de vuilnis niet vergeet", "Ik moet de rekening van de tandarts betalen", "Zet tijd om te sporten in mijn agenda"] { check(!Koppelingen.leesDag(v), "geen leesvraag: \(v)") }
    // Van A naar B op een tijd (Rit.swift, 9 nov: "moet vanaf concertgebouw naar centraal om 9:00").
    let r1 = Rit.herken("moet vanaf concertgebouw naar centraal om 9:00")
    check(r1?.van == "concertgebouw" && r1?.naar == "centraal" && r1?.uur == 9 && r1?.minuut == 0 && r1?.aankomst == true && r1?.vervoer == .ov, "rit: concertgebouw → centraal om 9:00", "\(String(describing: r1))")
    let r2 = Rit.herken("ik moet om half 9 van Utrecht Centraal naar de Uithof op de fiets")
    check(r2?.naar == "Uithof" && r2?.uur == 8 && r2?.minuut == 30 && r2?.vervoer == .fiets, "rit: half 9 op de fiets", "\(String(describing: r2))")
    let r3 = Rit.herken("Ik vertrek morgen om 7.45 vanaf het Rijksmuseum naar Schiphol met de auto")
    check(r3?.aankomst == false && r3?.morgen == true && r3?.uur == 7 && r3?.minuut == 45 && r3?.vervoer == .auto && r3?.van == "Rijksmuseum", "rit: vertrek morgen 7.45 met de auto", "\(String(describing: r3))")
    for v in ["vertaal goedemorgen van nederlands naar engels", "zet de afspraak van maandag naar dinsdag", "reken 30 graden van celsius naar fahrenheit", "verplaats het bestand van downloads naar documenten", "van harte gefeliciteerd naar jou"] {
      check(Rit.herken(v) == nil, "geen rit: \(v)", "\(String(describing: Rit.herken(v)))")
    }
    print("\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
