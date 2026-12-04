// Agenda en taken in het gesprek op de Mac (15 nov 2026, gelijk met melo-ios App/AgendaOrdenen.swift; "dit moet ook zo
// bij alle andere connectors"). Regels in AgendaActies.swift (hetzelfde bestand als op de iPhone). Op de Mac: Outlook-
// uitnodigingen beantwoorden, een vrij moment in je Outlook-agenda, en Microsoft To Do afvinken, weer open, verschuiven,
// belangrijk en naar een andere lijst. Elk na de kaart om af te vinken (Goedkeuring.swift), nagekeken, met terugzetten
// (MailTerug onder het antwoord). Nog niet op de Mac: een Outlook-afspraak verzetten of afzeggen (de iPhone doet dat via
// Bestaand.swift, die de Mac niet heeft) en Apple Herinneringen.
import SwiftUI

@MainActor enum AgendaOrdenenMac {
  /// Bij de start van de app (App.swift).
  static func haakIn() {
    AgendaOrdenenHaak.doe = { vraag in
      // De beslissing staat in ChatRoute.swift (16 nov), in dezelfde volgorde; bestanden en GitHub: BestandOrdenen.swift.
      let wat = ChatRoute.ordenen(vraag)
      // De stappen in beeld (Bezig.swift): een vrij moment geeft geen kaart, dan ook geen "eerst kijk jij".
      var klus: Int?
      switch wat {
      case .uitnodiging?: klus = Bezig.gedeeld.begin(Bezig.agendaLezen, eerstJij: true, bij: OrdenenVoortgang.bij)
      case .vrij?: klus = Bezig.gedeeld.begin(Bezig.agendaLezen, bij: OrdenenVoortgang.bij)
      case .taken?, .github?, .bestanden?: klus = Bezig.gedeeld.begin(Bezig.zoeken, eerstJij: true, bij: OrdenenVoortgang.bij)
      case nil: break
      }
      defer { if let klus { Bezig.gedeeld.klaar(klus) } }
      switch wat {
      case .uitnodiging(let u)?: return await uitnodigingen(u)
      case .vrij(let dagen, let minuten)?: return (await vrij(dagen, minuten: minuten), nil)
      case .taken(let o)?: return await taken(o)
      case .github(let o)?: return await BestandOrdenen.github(o)
      case .bestanden(let o)?: return await BestandOrdenen.bestanden(o)
      case nil: return nil
      }
    }
  }

  static var gelatenZoals: String { L("Goed, ik laat het zoals het is.", "Okay, I'll leave it as it is.", "Gut, ich lasse es, wie es ist.") }
  static var geenSchrijfrecht: String {
    L("Daarvoor moet Microsoft Melo één keer toestaan dit aan te passen. Dat lukte nu niet; probeer het nog eens.", "For this, Microsoft has to allow Melo to change it once. That didn't work now; please try again.", "Dafür muss Microsoft Melo einmal erlauben, das zu ändern. Das hat gerade nicht geklappt; versuch es noch einmal.")
  }
  static func schrijfrecht(_ sleutel: String) async -> Bool {
    if UserDefaults.standard.bool(forKey: sleutel) { return true }
    UserDefaults.standard.set(true, forKey: sleutel)
    do { try await Microsoft.verbind(); return true } catch { UserDefaults.standard.set(false, forKey: sleutel); return false }
  }
  static func wanneer(_ d: Date) -> String {
    let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.setLocalizedDateFormatFromTemplate("EEE d MMM HH:mm"); return f.string(from: d)
  }

