// Agenda en taken in de chat na jouw ja (15 nov 2026: "dit moet ook zo bij alle andere connectors"). De regels staan
// in Gedeeld/AgendaActies.swift; hier het verloop: ophalen, de kaart om af te vinken (App/Goedkeuring.swift), uitvoeren,
// nakijken, en één knop om terug te zetten (ActieTerugKaart). Outlook vraagt per dienst één keer opnieuw om schrijfrecht
// (Calendars.ReadWrite, Tasks.ReadWrite). Apple Herinneringen: afvinken en verschuiven via EventKit, met Droog (proef).
// Apple Agenda verzetten en afzeggen blijft App/Bestaand.swift; die vindt nu ook je Outlook-afspraken (outlookBestaand).
import EventKit
import SwiftUI

/// Wat er gebeurde en hoe het terug kan: de kaart onder het antwoord.
struct ActieTerug {
  var titel: String
  var regel: String
  var knop: String
  /// Wat terugzetten doet, voor de poort: de knop maakt bij jouw tik een Toestemming voor precies dit (Poort.naTik).
  var handeling: Handeling? = nil
  var doe: @Sendable (Toestemming?) async -> String
  /// Bij jouw tik op de knop (of "zet terug" in je eigen woorden, Chat.zetTerug): de toestemming en dan terugzetten.
  /// Botst het terugzetten met een regel, dan de zin van de poort en niets gedaan.
  @MainActor func naTik() async -> String {
    guard let h = handeling else { return await doe(nil) }
    if case .nee(let z) = Poort.vooraf(h) { return z }
    return await doe(Poort.naTik(h))
  }
}

@MainActor enum AgendaOrdenen {
  static var gelatenZoals: String { L("Goed, ik laat het zoals het is.", "Okay, I'll leave it as it is.", "Gut, ich lasse es, wie es ist.") }

  /// Eén keer schrijfrecht bij Microsoft (zoals Netjes houden voor mail). False: het lukte niet.
  static func schrijfrecht(_ sleutel: String) async -> Bool {
    if UserDefaults.standard.bool(forKey: sleutel) { return true }
    UserDefaults.standard.set(true, forKey: sleutel)
    do { try await Microsoft.verbind(); return true } catch { UserDefaults.standard.set(false, forKey: sleutel); return false }
  }
  static var geenSchrijfrecht: String {
    L("Daarvoor moet Microsoft Melo één keer toestaan dit aan te passen. Dat lukte nu niet; probeer het nog eens.", "For this, Microsoft has to allow Melo to change it once. That didn't work now; please try again.", "Dafür muss Microsoft Melo einmal erlauben, das zu ändern. Das hat gerade nicht geklappt; versuch es noch einmal.")
  }
  static func wanneer(_ d: Date) -> String {
    let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.setLocalizedDateFormatFromTemplate("EEE d MMM HH:mm"); return f.string(from: d)
  }

  // MARK: uitnodigingen (Outlook)

