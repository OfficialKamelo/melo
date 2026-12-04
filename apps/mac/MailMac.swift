// Mail.app in het gesprek (13 nov 2026; scripts: MailAppleScript.swift). Alleen als Outlook niet verbonden is (dan doet
// Outlook het, Connectors.swift) en de schakelaar Mail aan staat. Drie vragen lezen, één maakt een concept:
// - "vat de mail samen die ik geselecteerd heb": de selectie in Mail;
// - "wat is de laatste mail van Sanne": de nieuwste van die afzender in de inkomende post (hooguit 20 bekeken);
// - "heb ik vandaag mail over een rekening": van en onderwerp van de mail van vandaag (hooguit 40);
// - "beantwoord deze mail: …": een antwoord als concept in Concepten. Melo verstuurt nooit.
// macOS vraagt één keer of Melo Mail mag besturen. Er gaat niets van je Mac af.
import Foundation

enum MailMac {
  /// Bij de start van de app (App.swift): Connectors.swift vraagt Mail.app via MailAppHaak.
  static func haakIn() {
    MailAppHaak.neemt = { neemt($0) }
    MailAppHaak.achtergrond = { await achtergrond($0) }
  }

  /// Gaat deze vraag naar Mail.app (en dus niet naar "verbind Outlook")?
  static func neemt(_ vraag: String) -> Bool {
    // Outlook of Gmail verbonden (Connectors): die lezen de mail, niet Mail.app (anders twee keer dezelfde mail, 15 nov).
    guard !ConnectorDienst.outlook.aan, KoppelSchakel.aan("mail") else { return false }
    // Ook mail uit een tijdvak ("van een maand geleden", "vorige week"): MailPeriode.swift, 15 nov.
    return MailApp.isSelectie(vraag) || MailApp.beantwoord(vraag) != nil || Outlook.herken(vraag).map { $0.van != nil || MailApp.overVandaag(vraag) || $0.periode != nil } == true
  }

  static var geenToegang: String {
    L("(Melo kon Mail op deze Mac niet lezen: geen toestemming of geen account in Mail. Zeg dat eerlijk en wijs op Systeeminstellingen › Privacy en beveiliging › Automatisering › Melo › Mail. Verzin geen mail.)",
      "(Melo couldn't read Mail on this Mac: no permission or no account in Mail. Say so honestly and point to System Settings › Privacy & Security › Automation › Melo › Mail. Don't make up any email.)",
      "(Melo konnte Mail auf diesem Mac nicht lesen: keine Erlaubnis oder kein Account in Mail. Sag das ehrlich und verweise auf Systemeinstellungen › Datenschutz & Sicherheit › Automation › Melo › Mail. Erfinde keine Mail.)")
  }

  static var nietGelezen: String {
    L("(Mail op deze Mac gaf geen antwoord (te traag of een fout). Zeg dat eerlijk en verzin geen mail.)", "(Mail on this Mac didn't answer (too slow or an error). Say so honestly and don't make up any email.)", "(Mail auf diesem Mac hat nicht geantwortet (zu langsam oder ein Fehler). Sag das ehrlich und erfinde keine Mail.)")
  }

  /// Achtergrond voor het model bij een leesvraag, of nil (geen Mail-vraag).
  static func achtergrond(_ vraag: String) async -> String? {
    guard neemt(vraag), MailApp.beantwoord(vraag) == nil else { return nil }
    let taal = MeloTaal.vraag   // een losse taak erft de taal van de vraag niet (review 13 nov)
    return await Task.detached { () -> String in MeloTaal.$vraag.withValue(taal) {
      if MailApp.isSelectie(vraag) {
        let r = AppleNotities.voer(MailApp.selectie())
        guard let u = r.uit else { return r.geenToestemming ? geenToegang : nietGelezen }
        let ms = MailApp.berichten(u)
        return ms.isEmpty ? L("(In Mail is geen mail geselecteerd. Zeg dat.)", "(No email is selected in Mail. Say so.)", "(In Mail ist keine Mail ausgewählt. Sag das.)")
                          : MailApp.voorModel(ms, wat: "the email the user selected")
      }
      // Een tijdvak zonder afzender: de mail uit dat tijdvak (inkomende post en Ongewenst), als lijst of in groepen.
      // "Vandaag" blijft het script van vandaag hieronder.
      if let v = Outlook.herken(vraag), v.van == nil, let p = v.periode, !MailApp.overVandaag(vraag) {
        let r = AppleNotities.voer(MailApp.tijdvak(p))
        guard let u = r.uit else { return r.geenToestemming ? geenToegang : nietGelezen }
        return tijdvak(MailApp.tijdvakMails(u), vraag: v, periode: p)
      }
      if let van = Outlook.herken(vraag)?.van {
        let r = AppleNotities.voer(MailApp.laatsteVan(van))
        guard let u = r.uit else { return r.geenToestemming ? geenToegang : nietGelezen }
        let ms = MailApp.berichten(u)
        return ms.isEmpty ? L("(Geen mail van \(van) in de inkomende post van Mail. Zeg dat.)", "(No email from \(van) in the Mail inbox. Say so.)", "(Keine Mail von \(van) im Mail-Eingang. Sag das.)")
                          : MailApp.voorModel(ms, wat: "the newest email from \(van) in the inbox")
      }
      let r = AppleNotities.voer(MailApp.vandaag())
      guard let u = r.uit else { return r.geenToestemming ? geenToegang : nietGelezen }
      let ms = MailApp.berichten(u)
      return ms.isEmpty ? L("(Vandaag is er nog geen mail binnengekomen in Mail. Zeg dat.)", "(No email has come in today in Mail. Say so.)", "(Heute ist in Mail noch keine Mail eingegangen. Sag das.)")
                        : MailApp.voorModel(ms, wat: "sender and subject of today's emails in the inbox (\(ms.count), at most \(MailApp.maxVandaag))")
    } }.value
  }

