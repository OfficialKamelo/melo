// Toets voor de invoer die een kaart wordt (Vorm.swift). Zonder model, zonder netwerk, schrijft niets in een agenda.
// "Nu" staat vast op dinsdag 27 oktober 2026, 14:00. De verwachting is wat een mens bedoelt, niet wat de code nu doet.
// Draaien: sh toets-vorm.sh. Hetzelfde bestand in melo-ios en melo-mac.
import Foundation

@main struct Toets {
  @MainActor static var goed = 0, fout = 0
  @MainActor static func check(_ ok: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
    if ok { goed += 1 } else { fout += 1; print("✗ \(naam)  \(uitleg())") }
  }
  static let k = Calendar.current
  static let nu = k.date(from: DateComponents(year: 2026, month: 10, day: 27, hour: 14))!
  static func d(_ dag: Int, _ maand: Int = 10, _ u: Int? = nil, _ m: Int = 0) -> Date {
    k.date(from: DateComponents(year: 2026, month: maand, day: dag, hour: u ?? 0, minute: u == nil ? 0 : m))!
  }
  static func kort(_ v: Vorm?) -> String {
    guard let v else { return "nil" }
    let f = DateFormatter(); f.dateFormat = "EEE d MMM HH:mm"; f.locale = Locale(identifier: "en_US")
    return "\(v.soort) titel=\(v.titel) dag=\(v.dag.map(f.string) ?? "-") begin=\(v.begin.map(f.string) ?? "-") plek=\(v.plek) personen=\(v.personen) items=\(v.items) uit=\(v.uitkomst) zeker=\(v.zeker)"
  }

  /// Afspraak of herinnering.
  @MainActor static func plan(_ t: String, _ soort: VormSoort, titel: String, dag: Date, begin: Date?, plek: String = "", personen: [String] = [], zeker: Bool = true) {
    let v = Vormen.herken(t, nu: nu)
    let ok = v?.soort == soort && v?.titel == titel && v?.dag == dag && v?.begin == begin && v?.plek == plek && v?.personen == personen && v?.zeker == zeker
    check(ok, t, kort(v))
  }
  @MainActor static func lijst(_ t: String, _ titel: String, _ items: [String], zeker: Bool = true) {
    let v = Vormen.herken(t, nu: nu)
    check(v?.soort == .lijst && v?.titel == titel && v?.items == items && v?.zeker == zeker, t, kort(v))
  }

  /// Dinsdag 27 oktober 14:00; vrijdag is 30 oktober, dinsdag over een week 3 november.
  @MainActor static func andereTaal() {
    let boodschappen = L("Boodschappen", "Shopping", "Einkaufen")
    switch MeloTaal.nu {
    case .fr:
      plan("dîner avec priya vendredi à 20h chez noma", .afspraak, titel: "Dîner", dag: d(30), begin: d(30, 10, 20), plek: "Noma", personen: ["Priya"])
      plan("rappelle-moi demain à 9h de payer le loyer", .herinnering, titel: "Payer le loyer", dag: d(28), begin: d(28, 10, 9))
      plan("dentiste mardi prochain à 15h30", .afspraak, titel: "Dentiste", dag: d(3, 11), begin: d(3, 11, 15, 30))
      lijst("courses : lait, œufs, pain et café", boodschappen, ["Lait", "Œufs", "Pain", "Café"])
      lijst("acheter lait, œufs et pain", boodschappen, ["Lait", "Œufs", "Pain"])
      niets("quand est mon rendez-vous chez le dentiste ?")
      niets("comment vas-tu aujourd'hui")
    case .es:
      plan("cena con priya el viernes a las 20:00 en noma", .afspraak, titel: "Cena", dag: d(30), begin: d(30, 10, 20), plek: "Noma", personen: ["Priya"])
      plan("recuérdame mañana a las 9 pagar el alquiler", .herinnering, titel: "Pagar el alquiler", dag: d(28), begin: d(28, 10, 9))
      plan("dentista el próximo martes a las 15:30", .afspraak, titel: "Dentista", dag: d(3, 11), begin: d(3, 11, 15, 30))
      lijst("lista de la compra: leche, huevos, pan y café", boodschappen, ["Leche", "Huevos", "Pan", "Café"])
      niets("¿cuándo es mi cita con el dentista?")
    case .it:
      plan("cena con priya venerdì alle 20 da noma", .afspraak, titel: "Cena", dag: d(30), begin: d(30, 10, 20), plek: "Noma", personen: ["Priya"])
      plan("ricordami domani alle 9 di pagare l'affitto", .herinnering, titel: "Pagare l'affitto", dag: d(28), begin: d(28, 10, 9))
      plan("dentista martedì prossimo alle 15:30", .afspraak, titel: "Dentista", dag: d(3, 11), begin: d(3, 11, 15, 30))
      lijst("spesa: latte, uova, pane e caffè", boodschappen, ["Latte", "Uova", "Pane", "Caffè"])
      niets("quando ho l'appuntamento dal dentista?")
    case .pt:
      plan("jantar com priya sexta às 20h no noma", .afspraak, titel: "Jantar", dag: d(30), begin: d(30, 10, 20), plek: "Noma", personen: ["Priya"])
      plan("me lembre amanhã às 9 de pagar o aluguel", .herinnering, titel: "Pagar o aluguel", dag: d(28), begin: d(28, 10, 9))
      plan("dentista na próxima terça às 15:30", .afspraak, titel: "Dentista", dag: d(3, 11), begin: d(3, 11, 15, 30))
      lijst("compras: leite, ovos, pão e café", boodschappen, ["Leite", "Ovos", "Pão", "Café"])
      niets("quando é minha consulta no dentista?")
    case .da:
      plan("middag med priya fredag kl. 20 hos noma", .afspraak, titel: "Middag", dag: d(30), begin: d(30, 10, 20), plek: "Noma", personen: ["Priya"])
      plan("mind mig om at betale husleje i morgen kl. 9", .herinnering, titel: "Betale husleje", dag: d(28), begin: d(28, 10, 9))
      lijst("indkøb: mælk, æg, brød og kaffe", boodschappen, ["Mælk", "Æg", "Brød", "Kaffe"])
      niets("hvornår er min aftale hos tandlægen?")
    case .sv:
      plan("middag med priya fredag kl. 20 hos noma", .afspraak, titel: "Middag", dag: d(30), begin: d(30, 10, 20), plek: "Noma", personen: ["Priya"])
      plan("påminn mig om att betala hyran i morgon kl. 9", .herinnering, titel: "Betala hyran", dag: d(28), begin: d(28, 10, 9))
      lijst("inköpslista: mjölk, ägg, bröd och kaffe", boodschappen, ["Mjölk", "Ägg", "Bröd", "Kaffe"])
      niets("när är min tid hos tandläkaren?")
    case .nb:
      plan("middag med priya fredag kl. 20 hos noma", .afspraak, titel: "Middag", dag: d(30), begin: d(30, 10, 20), plek: "Noma", personen: ["Priya"])
      plan("minn meg på å betale husleie i morgen kl. 9", .herinnering, titel: "Betale husleie", dag: d(28), begin: d(28, 10, 9))
      lijst("handleliste: melk, egg, brød og kaffe", boodschappen, ["Melk", "Egg", "Brød", "Kaffe"])
      niets("når er timen min hos tannlegen?")
    default: break
    }
  }