  static func uitnodigingen(_ t: String, _ u: AgendaActies.Uitnodiging, nu: Date = Date()) async -> (String, ActieTerug?) {
    guard ConnectorDienst.agenda.aan else {
      return (L("Uitnodigingen beantwoorden kan met je Outlook-agenda: zet die aan bij Koppelingen. Apple Agenda laat dat niet toe.", "Replying to invitations works with your Outlook calendar: turn it on in Connections. Apple Calendar doesn't allow it.", "Einladungen beantworten geht mit deinem Outlook-Kalender: schalte ihn unter Verbindungen ein. Apple Kalender erlaubt das nicht."), nil)
    }
    let tijd = u.periode ?? DateInterval(start: Calendar.current.startOfDay(for: nu), duration: 30 * 86400)
    let alle = AgendaActies.afspraken(uit: (try? await AgendaGraph.doe("GET", AgendaActies.pad(tijd), nil)) ?? [:])
    var kies = AgendaActies.kies(alle, voor: u)
    guard !kies.isEmpty else { return (L("Ik vond geen uitnodiging die daarbij past. Er is niets veranderd.", "I didn't find a matching invitation. Nothing changed.", "Ich habe keine passende Einladung gefunden. Nichts wurde geändert."), nil) }
    guard await schrijfrecht(Microsoft.agendaSchrijfSleutel) else { return (geenSchrijfrecht, nil) }
    // E4: meer dan 10: per organisator bij elkaar, een voorbeeld op de kaart, uitvoeren in stukken met de stand.
    if kies.count > Veel.grens { kies = Veel.groepen(kies, naam: { $0.van }).flatMap(\.items) }
    let verzoek = Goedkeuring.Verzoek(soort: .verstuur,
                                      waar: ["Outlook", L("de organisator krijgt je antwoord", "the organizer gets your reply", "der Organisator bekommt deine Antwort")].joined(separator: " · ") + (u.bericht.map { " · „\($0)”" } ?? ""),
                                      wat: Veel.voorbeeld(kies, .uitnodigingen, naam: { $0.van }) ?? "", titel: GoedkeuringRegels.alsVraag(u.antwoord.kop(kies.count)),
                                      items: kies.map { .init(id: $0.id, titel: $0.titel + " · " + wanneer($0.begin), regel: $0.van) },
                                      kopPerAantal: GoedkeuringRegels.vragen(kies.count, u.antwoord.kop), jaPerAantal: GoedkeuringRegels.jaKnoppen(.uitnodiging, kies.count),
                                      handeling: AgendaActies.handelingAntwoord(kies))
    if let z = Goedkeuring.weigering(verzoek) { return (z, nil) }
    Bezig.gedeeld.stap(Bezig.kaartMaken, klaar: Bezig.gevonden(verzoek.items.count))
    guard let (aan, tik) = await Goedkeuring.gedeeld.vraagLijstMetTik(verzoek), !aan.isEmpty else { return (gelatenZoals, nil) }
    let gekozen = kies.filter { aan.contains($0.id) }, antwoord = u.antwoord, bericht = u.bericht
    OrdenenVoortgang.begin(gekozen.count)
    let r = await Veel.voerUit(gekozen, naam: { $0.van }, voortgang: OrdenenVoortgang.stand) { x in
      await AgendaActies.beantwoord(antwoord, x, bericht: bericht, toestemming: tik) ? x : nil
    }
    let gelukt = r.gelukt.map(\.was), mislukt = r.mislukt.map(\.titel), gestopt = Veel.gestoptZin(gedaan: r.gelukt.count + r.mislukt.count, gestopt: r.gestopt.count)
    if gelukt.isEmpty, !gestopt.isEmpty { return (gestopt, nil) }
    let zin = gelukt.isEmpty ? L("Dat lukte niet: Outlook bevestigde je antwoord niet. Kijk even in Outlook.", "That didn't work: Outlook didn't confirm your reply. Please check Outlook.", "Das hat nicht geklappt: Outlook hat deine Antwort nicht bestätigt. Schau kurz in Outlook.")
      : u.antwoord.gedaan(gelukt.count) + "." + (mislukt.isEmpty ? "" : L(" \(mislukt.count) lukte niet: \(mislukt.prefix(3).joined(separator: ", ")).", " \(mislukt.count) didn't work: \(mislukt.prefix(3).joined(separator: ", ")).", " \(mislukt.count) hat nicht geklappt: \(mislukt.prefix(3).joined(separator: ", ")).")) + (gestopt.isEmpty ? "" : " " + gestopt)
    // Terug naar je vorige antwoord, alleen als er een was. De organisator heeft het eerste antwoord dan al.
    let terug = gelukt.compactMap { x in AgendaActies.Antwoord.uit(status: x.antwoord).map { (x, $0) } }
    guard !terug.isEmpty, u.antwoord != .decline else { return (zin, gelukt.isEmpty ? nil : ActieTerug(titel: u.antwoord.gedaan(gelukt.count), regel: MailActies.gecontroleerd("Outlook"), knop: "", doe: { _ in "" })) }
    return (zin, ActieTerug(titel: u.antwoord.gedaan(gelukt.count), regel: MailActies.gecontroleerd("Outlook") + ". " + L("Terugzetten stuurt de organisator een nieuw antwoord.", "Undoing sends the organizer a new reply.", "Rückgängig schickt dem Organisator eine neue Antwort."),
                            knop: L("Zet je vorige antwoord terug", "Restore your previous reply", "Vorige Antwort wiederherstellen"),
                            handeling: AgendaActies.handelingAntwoord(terug.map(\.0)),
                            doe: { tik in
                              var n = 0
                              for (x, a) in terug where await AgendaActies.beantwoord(a, x, bericht: nil, toestemming: tik) { n += 1 }
                              return n == terug.count ? L("Je vorige antwoord staat weer (de organisator kreeg ook dit bericht).", "Your previous reply is back (the organizer got this one too).", "Deine vorige Antwort steht wieder (der Organisator hat auch diese bekommen).")
                                : L("Terugzetten lukte niet helemaal. Kijk even in Outlook.", "Undo didn't fully work. Please check Outlook.", "Rückgängig hat nicht ganz geklappt. Schau kurz in Outlook.")
                            }))
  }