  /// Mail.app uit een tijdvak: een overzicht in groepen (zelfde regels als Outlook, Outlook.groepeer), of een lijst van van
  /// en onderwerp. Mail.app weet niet wat je terugstuurde: ongelezen telt als niet beantwoord.
  static func tijdvak(_ alle: [Outlook.Mail], vraag v: Outlook.MailVraag, periode p: DateInterval, nu: Date = Date()) -> String {
    let waar = L("Mail op deze Mac", "Mail on this Mac", "Mail auf diesem Mac")
    if v.soort == .overzicht {
      return Outlook.overzichtAchtergrond(Outlook.groepeer(alle, verstuurd: nil), periode: p, waar: waar, adres: "Mail.app", nu: nu, vol: alle.count >= MailApp.maxTijdvak)
    }
    let gewoon = alle.filter { !$0.ongewenst }
    let regels = gewoon.sorted { $0.datum > $1.datum }.map { m in
      "• \(Tekst.wanneer(m.datum)) · \(m.van)\(m.gelezen ? "" : L(" (ongelezen)", " (unread)", " (ungelesen)"))\(Outlook.etiket(m.label)): \(m.onderwerp)"
    }
    return Tekst.achtergrond(wat: L("mails van \(MailPeriode.vanTot(p, nu: nu))", "emails from \(MailPeriode.vanTot(p, nu: nu))", "E-Mails vom \(MailPeriode.vanTot(p, nu: nu))"), waar: waar, regels: regels)
  }

  /// "beantwoord deze mail: …": het concept, met jouw tekst of een voorstel van Melo (Antwoord.swift). Geeft de zin voor de chat.
  static func beantwoord(_ vraag: String) async -> String? {
    guard neemt(vraag), var tekst = MailApp.beantwoord(vraag) else { return nil }
    var id: String?
    if tekst.isEmpty {
      let sel = await Task.detached { AppleNotities.voer(MailApp.selectie()) }.value
      guard let u = sel.uit, let m = MailApp.berichten(u).first else {
        return sel.uit == nil && sel.geenToestemming ? L("Melo mag Mail nog niet besturen. Zet het aan bij Systeeminstellingen › Privacy en beveiliging › Automatisering › Melo › Mail.", "Melo isn't allowed to control Mail yet. Turn it on in System Settings › Privacy & Security › Automation › Melo › Mail.", "Melo darf Mail noch nicht steuern. Schalte es unter Systemeinstellungen › Datenschutz & Sicherheit › Automation › Melo › Mail ein.")
                              : L("Selecteer eerst de mail in Mail.", "Select the email in Mail first.", "Wähl zuerst die Mail in Mail aus.")
      }
      tekst = (try? await Antwoord.opties(String(m.tekst.prefix(3000))))?.first ?? ""
      // Op precies die mail, ook als je intussen een andere aanklikte (review 13 nov); staat hij niet in de inkomende post,
      // dan de selectie.
      id = m.id
      guard !tekst.isEmpty else { return L("Ik kon geen antwoord bedenken. Zeg wat erin moet: “beantwoord deze mail: …”.", "I couldn't come up with a reply. Tell me what to say: “reply to this email: …”.", "Mir fiel keine Antwort ein. Sag, was rein soll: „antworte auf diese Mail: …“.") }
    }
    // De uitgang (28 nov): het concept gaat naar Mail en straks naar de afzender; geen geheim of hele mail erin.
    if case .nee(let z) = Uitgang.mag(Uitgang.Verzoek(kanaal: .mail, tekst: tekst, dienst: "mailApp")) { return z }
    let r = await Task.detached { [tekst, id] in
      let opId = id.map { AppleNotities.voer(MailApp.concept(tekst, id: $0)) }
      return opId.flatMap { $0.uit == "weg" ? nil : $0 } ?? AppleNotities.voer(MailApp.concept(tekst))
    }.value
    if r.uit == nil, !r.geenToestemming {
      return L("Het concept lukte niet. Probeer het zo nog eens.", "The draft didn't work. Try again in a moment.", "Der Entwurf hat nicht geklappt. Versuch es gleich noch einmal.")
    }
    switch r.uit {
    case "ok"?: return L("Je antwoord staat als concept in Mail (Concepten). Lees het na en verstuur het zelf.", "Your reply is saved as a draft in Mail (Drafts). Check it and send it yourself.", "Deine Antwort liegt als Entwurf in Mail (Entwürfe). Lies sie durch und sende sie selbst.")
    case "geen"?: return L("Selecteer eerst de mail in Mail.", "Select the email in Mail first.", "Wähl zuerst die Mail in Mail aus.")
    default: return L("Melo mag Mail nog niet besturen. Zet het aan bij Systeeminstellingen › Privacy en beveiliging › Automatisering › Melo › Mail.", "Melo isn't allowed to control Mail yet. Turn it on in System Settings › Privacy & Security › Automation › Melo › Mail.", "Melo darf Mail noch nicht steuern. Schalte es unter Systemeinstellungen › Datenschutz & Sicherheit › Automation › Melo › Mail ein.")
    }
  }
}

