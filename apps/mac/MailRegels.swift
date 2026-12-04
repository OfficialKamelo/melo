// Regels voor mail (4 nov 2026: verhuisd uit App/MailVoorstellen.swift, zodat ook de Outlook-connector ze gebruikt): welke mail om
// een antwoord vraagt, wat opgeruimd mag worden, wat op phishing lijkt, en één label per mail. Gelijk aan VoorstelRegels in
// melo-mac (Voorstellen.swift): pas ze samen aan. Toets: sh toets-mailvoorstel.sh.
import Foundation

/// Welke mail om een antwoord vraagt en wat opgeruimd mag worden. Gelijk aan VoorstelRegels in melo-mac: pas ze samen aan.
enum MailRegels {
  /// "Naam <adres@x.nl>" → "adres@x.nl".
  static func adres(_ afzender: String) -> String? {
    afzender.firstMatch(of: #/[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}/#).map { String($0.0) }
  }
  /// "Naam <adres@x.nl>" → "Naam"; zonder naam het domein ("x.nl").
  static func naam(_ afzender: String) -> String {
    let n = afzender.split(separator: "<").first.map { $0.trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: "\"")) } ?? ""
    if !n.isEmpty && !n.contains("@") { return n }
    return adres(afzender)?.split(separator: "@").last.map(String.init) ?? afzender
  }

  /// Pakketje onderweg of abonnement dat verlengt: daar hoort geen antwoord bij.
  static func pakketOfAbonnement(onderwerp: String, afzender: String) -> Bool {
    let o = onderwerp.lowercased(), a = afzender.lowercased()
    let abonnement = #"(wordt[^.]{0,40}verlengd|verlenging|verlengen|loopt (binnenkort )?af|renews|renewal|will renew|auto-renew|wird verlängert|verlängerung|sera renouvelé|renouvellement|se renovará|renovación)"#
    let pakket = #"(pakket|pakketje|zending|bezorg|onderweg|wordt vandaag|track ?& ?trace|verzonden|shipped|has shipped|out for delivery|on its way|delivery|delivered|paket|zustellung|colis|livraison|envío|tu pedido)"#
    let bezorgers = ["postnl", "dhl", "dpd", "ups", "gls", "budbee", "trunkrs", "amazon", "bol.com", "coolblue", "zalando"]
    if o.range(of: abonnement, options: .regularExpression) != nil || o.range(of: pakket, options: .regularExpression) != nil { return true }
    return bezorgers.contains(where: { a.contains($0) }) && o.range(of: #"(bestelling|order|bezorg|onderweg|verzonden)"#, options: .regularExpression) != nil
  }

  /// Een adres van een systeem, geen mens: noreply@, nieuwsbrief@, info@ en zo (ook met + of punt erachter).
  static func isAutomatisch(_ afzender: String) -> Bool {
    guard let a = adres(afzender)?.lowercased() else { return true }
    let lokaal = a.split(separator: "@").first.map(String.init) ?? a
    return lokaal.range(of: #"^(no-?reply|do-?not-?reply|donotreply|noreply|notifications?|notificaties|meldingen|nieuwsbrief|newsletters?|news|nieuws|info|marketing|mailer-daemon|postmaster|bounces?|support|service|klantenservice|hello|team|updates?|alerts?|billing|facturen?|invoices?|receipts?|orders?|bestellingen|shop|store|accounts?|security|offers|deals|promo|shipment-tracking|tracking|shipping|verzending|bezorging|delivery)([+._-].*)?$"#, options: .regularExpression) != nil
  }

  /// De tekst van een mail zonder het geciteerde deel eronder ("Op 1 nov schreef …", "> …") en zonder "Verzonden vanaf mijn iPhone".
  static func zonderCitaat(_ inhoud: String) -> String {
    var uit: [Substring] = []
    for r in inhoud.split(separator: "\n", omittingEmptySubsequences: false) {
      let t = r.trimmingCharacters(in: .whitespaces)
      if t.hasPrefix(">") || t.hasPrefix("-----Original Message") || t.hasPrefix("-----Oorspronkelijk bericht")
        || t.range(of: #"^(Op|On|Am|Le|El) .{4,200}(schreef|wrote|schrieb|a écrit|escribió)"#, options: .regularExpression) != nil
        || t.range(of: #"^(Van|From|Von|De):\s"#, options: .regularExpression) != nil && !uit.isEmpty { break }
      if t.range(of: #"^(Verzonden (vanaf|met|via) mijn|Sent from my|Von meinem .* gesendet|Envoyé de mon|Enviado desde mi)"#, options: .regularExpression) != nil { break }
      uit.append(r)
    }
    return uit.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
  }

  /// Vraagt deze mail om een antwoord van jou? Een vraag van een echt persoon: geen nieuwsbrief, geen noreply, niet van
  /// jezelf, geen pakketje of abonnement. `lijst`: de mail heeft een List-Unsubscribe-kop (dan is het een verzendlijst).
  static func vraagtAntwoord(afzender: String, onderwerp: String, inhoud: String, lijst: Bool, eigen: [String] = []) -> Bool {
    guard !lijst, !isAutomatisch(afzender), let a = adres(afzender)?.lowercased(), !eigen.contains(where: { $0.lowercased() == a }) else { return false }
    guard !pakketOfAbonnement(onderwerp: onderwerp, afzender: afzender), opruimen(afzender: afzender, onderwerp: onderwerp, lijst: lijst) == nil else { return false }
    let tekst = String(zonderCitaat(inhoud).prefix(1500)), klein = (onderwerp + "\n" + tekst).lowercased()
    if klein.range(of: #"(unsubscribe|afmelden|uitschrijven|abmelden|désabonner|darse de baja|view (it )?in (your )?browser|bekijk (deze mail )?in je browser)"#, options: .regularExpression) != nil { return false }
    if tekst.contains("?") || onderwerp.contains("?") { return true }
    return klein.range(of: #"(laat (je |jij |u )?(het |me |mij )?(even )?weten|let me know|lass (es )?mich wissen|tiens-moi au courant|dis-moi|avísame|házmelo saber)"#, options: .regularExpression) != nil
  }

  /// Wat Melo mag opruimen (archiveren, nooit verwijderen): nieuwsbrieven, reclame en meldingen die al afgehandeld zijn.
  enum Opruim: String, Codable, CaseIterable { case nieuwsbrief, reclame, afgehandeld }
  static func opruimen(afzender: String, onderwerp: String, lijst: Bool) -> Opruim? {
    let o = onderwerp.lowercased(), systeem = lijst || isAutomatisch(afzender)
    guard systeem else { return nil }
    // Nog onderweg ("wordt vandaag bezorgd") is niet afgehandeld.
    let klaar = #"(is (bezorgd|afgeleverd)|bezorgd!|has been delivered|was delivered|^delivered|wurde zugestellt|a été livré|ha sido entregado|betaling ontvangen|payment received|your receipt|je (ontvangst|aankoop)bewijs|ontvangstbevestiging|bedankt voor je betaling|thanks for your payment|zahlung erhalten|paiement reçu|pago recibido)"#
    if o.range(of: klaar, options: .regularExpression) != nil { return .afgehandeld }
    let reclame = #"(\d+ ?% ?(korting|off|rabatt|de réduction|de descuento)|korting|aanbieding|uitverkoop|\bsale\b|black friday|cyber monday|\bdeals?\b|gratis verzending|free shipping|angebot|\bpromo|soldes|rebajas|oferta|alleen vandaag|only today|last chance|laatste kans)"#
    if o.range(of: reclame, options: .regularExpression) != nil { return .reclame }
    if lijst || o.range(of: #"(nieuwsbrief|newsletter|digest|weekoverzicht|weekly|wekelijks|maandelijks|monthly)"#, options: .regularExpression) != nil { return .nieuwsbrief }
    return nil
  }

  /// Lijkt deze mail op phishing? Een bekende naam (bank, Belastingdienst, PostNL …) van een adres dat niet van die naam is, of
  /// "je account wordt geblokkeerd"-taal van een gratis mailadres (4 nov: "spam onderscheiden"). Liever te weinig dan te veel.
  static let merken: [String: [String]] = [
    "ing": ["ing.nl", "ing.com"], "rabobank": ["rabobank"], "abn amro": ["abnamro"], "belastingdienst": ["belastingdienst.nl"],
    "digid": ["digid.nl", "logius.nl"], "postnl": ["postnl"], "dhl": ["dhl"], "microsoft": ["microsoft", "outlook.com", "office.com"],
    "apple": ["apple.com", "icloud.com"], "netflix": ["netflix"], "bol.com": ["bol.com"], "kpn": ["kpn"], "ziggo": ["ziggo"],
    "paypal": ["paypal"], "tikkie": ["tikkie", "abnamro"], "coolblue": ["coolblue"], "ns": ["ns.nl"], "sns": ["snsbank"], "asn": ["asnbank"],
  ]
  static let gratisDomeinen = ["gmail.com", "outlook.com", "hotmail.com", "live.com", "yahoo.com", "icloud.com", "proton.me", "gmx.net"]
  static func verdacht(afzender: String, onderwerp: String, stukje: String = "") -> Bool {
    guard let a = adres(afzender)?.lowercased(), let domein = a.split(separator: "@").last.map(String.init) else { return false }
    let naam = naam(afzender).lowercased()
    // Hele woorden: "Hans" is geen NS, "Ingrid" geen ING.
    for (merk, domeinen) in merken where naam.range(of: "(^|[^\\p{L}])" + NSRegularExpression.escapedPattern(for: merk) + "($|[^\\p{L}])", options: .regularExpression) != nil {
      if !domeinen.contains(where: { domein.contains($0) }) { return true }
    }
    let dreig = #"(geblokkeerd|opgeschort|verifieer|verificatie vereist|bevestig (je|uw) (gegevens|account|identiteit)|ongebruikelijke aanmelding|laatste (kans|waarschuwing|herinnering)|account (is )?(vergrendeld|beperkt)|suspended|verify your (account|identity)|unusual sign-?in|account (locked|limited)|konto (gesperrt|eingeschränkt))"#
    let t = (onderwerp + " " + stukje).lowercased()
    return gratisDomeinen.contains(domein) && t.range(of: dreig, options: .regularExpression) != nil && isAutomatischeNaam(naam)
  }
  /// Een afzendernaam die een bedrijf of dienst lijkt ("Klantenservice", "Security team"), geen mens.
  static func isAutomatischeNaam(_ n: String) -> Bool {
    n.range(of: #"(service|support|team|security|beveiliging|klantenservice|helpdesk|account|admin|noreply|bank|betaling|payment)"#, options: .regularExpression) != nil
  }

  /// Eén label per mail, voor overzichten en om te ordenen: wat er met deze mail is.
  enum Label: String { case verdacht, vraag, belangrijk, gewoon, nieuwsbrief, reclame, afgehandeld }
  static func label(afzender: String, onderwerp: String, stukje: String, belangrijk: Bool, overig: Bool = false, eigen: [String] = []) -> Label {
    if verdacht(afzender: afzender, onderwerp: onderwerp, stukje: stukje) { return .verdacht }
    if let o = opruimen(afzender: afzender, onderwerp: onderwerp, lijst: false) {
      switch o { case .nieuwsbrief: return .nieuwsbrief; case .reclame: return .reclame; case .afgehandeld: return .afgehandeld }
    }
    if vraagtAntwoord(afzender: afzender, onderwerp: onderwerp, inhoud: stukje, lijst: false, eigen: eigen) { return .vraag }
    if belangrijk { return .belangrijk }
    // "Overig" bij Outlook (niet Focused) van een systeemadres: post, geen mens.
    if overig && isAutomatisch(afzender) { return .nieuwsbrief }
    return .gewoon
  }
}
