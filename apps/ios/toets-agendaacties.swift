// Toets voor agenda en taken na jouw ja (Gedeeld/AgendaActies.swift, 15 nov 2026): herkennen (nl/en), wat de code kiest,
// wat Graph krijgt, nakijken, terugzetten, wat er gebeurt als nakijken mislukt, en wat niet mag. Nagebootste Graph, geen
// netwerk, geen EventKit. Vaste "nu": zondag 15 nov 2026 12:29, Europe/Amsterdam. Draaien: sh toets-agendaacties.sh.
import Foundation
import SwiftUI

extension Color { init(hex: UInt32) { self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255) } }

/// Graph voor afspraken en taken, zoals Microsoft hem geeft (tijden in je eigen tijdzone, met Prefer).
final class NepAgendaGraph: @unchecked Sendable {
  var afspraken: [String: [String: Any]] = [:]
  var taken: [String: [String: [String: Any]]] = [:]   // lijst → id → taak
  var log: [String] = []
  var negeer = false
  var teller = 0
  func doe(_ methode: String, _ pad: String, _ body: [String: Any]?) throws -> [String: Any] {
    let b = body.flatMap { try? JSONSerialization.data(withJSONObject: $0, options: [.sortedKeys]) }.map { String(decoding: $0, as: UTF8.self) } ?? ""
    log.append("\(methode) \(pad) \(b)")
    let delen = pad.split(separator: "?").first!.split(separator: "/").map(String.init)   // me, events, id, (actie)
    if delen.count >= 3, delen[1] == "events" {
      let id = delen[2]
      guard var a = afspraken[id] else { throw ConnectorFout.dienst("ErrorItemNotFound") }
      if negeer && methode != "GET" { return [:] }
      if methode == "PATCH" {
        if let s = body?["start"] { a["start"] = s }; if let e = body?["end"] { a["end"] = e }
        afspraken[id] = a; return a
      }
      if methode == "POST", delen.count == 4 {
        switch delen[3] {
        case "accept": a["responseStatus"] = ["response": "accepted"]
        case "tentativelyAccept": a["responseStatus"] = ["response": "tentativelyAccepted"]
        case "decline": afspraken[id] = nil; return [:]   // Outlook haalt een geweigerde afspraak weg
        case "cancel": afspraken[id] = nil; return [:]
        default: throw ConnectorFout.dienst("400")
        }
        afspraken[id] = a; return [:]
      }
      return a
    }
    if delen.count >= 5, delen[1] == "todo", delen[2] == "lists" {
      let l = delen[3]
      if delen.count == 5 && methode == "POST" {
        if negeer { return ["id": "spook"] }
        teller += 1; let id = "n\(teller)"
        var t = body ?? [:]; t["id"] = id
        taken[l, default: [:]][id] = t
        return t
      }
      guard delen.count == 6, var t = taken[l]?[delen[5]] else { throw ConnectorFout.dienst("404") }
      if methode == "DELETE" { taken[l]?[delen[5]] = nil; return [:] }
      if methode == "PATCH" {
        if negeer { return [:] }
        for (k, v) in body ?? [:] { t[k] = v }
        taken[l]?[delen[5]] = t
      }
      return t
    }
    throw ConnectorFout.dienst("404")
  }
}

/// Met de tik van de toets (Poort.toetsTik): zoals jij op Doe het tikt.
@MainActor func beantwoordMetTik(_ a: AgendaActies.Antwoord, _ x: AgendaActies.Afspraak, bericht: String?) async -> Bool {
  await AgendaActies.beantwoord(a, x, bericht: bericht, toestemming: Poort.toetsTik(AgendaActies.handelingAntwoord([x])))
}
@MainActor func verzetMetTik(_ x: AgendaActies.Afspraak, begin: Date, eind: Date) async -> Bool {
  await AgendaActies.verzet(x, begin: begin, eind: eind, toestemming: Poort.toetsTik(AgendaActies.handelingVerzet(x, begin: begin, eind: eind)))
}
@MainActor func zegAfMetTik(_ x: AgendaActies.Afspraak, bericht: String?) async -> Bool {
  await AgendaActies.zegAf(x, bericht: bericht, toestemming: Poort.toetsTik(AgendaActies.handelingAfzeggen(x)))
}
@MainActor func todoMetTik(_ a: TakenActies.Actie, _ x: TaakItem, lijsten: [String: String] = [:]) async -> TaakItem? {
  await TakenActies.todo(a, x, lijsten: lijsten, toestemming: Poort.toetsTik(TakenActies.handeling(a, [x])))
}