  // MARK: een vrij moment (alleen lezen)

  static func vrij(_ dagen: DateInterval, minuten: Int, nu: Date = Date()) async -> String {
    var bezet: [DateInterval] = []
    if ConnectorDienst.agenda.aan {
      bezet += AgendaActies.afspraken(uit: (try? await AgendaGraph.doe("GET", AgendaActies.pad(dagen), nil)) ?? [:]).filter { !$0.heleDag && $0.antwoord != "declined" }.map { DateInterval(start: $0.begin, end: max($0.begin, $0.eind)) }
    }
    if let apple = try? await Bestaand.agenda(nu: nu) {
      bezet += apple.filter { !$0.heleDag && $0.eind > dagen.start && $0.begin < dagen.end }.map { DateInterval(start: $0.begin, end: max($0.begin, $0.eind)) }
    }
    return AgendaActies.vrijZin(AgendaActies.vrij(bezet, in: dagen, minuten: minuten, nu: nu), minuten: minuten)
  }

  // MARK: Outlook in Bestaand (verzetten en afzeggen)

  /// Outlook-afspraken als AgendaItem voor Bestaand.kies, met "outlook:" voor de id.
  static func outlookItems(nu: Date = Date()) async -> (items: [AgendaItem], afspraken: [String: AgendaActies.Afspraak]) {
    guard ConnectorDienst.agenda.aan else { return ([], [:]) }
    let k = Calendar.current
    let tijd = DateInterval(start: k.startOfDay(for: nu), end: k.date(byAdding: .day, value: 60, to: nu)!)
    let a = AgendaActies.afspraken(uit: (try? await AgendaGraph.doe("GET", AgendaActies.pad(tijd), nil)) ?? [:])
    return (a.map { AgendaItem(id: "outlook:" + $0.id, titel: $0.titel, begin: $0.begin, eind: $0.eind, plek: $0.plek, heleDag: $0.heleDag) },
            Dictionary(a.map { ("outlook:" + $0.id, $0) }, uniquingKeysWith: { x, _ in x }))
  }