  @MainActor static func niets(_ t: String) { let v = Vormen.herken(t, nu: nu); check(v == nil, t, "verwacht geen kaart, kreeg " + kort(v)) }

  /// Van getypte zin naar agenda (AgendaKiezer, 5 nov): de kaart maakt de titel, AgendaKiezer kiest uit de agenda's van Robin.
  @MainActor static func agenda(_ t: String, _ verwacht: String?) {
    let agendas = [AgendaKiezer.Agenda(id: "g", naam: "voorbeeldagenda@gmail.com", bron: "Gmail"),
                   AgendaKiezer.Agenda(id: "p", naam: "Privé", bron: "iCloud"), AgendaKiezer.Agenda(id: "w", naam: "Werk", bron: "iCloud"),
                   AgendaKiezer.Agenda(id: "s", naam: "School", bron: "iCloud"), AgendaKiezer.Agenda(id: "sp", naam: "Sport", bron: "iCloud"),
                   AgendaKiezer.Agenda(id: "so", naam: "Sociaal", bron: "iCloud", standaard: true)]
    guard let v = Vormen.herken(t, nu: nu), v.soort == .afspraak else { check(false, "agenda: " + t, "geen afspraak: " + kort(Vormen.herken(t, nu: nu))); return }
    let k = AgendaKiezer.kies(titel: v.opslagTitel, plek: v.plek, agendas: agendas)
    check(k?.agenda.naam == verwacht, "agenda: " + t, "titel \(v.opslagTitel) → \(k?.agenda.naam ?? "standaard"), verwacht \(verwacht ?? "standaard")")
  }

