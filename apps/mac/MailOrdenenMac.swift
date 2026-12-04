// Mail ordenen in het gesprek op de Mac (15 nov 2026, gelijk met melo-ios App/MailOrdenen.swift). De regels staan in
// MailActies.swift; hier het verloop: mails ophalen (Outlook, of Mail.app als Outlook niet verbonden is), de kaart om af te
// vinken (Goedkeuring.swift), uitvoeren, nakijken, en de bon met Zet terug boven het antwoord. Outlook vraagt de eerste keer
// één keer opnieuw om toestemming (Mail.ReadWrite, Microsoft.schrijfSleutel). Mail.app: alleen naar Ongewenst en terug.
import SwiftUI

@MainActor enum MailOrdenenMac {
  /// Bij de start van de app (App.swift).
  static func haakIn() {
    MailOrdenenHaak.doe = { vraag in
      // De beslissing staat in ChatRoute.swift (16 nov).
      guard let o = ChatRoute.mailOrdenen(vraag, mailAan: ConnectorDienst.outlook.aan || KoppelSchakel.aan("mail")) else { return nil }
      return await doe(vraag, o)
    }
    // De bon en de balk (Bon.swift) en de stappen in beeld (Bezig.swift).
    BonLoop.toonBalk = { id, t, loop in TerugBalkStand.gedeeld.toon(bij: id, tekst: t.titel, knop: t.knop) { loop.tik(t) } }
    BonLoop.balkWeg = { TerugBalkStand.gedeeld.weg($0) }
    OrdenenVoortgang.ookMeld = { Bezig.gedeeld.lopend($0) }
    StappenBoek.live = { s, bij in
      Task { @MainActor in
        if Bezig.gedeeld.bij != bij { Bezig.gedeeld.begin(bij: bij) }
        Bezig.gedeeld.gedaan(StappenRegels.omschrijving(s))
      }
    }
    MailActies.mailApp = { script in
      await Task.detached { AppleNotities.voer(script).uit }.value
    }
  }

