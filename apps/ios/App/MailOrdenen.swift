// Mail ordenen in de chat (15 nov 2026: "Kan je mails naar spam zetten die niet belangrijk zijn?"). De regels staan
// in Gedeeld/MailActies.swift; hier het verloop: mails ophalen, de kaart om af te vinken (App/Goedkeuring.swift), uitvoeren,
// nakijken, en de kaart met "Zet terug in Inbox" (ontwerp "Melo werkt in je mail", bord 2 en 3). Outlook vraagt de eerste
// keer één keer opnieuw om toestemming (Mail.ReadWrite, Microsoft.schrijfSleutel), net als "Netjes houden".
import SwiftUI

@MainActor enum MailOrdenen {
  /// Het hele verloop: de zin voor de chat en, als er iets gebeurde, de kaart om het terug te zetten.
  /// `begint`: vlak voordat Melo echt in je mail gaat werken (na jouw tik), met het aantal; dan verschijnt de stopknop (E3).
  /// `voortgang`: na elk stuk bij meer dan 10 mails (E4).
  static func doe(_ t: String, _ o: MailActies.Opdracht, nu: Date = Date(), begint: (Int) -> Void = { _ in },
                  voortgang: (@Sendable (Int, Int) -> Void)? = nil) async -> (String, MailActieKaartGegevens?) {
    if o.keuze == .onduidelijk { return (MailActies.welke, nil) }
    let bronnen = MailBron.voor(t)
    guard !bronnen.isEmpty else {
      return (L("Verbind eerst je mail bij Koppelingen (Outlook of iCloud Mail).", "Connect your email in Connections first (Outlook or iCloud Mail).", "Verbinde zuerst deine Mail unter Verbindungen (Outlook oder iCloud Mail)."), nil)
    }
    if bronnen == [.gmail] { return (MailActies.gmailNiet, nil) }
    var doelen: [MailDoel] = []
    for b in bronnen where b != .gmail {
      let mails: [Outlook.Mail]
      if o.actie == .terugNaarInbox {
        mails = ((try? await b.ongewenst()) ?? []).map { var m = $0; m.ongewenst = true; return m }
      } else {
        // Uit de Inbox; bij "niet belangrijk" zonder tijdvak de laatste 30 dagen (15 nov).
        mails = (try? await b.mails(voor: MailActies.vraag(voor: o, nu: nu), nu: nu)) ?? []
      }
      // "Niet belangrijk": nooit een gesprek waarin jij zelf iets stuurde (15 nov).
      // Ook nooit mail van mensen naar wie jij mailde.
      var eigen: Set<String> = [], aan: Set<String> = []
      if o.keuze == .nietBelangrijk, o.actie != .terugNaarInbox {
        let sinds = o.periode?.start ?? MailActies.standaardPeriode(nu: nu).start
        eigen = Set(((await b.verstuurd(na: mails, sinds: sinds)) ?? [:]).keys)
        aan = await b.geschrevenAan(sinds: sinds.addingTimeInterval(-60 * 86400))
      }
      doelen += MailActies.doelen(MailActies.kandidaten(mails, opdracht: o, eigenGesprekken: eigen, geschrevenAan: aan, nu: nu), bron: b)
    }
    doelen = Array(doelen.prefix(MailActies.hooguit))
    // Meer dan 10 (E4): per afzender bij elkaar, zoals Melo ze ook uitvoert.
    if doelen.count > MailActies.grens { doelen = MailActies.stukken(doelen).flatMap { $0 } }
    guard !doelen.isEmpty else { return (MailActies.geenZin(o), nil) }
    // De stappen die echt gebeurd zijn (App/Bezig.swift).
    Bezig.gedeeld.stap(Bezig.mailsGevonden(doelen.count, van: o.van), klaar: Bezig.mailGelezen)
    // Outlook: de eerste keer schrijfrecht vragen (één keer opnieuw inloggen bij Microsoft).
    if doelen.contains(where: { $0.bron == .outlook }), !UserDefaults.standard.bool(forKey: Microsoft.schrijfSleutel) {
      UserDefaults.standard.set(true, forKey: Microsoft.schrijfSleutel)
      do { try await Microsoft.verbind() } catch {
        UserDefaults.standard.set(false, forKey: Microsoft.schrijfSleutel)
        return (L("Daarvoor moet Microsoft Melo één keer toestaan je mail te ordenen. Dat lukte nu niet; probeer het nog eens.", "For this, Microsoft has to allow Melo to organize your mail once. That didn't work now; please try again.", "Dafür muss Microsoft Melo einmal erlauben, deine Mail zu ordnen. Das hat gerade nicht geklappt; versuch es noch einmal."), nil)
      }
    }
    let gebruikt = MailBron.allCases.filter { b in doelen.contains { $0.bron == b } }
    let onder = gebruikt.count == 1 ? MailActies.onderkop(gebruikt[0], adres: gebruikt[0].adres, actie: o.actie)
      : MailActies.onderkop(.outlook, adres: "", actie: o.actie).replacingOccurrences(of: MailBron.outlook.naam, with: gebruikt.map(\.naam).joined(separator: ", "))
    let verzoek = Goedkeuring.Verzoek(soort: o.actie == .prullenbak ? .verwijder : .wijzig, waar: onder, wat: MailActies.voorbeeld(doelen) ?? "",
                                      titel: o.actie.vraag,
                                      items: doelen.map { .init(id: MailActies.sleutel($0), titel: $0.titel, regel: $0.regel, groep: $0.afzender) },
                                      kopPerAantal: (0...doelen.count).map { o.actie.kop($0) + "?" },   // canvas v133: "25 mails naar Archief?"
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
    let gekozen = MailActies.gekozen(doelen, aan: aan)
    begint(gekozen.filter(\.aan).count)
    let u = await MailActies.voerUit(o.actie, gekozen, toestemming: tik, voortgang: voortgang)
    guard !u.gelukt.isEmpty, !o.actie.terugKnop.isEmpty else { return (MailActies.zin(u), nil) }
    return (MailActies.antwoord(u, van: o.van), MailActieKaartGegevens(actie: o.actie, titel: o.actie.bon(u.gelukt.count), regel: MailActies.nagekeken(u), doelen: u.gelukt))
  }
}