  @MainActor static func main() {
    // Andere talen (27 okt): eerst de vaste woorden naar Engels (Herkenning in Talen.swift). Alleen de zinnen van die taal.
    if Herkenning.lijsten[MeloTaal.nu] != nil { andereTaal(); print("\(MeloTaal.nu.rawValue): \(goed) goed, \(fout) fout"); exit(fout == 0 ? 0 : 1) }
    // In welke agenda (5 nov).
    agenda("kapper vrijdag 16:00", "Privé")
    agenda("tandarts dinsdag 10:30", "Privé")
    agenda("etentje met priya vrijdag 20:00 bij noma", "Sociaal")
    agenda("borrel donderdag 17:00", "Sociaal")
    agenda("vergadering morgen 9:00", "Werk")
    agenda("meeting met klant woensdag 14:00", "Werk")
    agenda("training donderdag 19:00", "Sport")
    agenda("padel zaterdag 10:00", "Sport")
    agenda("tentamen statistiek 12 november 9:00", "School")
    agenda("dinner with priya friday 8pm at noma", "Sociaal")
    agenda("team meeting tomorrow 10am", "Werk")
    agenda("friseur freitag 16 uhr", "Privé")
    agenda("afspraak met joost vrijdag 15:00", nil)
    // Afspraken, in drie talen. Vrijdag is 30 oktober.
    plan("dinner with priya friday 8pm at noma", .afspraak, titel: "Dinner", dag: d(30), begin: d(30, 10, 20), plek: "Noma", personen: ["Priya"])
    check(Vormen.herken("dinner with priya friday 8pm at noma", nu: nu)?.opslagTitel == "Dinner with Priya", "opslagtitel met persoon")
    plan("etentje met priya vrijdag 20:00 bij noma", .afspraak, titel: "Etentje", dag: d(30), begin: d(30, 10, 20), plek: "Noma", personen: ["Priya"])
    plan("Abendessen mit Priya Freitag 20 Uhr im Noma", .afspraak, titel: "Abendessen", dag: d(30), begin: d(30, 10, 20), plek: "Noma", personen: ["Priya"])
    plan("dinner with priya fri 8pm", .afspraak, titel: "Dinner", dag: d(30), begin: d(30, 10, 20), personen: ["Priya"])
    plan("lunch met anna en tom morgen", .afspraak, titel: "Lunch", dag: d(28), begin: d(28, 10, 12, 30), personen: ["Anna", "Tom"])
    check(Vormen.herken("lunch met anna en tom morgen", nu: nu)?.tijdGeraden == true, "lunch zonder tijd: tijd geraden")
    plan("tandarts dinsdag 15:00", .afspraak, titel: "Tandarts", dag: d(3, 11), begin: d(3, 11, 15))
    // Klanttest 1 nov: titel werd "Om", tijd 09:00 met vraagteken, de herinnering een dag eerder ontbrak.
    plan("Zet volgende week dinsdag om 10 uur de tandarts in mijn agenda en herinner me een dag van tevoren", .afspraak, titel: "Tandarts", dag: d(3, 11), begin: d(3, 11, 10))
    check(Vormen.herken("Zet volgende week dinsdag om 10 uur de tandarts in mijn agenda en herinner me een dag van tevoren", nu: nu)?.vooraf == 86400, "een dag van tevoren: melding 1 dag eerder", kort(Vormen.herken("Zet volgende week dinsdag om 10 uur de tandarts in mijn agenda en herinner me een dag van tevoren", nu: nu)))
    plan("Zet volgende week dinsdag om 1 uur de tandarts in mijn agenda", .afspraak, titel: "Tandarts", dag: d(3, 11), begin: d(3, 11, 13))
    plan("zet de tandarts dinsdag om 10 uur in mijn agenda", .afspraak, titel: "Tandarts", dag: d(3, 11), begin: d(3, 11, 10))
    plan("morgen om 9 bij de tandarts", .afspraak, titel: "Tandarts", dag: d(28), begin: d(28, 10, 9))
    plan("koffie met sanne om half 4", .afspraak, titel: "Koffie", dag: d(27), begin: d(27, 10, 15, 30), personen: ["Sanne"])
    plan("borrel vrijdagavond om 6", .afspraak, titel: "Borrel", dag: d(30), begin: d(30, 10, 18))
    plan("dinner at 8", .afspraak, titel: "Dinner", dag: d(27), begin: d(27, 10, 20))
    plan("volgende week maandag sporten", .afspraak, titel: "Sporten", dag: d(2, 11), begin: d(2, 11, 9))
    plan("28 oktober verjaardag oma", .afspraak, titel: "Verjaardag oma", dag: d(28), begin: d(28, 10, 9))
    plan("plan maandag 10:00 overleg met Noor in mijn agenda", .afspraak, titel: "Overleg", dag: d(2, 11), begin: d(2, 11, 10), personen: ["Noor"])
    plan("lunch met anna, tom en noor morgen", .afspraak, titel: "Lunch", dag: d(28), begin: d(28, 10, 12, 30), personen: ["Anna", "Tom", "Noor"])
    plan("lunch met Anne van der Berg om 13:00", .afspraak, titel: "Lunch", dag: d(28), begin: d(28, 10, 13), personen: ["Anne van der Berg"])
    // Een tijd die vandaag al voorbij is: morgen.
    plan("yoga 9:30", .afspraak, titel: "Yoga", dag: d(28), begin: d(28, 10, 9, 30))
    // Moeilijke zinnen (27 okt: "en nu even een moeilijke prompt"). Dinsdag 3 november, donderdag 5 november.
    plan("volgende week donderdag om kwart voor 8 's avonds etentje met Anne van der Berg en Tom bij De Kas", .afspraak, titel: "Etentje",
         dag: d(5, 11), begin: d(5, 11, 19, 45), plek: "De Kas", personen: ["Anne van der Berg", "Tom"])
    plan("sollicitatiegesprek overmorgen 9u bij Coolblue in Rotterdam", .afspraak, titel: "Sollicitatiegesprek", dag: d(29), begin: d(29, 10, 9), plek: "Coolblue, Rotterdam")
    plan("Abendessen mit Lena und Jonas nächsten Samstag um halb acht im Nobelhart", .afspraak, titel: "Abendessen", dag: d(31), begin: d(31, 10, 19, 30),
         plek: "Nobelhart", personen: ["Lena", "Jonas"])
    plan("morgen om 3 met de kinderen naar de dierentuin", .afspraak, titel: "Met de kinderen naar de dierentuin", dag: d(28), begin: d(28, 10, 15))
    plan("remind me to call the dentist next tuesday at 4.30pm", .herinnering, titel: "Call the dentist", dag: d(3, 11), begin: d(3, 11, 16, 30))
    plan("tandarts 3 november 14:15 30 min", .afspraak, titel: "Tandarts", dag: d(3, 11), begin: d(3, 11, 14, 15))
    check(Vormen.herken("tandarts 3 november 14:15 30 min", nu: nu)?.minuten == 30, "duur 30 min")
    // Toets op de iPhone 5 nov: "op de 3e" werd morgen, met "op de 3e" in de titel. Nu: 27 okt → 3 november; de 30e → 30 okt.
    plan("Zet kapper op de 3e om 2 uur", .afspraak, titel: "Kapper", dag: d(3, 11), begin: d(3, 11, 14))
    plan("tandarts de 30e om 10:00", .afspraak, titel: "Tandarts", dag: d(30), begin: d(30, 10, 10))
    niets("Zeg kapper op de 3e af")
    niets("Zeg MELOTEST Kapper op de 3e af")
    // Toets van 20 (9 nov): "laatste dag van de maand" is de laatste dag van deze maand (27 okt → 31 okt).
    print("laatste dag:", kort(Vormen.herken("Herinner me op de laatste dag van de maand de meterstanden door te geven", nu: nu)))
    check(Vormen.herken("Herinner me op de laatste dag van de maand de meterstanden door te geven", nu: nu).map { ($0.dag.map { k.isDate($0, inSameDayAs: d(31)) } ?? false) && $0.soort == .herinnering && $0.titel.lowercased().contains("meterstand") } == true, "laatste dag van de maand: 31 okt, herinnering meterstanden", kort(Vormen.herken("Herinner me op de laatste dag van de maand de meterstanden door te geven", nu: nu)))
    check(Vormen.herken("remind me on the last day of the month to pay rent at 9am", nu: nu).map { ($0.dag.map { k.isDate($0, inSameDayAs: d(31)) } ?? false) } == true, "last day of the month: 31 okt")
    plan("dentist on the 3rd at 2pm", .afspraak, titel: "Dentist", dag: d(3, 11), begin: d(3, 11, 14))
    plan("ontbijt 's ochtends om 8 met oma", .afspraak, titel: "Ontbijt", dag: d(28), begin: d(28, 10, 8), personen: ["Oma"])

    // Praktijktoets 29 okt (docs/melo-ios/PRAKTIJKTOETS-29OKT.md): een datum gaat voor de weekdag ervoor, "over …" vanaf nu,
    // een tijdvak met een eind. Eerst werd "zaterdag 7 november" de eerstvolgende zaterdag, en Enter zette dat in Agenda.
    plan("verjaardag Sanne zaterdag 7 november om 20:00", .afspraak, titel: "Verjaardag Sanne", dag: d(7, 11), begin: d(7, 11, 20))
    plan("vlucht naar Londen maandag 23 november 07:15", .afspraak, titel: "Vlucht naar Londen", dag: d(23, 11), begin: d(23, 11, 7, 15))
    plan("etentje met Lisa vrijdag 13 november 19:00", .afspraak, titel: "Etentje", dag: d(13, 11), begin: d(13, 11, 19), personen: ["Lisa"])
    plan("dinsdag 3 november ouderavond 19:30", .afspraak, titel: "Ouderavond", dag: d(3, 11), begin: d(3, 11, 19, 30))
    plan("kerstviering 17 december 18:00", .afspraak, titel: "Kerstviering", dag: d(17, 12), begin: d(17, 12, 18))
    plan("tandarts 05-11 om 14:30", .afspraak, titel: "Tandarts", dag: d(5, 11), begin: d(5, 11, 14, 30))
    plan("kapper 18/11 16u30", .afspraak, titel: "Kapper", dag: d(18, 11), begin: d(18, 11, 16, 30))
    plan("afspraak bij de huisarts op 16 november om 10.40", .afspraak, titel: "Huisarts", dag: d(16, 11), begin: d(16, 11, 10, 40))
    // 14 november 2026 is een zaterdag: de kaart is een voorbeeld, ↩ vraagt het aan Melo.
    plan("vrijdag 14 november etentje 19:00", .afspraak, titel: "Etentje", dag: d(14, 11), begin: d(14, 11, 19), zeker: false)
    let vergadering = Vormen.herken("vergadering donderdag 12 november van 14:00 tot 15:30", nu: nu)
    check(vergadering?.titel == "Vergadering" && vergadering?.begin == d(12, 11, 14) && vergadering?.minuten == 90, "vergadering 12 nov 14:00–15:30", kort(vergadering))
    let tandarts = Vormen.herken("tandarts morgen 14:00-15:00", nu: nu)
    check(tandarts?.begin == d(28, 10, 14) && tandarts?.minuten == 60, "tandarts 14:00-15:00", kort(tandarts))
    let voetbal = Vormen.herken("voetbal donderdag van 18:00 tot 19:15", nu: nu)
    check(voetbal?.titel == "Voetbal" && voetbal?.begin == d(29, 10, 18) && voetbal?.minuten == 75, "voetbal 18:00 tot 19:15", kort(voetbal))
    // Vanaf nu (dinsdag 27 okt, 14:00). Over twee weken is dinsdag 10 november.
    plan("over twee weken tandarts om 10 uur", .afspraak, titel: "Tandarts", dag: d(10, 11), begin: d(10, 11, 10))
    plan("zet over twee weken op dinsdag om 11 uur de kapper in mijn agenda", .afspraak, titel: "Kapper", dag: d(10, 11), begin: d(10, 11, 11))
    plan("over 3 dagen om kwart over 2 bank", .afspraak, titel: "Bank", dag: d(30), begin: d(30, 10, 14, 15))
    plan("herinner me over 10 minuten aan de oven", .herinnering, titel: "Aan de oven", dag: d(27), begin: d(27, 10, 14, 10))
    plan("herinner me over een uur om de was eruit te halen", .herinnering, titel: "Was eruit halen", dag: d(27), begin: d(27, 10, 15))
    plan("herinner me over een kwartier aan de thee", .herinnering, titel: "Aan de thee", dag: d(27), begin: d(27, 10, 14, 15))
    plan("remind me in 2 hours to call mom", .herinnering, titel: "Call mom", dag: d(27), begin: d(27, 10, 16))
    // Iets veranderen is geen nieuwe afspraak ("Maak" om 21:00, "Verzet de tandarts van naar").
    niets("maak het 21:00")
    niets("nee, maak er 14:00 van")
    niets("Verzet de tandarts van morgen naar 15:00")
    niets("verplaats de kapper naar vrijdag")
    niets("make it 9pm")
    // Dagtoets 29 okt (docs/testen/2026-10-29-uitvoering): een zekere kaart die ↩ meteen opslaat, moet kloppen.
    // K06: "de dag ervoor" wijst naar de brief in het gesprek; die dag kent de kaart niet.
    niets("Herinner me de dag ervoor om 9 uur")
    niets("remind me the day before at 9")
    niets("zet het een dag van tevoren in mijn agenda")
    // K10: meer dagen of de hele dag kan de kaart niet ("Vakantie 9 tot met 2027 Als Hele Dagen" om 9:00).
    niets("Zet vakantie 9 tot en met 16 april 2027 als hele dagen in mijn agenda")
    niets("vakantie 9 t/m 16 april")
    niets("studiedag 13 november de hele dag")
    // Een tijdvak op één dag blijft een kaart.
    let noor = Vormen.herken("Zet donderdag 12 november van 14:00 tot 15:30 vergadering met Noor in mijn agenda", nu: nu)
    check(noor?.zeker == true && noor?.begin == d(12, 11, 14) && noor?.minuten == 90, "K02 vergadering met Noor 14:00–15:30", kort(noor))
    // K09: "vanaf volgende week": de eerste keer is dinsdag 3 november (nu is dinsdag 27 okt), niet deze week.
    let voetbalReeks = Vormen.herken("Plan vanaf volgende week elke dinsdag en donderdag voetbaltraining van 18:00 tot 19:15", nu: nu)
    check(voetbalReeks?.titel == "Voetbaltraining" && voetbalReeks?.begin == d(3, 11, 18) && voetbalReeks?.minuten == 75
          && voetbalReeks?.herhaling?.weekdagen == [3, 5], "K09 voetbaltraining vanaf volgende week", kort(voetbalReeks))
    let deze = Vormen.herken("elke dinsdag en donderdag voetbal van 18:00 tot 19:15", nu: nu)
    check(deze?.begin == d(27, 10, 18), "zonder 'vanaf volgende week' gewoon vandaag 18:00", kort(deze))
    // K12: 12 november 2026 is een donderdag. Melo vraagt welke dag; een passende weekdag geeft geen vraag.
    let vraag = Vormen.weekdagVraag("Zet vrijdag 12 november 2026 om 14:00 in mijn agenda", nu: nu) ?? ""
    check(vraag.contains("12") && vraag.contains("13"), "K12 weekdag past niet: vraag met 12 en 13 november", vraag)
    check(Vormen.weekdagVraag("Zet donderdag 12 november om 14:00 in mijn agenda", nu: nu) == nil, "passende weekdag: geen vraag")
    check(Vormen.weekdagVraag("Zet morgen om 10:00 tandarts in mijn agenda", nu: nu) == nil, "geen datum: geen vraag")
    // R28b, R04, R30: een jaartal telt, een dag die niet bestaat is geen dag, een mededeling is geen opdracht.
    let schrikkel = Vormen.herken("Zet 29 februari 2028 om 10:00 schrikkeldag in mijn agenda", nu: nu)
    check(schrikkel?.titel == "Schrikkeldag" && schrikkel?.begin == k.date(from: DateComponents(year: 2028, month: 2, day: 29, hour: 10)), "R28b 29 februari 2028", kort(schrikkel))
    let kerst27 = Vormen.herken("kerst 25 december 2027 om 18:00", nu: nu)
    check(kerst27?.begin == k.date(from: DateComponents(year: 2027, month: 12, day: 25, hour: 18)) && kerst27?.titel == "Kerst", "25 december 2027: dat jaar", kort(kerst27))
    check(Vormen.herken("31 februari om 10:00", nu: nu)?.zeker != true, "R04 31 februari: geen zekere kaart", kort(Vormen.herken("31 februari om 10:00", nu: nu)))
    check(Vormen.weekdagVraag("31 februari om 10:00", nu: nu)?.contains("31 februari") == true, "R04 31 februari: Melo vraagt welke dag", Vormen.weekdagVraag("31 februari om 10:00", nu: nu) ?? "nil")
    // TestFlight 58 (18 nov): een datum zonder spatie ("28november") gaf "„28november” bestaat niet", ook met "28 November 2026" erachter.
    check(Vormen.datumSpatie("28november") == "28 november" && Vormen.datumSpatie("28.November") == "28. November"
          && Vormen.datumSpatie("november28 om 10:00") == "november 28 om 10:00" && Vormen.datumSpatie("3sep") == "3 sep", "datum zonder spatie: spatie erbij",
          Vormen.datumSpatie("28november") + " | " + Vormen.datumSpatie("28.November") + " | " + Vormen.datumSpatie("november28 om 10:00"))
    check(Vormen.datumSpatie("covid19 a28nov dec2026 10:30") == "covid19 a28nov dec2026 10:30", "geen maand of vast aan een woord: blijft", Vormen.datumSpatie("covid19 a28nov dec2026 10:30"))
    let kiek = "Zet in mijn agenda 28november \u{201C}date met kiek\u{201D} 19:00"
    check(Vormen.weekdagVraag(kiek, nu: nu) == nil, "28november: geen vraag welke dag", Vormen.weekdagVraag(kiek, nu: nu) ?? "nil")
    check(Vormen.weekdagVraag(kiek + " 28 November 2026", nu: nu) == nil, "28november + 28 November 2026: geen vraag", Vormen.weekdagVraag(kiek + " 28 November 2026", nu: nu) ?? "nil")
    let kiekKaart = Vormen.herken(kiek, nu: nu)
    check(kiekKaart?.begin == k.date(from: DateComponents(year: 2026, month: 11, day: 28, hour: 19)) && kiekKaart?.titel.lowercased().contains("date") == true,
          "28november 19:00: kaart op 28 november 19:00", kort(kiekKaart))
    check(Plannen.dag("28november", nu: nu) == k.date(from: DateComponents(year: 2026, month: 11, day: 28)) && Plannen.dag("november28", nu: nu) == k.date(from: DateComponents(year: 2026, month: 11, day: 28)),
          "Plannen.dag 28november en november28")
    check(Vormen.weekdagVraag("31februari om 10:00", nu: nu)?.contains("31 februari") == true, "31februari: nog steeds de vraag welke dag", Vormen.weekdagVraag("31februari om 10:00", nu: nu) ?? "nil")
    check(Vormen.herken("Zet zondag 29 maart 2026 om 02:30 een test in mijn agenda", nu: nu)?.zeker != true, "R29 een dag in het verleden: niet zeker")
    niets("Noor is op 14 maart jarig")
    plan("Noor jarig 14 maart", .afspraak, titel: "Noor jarig", dag: k.date(from: DateComponents(year: 2027, month: 3, day: 14))!, begin: k.date(from: DateComponents(year: 2027, month: 3, day: 14, hour: 9))!)
    // R05: twee dingen op twee dagen zijn geen één afspraak.
    niets("Morgen tandarts om 9 en vrijdag bioscoop om 20")
    plan("vrijdag 13 november etentje 19:00", .afspraak, titel: "Etentje", dag: d(13, 11), begin: d(13, 11, 19))
    // R09: eerlijk verdelen in centen; de delen tellen weer op tot het bedrag.
    let drie = Vormen.herken("Verdeel € 66,50 eerlijk over drie personen, tot op de cent", nu: nu)
    check(drie?.soort == .som && drie?.uitkomst == "1 × " + Vormen.euro(22.17) + L(" en ", " and ", " und ") + "2 × " + Vormen.euro(22.16)
          || drie?.uitkomst == "2 × " + Vormen.euro(22.17) + L(" en ", " and ", " und ") + "1 × " + Vormen.euro(22.16), "R09 € 66,50 over drie", kort(drie))
    // K18, R27: een percentage van een bedrag rekent de app zelf, met het totaal bij een fooi.
    let fooi = Vormen.herken("Hoeveel is 15% fooi op € 84,60?", nu: nu)
    check(fooi?.uitkomst == Vormen.euro(12.69) + L(" fooi, samen ", " tip, total ", " Trinkgeld, zusammen ") + Vormen.euro(97.29), "K18 15% fooi op € 84,60", kort(fooi))
    let trinkgeld = Vormen.herken("Wie viel sind 15 % Trinkgeld auf 64,20 €?", nu: nu)
    check(trinkgeld?.uitkomst.hasPrefix(Vormen.euro(9.63)) == true, "R27 15 % Trinkgeld auf 64,20 €", kort(trinkgeld))
    // "17 x 23": keer, op de typkaart (harnas 4 nov).
    check(Vormen.herken("wat is 17 x 23", nu: nu)?.uitkomst == "391", "17 x 23 = 391", kort(Vormen.herken("wat is 17 x 23", nu: nu)))
    let btw = Vormen.herken("21% btw over 100", nu: nu)
    check(btw?.uitkomst == "21", "21% btw over 100 = 21", kort(btw))
    let zes = Vormen.herken("Verdeel € 84,60 over 6 personen", nu: nu)
    check(zes?.uitkomst == Vormen.euro(14.10) + L(" per persoon", " each", " pro Person"), "R08 € 84,60 over 6 blijft € 14,10 per persoon", kort(zes))
    // Een periode (29 okt, foto van een skireis): eerste en laatste dag; de typkaart laat hem aan Melo.
    func periode(_ t: String) -> String {
      guard let p = Vormen.periode(t, nu: nu) else { return "nil" }
      let f = DateFormatter(); f.dateFormat = "d-M-yyyy"; return f.string(from: p.van) + " " + f.string(from: p.tot)
    }
    for (t, verwacht) in [("De skireis zal plaatsvinden van vrijdag 9 april tot en met vrijdag 16 april 2027, dit is inclusief reisdagen.", "9-4-2027 16-4-2027"),
                          ("vakantie 9 t/m 16 april", "9-4-2027 16-4-2027"), ("kamp 30 oktober - 2 november", "30-10-2026 2-11-2026"),
                          ("kerst bij oma 26-12 t/m 2-1", "26-12-2026 2-1-2027"), ("28 december tot 3 januari skiën", "28-12-2026 3-1-2027"),
                          ("van 14:00 tot 15:30", "nil"), ("9 tot 16 uur werken", "nil"), ("kapper 18-11 om 16:30", "nil")] {
      check(periode(t) == verwacht, "periode \"\(t)\" → \(verwacht)", "kreeg \(periode(t))")
    }
    niets("vakantie 9 t/m 16 april")

    // Beleefd gevraagd is ook een opdracht (27 okt: "zet het in mijn agenda" deed niets). Woensdag 28 oktober.
    plan("kun je tandarts morgen om 10 in mijn agenda zetten", .afspraak, titel: "Tandarts", dag: d(28), begin: d(28, 10, 10))
    plan("wil je een afspraak maken met de tandarts morgen om 10", .afspraak, titel: "Tandarts", dag: d(28), begin: d(28, 10, 10))
    plan("maak een afspraak tandarts morgen 10 uur", .afspraak, titel: "Tandarts", dag: d(28), begin: d(28, 10, 10))
    plan("zet in mijn agenda: tandarts morgen 10:00", .afspraak, titel: "Tandarts", dag: d(28), begin: d(28, 10, 10))
    plan("can you add dentist tomorrow at 10 to my calendar", .afspraak, titel: "Dentist", dag: d(28), begin: d(28, 10, 10))
    plan("put dentist tomorrow at 10 in my calendar", .afspraak, titel: "Dentist", dag: d(28), begin: d(28, 10, 10))
    plan("kannst du Zahnarzt morgen um 10 in meinen Kalender eintragen", .afspraak, titel: "Zahnarzt", dag: d(28), begin: d(28, 10, 10))
    // "het" en "dit" verwijzen naar het gesprek: dat weet Melo, niet de kaart. Een echte vraag blijft een vraag.
    // "ik moet … betalen" met een dag: een herinnering (proef 28 okt). Zondag 15 november.
    plan("Ik moet de rekening van de tandarts van 89 euro voor 15 november betalen", .herinnering, titel: "Rekening van de tandarts van 89 euro betalen", dag: d(15, 11), begin: nil)
    plan("ik moet vrijdag de huur overmaken", .herinnering, titel: "Huur overmaken", dag: d(30), begin: nil)
    niets("ik moet nadenken over mijn baan")
    niets("zet het in mijn agenda")
    niets("kun je me helpen met mijn agenda?")
    niets("kun je uitleggen hoe een agenda werkt?")
    // Herinneringen.
    plan("herinner me morgen om 9 de huur te betalen", .herinnering, titel: "Huur betalen", dag: d(28), begin: d(28, 10, 9))
    niets("remind me to pay rent tomorrow")   // 17 nov: zonder tijd geen kaart, Melo vraagt hoe laat (HerinnerGesprek)
    plan("erinnere mich morgen an die Miete", .herinnering, titel: "Miete", dag: d(28), begin: nil)
    plan("bel mama om 3", .herinnering, titel: "Bel mama", dag: d(27), begin: d(27, 10, 15))
    plan("call mom tomorrow 6pm", .herinnering, titel: "Call mom", dag: d(28), begin: d(28, 10, 18))
    plan("bel mama", .herinnering, titel: "Bel mama", dag: d(27), begin: nil, zeker: false)
    plan("vergeet niet de plantjes water te geven", .herinnering, titel: "Plantjes water geven", dag: d(27), begin: nil)

    // Lijsten.
    func lijst(_ t: String, _ titel: String, _ items: [String], zeker: Bool = true) {
      let v = Vormen.herken(t, nu: nu)
      check(v?.soort == .lijst && v?.titel == titel && v?.items == items && v?.zeker == zeker, t, kort(v))
    }
    lijst("boodschappen: melk, eieren, brood en koffie", "Boodschappen", ["Melk", "Eieren", "Brood", "Koffie"])
    lijst("buy milk, eggs, bread and coffee", "Shopping", ["Milk", "Eggs", "Bread", "Coffee"])
    lijst("Einkaufen: Milch, Eier, Brot und Kaffee", "Einkaufen", ["Milch", "Eier", "Brot", "Kaffee"])
    lijst("koop melk en eieren", "Boodschappen", ["Melk", "Eieren"], zeker: false)
    let morgenLijst = Vormen.herken("boodschappen morgen: melk, kaas, appels", nu: nu)
    check(morgenLijst?.soort == .lijst && morgenLijst?.titel == "Boodschappen" && morgenLijst?.items == ["Melk", "Kaas", "Appels"] && morgenLijst?.dag == d(28),
          "lijst met kop en dag", kort(morgenLijst))
    lijst("koop morgen melk, kaas en appels", "Boodschappen", ["Melk", "Kaas", "Appels"])

    // Sommen.
    func som(_ t: String, _ uit: String) {
      let v = Vormen.herken(t, nu: nu)
      check(v?.soort == .som && v?.uitkomst.hasPrefix(uit) == true, t, kort(v))
    }
    som("18% van 3450", "621")
    som("18% of 3450", "621")
    som("12 * 14", "168")
    som("Wat is 12 keer 14", "168")
    som("(3 + 4)^2", "49")
    som("verdeel 84 over 3", "28")
    som("split 2400 between 3", "800")
    som("√144", "12")
    // In elke taal dezelfde getallen; de opmaak ("of"/"or", komma/punt) volgt de taal.
    func getallen(_ t: String, _ delen: [String]) {
      let v = Vormen.herken(t, nu: nu)
      check(v?.soort == .som && delen.allSatisfy { v?.uitkomst.contains($0) == true }, t, kort(v))
    }
    getallen("(1250 - 180) * 1,21 / 4", ["323", "675"])
    getallen("verdeel €247,50 over 6", ["41", "25"])
    getallen("x² - 5x + 6 = 0", ["x = 2", "x = 3"])
    let x = Vormen.herken("3x + 7 = 22", nu: nu)
    check(x?.soort == .som && x?.uitkomst.contains("5") == true, "3x + 7 = 22", kort(x))

    // VormHerhaling (27 okt). Dinsdag 27 oktober 14:00; maandag is 2 november.
    func herhaal(_ t: String, _ soort: VormSoort, titel: String, dag: Date, begin: Date?, _ h: VormHerhaling) {
      let v = Vormen.herken(t, nu: nu)
      check(v?.soort == soort && v?.titel == titel && v?.dag == dag && v?.begin == begin && v?.herhaling == h && v?.zeker == true,
            t, kort(v) + " herhaling=\(v?.herhaling.map { "\($0)" } ?? "-")")
    }
    herhaal("elke maandag 9:00 sport", .afspraak, titel: "Sport", dag: d(2, 11), begin: d(2, 11, 9), VormHerhaling(elke: .week, weekdagen: [2]))
    // Vandaag telt mee als de tijd nog komt.
    herhaal("every tuesday at 6pm yoga", .afspraak, titel: "Yoga", dag: d(27), begin: d(27, 10, 18), VormHerhaling(elke: .week, weekdagen: [3]))
    herhaal("elke dinsdag om 10:00 teamoverleg", .afspraak, titel: "Teamoverleg", dag: d(3, 11), begin: d(3, 11, 10), VormHerhaling(elke: .week, weekdagen: [3]))
    herhaal("jeden Montag und Donnerstag um 19 Uhr Training", .afspraak, titel: "Training", dag: d(29), begin: d(29, 10, 19), VormHerhaling(elke: .week, weekdagen: [2, 5]))
    herhaal("elke maandag, woensdag en vrijdag om 7:00 zwemmen", .afspraak, titel: "Zwemmen", dag: d(28), begin: d(28, 10, 7), VormHerhaling(elke: .week, weekdagen: [2, 4, 6]))
    herhaal("remind me every friday at 5pm to water the plants", .herinnering, titel: "Water the plants", dag: d(30), begin: d(30, 10, 17), VormHerhaling(elke: .week, weekdagen: [6]))
    herhaal("herinner me elke dag om 8:00 mijn pil te nemen", .herinnering, titel: "Mijn pil nemen", dag: d(28), begin: d(28, 10, 8), VormHerhaling(elke: .dag))
    herhaal("elke werkdag om 8:30 standup", .afspraak, titel: "Standup", dag: d(28), begin: d(28, 10, 8, 30), VormHerhaling(elke: .week, weekdagen: VormHerhaling.werkdagen))
    herhaal("elke ochtend om 7 hardlopen", .afspraak, titel: "Hardlopen", dag: d(28), begin: d(28, 10, 7), VormHerhaling(elke: .dag))
    herhaal("elke avond om 10 tanden poetsen", .afspraak, titel: "Tanden poetsen", dag: d(27), begin: d(27, 10, 22), VormHerhaling(elke: .dag))
    herhaal("every other friday 4pm team drinks", .afspraak, titel: "Team drinks", dag: d(30), begin: d(30, 10, 16), VormHerhaling(elke: .week, om: 2, weekdagen: [6]))
    herhaal("om de week op vrijdag 16:00 borrel", .afspraak, titel: "Borrel", dag: d(30), begin: d(30, 10, 16), VormHerhaling(elke: .week, om: 2, weekdagen: [6]))
    herhaal("betaal huur elke maand op de 1e", .herinnering, titel: "Betaal huur", dag: d(1, 11), begin: nil, VormHerhaling(elke: .maand, dagVanMaand: 1))
    herhaal("verjaardag oma elk jaar op 28 oktober", .afspraak, titel: "Verjaardag oma", dag: d(28), begin: d(28, 10, 9), VormHerhaling(elke: .jaar))
    herhaal("maandags 19:00 voetbal", .afspraak, titel: "Voetbal", dag: d(2, 11), begin: d(2, 11, 19), VormHerhaling(elke: .week, weekdagen: [2]))
    herhaal("wekelijks overleg met Noor donderdag 11:00", .afspraak, titel: "Overleg", dag: d(29), begin: d(29, 10, 11), VormHerhaling(elke: .week))
    // Geen herhaling: "om de hoek" is een plek, geen "om de week".
    let hoek = Vormen.herken("koffie om de hoek morgen om 10:00", nu: nu)
    check(hoek?.soort == .afspraak && hoek?.herhaling == nil && hoek?.begin == d(28, 10, 10), "koffie om de hoek", kort(hoek))
    // Werk voor Melo zelf blijft een taak.
    niets("every morning at 8 summarize my inbox")
    niets("elke vrijdag kijk of er nieuwe facturen zijn")
    niets("jeden Morgen um 7 fasse meine Mails zusammen")
    niets("elke ochtend")

    // De chip: zo leest een mens het, in de taal van de app.
    func chip(_ h: VormHerhaling, _ dag: Date, _ verwacht: String) { check(h.tekst(dag) == verwacht, "chip " + verwacht, h.tekst(dag)) }
    // In de andere talen (16 nov): de dag in die taal ("毎月曜日"), zoals de app hem schrijft. De toets zette eerst de Engelse
    // naam in het Japanse sjabloon ("毎Monday") en keurde zo de goede chip af.
    let ander = ![.nl, .en, .de].contains(MeloTaal.nu)
    func wd(_ i: Int, _ en: String) -> String { guard ander else { return en }; let f = DateFormatter(); f.locale = MeloTaal.nu.locale; return f.weekdaySymbols[i - 1] }
    chip(VormHerhaling(elke: .week, weekdagen: [2]), d(2, 11), rekenTekst("Elke maandag", "Every \(wd(2, "Monday"))", "Jeden Montag"))
    chip(VormHerhaling(elke: .week, weekdagen: [2, 5]), d(2, 11), rekenTekst("Elke maandag en donderdag", "Every \(wd(2, "Monday"))\(rekenTekst(" en ", " and ", " und "))\(wd(5, "Thursday"))", "Jeden Montag und Donnerstag"))
    chip(VormHerhaling(elke: .week, om: 2, weekdagen: [6]), d(30), rekenTekst("Om de week op vrijdag", "Every other \(wd(6, "Friday"))", "Jeden zweiten Freitag"))
    chip(VormHerhaling(elke: .week, weekdagen: VormHerhaling.werkdagen), d(28), rekenTekst("Elke werkdag", "Every weekday", "Jeden Werktag"))
    chip(VormHerhaling(elke: .week), d(29), rekenTekst("Elke donderdag", "Every \(wd(5, "Thursday"))", "Jeden Donnerstag"))
    chip(VormHerhaling(elke: .maand, dagVanMaand: 1), d(1, 11), rekenTekst("Elke maand op de 1e", ander ? "Monthly on day 1" : "Monthly on the 1st", "Monatlich am 1."))
    chip(VormHerhaling(elke: .dag), d(28), rekenTekst("Elke dag", "Every day", "Jeden Tag"))

    // Botsing: wat er al staat. Vrijdag 30 oktober Padel 19:30–21:00.
    let padel = BezetBlok(titel: "Padel", begin: d(30, 10, 19, 30), eind: d(30, 10, 21))
    let kapper = BezetBlok(titel: "Kapper", begin: d(30, 10, 20, 30), eind: d(30, 10, 21))
    check(Vormen.botsing(d(30, 10, 20), minuten: 60, met: [kapper, padel]) == padel, "botst met de eerste: Padel")
    check(Vormen.botsing(d(30, 10, 21), minuten: 60, met: [padel]) == nil, "aansluitend botst niet")
    check(Vormen.botsing(d(30, 10, 18, 30), minuten: 60, met: [padel]) == nil, "eindigt als Padel begint: geen botsing")
    // Een lang blok (stage 09:00–17:30) is achtergrond: geen botsing; een korte afspraak erin wel (5 nov).
    let stage = BezetBlok(titel: "Stage", begin: d(30, 10, 9), eind: d(30, 10, 17, 30))
    check(Vormen.botsing(d(30, 10, 14), minuten: 60, met: [stage]) == nil, "stage van 8,5 uur botst niet")
    let lunch = BezetBlok(titel: "Lunch", begin: d(30, 10, 13), eind: d(30, 10, 14, 30))
    check(Vormen.botsing(d(30, 10, 14), minuten: 60, met: [stage, lunch]) == lunch, "binnen de stage botst de lunch wel")
    check(Vormen.botsing(d(30, 10, 18, 30), minuten: 90, met: [padel]) == padel, "loopt door in Padel")
    check(Vormen.botsingTekst(padel).contains("Padel"), "tekst noemt de afspraak", Vormen.botsingTekst(padel))
    check(Vormen.botsingTekst(BezetBlok(titel: " ", begin: padel.begin, eind: padel.eind)).count > 10, "zonder titel: een afspraak")

    // Geen kaart: vragen, terugkerende taken, losse getallen, gewone zinnen.
    niets("wanneer heb ik morgen tijd?")
    niets("wat staat er deze week in mijn agenda")
    niets("elke ochtend om 7:30 mijn dag klaarzetten")
    niets("hoe gaat het")
    niets("kan je mijn week plannen")
    niets("plan mijn week")
    niets("28-10")
    niets("06-12345678")
    niets("20:00")
    niets("schrijf een mail aan de verhuurder over de lekkage, de verwarming en de deur")
    niets("ik voel me niet zo lekker vandaag, wat kan ik doen")
    niets("/")
    niets("hi")

    // Een datum maakt nog geen afspraak (8 nov: "echt alles finetunen"). Vragen, zoeken, rekenen, uitleggen, vertalen,
    // het weer en boeken of kaartjes halen zijn voor Melo of de reiskaart. Op de code van 7 nov gaven 27 van deze zinnen een
    // zekere afspraakkaart ("Hoeveel dagen tot", "Weer", "Zoek restaurants"), en ↩ zette die in Agenda. Nu: geen enkele.
    let geenAfspraak = [
      "wat is het weer vrijdag",
      "hoeveel dagen tot 12 december",
      "is de AH open op zondag",
      "wanneer is koningsdag",
      "wat gebeurde er op 5 mei",
      "boek een vlucht naar Rome op 3 maart",
      "bereken mijn vakantiedagen tot 31 december",
      "verlengt mijn abonnement op 1 januari?",
      "vertaal naar het Duits: ik kom vrijdag om 8 uur",
      "vertaal ik kom vrijdag om 8 uur naar het Engels",
      "schrijf een mail aan de verhuurder dat ik op 1 december verhuis",
      "schrijf een mail aan Sanne dat de vergadering vrijdag om 10 uur is",
      "regent het morgen in Utrecht",
      "weer morgen in Utrecht",
      "hoe laat gaat de zon morgen onder",
      "maak een samenvatting van de vergadering van dinsdag",
      "geef me een recept voor zondag",
      "hoeveel kost een kaartje voor de Efteling op 20 december",
      "welke dag is 12 december",
      "tel 30 dagen op bij 12 december",
      "zoek restaurants in Utrecht voor zaterdag",
      "dagen tot kerst",
      "openingstijden Jumbo zondag",
      "vertel me iets leuks over 5 mei",
      "leg uit wat er op 4 mei gebeurt",
      "reken uit hoeveel weken het is tot 1 maart",
      "haal voor mij een ticket voor Rijksmuseum 12 december",
      "zoek een trein naar Utrecht morgen om 9",
      "check of mijn pakket morgen komt",
      "what's the weather on friday",
      "weather tomorrow in London",
      "how many days until december 12",
      "is the store open on sunday",
      "when is kings day",
      "what happened on may 5",
      "book a flight to rome on march 3",
      "calculate my vacation days until december 31",
      "does my subscription renew on january 1?",
      "translate see you friday at 8 into dutch",
      "write an email to my landlord that I'm moving out on december 1",
      "summarize the meeting from tuesday",
      "find me a restaurant for saturday at 8",
      "add 30 days to december 12",
      "get me tickets for the Rijksmuseum on december 12",
      "explain what happens on may 4",
      "wie wird das Wetter am Freitag",
      "Wetter morgen in Berlin",
      "wie viele Tage bis zum 12. Dezember",
      "hat der Supermarkt am Sonntag offen",
      "wann ist Königstag",
      "was ist am 5. Mai passiert",
      "buche einen Flug nach Rom am 3. März",
      "schreib Noor am Freitag eine Nachricht",
      "berechne meine Urlaubstage bis 31. Dezember",
      "verlängert sich mein Abo am 1. Januar?",
      "übersetze ins Englische: ich komme Freitag um 8",
      "schreib eine E-Mail an meinen Vermieter, dass ich am 1. Dezember ausziehe",
      "fasse das Meeting von Dienstag zusammen",
      "finde ein Restaurant für Samstag um 20 Uhr",
      "erkläre mir, was am 4. Mai passiert",
      "hoe lang is het nog tot 1 januari",
      "how long until december 25",
      "wie lange noch bis zum 24. Dezember",
      "reserveer een tafel bij Noma vrijdag 20:00",
      "book a table at noma friday 8pm",
      "Rewe offen am Sonntag",
      "AH open zondag",
      "Albert Heijn openingstijden morgen",
      "zeig mir die Termine vom Freitag",
      "show me my calendar for friday",
      "toon mij de afspraken van vrijdag",
      "vertaal 'vrijdag om 8 uur bij de kapper' naar het Engels",
      "kijk of ik vrijdag om 3 vrij ben",
      "schau nach, ob ich am Freitag um 15 Uhr frei bin",
      "vergelijk de prijzen van vrijdag en zaterdag",
      "geef me ideeën voor zaterdagavond",
      "give me ideas for saturday night",
      "erzähl mir was über den 9. November",
    ]
    var vals = 0
    for t in geenAfspraak { let v = Vormen.herken(t, nu: nu); if v != nil { vals += 1 }; check(v == nil, "geen afspraak: " + t, kort(v)) }
    print("Zinnen met een datum die geen afspraak zijn: \(geenAfspraak.count), valse kaarten: \(vals)")
    // Iemand iets sturen op een dag kan Melo niet later voor je doen; een herinnering op die dag wel, en het blijft geen afspraak.
    // Zo ook "bel mama om 3" hierboven.
    plan("stuur Noor vrijdag een bericht", .herinnering, titel: "Stuur Noor een bericht", dag: d(30), begin: nil)
    plan("text Noor on friday", .herinnering, titel: "Text Noor", dag: d(30), begin: nil)
    // En wat er wel een afspraak blijft, ook met die woorden erin.
    plan("check-up bij de tandarts vrijdag 10:00", .afspraak, titel: "Check-up", dag: d(30), begin: d(30, 10, 10), plek: "Tandarts")
    plan("morgen weer sporten om 9", .afspraak, titel: "Weer sporten", dag: d(28), begin: d(28, 10, 9))
    plan("etentje met Toon vrijdag 20:00", .afspraak, titel: "Etentje", dag: d(30), begin: d(30, 10, 20), personen: ["Toon"])
    plan("open dag op school zaterdag 10:00", .afspraak, titel: "Open dag", dag: d(31), begin: d(31, 10, 10), plek: "School")
    plan("zet etentje bij Noma vrijdag 20:00 in mijn agenda", .afspraak, titel: "Etentje", dag: d(30), begin: d(30, 10, 20), plek: "Noma")
    niets("herinner me vrijdag om tickets voor het Rijksmuseum te kopen")   // 17 nov: zonder tijd geen kaart (HerinnerGesprek)

    // Rustig tijdens het typen.
    var volger = VormVolger()
    var laatst: Vorm?
    for n in 1..."dinner with priya friday 8pm".count {
      let t = String("dinner with priya friday 8pm".prefix(n))
      laatst = volger.zie(t, Vormen.herken(t, nu: nu))
      if t == "dinner with priya fri" { check(laatst?.soort == .afspraak, "kaart bij 'fri'", kort(laatst)) }
      if t == "dinner with priya frid" { check(laatst?.soort == .afspraak, "kaart blijft midden in 'frid'", kort(laatst)) }
    }
    check(laatst?.begin == d(30, 10, 20), "eind van het typen: vrijdag 20:00", kort(laatst))
    check(volger.zie("", nil) == nil, "leeg: geen kaart")
    var v2 = VormVolger()
    let a = Vorm(soort: .afspraak, titel: "A"), s = Vorm(soort: .som, titel: "S")
    _ = v2.zie("abc", a)
    check(v2.zie("abcd", s)?.soort == .afspraak, "andere soort wint niet bij één toets")
    check(v2.zie("abcde", s)?.soort == .som, "andere soort wint bij de tweede toets")
    var v3 = VormVolger()
    _ = v3.zie("bel mama", Vormen.herken("bel mama", nu: nu))
    v3.zetVast()
    check(v3.getoond?.zeker == true, "Tab zet een vage kaart vast")
    check(v3.zie("bel mama ", Vormen.herken("bel mama ", nu: nu))?.zeker == true, "vast blijft vast tijdens het typen")

    // K14 (review 30 okt, zoals melo-mac): "nee, maak er 15:00 van" op de afspraak die net is gezet; de duur blijft als die niet genoemd is.
    let noorPunt = PlanPunt(herinnering: false, titel: "Vergadering met Noor", begin: d(12, 11, 14), minuten: 90, plek: "")
    let later = Plannen.aangepast(noorPunt, door: "nee, maak er 15:00 van", nu: nu)
    check(later?.begin == d(12, 11, 15) && later?.minuten == 90 && later?.titel == "Vergadering met Noor", "K14 naar 15:00, 90 min", String(describing: later))
    check(Vormen.treft(Vormen.wijzig, "nee, maak er 15:00 van"), "K14 herkent de correctie")
    let vrijdag = Plannen.aangepast(noorPunt, door: "verzet naar vrijdag", nu: nu)
    check(vrijdag?.begin == d(30, 10, 14), "verzet naar vrijdag: zelfde tijd", String(describing: vrijdag?.begin))
    check(Plannen.aangepast(noorPunt, door: "nee laat maar", nu: nu) == nil, "zonder nieuwe tijd geen kaart")
    check(Plannen.recentGezet() == nil, "zonder gezette afspraak niets te verzetten")
    // Klanttest 1 nov: "Nee, het is de tandarts, om 15:00, en volgende week dus 10 november" werd een nieuwe kaart "Om".
    let omPunt = PlanPunt(herinnering: false, titel: "Om", begin: d(3, 11, 9), minuten: 60, plek: "")
    let zin = "Nee, het is de tandarts, om 15:00, en volgende week dus 10 november"
    check(Vormen.treft(Vormen.wijzig, zin.lowercased()), "correctie met 'het is de …' herkend")
    check(Vormen.herken(zin, nu: nu) == nil, "correctie is geen nieuwe kaart", kort(Vormen.herken(zin, nu: nu)))
    let goedPunt = Plannen.aangepast(omPunt, door: zin, nu: nu)
    check(goedPunt?.titel == "Tandarts" && goedPunt?.begin == d(10, 11, 15), "correctie: Tandarts op 10 nov 15:00", String(describing: goedPunt))
    check(Plannen.aangepast(noorPunt, door: "ik bedoel de tandarts", nu: nu)?.titel == "Tandarts", "alleen een andere naam")
    let zin2 = "Nee, het is om 15:00, en volgende week dus 10 november"
    check(Vormen.treft(Vormen.wijzig, zin2.lowercased()), "correctie 'het is om' herkend")
    check(Plannen.aangepast(PlanPunt(herinnering: false, titel: "Tandarts", begin: d(3, 11, 10), minuten: 60, plek: ""), door: zin2, nu: nu)?.begin == d(10, 11, 15), "het is om 15:00 → 10 nov 15:00")
    check(Plannen.nagekeken("Staat in Agenda: Tandarts, dinsdag 10 nov om 15:00.", gezet: false) == Plannen.nietGepland, "model zegt 'Staat in Agenda' zonder te zetten: eerlijke zin")

    print("\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