  static func doe(_ t: String, _ o: MailActies.Opdracht, nu: Date = Date()) async -> (String, MailTerug?) {
    if o.keuze == .onduidelijk { return (MailActies.welke, nil) }
    let bron: MailBron = ConnectorDienst.outlook.aan ? .outlook : .mailApp
    if bron == .mailApp, !MailActies.kanMailApp(o.actie) { return (MailActies.mailAppNiet, nil) }
    let klus = Bezig.gedeeld.begin(Bezig.mailLezen, eerstJij: true, bij: OrdenenVoortgang.bij)
    defer { Bezig.gedeeld.klaar(klus) }
    var mails: [Outlook.Mail] = []
    if bron == .outlook {
      let eigen = [bron.adres].filter { !$0.isEmpty }
      if o.actie == .terugNaarInbox {
        let j = (try? await Microsoft.haal("/me/mailFolders/junkemail/messages?$select=\(Outlook.selectie)&$top=25")) ?? [:]
        mails = Outlook.mails(uit: j, eigen: eigen).map { var m = $0; m.ongewenst = true; return m }
      } else {
        mails = (try? await Outlook.mailsInTijdvak(MailActies.vraag(voor: o), eigen: eigen)) ?? []
      }
    } else {
      // Mail.app: de inkomende post (of Ongewenst) van het tijdvak, standaard de laatste 30 dagen.
      let p = o.periode ?? DateInterval(start: nu.addingTimeInterval(-30 * 86400), end: nu)
      guard let uit = await Task.detached(operation: { AppleNotities.voer(MailApp.tijdvak(p)).uit }).value else { return (MailMac.geenToegang, nil) }
      mails = MailApp.tijdvakMails(uit).filter { o.actie == .terugNaarInbox ? $0.ongewenst : !$0.ongewenst }
    }
    var doelen = MailActies.doelen(MailActies.kandidaten(mails, opdracht: o), bron: bron)
    // Meer dan 10 (E4): per afzender bij elkaar, zoals Melo ze ook uitvoert; het voorbeeld staat boven de lijst.
    if doelen.count > MailActies.grens { doelen = MailActies.stukken(doelen).flatMap { $0 } }
    guard !doelen.isEmpty else {
      return (L("Ik vond geen mails die daarbij passen. Er is niets veranderd.", "I didn't find any emails that match. Nothing changed.", "Ich habe keine passenden E-Mails gefunden. Nichts wurde geändert."), nil)
    }
    // De stappen die echt gebeurd zijn (Bezig.swift).
    Bezig.gedeeld.stap(Bezig.mailsGevonden(doelen.count, van: o.van), klaar: Bezig.mailGelezen)
    if bron == .outlook, !UserDefaults.standard.bool(forKey: Microsoft.schrijfSleutel) {
      UserDefaults.standard.set(true, forKey: Microsoft.schrijfSleutel)
      do { try await Microsoft.verbind() } catch {
        UserDefaults.standard.set(false, forKey: Microsoft.schrijfSleutel)
        return (L("Daarvoor moet Microsoft Melo één keer toestaan je mail te ordenen. Dat lukte nu niet; probeer het nog eens.", "For this, Microsoft has to allow Melo to organize your mail once. That didn't work now; please try again.", "Dafür muss Microsoft Melo einmal erlauben, deine Mail zu ordnen. Das hat gerade nicht geklappt; versuch es noch einmal."), nil)
      }
    }
    let verzoek = Goedkeuring.Verzoek(soort: o.actie == .prullenbak ? .verwijder : .wijzig, waar: MailActies.onderkop(bron, adres: bron.adres, actie: o.actie), wat: MailActies.voorbeeld(doelen) ?? "",
                                      titel: o.actie.vraag, items: doelen.map { .init(id: MailActies.sleutel($0), titel: $0.titel, regel: $0.regel, groep: $0.afzender) },
                                      kopPerAantal: (0...doelen.count).map { o.actie.kop($0) + "?" },   // canvas v133
                                      jaPerAantal: (0...doelen.count).map { o.actie.ja($0) },
                                      handeling: MailActies.handeling(o.actie, doelen))
    // Botst het met een regel ("Nooit iets verwijderen"): geen kaart, de zin van de poort.
    if let z = Goedkeuring.weigering(verzoek) { return (z, nil) }
    Bezig.gedeeld.stap(Bezig.kaartMaken)
    try? await Task.sleep(for: .milliseconds(450))   // de stappen zijn te lezen voordat de kaart opkomt
    if Goedkeuring.gedeeld.kijkers > 0, !Task.isCancelled { Bezig.gedeeld.kaart(Bezig.vondMails(doelen.count, van: o.van)) }
    guard let (aan, tik) = await Goedkeuring.gedeeld.vraagLijstMetTik(verzoek), !aan.isEmpty else {
      return (L("Goed, ik laat ze staan.", "Okay, I'll leave them.", "Gut, ich lasse sie stehen."), nil)
    }
    let gekozen = doelen.map { d in var d = d; d.aan = aan.contains(MailActies.sleutel(d)); return d }
    // E4 (17 nov): "10 van 25 klaar. Stoppen kan." onder het antwoord, ook op de Mac.
    OrdenenVoortgang.begin(gekozen.filter(\.aan).count)
    let u = await MailActies.voerUit(o.actie, gekozen, toestemming: tik, voortgang: OrdenenVoortgang.stand)
    guard !u.gelukt.isEmpty, !o.actie.terugKnop.isEmpty else { return (MailActies.zin(u), nil) }
    let terug = u.gelukt, actie = o.actie
    return (MailActies.antwoord(u, van: o.van), MailTerug(titel: actie.bon(terug.count), regel: MailActies.nagekeken(u), knop: actie.terugKnop,
                                         handeling: MailActies.handeling(actie.omgekeerd, terug),
                                         doe: { tik in MailActies.zin(await MailActies.voerUit(actie.omgekeerd, terug, toestemming: tik)) }))
  }
}
