// Toets van Jouw regels en de poort (Gedeeld/JouwRegels.swift, Gedeeld/Poort.swift), 15 nov 2026.
// Zonder netwerk, zonder Sleutelhanger, zonder scherm; de regels alleen in het geheugen (of in een tijdelijk bestand).
import Foundation

@main struct ToetsRegels {
  nonisolated(unsafe) static var goed = 0, fout = 0
  static func zie(_ ok: Bool, _ naam: String, _ extra: @autoclosure () -> String = "") {
    if ok { goed += 1 } else { fout += 1; print("FOUT  \(naam) \(extra())") }
  }

  static func main() {
    var k = Calendar(identifier: .gregorian); k.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
    func dag(_ s: String) -> Date { let f = ISO8601DateFormatter(); f.timeZone = k.timeZone; return f.date(from: s)! }
    let nu = dag("2026-11-16T10:00:00+01:00") // maandag

    // MARK: herkennen
    let nieuw: [(String, RegelSoort)] = [
      ("Mail nooit naar Sanne", .nooitNaar("Sanne")),
      ("mail nooit meer naar sanne@voorbeeld.nl", .nooitNaar("sanne@voorbeeld.nl")),
      ("Stuur nooit iets naar Pieter de Vries", .nooitNaar("Pieter de Vries")),
      ("Never email Mark again", .nooitNaar("Mark")),
      ("Don't ever send anything to Lisa", .nooitNaar("Lisa")),
      ("Plan niets na 22:00", .nietNa(22 * 60)),
      ("plan nooit iets na 22u", .nietNa(22 * 60)),
      ("Geen afspraken na 10 uur 's avonds", .nietNa(22 * 60)),
      ("Don't schedule anything after 10pm", .nietNa(22 * 60)),
      ("Nothing after 21:30 in my calendar please", .nietNa(21 * 60 + 30)),
      ("Plan voortaan niets voor 8 uur", .nietVoor(8 * 60)),
      ("No meetings before 9am", .nietVoor(9 * 60)),
      ("Plan nooit iets in het weekend", .nietInWeekend),
      ("Geen afspraken in het weekend", .nietInWeekend),
      ("Verwijder nooit mijn mails", .nooitVerwijderen),
      ("Never delete anything", .nooitVerwijderen),
    ]
    for (z, s) in nieuw { let o = JouwRegels.herken(z); zie(o == .nieuw(s), "herken: \(z)", "\(String(describing: o))") }

    let intrek: [(String, RegelSoort)] = [
      ("Je mag weer mailen naar Sanne", .nooitNaar("Sanne")),
      ("Je mag weer na 22:00 plannen", .nietNa(22 * 60)),
      ("Vergeet de regel over het weekend", .nietInWeekend),
    ]
    for (z, s) in intrek { let o = JouwRegels.herken(z); zie(o == .intrekken(s), "intrekken: \(z)", "\(String(describing: o))") }

    let geen = ["Schrijf een korte, vriendelijke mail om een afspraak te verzetten. Gebruik geen invulvelden.", "Mail Sanne dat ik later ben", "Waarom plan je niets na 22:00?", "Mail ik nooit naar Sanne?", "Plan een afspraak morgen na 14:00",
                "Plan geen afspraak morgen na 14:00", "Ik wil nooit meer zo moe zijn", "Wat zijn mijn regels", "Stuur nooit meer reclame",
                "Don't email me spam", "Heb ik mail van Sanne?", "Zet de mails van LinkedIn naar spam", "Verwijder de mail van Bol"]
    for z in geen { let o = JouwRegels.herken(z); zie(o == nil, "geen regel: \(z)", "\(String(describing: o))") }

    // MARK: status en geschiedenis
    let r = JouwRegels(bestand: nil)
    zie(r.verwerk("Plan niets na 22:00", nu: nu)?.hasPrefix("Regel bewaard") == true, "bewaard")
    zie(r.verwerk("Plan niets na 22:00", nu: nu)?.hasPrefix("Die regel geldt al") == true, "dubbel")
    zie(r.actief.count == 1, "één actief na dubbel")
    zie(r.verwerk("Plan niets na 21:00", nu: nu.addingTimeInterval(60))?.hasPrefix("Regel aangepast") == true, "vervangen zin")
    zie(r.actief.map(\.soort) == [.nietNa(21 * 60)], "alleen 21:00 actief")
    let oud = r.alle.first { $0.soort == .nietNa(22 * 60) }
    zie(oud?.status == .vervangen, "22:00 vervangen")
    zie(oud?.geschiedenis.map(\.wat) == [.aangemaakt, .vervangen], "geschiedenis oud")
    zie(oud?.geschiedenis.last?.door == r.actief.first?.id, "verwijzing naar de nieuwe")
    _ = r.verwerk("Mail nooit naar Sanne", nu: nu)
    zie(r.actief.count == 2, "twee actief")
    zie(r.verwerk("Je mag weer mailen naar sanne", nu: nu)?.hasPrefix("Regel ingetrokken") == true, "ingetrokken (hoofdletters maken niet uit)")
    zie(r.alle.first { $0.soort == .nooitNaar("Sanne") }?.status == .ingetrokken, "status ingetrokken")
    zie(r.verwerk("Je mag weer mailen naar Pieter", nu: nu) == "Die regel had ik niet.", "intrekken zonder regel")
    zie(r.eerder.count == 2, "eerder: vervangen en ingetrokken")
    let terug = r.zetTerug(r.alle.first { $0.soort == .nooitNaar("Sanne") }!.id, nu: nu)
    zie(terug?.status == .actief && r.actief.count == 2, "zet terug")

    // Bewaren in een bestand en weer lezen.
    let pad = FileManager.default.temporaryDirectory.appending(path: "toets-regels-\(UUID().uuidString).json")
    let b = JouwRegels(bestand: pad)
    b.voegToe(.nietInWeekend, zin: "Plan nooit iets in het weekend", nu: nu)
    b.voegToe(.nietNa(1320), zin: "Plan niets na 22:00", nu: nu)
    b.trekIn(b.actief[0].id, zin: "vergeet het weekend", nu: nu)
    // 16 nov: het bestand moet er echt staan (eerder ging een mislukte schrijfpoging stil verloren en hing deze toets af van
    // waar hij draaide: buiten een app-container kan macOS geen .completeFileProtection).
    zie(FileManager.default.fileExists(atPath: pad.path), "bewaard: het bestand staat er")
    let b2 = JouwRegels(bestand: pad)
    zie(b2.alle == b.alle && b2.actief.map(\.soort) == [.nietNa(1320)], "bewaard en gelezen", "\(b2.alle.count) van \(b.alle.count)")
    try? FileManager.default.removeItem(at: pad)
    try? FileManager.default.removeItem(at: pad)

    // MARK: regels tegen handelingen
    let s = JouwRegels(bestand: nil)
    s.voegToe(.nooitNaar("Sanne"), zin: "x"); s.voegToe(.nooitNaar("boss@werk.nl"), zin: "x"); s.voegToe(.nietNa(1320), zin: "x")
    s.voegToe(.nietVoor(480), zin: "x"); s.voegToe(.nietInWeekend, zin: "x"); s.voegToe(.nooitVerwijderen, zin: "x")
    func iv(_ a: String, _ e: String) -> DateInterval { DateInterval(start: dag(a), end: dag(e)) }
    let gevallen: [(Handeling, Bool, String)] = [
      (.init(soort: .versturen, dienst: "outlook", aan: ["Sanne de Vries <sanne@x.nl>"]), true, "naam in ontvanger"),
      (.init(soort: .versturen, dienst: "outlook", aan: ["Sannemarie <sm@x.nl>"]), false, "ander woord"),
      (.init(soort: .versturen, dienst: "outlook", aan: ["Baas <boss@werk.nl>"]), true, "adres"),
      (.init(soort: .versturen, dienst: "outlook", aan: ["bigboss@werk.nl"]), false, "ander adres"),
      (.init(soort: .plannen, dienst: "agenda", wanneer: [iv("2026-11-16T21:00:00+01:00", "2026-11-16T22:00:00+01:00")]), false, "eindigt om 22:00"),
      (.init(soort: .plannen, dienst: "agenda", wanneer: [iv("2026-11-16T21:30:00+01:00", "2026-11-16T22:30:00+01:00")]), true, "loopt over 22:00"),
      (.init(soort: .plannen, dienst: "agenda", wanneer: [iv("2026-11-16T23:00:00+01:00", "2026-11-17T00:30:00+01:00")]), true, "over middernacht"),
      (.init(soort: .plannen, dienst: "agenda", wanneer: [iv("2026-11-16T07:30:00+01:00", "2026-11-16T08:30:00+01:00")]), true, "voor 8"),
      (.init(soort: .plannen, dienst: "agenda", wanneer: [iv("2026-11-21T10:00:00+01:00", "2026-11-21T11:00:00+01:00")]), true, "zaterdag"),
      (.init(soort: .plannen, dienst: "agenda", wanneer: [iv("2026-11-16T10:00:00+01:00", "2026-11-16T11:00:00+01:00")]), false, "maandag 10"),
      (.init(soort: .verwijderen, dienst: "icloud", doelen: ["1"]), true, "verwijderen"),
      (.init(soort: .verplaatsen, dienst: "icloud", doelen: ["1"]), false, "archiveren mag"),
      (.init(soort: .wijzigen, dienst: "agenda", doelen: ["e1"], wanneer: [iv("2026-11-16T22:00:00+01:00", "2026-11-16T23:00:00+01:00")]), true, "verzetten na 22:00"),
      (.init(soort: .versturen, dienst: "agenda", doelen: ["e1"], aan: ["Sanne de Vries"]), true, "uitnodiging beantwoorden aan Sanne"),
      (.init(soort: .verwijderen, dienst: "agenda", doelen: ["e1"], wanneer: [iv("2026-11-16T22:00:00+01:00", "2026-11-16T23:00:00+01:00")]), true, "afzeggen: alleen nooit verwijderen"),
    ]
    for (h, verboden, naam) in gevallen { zie((s.botst(h, kalender: k) != nil) == verboden, "regel: \(naam)") }

    // MARK: de poort
    Poort.regels = { s }
    Poort.inProef = false
    Poort.leeg()
    let mail = Handeling(soort: .verplaatsen, dienst: "icloud", doelen: ["icloud:1", "icloud:2"])
    zie(Poort.mag(mail, nil) == .nee(Poort.geenTik), "zonder tik: nee")
    let t = Poort.naTik(mail)
    zie(Poort.mag(mail.alleen(["icloud:1"]), t) == .ja, "met tik, subset: ja")
    zie(Poort.mag(mail.alleen(["icloud:1"]), t) == .nee(Poort.geenTik), "tweede keer: nee")
    // Een lijst: elke aangevinkte rij één keer, rij voor rij (bestanden, agenda).
    let tr = Poort.naTik(mail)
    zie(Poort.mag(mail.alleen(["icloud:1"]), tr) == .ja, "rij 1 met tik")
    zie(Poort.mag(mail.alleen(["icloud:1"]), tr) == .nee(Poort.geenTik), "rij 1 nog eens: nee")
    zie(Poort.mag(mail.alleen(["icloud:2"]), tr) == .ja, "rij 2 met dezelfde tik")
    zie(Poort.mag(mail.alleen(["icloud:2"]), tr) == .nee(Poort.geenTik), "tik op: nee")
    let tl = Poort.naTik(mail)
    zie(Poort.mag(Handeling(soort: .verplaatsen, dienst: "icloud"), tl) == .nee(Poort.geenTik), "lijst-tik zonder rijen: nee")
    // Eén ding zonder lijst: één keer.
    let los = Handeling(soort: .verwijderen, dienst: "melomap")
    let tlos = Poort.naTik(los)
    zie(Poort.mag(los, tlos) == .nee(Poort.botstZin(s.actief.first { $0.soort == .nooitVerwijderen }!)), "regel nooit verwijderen gaat voor")
    let wijzig = Handeling(soort: .wijzigen, dienst: "melomap")
    let tw = Poort.naTik(wijzig)
    zie(Poort.mag(wijzig, tw) == .ja && Poort.mag(wijzig, tw) == .nee(Poort.geenTik), "los: één keer")
    let t2 = Poort.naTik(mail.alleen(["icloud:1"]))
    zie(Poort.mag(mail, t2) == .nee(Poort.geenTik), "meer rijen dan aangevinkt: nee")
    let t3 = Poort.naTik(mail)
    zie(Poort.mag(Handeling(soort: .verplaatsen, dienst: "outlook", doelen: ["icloud:1"]), t3) == .nee(Poort.geenTik), "andere dienst: nee")
    let t4 = Poort.naTik(mail)
    zie(Poort.mag(Handeling(soort: .verwijderen, dienst: "icloud", doelen: ["icloud:1"]), t4).isNee, "andere soort: nee")
    let t5 = Poort.naTik(mail, nu: nu)
    zie(Poort.mag(mail, t5, nu: nu.addingTimeInterval(601)) == .nee(Poort.geenTik), "na tien minuten: nee")
    // Regels gaan voor de tik.
    let naarSanne = Handeling(soort: .versturen, dienst: "outlook", doelen: ["c1"], aan: ["sanne@x.nl", "Sanne"])
    let t6 = Poort.naTik(naarSanne)
    if case .nee(let z) = Poort.mag(naarSanne, t6) { zie(z.contains("Nooit mailen naar Sanne"), "regel noemt zichzelf", z) } else { zie(false, "regel gaat voor de tik") }
    zie(Poort.vooraf(naarSanne).isNee, "vooraf: botst")
    let anderAan = Handeling(soort: .versturen, dienst: "outlook", doelen: ["c1"], aan: ["piet@x.nl"])
    let t7 = Poort.naTik(anderAan)
    zie(Poort.mag(Handeling(soort: .versturen, dienst: "outlook", doelen: ["c1"], aan: ["piet@x.nl", "kees@x.nl"]), t7) == .nee(Poort.geenTik), "extra ontvanger: nee")
    // Betalen nooit, ook met tik.
    let betaal = Handeling(soort: .betalen, dienst: "bank")
    zie(Poort.mag(betaal, Poort.naTik(betaal)) == .nee(Poort.nooitBetalen), "betalen nooit")
    // Plannen zonder tik mag, maar niet tegen een regel.
    let goedPlan = Handeling(soort: .plannen, dienst: "agenda", wanneer: [iv("2026-11-16T10:00:00+01:00", "2026-11-16T11:00:00+01:00")])
    zie(Poort.mag(goedPlan, nil, kalender: k) == .ja, "plannen zonder tik")
    let laatPlan = Handeling(soort: .plannen, dienst: "agenda", wanneer: [iv("2026-11-16T22:30:00+01:00", "2026-11-16T23:00:00+01:00")])
    zie(Poort.mag(laatPlan, nil, kalender: k).isNee, "plannen na 22:00: nee")
    // Een bericht aan jezelf (WhatsApp aan je eigen nummer): zonder tik.
    zie(Poort.mag(Handeling(soort: .jezelf, dienst: "whatsapp"), nil) == .ja, "aan jezelf zonder tik")
    // Proef: alles wat mag, wordt nep.
    Poort.inProef = true
    let t8 = Poort.naTik(mail)
    zie(Poort.mag(mail, t8) == .nep, "proef: nep")
    zie(Poort.mag(mail, nil).isNee, "proef zonder tik: nog steeds nee")
    Poort.inProef = JouwRegels.inProef
    zie(JouwRegels.inProef, "deze toets telt als proef (MELO_TOETS)")
    // Het logboek ziet elk oordeel.
    var gezien = 0
    Poort.gezien = { _, _ in gezien += 1 }
    _ = Poort.mag(mail, nil)
    zie(gezien == 1, "logboek")
    Poort.gezien = nil

    // MARK: geheimen
    let g = Geheim("hunter2!")
    zie("\(g)" == "•••" && String(describing: g) == "•••" && String(reflecting: g) == "•••", "geheim niet in tekst")
    zie(g.onthul() == "hunter2!", "onthul voor invullen")
    let u = KluisUitkomst(handle: "Vattenfall", stand: .gelukt)
    zie(u.voorModel == "kluis:Vattenfall gelukt", "model ziet handle en status")
    let json = String(data: try! JSONEncoder().encode(u), encoding: .utf8)!
    zie(!json.contains("hunter2"), "uitkomst zonder wachtwoord")

    // MARK: vingerafdruk (16 nov): de uitgevoerde actie moet precies de kaart zijn
    Poort.inProef = false; Poort.leeg(); Poort.regels = { JouwRegels(bestand: URL(fileURLWithPath: NSTemporaryDirectory()).appending(path: "regels-leeg-\(UUID().uuidString).json")) }
    let archief = Handeling(soort: .verplaatsen, dienst: "mail", doelen: ["outlook:a", "outlook:b"], actie: "archiveer")
    let vt1 = Poort.toetsTik(archief)
    var anders = archief; anders.actie = "naarOngewenst"
    zie(Poort.mag(anders.alleen(["outlook:a"]), vt1).isNee, "kaart Archief, uitvoerder naar Ongewenst: nee")
    zie(Poort.mag(archief.alleen(["outlook:a"]), vt1) == .ja, "zelfde actie, aangevinkte rij: ja")
    zie(Poort.mag(archief.alleen(["outlook:a"]), vt1).isNee, "dubbele tik op dezelfde rij: nee")
    zie(Poort.mag(archief.alleen(["outlook:c"]), vt1).isNee, "een rij die niet op de kaart stond: nee")
    zie(Poort.mag(archief.alleen(["outlook:b"]), vt1) == .ja && Poort.mag(archief.alleen(["outlook:b"]), vt1).isNee, "laatste rij één keer, daarna op")
    let concept = Handeling(soort: .wijzigen, dienst: "mail", doelen: ["m1"], actie: "createReply", account: "outlook", inhoud: Poort.afdruk("Vrijdag is goed."))
    let vt2 = Poort.toetsTik(concept)
    var aangepast = concept; aangepast.inhoud = Poort.afdruk("Vrijdag is goed. Ik neem taart mee.")
    zie(Poort.mag(aangepast, vt2).isNee, "aangepast concept: nieuwe tik nodig")
    var anderAccount = concept; anderAccount.account = "icloud"
    zie(Poort.mag(anderAccount, vt2).isNee, "ander account: nee")
    zie(Poort.mag(concept, vt2) == .ja && Poort.mag(concept, vt2).isNee, "precies de kaart: één keer ja")
    let bericht = Handeling(soort: .versturen, dienst: "mail", aan: ["Eva <eva@voorbeeld.nl>"], actie: "verstuur", inhoud: Poort.afdruk("Hoi"), bijlagen: ["offerte.pdf"])
    let vt3 = Poort.toetsTik(bericht)
    var meerOntvangers = bericht; meerOntvangers.aan.append("Bas <bas@voorbeeld.nl>")
    zie(Poort.mag(meerOntvangers, vt3).isNee, "extra ontvanger: nee")
    var minderOntvangers = bericht; minderOntvangers.aan = []
    zie(Poort.mag(minderOntvangers, vt3).isNee, "andere ontvangers (minder): nee")
    var andereBijlage = bericht; andereBijlage.bijlagen = ["salaris.pdf"]
    zie(Poort.mag(andereBijlage, vt3).isNee, "andere bijlage: nee")
    zie(Poort.mag(bericht, vt3) == .ja, "precies het bericht van de kaart: ja")
    let verzet = Handeling(soort: .wijzigen, dienst: "agenda", doelen: ["e1@1763380800"], wanneer: [DateInterval(start: Date(timeIntervalSince1970: 1763460000), duration: 3600)], actie: "verzet", inhoud: Poort.afdruk("Tandarts"))
    let vt4 = Poort.toetsTik(verzet)
    var andereTijd = verzet; andereTijd.wanneer = [DateInterval(start: Date(timeIntervalSince1970: 1763463600), duration: 3600)]
    zie(Poort.mag(andereTijd, vt4).isNee, "andere tijd dan de kaart: nee")
    var andereKeer = verzet; andereKeer.doelen = ["e1@1763985600"]
    zie(Poort.mag(andereKeer, vt4).isNee, "andere keer van een terugkerende afspraak: nee")
    zie(Poort.mag(verzet, vt4) == .ja, "precies die keer en tijd: ja")
    let vt5 = Poort.toetsTik(Handeling(soort: .verwijderen, dienst: "agenda", doelen: ["x"], actie: "afzeggen"))
    zie(Poort.mag(Handeling(soort: .verwijderen, dienst: "agenda", doelen: ["x"], actie: "afzeggen"), vt5, nu: Date().addingTimeInterval(Poort.geldig + 1)).isNee, "verlopen kaart (na 10 minuten): nee")
    zie(Poort.mag(verzet, Poort.toetsTik(concept)).isNee, "'ja' op de verkeerde kaart: nee")
    zie(Poort.afdruk("abc") == Poort.afdruk("abc") && Poort.afdruk("abc") != Poort.afdruk("abd") && !Poort.afdruk("geheim").contains("geheim"), "afdruk: vast, anders bij andere tekst, geen tekst erin")
    Poort.regels = { JouwRegels.gedeeld }; Poort.inProef = JouwRegels.inProef

    print("toets-regels: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
