// Nieuwe mail sinds de vorige keer (18 nov 2026), voor de rekeningen-thread: welke mail kwam er binnen sinds Melo het laatst
// keek, over alle mailboxen die aanstaan. Geen nieuwe netwerkcode: MailBron.mails (Gedeeld/Mailbronnen.swift) met een
// tijdvak en alleen de Inbox. Per mailbox hooguit 8 seconden (Tijdslimiet); lukt een mailbox niet, dan slaat Melo hem over.
// Ongewenst en automatische mail (nieuwsbrieven, meldingen) gaan eruit. Nieuwste eerst, hooguit 40.
// `nieuw(nu:)` onthoudt tot wanneer gekeken is ("nieuwemail.tot"), zodat elke mail één keer langskomt. Lukte geen enkele
// mailbox, dan blijft de stempel staan en komt dezelfde mail de volgende keer nog langs.
// Heet MailSinds: de naam NieuweMail is al van de antwoordvoorstellen (Gedeeld/Mailbronnen.swift), die alleen ongelezen
// mail met de tekst ophalen (hooguit 10).
// Nog niet aangehaakt (wacht op branch betaaldag, MailVondsten). Toets: sh toets-nieuwemail.sh (alleen de regels, zonder netwerk).
import Foundation

/// De regels van het tijdvak en de stempel, los van mailboxen (toetsbaar zonder netwerk).
enum MailSindsRegel {
  /// Eerste keer (nog geen stempel): de afgelopen 24 uur.
  static let eersteKeer: TimeInterval = 24 * 3600
  static let hooguit = 40

  /// Van de stempel (of 24 uur terug) tot nu. Een stempel in de toekomst (klok verzet) telt als nu.
  static func venster(tot: Date?, nu: Date) -> DateInterval {
    let start = min(tot ?? nu.addingTimeInterval(-eersteKeer), nu)
    return DateInterval(start: start, end: nu)
  }
  /// Na de stempel en niet na nu. Precies op de stempel telde de vorige keer al mee.
  static func telt(_ datum: Date, in v: DateInterval) -> Bool { datum > v.start && datum <= v.end }
  /// De nieuwe stempel: nu als minstens één mailbox lukte, anders de oude.
  static func stempel(oud: Date?, nu: Date, gelukt: Int) -> Date? { gelukt > 0 ? nu : oud }
  /// Nieuwste eerst, hooguit `max` (standaard `hooguit`).
  static func orden<T>(_ lijst: [T], max: Int = hooguit, datum: (T) -> Date) -> [T] {
    Array(lijst.sorted { datum($0) > datum($1) }.prefix(max))
  }

  /// Hooguit zoveel keer `hooguit` per mailbox (audit 18 nov). Een mailbox geeft de nieuwste `hooguit` van het tijdvak.
  /// Kwamen er meer binnen (drie dagen Je ochtend niet open, veel nieuwsbrieven), dan viel de oudere mail eerst weg, met de
  /// rekeningen erin. Nu vraagt Melo het oudere deel apart op, pagina voor pagina.
  static let paginas = 5
  /// Het tijdvak van de volgende pagina: van het begin tot de oudste mail van deze pagina. Nil als deze pagina niet vol was.
  static func volgende(_ v: DateInterval, aantal: Int, oudste: Date?) -> DateInterval? {
    guard aantal >= hooguit, let oudste, oudste > v.start, oudste < v.end else { return nil }
    return DateInterval(start: v.start, end: oudste)
  }
}

#if !TOETS
@MainActor enum MailSinds {
  private static let sleutel = "nieuwemail.tot"

  /// Tot wanneer Melo de mail al bekeken heeft.
  static var tot: Date? {
    get { UserDefaults.standard.object(forKey: sleutel) as? Date }
    set { UserDefaults.standard.set(newValue, forKey: sleutel) }
  }

  /// De mail die sinds `datum` binnenkwam, over alle mailboxen die aanstaan.
  static func sinds(_ datum: Date, nu: Date = Date(), ookAutomatisch: Bool = false) async -> [(MailBron, Outlook.Mail)] {
    await ophalen(MailSindsRegel.venster(tot: datum, nu: nu), nu: nu, ookAutomatisch: ookAutomatisch).mails
  }