  /// Een Outlook-afspraak verzetten of afzeggen: de kaart (versturen als iemand bericht krijgt), dan nakijken.
  static func outlookBestaand(_ x: AgendaActies.Afspraak, verzet nieuw: PlanPunt?) async -> (String, ActieTerug?) {
    guard await schrijfrecht(Microsoft.agendaSchrijfSleutel) else { return (geenSchrijfrecht, nil) }
    let duur = x.eind.timeIntervalSince(x.begin)
    let titel: String, regel: String
    if let nieuw { titel = L("\(x.titel) verzetten", "Move \(x.titel)", "\(x.titel) verschieben"); regel = wanneer(x.begin) + " → " + wanneer(nieuw.begin) }
    else { titel = L("\(x.titel) afzeggen", "Cancel \(x.titel)", "\(x.titel) absagen"); regel = wanneer(x.begin) }
    let wie = x.organisator ? (x.deelnemers > 0 ? L("de deelnemers krijgen bericht", "attendees are notified", "die Teilnehmer bekommen Bescheid") : "")
      : L("\(x.van.isEmpty ? "de organisator" : x.van) krijgt bericht", "\(x.van.isEmpty ? "the organizer" : x.van) is notified", "\(x.van.isEmpty ? "der Organisator" : x.van) bekommt Bescheid")
    let verzoek = Goedkeuring.Verzoek(soort: AgendaActies.stuurtBericht(x) ? .verstuur : (nieuw == nil ? .verwijder : .wijzig),
                                      waar: (["Outlook", wie] + (nieuw == nil ? [L("niet terug te zetten", "can't be undone", "nicht rückgängig zu machen")] : [])).filter { !$0.isEmpty }.joined(separator: " · "),
                                      wat: "", titel: GoedkeuringRegels.alsVraag(titel), items: [.init(id: x.id, titel: x.titel, regel: regel)],
                                      handeling: nieuw.map { AgendaActies.handelingVerzet(x, begin: $0.begin, eind: $0.begin.addingTimeInterval(duur)) } ?? AgendaActies.handelingAfzeggen(x))
    if let z = Goedkeuring.weigering(verzoek) { return (z, nil) }
    Bezig.gedeeld.stap(Bezig.kaartMaken, klaar: Bezig.gevonden(verzoek.items.count))
    guard let (aan, tik) = await Goedkeuring.gedeeld.vraagLijstMetTik(verzoek), aan.contains(x.id) else { return (gelatenZoals, nil) }
    if let nieuw {
      let eind = nieuw.begin.addingTimeInterval(duur)
      guard await AgendaActies.verzet(x, begin: nieuw.begin, eind: eind, toestemming: tik) else {
        return (L("Dat lukte niet: Outlook bevestigde de nieuwe tijd niet. Kijk even in Outlook.", "That didn't work: Outlook didn't confirm the new time. Please check Outlook.", "Das hat nicht geklappt: Outlook hat die neue Zeit nicht bestätigt. Schau kurz in Outlook."), nil)
      }
      let oud = x
      return (L("\(x.titel) staat nu op \(wanneer(nieuw.begin)).", "\(x.titel) is now on \(wanneer(nieuw.begin)).", "\(x.titel) ist jetzt am \(wanneer(nieuw.begin))."),
              ActieTerug(titel: L("\(x.titel) verzet", "\(x.titel) moved", "\(x.titel) verschoben"), regel: MailActies.gecontroleerd("Outlook"), knop: L("Zet terug op \(wanneer(x.begin))", "Move back to \(wanneer(x.begin))", "Zurück auf \(wanneer(x.begin))"),
                         handeling: AgendaActies.handelingVerzet(oud, begin: oud.begin, eind: oud.eind),
                         doe: { tik in await AgendaActies.verzet(oud, begin: oud.begin, eind: oud.eind, toestemming: tik) ? L("\(oud.titel) staat weer op \(wanneer(oud.begin)).", "\(oud.titel) is back on \(wanneer(oud.begin)).", "\(oud.titel) ist wieder am \(wanneer(oud.begin)).")
                                : L("Terugzetten lukte niet. Kijk even in Outlook.", "Undo didn't work. Please check Outlook.", "Rückgängig hat nicht geklappt. Schau kurz in Outlook.") }))
    }
    guard await AgendaActies.zegAf(x, bericht: nil, toestemming: tik) else {
      return (L("Dat lukte niet: Outlook bevestigde het afzeggen niet. Kijk even in Outlook.", "That didn't work: Outlook didn't confirm the cancellation. Please check Outlook.", "Das hat nicht geklappt: Outlook hat die Absage nicht bestätigt. Schau kurz in Outlook."), nil)
    }
    return (L("\(x.titel) op \(wanneer(x.begin)) is afgezegd.", "\(x.titel) on \(wanneer(x.begin)) is cancelled.", "\(x.titel) am \(wanneer(x.begin)) ist abgesagt."), nil)
  }

  // MARK: taken (To Do en Herinneringen)