@main struct Toets {
  @MainActor static var goed = 0, fout = 0
  @MainActor static func check(_ ok: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
    if ok { goed += 1 } else { fout += 1; print("✗ \(naam)  \(uitleg())") }
  }
  @MainActor static func main() async {
    // De poort (Gedeeld/Poort.swift): deze toets toetst de echte weg met nagebootste diensten, dus geen proef, eigen lege
    // regels, en de toets tikt zelf (Poort.toetsTik, alleen met -D TOETS).
    Poort.inProef = false
    let toetsRegels = JouwRegels(bestand: nil)
    Poort.regels = { toetsRegels }
    let k = Calendar.current
    func d(_ s: String, _ u: Int = 0, _ m: Int = 0) -> Date {
      let p = s.split(separator: "-").compactMap { Int($0) }
      return k.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: u, minute: m))!
    }
    let nu = d("2026-11-15", 12, 29)
    func lokaal(_ x: Date) -> [String: Any] { AgendaGraph.tijd(x) }

    // Uitnodigingen herkennen
    typealias U = AgendaActies.Uitnodiging
    func u(_ t: String, _ a: AgendaActies.Antwoord?, naam: String? = nil, bericht: String? = nil, dag: Bool = false, alles: Bool = false) {
      let w = AgendaActies.herkenUitnodiging(t, nu: nu)
      check(w?.antwoord == a && (naam == nil || w?.naam == naam) && (bericht == nil || w?.bericht == bericht) && (!dag || w?.periode != nil) && (!alles || w?.alles == true), t, "\(String(describing: w))")
    }
    u("Accepteer de uitnodiging van Priya", .accept, naam: "Priya")
    u("accept the meeting invite from Tom", .accept, naam: "Tom")
    u("weiger de meeting van vrijdag met bericht: ik ben op vakantie", .decline, bericht: "ik ben op vakantie", dag: true)
    u("decline the invitation for the budget review", .decline, naam: "budget review")
    u("zeg misschien op de vergadering van maandag", .tentativelyAccept, dag: true)
    u("answer maybe to the invite from Sam", .tentativelyAccept, naam: "Sam")
    u("accepteer alle uitnodigingen", .accept, alles: true)
    u("Einladung von Anna annehmen", .accept, naam: "Anna")
    u("hoe accepteer ik een uitnodiging in Outlook?", nil)
    u("wat staat er morgen in mijn agenda?", nil)
    u("accepteer de cookies", nil)

    // Welke uitnodigingen
    let lijst: [AgendaActies.Afspraak] = [
      .init(id: "e1", titel: "Budget review", begin: d("2026-11-16", 10), eind: d("2026-11-16", 11), organisator: false, deelnemers: 5, antwoord: "notResponded", van: "Priya Shah"),
      .init(id: "e2", titel: "Lunch", begin: d("2026-11-16", 12), eind: d("2026-11-16", 13), organisator: true, deelnemers: 1, antwoord: "organizer", van: "Robin"),
      .init(id: "e3", titel: "Weekstart", begin: d("2026-11-17", 9), eind: d("2026-11-17", 10), organisator: false, deelnemers: 8, antwoord: "accepted", van: "Tom"),
      .init(id: "e4", titel: "Kwartaalcijfers", begin: d("2026-11-20", 14), eind: d("2026-11-20", 15), organisator: false, deelnemers: 3, antwoord: "none", van: "Sam"),
    ]
    check(AgendaActies.kies(lijst, voor: U(antwoord: .accept, alles: true)).map(\.id) == ["e1", "e4"], "alle: alleen wat nog open staat, nooit je eigen", "\(AgendaActies.kies(lijst, voor: U(antwoord: .accept, alles: true)).map(\.id))")
    check(AgendaActies.kies(lijst, voor: U(antwoord: .decline, naam: "Tom")).map(\.id) == ["e3"], "van Tom: ook een al geaccepteerde mag je weigeren")
    check(AgendaActies.kies(lijst, voor: U(antwoord: .accept, naam: "Priya")).map(\.id) == ["e1"], "van Priya (organisator)")
    check(AgendaActies.kies(lijst, voor: U(antwoord: .accept, naam: "Robin")).isEmpty, "je eigen afspraak beantwoord je niet")
    check(AgendaActies.kies(lijst, voor: U(antwoord: .accept, periode: DateInterval(start: d("2026-11-20"), duration: 86400))).map(\.id) == ["e4"], "op vrijdag")

    // Wat Graph krijgt
    let v1 = AgendaActies.antwoordVerzoek(.decline, id: "AB+c", bericht: "ik ben op vakantie")
    check(v1.pad == "/me/events/AB%2Bc/decline" && v1.body["sendResponse"] as? Bool == true && v1.body["comment"] as? String == "ik ben op vakantie", "Graph: decline met bericht", "\(v1)")
    check(AgendaActies.antwoordVerzoek(.accept, id: "x", bericht: nil).body["comment"] == nil, "Graph: accept zonder bericht")
    check(AgendaActies.antwoordVerzoek(.tentativelyAccept, id: "x", bericht: nil).pad.hasSuffix("/tentativelyAccept"), "Graph: misschien")
    let v2 = AgendaActies.verzetVerzoek(id: "e2", begin: d("2026-11-17", 14), eind: d("2026-11-17", 15))
    check((v2.body["start"] as? [String: Any])?["dateTime"] as? String == "2026-11-17T14:00:00" && (v2.body["start"] as? [String: Any])?["timeZone"] as? String == "Europe/Amsterdam", "Graph: verzetten in je eigen tijdzone", "\(v2.body)")
    check(AgendaActies.zegAfVerzoek(lijst[1], bericht: "sorry").pad.hasSuffix("/e2/cancel"), "eigen afspraak afzeggen: cancel")
    check(AgendaActies.zegAfVerzoek(lijst[0], bericht: nil).pad.hasSuffix("/e1/decline"), "afspraak van een ander afzeggen: weigeren")
    check(AgendaActies.stuurtBericht(lijst[0]) && AgendaActies.stuurtBericht(lijst[1]) && !AgendaActies.stuurtBericht(.init(id: "x", titel: "x", begin: nu, eind: nu, organisator: true, deelnemers: 0)), "verstuur-kaart als er iemand bericht krijgt")
    check(AgendaActies.pad(DateInterval(start: d("2026-11-16"), duration: 86400)).contains("isOrganizer,attendees,responseStatus"), "calendarView haalt organisator en antwoord op")

    // Uitvoeren en nakijken (nagebootst)
    let nep = NepAgendaGraph()
    nep.afspraken = [
      "e1": ["id": "e1", "subject": "Budget review", "start": lokaal(d("2026-11-16", 10)), "end": lokaal(d("2026-11-16", 11)), "isOrganizer": false, "attendees": [1, 2], "responseStatus": ["response": "notResponded"], "organizer": ["emailAddress": ["name": "Priya"]]],
      "e2": ["id": "e2", "subject": "Lunch", "start": lokaal(d("2026-11-16", 12)), "end": lokaal(d("2026-11-16", 13)), "isOrganizer": true, "attendees": [1], "responseStatus": ["response": "organizer"]],
      "e3": ["id": "e3", "subject": "Weekstart", "start": lokaal(d("2026-11-17", 9)), "end": lokaal(d("2026-11-17", 10)), "isOrganizer": false, "attendees": [1], "responseStatus": ["response": "accepted"]],
    ]
    AgendaGraph.doe = { m, p, b in try nep.doe(m, p, b) }
    let gelezen = AgendaActies.afspraken(uit: ["value": Array(nep.afspraken.values)])
    check(gelezen.count == 3 && gelezen.contains { $0.id == "e1" && $0.antwoord == "notResponded" && !$0.organisator && $0.van == "Priya" && $0.begin == d("2026-11-16", 10) }, "afspraken lezen (tijd, antwoord, organisator)")
    check(await beantwoordMetTik(.accept, lijst[0], bericht: nil), "accepteren, nagekeken")
    check((nep.afspraken["e1"]?["responseStatus"] as? [String: Any])?["response"] as? String == "accepted", "Outlook: geaccepteerd")
    check(await beantwoordMetTik(.decline, lijst[2], bericht: "sorry"), "weigeren: de afspraak mag weg zijn")
    check(await verzetMetTik(lijst[1], begin: d("2026-11-17", 14), eind: d("2026-11-17", 15)), "verzetten, nagekeken")
    check(await verzetMetTik(lijst[1], begin: d("2026-11-16", 12), eind: d("2026-11-16", 13)), "terugzetten naar de oude tijd")
    // De poort: verzetten na 22:00 tegen de regel in gebeurt niet, ook niet met een tik; zonder tik niets.
    toetsRegels.voegToe(.nietNa(22 * 60), zin: "Plan niets na 22:00")
    let laat = (d("2026-11-17", 22), d("2026-11-17", 23))
    check(!(await verzetMetTik(lijst[1], begin: laat.0, eind: laat.1)) && Poort.vooraf(AgendaActies.handelingVerzet(lijst[1], begin: laat.0, eind: laat.1)).isNee, "poort: verzetten na 22:00 botst met de regel")
    toetsRegels.trekIn(toetsRegels.actief[0].id, zin: "x")
    check(!(await AgendaActies.verzet(lijst[1], begin: d("2026-11-17", 14), eind: d("2026-11-17", 15), toestemming: nil)), "poort: verzetten zonder tik: niets")
    toetsRegels.voegToe(.nooitNaar("Priya"), zin: "Mail nooit naar Priya")
    check(!(await beantwoordMetTik(.accept, lijst[0], bericht: nil)), "poort: antwoord aan Priya botst met de regel")
    toetsRegels.trekIn(toetsRegels.actief[0].id, zin: "x")
    nep.negeer = true
    check(!(await verzetMetTik(lijst[1], begin: d("2026-11-18", 9), eind: d("2026-11-18", 10))), "nakijken mislukt: niet gedaan")
    check(!(await beantwoordMetTik(.tentativelyAccept, lijst[0], bericht: nil)), "antwoord dat niet aankwam: niet gedaan")
    nep.negeer = false
    check(await zegAfMetTik(lijst[1], bericht: "sorry") && nep.afspraken["e2"] == nil, "eigen afspraak afgezegd, nagekeken")
    check(!(await zegAfMetTik(.init(id: "bestaat-niet", titel: "x", begin: nu, eind: nu, organisator: false), bericht: nil)), "onbekende afspraak: eerlijk mislukt")
    check(AgendaActies.Antwoord.uit(status: "accepted") == .accept && AgendaActies.Antwoord.uit(status: "notResponded") == nil, "terug naar het vorige antwoord, niet naar 'geen antwoord'")
    check(!nep.log.contains { $0.hasPrefix("DELETE /me/events") || $0.contains("/sendMail") }, "agenda: nooit DELETE of mail versturen")

    // Een vrij moment (alleen lezen)
    check(AgendaActies.herkenVrij("wanneer ben ik morgen een uur vrij?", nu: nu).map { $0.minuten == 60 && $0.dagen.start == d("2026-11-16") } == true, "vrij: morgen, een uur")
    check(AgendaActies.herkenVrij("find a free slot of 30 minutes this week", nu: nu)?.minuten == 30, "vrij: 30 minuten")
    check(AgendaActies.herkenVrij("wat is vrije tijd", nu: nu) == nil, "vrij: uitlegvraag niet")
    // Basis-toets 15 nov: zonder "wanneer"
    check(AgendaActies.herkenVrij("Heb ik morgen een uur vrij?", nu: nu).map { $0.minuten == 60 && $0.dagen.start == d("2026-11-16") } == true, "vrij: heb ik morgen een uur vrij")
    check(AgendaActies.herkenVrij("Am I free tomorrow?", nu: nu) != nil, "vrij: am i free")
    check(AgendaActies.herkenVrij("Ben ik vrij om te gaan?", nu: nu) == nil, "vrij: geen duur en geen wanneer = niet")
    check(TakenActies.herken("zet al mijn taken van vandaag op morgen", nu: nu).map { if case .verschuif = $0.actie { return true }; return false } == true, "taken: zet … op morgen")
    check(TakenActies.herken("doe mijn taken van vandaag naar morgen", nu: nu).map { if case .verschuif = $0.actie { return true }; return false } == true, "taken: doe … naar morgen")
    check(TakenActies.herken("zet melk op mijn lijst", nu: nu).map { if case .verschuif = $0.actie { return true }; return false } != true, "taken: op de lijst is geen verschuiven")
    let bezet = [DateInterval(start: d("2026-11-16", 9), end: d("2026-11-16", 11)), DateInterval(start: d("2026-11-16", 11, 30), end: d("2026-11-16", 16))]
    let vrij = AgendaActies.vrij(bezet, in: DateInterval(start: d("2026-11-16"), duration: 86400), minuten: 60, nu: nu)
    check(vrij.map(\.start) == [d("2026-11-16", 16)], "vrij: alleen 16:00 (11:00–11:30 is te kort)", "\(vrij)")
    let weekend = AgendaActies.vrij([], in: DateInterval(start: d("2026-11-14"), duration: 2 * 86400), minuten: 60, nu: d("2026-11-14", 8))
    check(weekend.isEmpty, "vrij: geen weekend")
    let vandaag = AgendaActies.vrij([], in: DateInterval(start: d("2026-11-16"), duration: 86400), minuten: 30, nu: d("2026-11-16", 13, 10))
    check(vandaag.first?.start == d("2026-11-16", 13, 30), "vrij: niet in het verleden, op het halve uur", "\(vandaag)")
    check(AgendaActies.vrijZin([], minuten: 60).hasPrefix("Ik vond geen vrij stuk"), "vrij: eerlijk als er niets is")

    // Taken herkennen
    typealias A = TakenActies.Actie
    func t(_ s: String, _ a: A?, naam: String? = nil, dag: Bool = false, alles: Bool = false) {
      let o = TakenActies.herken(s, nu: nu)
      check(o?.actie == a && (naam == nil || o?.naam == naam) && (!dag || o?.dag != nil) && (!alles || o?.alles == true), s, "\(String(describing: o))")
    }
    t("schuif alles van vandaag naar morgen", .verschuif(naar: d("2026-11-16")), dag: true, alles: true)
    t("move all my tasks from today to tomorrow", .verschuif(naar: d("2026-11-16")), dag: true, alles: true)
    t("vink de taak boodschappen af", .afvinken, naam: "boodschappen")
    t("vink boodschappen af", .afvinken, naam: "boodschappen")
    t("mark the task call the plumber as done", .afvinken, naam: "call plumber")
    t("zet de taak belasting weer open", .weerOpen, naam: "belasting")
    t("markeer de taak offerte als belangrijk", .belangrijk, naam: "offerte")
    t("zet de taak offerte naar de lijst Werk", .naarLijst("Werk"), naam: "offerte")
    t("move the task invoice to the Work list", .naarLijst("Work"), naam: "invoice")
    t("verschuif de taak tandarts bellen naar vrijdag", .verschuif(naar: d("2026-11-20")), naam: "tandarts bellen")
    t("verzet de tandarts naar vrijdag", nil)          // geen taakwoord: dat is de agenda (Bestaand)
    t("verzet de meeting naar morgen", nil)
    t("wat staat er op mijn to do lijst?", nil)
    t("hoe vink ik een taak af?", nil)
    t("vink af", nil)                                   // niets genoemd: niet raden

    // Welke taken
    let taken: [TaakItem] = [
      TaakItem(bron: .todo, id: "t1", lijstID: "L1", lijst: "Taken", titel: "Boodschappen", voor: d("2026-11-15")),
      TaakItem(bron: .todo, id: "t2", lijstID: "L1", lijst: "Taken", titel: "Belasting aangifte", voor: d("2026-11-13")),
      TaakItem(bron: .todo, id: "t3", lijstID: "L2", lijst: "Werk", titel: "Offerte sturen", voor: d("2026-11-18"), belangrijk: true),
      TaakItem(bron: .herinneringen, id: "r1", lijstID: "H", lijst: "Herinneringen", titel: "Oma bellen", voor: d("2026-11-15", 18)),
      TaakItem(bron: .todo, id: "t4", lijstID: "L1", lijst: "Taken", titel: "Fiets maken", voor: nil),
      TaakItem(bron: .todo, id: "t5", lijstID: "L1", lijst: "Taken", titel: "Klaar ding", voor: d("2026-11-15"), af: true),
    ]
    let alles = TakenActies.herken("schuif alles van vandaag naar morgen", nu: nu)!
    check(TakenActies.kies(taken, voor: alles, nu: nu).map(\.id) == ["t2", "t1", "r1"], "vandaag: ook wat te laat is, niet wat af is of geen datum heeft", "\(TakenActies.kies(taken, voor: alles, nu: nu).map(\.id))")
    check(TakenActies.kies(taken, voor: TakenActies.herken("vink boodschappen af", nu: nu)!, nu: nu).map(\.id) == ["t1"], "op naam")
    check(TakenActies.kies(taken, voor: .init(actie: .belangrijk, naam: "offerte"), nu: nu).isEmpty, "al belangrijk: niets te doen")
    check(TakenActies.kies(taken, voor: .init(actie: .weerOpen, alles: true), nu: nu).map(\.id) == ["t5"], "weer open: alleen wat af is")
    check(TakenActies.kies(taken, voor: .init(actie: .naarLijst("Werk"), naam: "offerte"), nu: nu).isEmpty, "staat al in die lijst")

    // To Do: Graph
    let p1 = TakenActies.todoVerzoek(.afvinken, taken[0])
    check(p1.methode == "PATCH" && p1.pad == "/me/todo/lists/L1/tasks/t1" && p1.body["status"] as? String == "completed", "To Do: afvinken", "\(p1)")
    check(((TakenActies.todoVerzoek(.verschuif(naar: d("2026-11-16")), taken[0]).body["dueDateTime"] as? [String: Any])?["dateTime"] as? String) == "2026-11-16T00:00:00", "To Do: nieuwe vervaldag")
    check(TakenActies.todoVerzoek(.belangrijk, taken[0]).body["importance"] as? String == "high", "To Do: belangrijk")
    check(TakenActies.takenPad(lijst: "L1", ookAf: false).contains("status%20ne%20%27completed%27"), "To Do: open taken")
    nep.taken = ["L1": ["t1": ["id": "t1", "title": "Boodschappen", "status": "notStarted", "importance": "normal", "dueDateTime": lokaal(d("2026-11-15"))]], "L2": [:]]
    let af = await todoMetTik(.afvinken, taken[0])
    check(af?.af == true && nep.taken["L1"]?["t1"]?["status"] as? String == "completed", "To Do: afgevinkt, nagekeken")
    check(TakenActies.terug(.afvinken, was: taken[0]) == .weerOpen, "terug: weer open")
    let open = await todoMetTik(.weerOpen, af!)
    check(open?.af == false, "To Do: weer open")
    let schuif = await todoMetTik(.verschuif(naar: d("2026-11-16")), taken[0])
    check(schuif.flatMap(\.voor).map { k.isDate($0, inSameDayAs: d("2026-11-16")) } == true, "To Do: verschoven, nagekeken")
    check(TakenActies.terug(.verschuif(naar: d("2026-11-16")), was: taken[0]) == .verschuif(naar: d("2026-11-15")), "terug: de oude dag")
    let verhuisd = await todoMetTik(.naarLijst("Werk"), taken[0], lijsten: ["L1": "Taken", "L2": "Werk"])
    check(verhuisd?.lijstID == "L2" && nep.taken["L1"]?["t1"] == nil && nep.taken["L2"]?.count == 1, "To Do: naar Werk (eerst nieuw, dan oud weg)", "\(String(describing: verhuisd)) \(nep.taken)")
    check(await todoMetTik(.naarLijst("Bestaat niet"), taken[2], lijsten: ["L1": "Taken"]) == nil, "To Do: onbekende lijst, niets gedaan")
    nep.taken["L1"] = ["t9": ["id": "t9", "title": "x", "status": "notStarted"]]
    nep.negeer = true
    let spook = await todoMetTik(.naarLijst("Werk"), TaakItem(bron: .todo, id: "t9", lijstID: "L1", lijst: "Taken", titel: "x", voor: nil), lijsten: ["L1": "Taken", "L2": "Werk"])
    check(spook == nil && nep.taken["L1"]?["t9"] != nil, "To Do: nieuwe taak niet te vinden: de oude blijft staan")
    check(await todoMetTik(.afvinken, TaakItem(bron: .todo, id: "t9", lijstID: "L1", lijst: "Taken", titel: "x", voor: nil)) == nil, "To Do: nakijken mislukt, niet gedaan")
    nep.negeer = false
    check(TakenActies.zin(.afvinken, gelukt: 2, mislukt: ["Fiets"]) == "2 taken afgevinkt. 1 lukte niet: Fiets.", "zin", TakenActies.zin(.afvinken, gelukt: 2, mislukt: ["Fiets"]))
    check(TakenActies.zin(.afvinken, gelukt: 0, mislukt: ["x"]).hasPrefix("Dat lukte niet"), "zin: niets gelukt")
    check(TakenActies.Actie.verschuif(naar: d("2026-11-16")).kop(3).hasPrefix("3 taken naar "), "kop van de kaart")

    print("AgendaActies: \(goed) goed, \(fout) fout")
    if fout > 0 { exit(1) }
  }
}