  /// De mail sinds de vorige keer (de eerste keer: de afgelopen 24 uur). Daarna schuift de stempel naar nu, als minstens één
  /// mailbox lukte. `ookAutomatisch` (18 nov, MailVondstenInbox): ook mail van een systeem. Een factuur komt bijna altijd van
  /// noreply@ of facturen@, en MailRegels.isBulk noemt die automatisch; ongewenst blijft eruit.
  /// De stempel per mailbox (audit 18 nov). Eerst was er één stempel voor alles: lukte Gmail en had Outlook even geen
  /// verbinding, dan schoof de stempel toch op, en kwam de mail van Outlook uit dat tijdvak nooit meer langs. Zonder eigen
  /// stempel geldt de oude gedeelde.
  static func totVan(_ bron: MailBron) -> Date? {
    UserDefaults.standard.object(forKey: sleutel + "." + bron.rawValue) as? Date ?? tot
  }
  private static func zet(_ bron: MailBron, _ d: Date?) { UserDefaults.standard.set(d, forKey: sleutel + "." + bron.rawValue) }

  static func nieuw(nu: Date = Date(), ookAutomatisch: Bool = false) async -> [(MailBron, Outlook.Mail)] {
    var alles: [(MailBron, Outlook.Mail)] = [], gelukt = 0
    for bron in MailBron.allCases where bron.dienst.aan {
      let v = MailSindsRegel.venster(tot: totVan(bron), nu: nu)
      guard let lijst = await haalPaginas(bron, v, nu: nu, ookAutomatisch: ookAutomatisch) else { continue }
      gelukt += 1
      zet(bron, MailSindsRegel.stempel(oud: totVan(bron), nu: nu, gelukt: 1))
      alles += lijst
    }
    tot = MailSindsRegel.stempel(oud: tot, nu: nu, gelukt: gelukt)
    return MailSindsRegel.orden(alles, max: MailSindsRegel.hooguit * MailSindsRegel.paginas * MailBron.allCases.count) { $0.1.datum }
  }

  /// Eén mailbox, pagina voor pagina (MailSindsRegel.volgende). Nil als de eerste pagina niet lukte; lukt een latere pagina
  /// niet, dan blijft wat er al was (de stempel schuift dan toch: liever een paar oude mails missen dan elke ochtend dezelfde).
  private static func haalPaginas(_ bron: MailBron, _ v: DateInterval, nu: Date, ookAutomatisch: Bool) async -> [(MailBron, Outlook.Mail)]? {
    guard let eerste = await haalRuw(bron, v, nu: nu) else { return nil }
    var ruw = eerste, pagina = eerste, vak = v
    for _ in 1..<MailSindsRegel.paginas {
      guard let volgende = MailSindsRegel.volgende(vak, aantal: pagina.count, oudste: pagina.map(\.datum).min()),
            let p = await haalRuw(bron, volgende, nu: nu) else { break }
      let gezien = Set(ruw.map(\.id))
      pagina = p.filter { !gezien.contains($0.id) }
      if pagina.isEmpty { break }
      ruw += pagina; vak = volgende
    }
    return ruw.filter { !$0.ongewenst && (ookAutomatisch || !$0.automatisch) && MailSindsRegel.telt($0.datum, in: v) }.map { (bron, $0) }
  }
  private static func haalRuw(_ bron: MailBron, _ v: DateInterval, nu: Date) async -> [Outlook.Mail]? {
    let vraag = Outlook.MailVraag(aantal: MailSindsRegel.hooguit, periode: v, alleenInbox: true)
    return await Tijdslimiet.binnen(8, { try? await bron.mails(voor: vraag, nu: nu) })
  }

  private static func ophalen(_ v: DateInterval, nu: Date, ookAutomatisch: Bool) async -> (mails: [(MailBron, Outlook.Mail)], gelukt: Int) {
    var alles: [(MailBron, Outlook.Mail)] = [], gelukt = 0
    for bron in MailBron.allCases where bron.dienst.aan {
      guard let lijst = await haal(bron, v, nu: nu, ookAutomatisch: ookAutomatisch) else { continue }
      gelukt += 1
      alles += lijst
    }
    return (MailSindsRegel.orden(alles) { $0.1.datum }, gelukt)
  }

  /// Eén mailbox, hooguit 8 seconden. Nil als het niet lukte.
  private static func haal(_ bron: MailBron, _ v: DateInterval, nu: Date, ookAutomatisch: Bool) async -> [(MailBron, Outlook.Mail)]? {
    let vraag = Outlook.MailVraag(aantal: MailSindsRegel.hooguit, periode: v, alleenInbox: true)
    guard let lijst = await Tijdslimiet.binnen(8, { try? await bron.mails(voor: vraag, nu: nu) }) else { return nil }
    return lijst.filter { !$0.ongewenst && (ookAutomatisch || !$0.automatisch) && MailSindsRegel.telt($0.datum, in: v) }.map { (bron, $0) }
  }
}
#endif