  static func taken(_ t: String, _ o: TakenActies.Opdracht, nu: Date = Date()) async -> (String, ActieTerug?) {
    let ookAf: Bool = { if case .weerOpen = o.actie { return true }; return false }()
    var alle: [TaakItem] = [], lijsten: [String: String] = [:]
    if ConnectorDienst.todo.aan {
      let l = ((try? await AgendaGraph.doe("GET", "/me/todo/lists?$select=id,displayName&$top=20", nil))?["value"] as? [[String: Any]]) ?? []
      for x in l { if let id = x["id"] as? String { lijsten[id] = x["displayName"] as? String ?? "" } }
      for (id, naam) in lijsten.sorted(by: { $0.value < $1.value }).prefix(10) {
        alle += TakenActies.taken(uit: (try? await AgendaGraph.doe("GET", TakenActies.takenPad(lijst: id, ookAf: ookAf), nil)) ?? [:], lijstID: id, lijst: naam)
      }
    }
    // Herinneringen: alleen afvinken en verschuiven (en weer open).
    let appleKan: Bool = { switch o.actie { case .afvinken, .weerOpen, .verschuif: return true; default: return false } }()
    if appleKan { alle += await Herinneringen.lees(ookAf: ookAf) }
    var kies = TakenActies.kies(alle, voor: o, nu: nu)
    guard !kies.isEmpty else {
      return (ConnectorDienst.todo.aan || appleKan ? L("Ik vond geen taken die daarbij passen. Er is niets veranderd.", "I didn't find any matching tasks. Nothing changed.", "Ich habe keine passenden Aufgaben gefunden. Nichts wurde geändert.")
              : L("Dat kan met Microsoft To Do: zet het aan bij Koppelingen.", "That works with Microsoft To Do: turn it on in Connections.", "Das geht mit Microsoft To Do: schalte es unter Verbindungen ein."), nil)
    }
    if kies.contains(where: { $0.bron == .todo }), !(await schrijfrecht(Microsoft.takenSchrijfSleutel)) { return (geenSchrijfrecht, nil) }
    let bronnen = [TaakBron.todo, .herinneringen].filter { b in kies.contains { $0.bron == b } }.map(\.naam)
    // E4: meer dan 10: per lijst bij elkaar, een voorbeeld op de kaart, uitvoeren in stukken met de stand.
    if kies.count > Veel.grens { kies = Veel.groepen(kies, naam: { $0.lijst }).flatMap(\.items) }
    let verzoek = Goedkeuring.Verzoek(soort: .wijzig, waar: (bronnen + [L("terug te zetten", "can be undone", "rückgängig zu machen")]).joined(separator: " · "),
                                      wat: Veel.voorbeeld(kies, .taken, naam: { $0.lijst }) ?? "",
                                      titel: GoedkeuringRegels.alsVraag(o.actie.kop(kies.count)),
                                      items: kies.map { .init(id: $0.bron.rawValue + ":" + $0.id, titel: $0.titel, regel: ([$0.lijst] + ($0.voor.map { [Tekst.dag($0)] } ?? [])).joined(separator: " · ")) },
                                      kopPerAantal: GoedkeuringRegels.vragen(kies.count, o.actie.kop), jaPerAantal: GoedkeuringRegels.jaKnoppen(.taak, kies.count),
                                      handeling: TakenActies.handeling(o.actie, kies))
    if let z = Goedkeuring.weigering(verzoek) { return (z, nil) }
    Bezig.gedeeld.stap(Bezig.kaartMaken, klaar: Bezig.gevonden(verzoek.items.count))
    guard let (aan, tik) = await Goedkeuring.gedeeld.vraagLijstMetTik(verzoek), !aan.isEmpty else { return (gelatenZoals, nil) }
    let gekozen = kies.filter { aan.contains(TakenActies.sleutel($0)) }, actieNu = o.actie, lijstenNu0 = lijsten
    OrdenenVoortgang.begin(gekozen.count)
    let r = await Veel.voerUit(gekozen, naam: { $0.lijst }, voortgang: OrdenenVoortgang.stand) { x in
      x.bron == .todo ? await TakenActies.todo(actieNu, x, lijsten: lijstenNu0, toestemming: tik) : await Herinneringen.doe(actieNu, x, toestemming: tik)
    }
    let gelukt = r.gelukt, mislukt = r.mislukt.map(\.titel), gestopt = Veel.gestoptZin(gedaan: r.gelukt.count + r.mislukt.count, gestopt: r.gestopt.count)
    if gelukt.isEmpty, !gestopt.isEmpty { return (gestopt, nil) }
    let zin = TakenActies.zin(o.actie, gelukt: gelukt.count, mislukt: mislukt) + (gestopt.isEmpty ? "" : " " + gestopt)
    guard !gelukt.isEmpty else { return (zin, nil) }
    let lijstenNu = lijsten
    let klaar = gelukt   // vaste kopie voor Zet terug (de closure is @Sendable)
    return (zin, ActieTerug(titel: o.actie.gedaan(gelukt.count), regel: MailActies.gecontroleerd(bronnen.joined(separator: ", ")),
                            knop: L("Zet terug", "Undo", "Rückgängig"),
                            handeling: klaar.first.flatMap { TakenActies.terug(o.actie, was: $0.was) }.map { TakenActies.handeling($0, klaar.map(\.nu)) },
                            doe: { tik in
                              var n = 0
                              for g in klaar {
                                guard let a = TakenActies.terug(o.actie, was: g.was) else { continue }
                                let r = g.nu.bron == .todo ? await TakenActies.todo(a, g.nu, lijsten: lijstenNu, toestemming: tik) : await Herinneringen.doe(a, g.nu, toestemming: tik)
                                if r != nil { n += 1 }
                              }
                              return n == klaar.count ? L("Teruggezet: alles staat weer zoals het was.", "Undone: everything is back as it was.", "Rückgängig gemacht: alles ist wieder wie vorher.")
                                : L("Terugzetten lukte bij \(n) van de \(klaar.count). Kijk even na.", "Undo worked for \(n) of \(klaar.count). Please check.", "Rückgängig klappte bei \(n) von \(klaar.count). Schau kurz nach.")
                            }))
  }
}