  static func uitnodigingen(_ u: AgendaActies.Uitnodiging, nu: Date = Date()) async -> (String, MailTerug?) {
    let tijd = u.periode ?? DateInterval(start: Calendar.current.startOfDay(for: nu), duration: 30 * 86400)
    var kies = AgendaActies.kies(AgendaActies.afspraken(uit: (try? await AgendaGraph.doe("GET", AgendaActies.pad(tijd), nil)) ?? [:]), voor: u)
    guard !kies.isEmpty else { return (L("Ik vond geen uitnodiging die daarbij past. Er is niets veranderd.", "I didn't find a matching invitation. Nothing changed.", "Ich habe keine passende Einladung gefunden. Nichts wurde geändert."), nil) }
    guard await schrijfrecht(Microsoft.agendaSchrijfSleutel) else { return (geenSchrijfrecht, nil) }
    // E4: meer dan 10: per organisator bij elkaar, een voorbeeld op de kaart, uitvoeren in stukken met de stand.
    if kies.count > Veel.grens { kies = Veel.groepen(kies, naam: { $0.van }).flatMap(\.items) }
    let verzoek = Goedkeuring.Verzoek(soort: .verstuur,
                                      waar: "Outlook · " + L("de organisator krijgt je antwoord", "the organizer gets your reply", "der Organisator bekommt deine Antwort") + (u.bericht.map { " · „\($0)”" } ?? ""),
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
    guard !gelukt.isEmpty else { return (L("Dat lukte niet: Outlook bevestigde je antwoord niet. Kijk even in Outlook.", "That didn't work: Outlook didn't confirm your reply. Please check Outlook.", "Das hat nicht geklappt: Outlook hat deine Antwort nicht bestätigt. Schau kurz in Outlook."), nil) }
    let zin = u.antwoord.gedaan(gelukt.count) + "." + (mislukt.isEmpty ? "" : L(" \(mislukt.count) lukte niet: \(mislukt.prefix(3).joined(separator: ", ")).", " \(mislukt.count) didn't work: \(mislukt.prefix(3).joined(separator: ", ")).", " \(mislukt.count) hat nicht geklappt: \(mislukt.prefix(3).joined(separator: ", ")).")) + (gestopt.isEmpty ? "" : " " + gestopt)
    let terug = gelukt.compactMap { x in AgendaActies.Antwoord.uit(status: x.antwoord).map { (x, $0) } }
    guard !terug.isEmpty, u.antwoord != .decline else { return (zin, nil) }
    return (zin, MailTerug(titel: u.antwoord.gedaan(gelukt.count), regel: MailActies.gecontroleerd("Outlook") + ". " + L("Terugzetten stuurt de organisator een nieuw antwoord.", "Undoing sends the organizer a new reply.", "Rückgängig schickt dem Organisator eine neue Antwort."),
                           knop: L("Zet je vorige antwoord terug", "Restore your previous reply", "Vorige Antwort wiederherstellen"),
                           handeling: AgendaActies.handelingAntwoord(terug.map(\.0)),
                           doe: { tik in
                             var n = 0
                             for (x, a) in terug where await AgendaActies.beantwoord(a, x, bericht: nil, toestemming: tik) { n += 1 }
                             return n == terug.count ? L("Je vorige antwoord staat weer (de organisator kreeg ook dit bericht).", "Your previous reply is back (the organizer got this one too).", "Deine vorige Antwort steht wieder (der Organisator hat auch diese bekommen).")
                               : L("Terugzetten lukte niet helemaal. Kijk even in Outlook.", "Undo didn't fully work. Please check Outlook.", "Rückgängig hat nicht ganz geklappt. Schau kurz in Outlook.")
                           }))
  }

  static func vrij(_ dagen: DateInterval, minuten: Int, nu: Date = Date()) async -> String {
    let bezet = AgendaActies.afspraken(uit: (try? await AgendaGraph.doe("GET", AgendaActies.pad(dagen), nil)) ?? [:])
      .filter { !$0.heleDag && $0.antwoord != "declined" }.map { DateInterval(start: $0.begin, end: max($0.begin, $0.eind)) }
    return AgendaActies.vrijZin(AgendaActies.vrij(bezet, in: dagen, minuten: minuten, nu: nu), minuten: minuten)
      + "\n" + L("(Alleen je Outlook-agenda.)", "(Your Outlook calendar only.)", "(Nur dein Outlook-Kalender.)")
  }

  static func taken(_ o: TakenActies.Opdracht, nu: Date = Date()) async -> (String, MailTerug?) {
    let ookAf: Bool = { if case .weerOpen = o.actie { return true }; return false }()
    var alle: [TaakItem] = [], lijsten: [String: String] = [:]
    let l = ((try? await AgendaGraph.doe("GET", "/me/todo/lists?$select=id,displayName&$top=20", nil))?["value"] as? [[String: Any]]) ?? []
    for x in l { if let id = x["id"] as? String { lijsten[id] = x["displayName"] as? String ?? "" } }
    for (id, naam) in lijsten.sorted(by: { $0.value < $1.value }).prefix(10) {
      alle += TakenActies.taken(uit: (try? await AgendaGraph.doe("GET", TakenActies.takenPad(lijst: id, ookAf: ookAf), nil)) ?? [:], lijstID: id, lijst: naam)
    }
    var kies = TakenActies.kies(alle, voor: o, nu: nu)
    guard !kies.isEmpty else { return (L("Ik vond geen taken die daarbij passen. Er is niets veranderd.", "I didn't find any matching tasks. Nothing changed.", "Ich habe keine passenden Aufgaben gefunden. Nichts wurde geändert."), nil) }
    guard await schrijfrecht(Microsoft.takenSchrijfSleutel) else { return (geenSchrijfrecht, nil) }
    // E4: meer dan 10: per lijst bij elkaar, een voorbeeld op de kaart, uitvoeren in stukken met de stand.
    if kies.count > Veel.grens { kies = Veel.groepen(kies, naam: { $0.lijst }).flatMap(\.items) }
    let verzoek = Goedkeuring.Verzoek(soort: .wijzig, waar: "Microsoft To Do · " + L("terug te zetten", "can be undone", "rückgängig zu machen"),
                                      wat: Veel.voorbeeld(kies, .taken, naam: { $0.lijst }) ?? "",
                                      titel: GoedkeuringRegels.alsVraag(o.actie.kop(kies.count)),
                                      items: kies.map { .init(id: TakenActies.sleutel($0), titel: $0.titel, regel: ([$0.lijst] + ($0.voor.map { [Tekst.dag($0)] } ?? [])).joined(separator: " · ")) },
                                      kopPerAantal: GoedkeuringRegels.vragen(kies.count, o.actie.kop), jaPerAantal: GoedkeuringRegels.jaKnoppen(.taak, kies.count),
                                      handeling: TakenActies.handeling(o.actie, kies))
    if let z = Goedkeuring.weigering(verzoek) { return (z, nil) }
    Bezig.gedeeld.stap(Bezig.kaartMaken, klaar: Bezig.gevonden(verzoek.items.count))
    guard let (aan, tik) = await Goedkeuring.gedeeld.vraagLijstMetTik(verzoek), !aan.isEmpty else { return (gelatenZoals, nil) }
    let gekozen = kies.filter { aan.contains(TakenActies.sleutel($0)) }, actieNu = o.actie, lijstenNu0 = lijsten
    OrdenenVoortgang.begin(gekozen.count)
    let r = await Veel.voerUit(gekozen, naam: { $0.lijst }, voortgang: OrdenenVoortgang.stand) { x in
      await TakenActies.todo(actieNu, x, lijsten: lijstenNu0, toestemming: tik)
    }
    let gelukt = r.gelukt, mislukt = r.mislukt.map(\.titel), gestopt = Veel.gestoptZin(gedaan: r.gelukt.count + r.mislukt.count, gestopt: r.gestopt.count)
    if gelukt.isEmpty, !gestopt.isEmpty { return (gestopt, nil) }
    let zin = TakenActies.zin(o.actie, gelukt: gelukt.count, mislukt: mislukt) + (gestopt.isEmpty ? "" : " " + gestopt)
    guard !gelukt.isEmpty else { return (zin, nil) }
    let lijstenNu = lijsten, actie = o.actie
    return (zin, MailTerug(titel: actie.gedaan(gelukt.count), regel: MailActies.gecontroleerd("Microsoft To Do"), knop: L("Zet terug", "Undo", "Rückgängig"),
                           handeling: gelukt.first.flatMap { TakenActies.terug(actie, was: $0.was) }.map { TakenActies.handeling($0, gelukt.map(\.nu)) },
                           doe: { [gelukt] tik in
                             var n = 0
                             for g in gelukt { if let a = TakenActies.terug(actie, was: g.was), await TakenActies.todo(a, g.nu, lijsten: lijstenNu, toestemming: tik) != nil { n += 1 } }
                             return n == gelukt.count ? L("Teruggezet: alles staat weer zoals het was.", "Undone: everything is back as it was.", "Rückgängig gemacht: alles ist wieder wie vorher.")
                               : L("Terugzetten lukte bij \(n) van de \(gelukt.count). Kijk even na.", "Undo worked for \(n) of \(gelukt.count). Please check.", "Rückgängig klappte bei \(n) von \(gelukt.count). Schau kurz nach.")
                           }))
  }
}