// MARK: - Mail.app uit een tijdvak (15 nov): hier en niet in MailAppleScript.swift, want het hangt aan Outlook.Mail en
// MailPeriode.swift (toets-notities.sh bouwt MailAppleScript.swift los).

extension MailApp {
  static let maxTijdvak = 50
  /// Mail uit een tijdvak (15 nov, MailPeriode.swift): van, onderwerp, datum, id, gelezen, vlag en of hij in Ongewenst
  /// staat, zonder de tekst. Hooguit \(MailApp.maxTijdvak) uit de inkomende post en 10 uit Ongewenst. Alleen lezen.
    static func tijdvak(_ p: DateInterval) -> String {
    let k = MailPeriode.kal
    func datum(_ naam: String, _ d: Date) -> String {
      let c = k.dateComponents([.year, .month, .day], from: d)
      return """
        set \(naam) to current date
        set day of \(naam) to 1
        set year of \(naam) to \(c.year ?? 2026)
        set month of \(naam) to \(c.month ?? 1)
        set day of \(naam) to \(c.day ?? 1)
        set time of \(naam) to 0
      """
    }
    func rij(_ ongewenst: String) -> String {
      "(sender of m) & (character id 30) & (subject of m) & (character id 30) & ((date received of m) as «class isot» as string) & (character id 30) & (message id of m) & (character id 30) & (read status of m) & (character id 30) & (flagged status of m) & (character id 30) & \"\(ongewenst)\" & (character id 31)"
    }
    return """
    tell application "Mail"
      with timeout of 30 seconds
    \(datum("begin", k.startOfDay(for: p.start)))
    \(datum("eind", k.date(byAdding: .day, value: 1, to: MailPeriode.laatsteDag(p))!))
      set uit to ""
      set i to 0
      repeat with m in (messages of inbox whose date received ≥ begin and date received < eind)
        set i to i + 1
        if i > \(MailApp.maxTijdvak) then exit repeat
        set uit to uit & \(rij("0"))
      end repeat
      try
        set j to 0
        repeat with m in (messages of junk mailbox whose date received ≥ begin and date received < eind)
          set j to j + 1
          if j > 10 then exit repeat
          set uit to uit & \(rij("1"))
        end repeat
      end try
      return uit
      end timeout
    end tell
    """
  }

  /// Wat `tijdvak` teruggaf als mails (zelfde vorm als Outlook, voor Outlook.groepeer).
  static func tijdvakMails(_ uit: String) -> [Outlook.Mail] {
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = MailPeriode.kal.timeZone; f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
    return uit.components(separatedBy: MailApp.bericht).compactMap { b in
      let v = b.components(separatedBy: MailApp.veld)
      guard v.count >= 7, !(v[0].isEmpty && v[1].isEmpty) else { return nil }
      let onderwerp = v[1].isEmpty ? L("(geen onderwerp)", "(no subject)", "(kein Betreff)") : v[1]
      let vlag = v[5] == "true"
      var m = Outlook.Mail(van: MailRegels.naam(v[0]).isEmpty ? "?" : MailRegels.naam(v[0]), onderwerp: onderwerp, datum: f.date(from: v[2]) ?? Date(),
                           stukje: "", gelezen: v[4] == "true", belangrijk: vlag, id: v[3],
                           label: MailRegels.label(afzender: v[0], onderwerp: onderwerp, stukje: "", belangrijk: vlag))
      m.ongewenst = v[6].hasPrefix("1")
      return m
    }
  }

}