/// Apple Herinneringen (EventKit): lezen, afvinken, weer open, verschuiven. Met Droog: in een proef alleen wat de proef maakte.
enum Herinneringen {
  static func lees(ookAf: Bool) async -> [TaakItem] {
    let w = EKEventStore()
    guard !Droog.nep, await Voorvraag.mag(.herinneringen), (try? await w.requestFullAccessToReminders()) == true else { return [] }
    let p = ookAf ? w.predicateForCompletedReminders(withCompletionDateStarting: Date().addingTimeInterval(-14 * 86400), ending: Date(), calendars: nil)
                  : w.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)
    // Omzetten in de terugroep zelf: EKReminder is niet Sendable, TaakItem wel (Swift 6, Release-bouw 15 nov).
    return await withCheckedContinuation { c in
      w.fetchReminders(matching: p) { r in
        c.resume(returning: (r ?? []).prefix(200).map { x in
          TaakItem(bron: .herinneringen, id: x.calendarItemIdentifier, lijstID: x.calendar.calendarIdentifier, lijst: x.calendar.title, titel: x.title ?? "",
                   voor: x.dueDateComponents.flatMap { Calendar.current.date(from: $0) }, belangrijk: x.priority > 0 && x.priority <= 4, af: x.isCompleted)
        })
      }
    }
  }

  /// Eén herinnering aanpassen en nakijken (opnieuw ophalen). Nil: niet gelukt of niet toegestaan.
  /// `toestemming`: jouw tik op de kaart (Gedeeld/Poort.swift); zonder tik, of tegen een regel in: nil, niets gedaan.
  static func doe(_ a: TakenActies.Actie, _ t: TaakItem, toestemming: Toestemming?) async -> TaakItem? {
    switch Poort.mag(TakenActies.handeling(a, [t]), toestemming) {
    case .nee: return nil
    case .nep: return t
    case .ja: break
    }
    guard Droog.mag(.herinnering, t.id) else { return nil }
    let w = EKEventStore()
    guard (try? await w.requestFullAccessToReminders()) == true, let r = w.calendarItem(withIdentifier: t.id) as? EKReminder else { return nil }
    let k = Calendar.current
    switch a {
    case .afvinken: r.isCompleted = true
    case .weerOpen: r.isCompleted = false
    case .verschuif(let d):
      // De tijd van de herinnering blijft, de dag verandert.
      var c = r.dueDateComponents ?? DateComponents()
      let n = k.dateComponents([.year, .month, .day], from: d)
      c.year = n.year; c.month = n.month; c.day = n.day; c.calendar = k
      r.dueDateComponents = c
      if let alarms = r.alarms, !alarms.isEmpty, let nieuw = k.date(from: c) { r.alarms = [EKAlarm(absoluteDate: nieuw)] }
    default: return nil
    }
    do { try w.save(r, commit: true) } catch { return nil }
    w.reset()
    guard let terug = w.calendarItem(withIdentifier: t.id) as? EKReminder else { return nil }
    var uit = t
    uit.af = terug.isCompleted
    uit.voor = terug.dueDateComponents.flatMap { k.date(from: $0) }
    switch a {
    case .afvinken: return uit.af ? uit : nil
    case .weerOpen: return !uit.af ? uit : nil
    case .verschuif(let d): return uit.voor.map { k.isDate($0, inSameDayAs: d) } == true ? uit : nil
    default: return nil
    }
  }
}

/// E4 op de iPhone (17 nov 2026): de stand onder het antwoord terwijl Melo uitnodigingen, taken of bestanden in stukken doet,
/// en de stopknop zodra het werk begint (Chat.ordenen zet `start` en `meld`, en haalt ze daarna weg). Op de Mac: Melo.swift.
@MainActor enum OrdenenVoortgang {
  static var meld: ((String) -> Void)?
  /// Het werk begint na jouw tik, met zoveel items: de stopknop aan, en boven `Veel.grens` meteen "0 van 25 klaar".
  static var start: ((Int) -> Void)?
  static var stand: @Sendable (Int, Int) -> Void { { k, n in Task { @MainActor in meld?(Veel.bezig(k, van: n)) } } }
  static func begin(_ n: Int) { start?(n) }
}
