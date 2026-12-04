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

  // MARK: verzendlijst of systeem (15 nov, Robin's overzicht van 2-8 nov zette onder Gemist LinkedIn "Fleur heeft onze
  // dagelijkse puzzel opgelost. En u?" en twee Black Friday-mails van NAKED: een vraagteken van een verzendlijst is geen vraag).

  /// Koppen die alleen een verzendlijst of een systeem meestuurt. `koppen`: namen in kleine letters.
  static func lijstKop(_ koppen: [String: String]) -> Bool {
    if ["list-unsubscribe", "list-id", "feedback-id", "x-campaign", "x-campaignid", "x-mailchimp-campaign", "x-autoreply", "x-autorespond"].contains(where: { koppen[$0] != nil }) { return true }
    if let p = koppen["precedence"]?.lowercased(), p.range(of: #"\b(bulk|list|junk)\b"#, options: .regularExpression) != nil { return true }
    if let a = koppen["auto-submitted"]?.lowercased().trimmingCharacters(in: .whitespaces), !a.isEmpty, a != "no" { return true }
    return false
  }
  /// Domeinen die alleen in bulk mailen (meldingen van sociale netwerken, verzendhuizen).
  static let bulkDomeinen = ["linkedin.com", "facebookmail.com", "instagram.com", "x.com", "twitter.com", "tiktok.com", "pinterest.com",
    "mailchimp.com", "mcsv.net", "mcdlv.net", "list-manage.com", "sendgrid.net", "sendgrid.com", "klaviyomail.com", "klaviyo.com",
    "hubspotemail.net", "hubspot.com", "hs-email.net", "mailjet.com", "sendinblue.com", "brevo.com", "amazonses.com", "exacttarget.com",
    "salesforce.com", "createsend.com", "cmail19.com", "cmail20.com", "mandrillapp.com", "mailgun.org", "sparkpostmail.com", "rsgsv.net",
    "substack.com", "beehiiv.com", "mailerlite.com", "activecampaign.com", "emarsys.net", "selligent.com", "spotler.com", "copernica.com"]
  /// Een verzenddomein ("email.nakedcph.com", "em.zalando.nl", "news.bol.com").
  static func bulkDomein(_ domein: String) -> Bool {
    let d = domein.lowercased()
    if bulkDomeinen.contains(where: { d == $0 || d.hasSuffix("." + $0) }) { return true }
    return d.range(of: #"^(e|em|email|emails|mail\d*|mailing|mailings|news|newsletters?|nieuwsbrief|info|marketing|mkt|promo|campaigns?|send|bounces?|notifications?|notify|updates?)\.[a-z0-9-]+\.[a-z.]{2,}$"#, options: .regularExpression) != nil
      && !gratisDomeinen.contains(d)
  }
  /// Reclame of nieuwsbrief aan de woorden, ook in de tekst. Sterk: dat zegt geen mens. Zwak: alleen van een bedrijfsadres en
  /// geen antwoord op iets van jou ("Re: korting?" van een collega blijft een mail).
  static let sterkeReclame = #"(black ?friday|cyber ?monday|singles ?day|\d+ ?% ?(korting|off|rabatt|de réduction|de descuento|extra)|tot \d+ ?% |up to \d+ ?%|bis zu \d+ ?%|kortingscode|promocode|promo code|discount code|gutscheincode|rabattcode|coupon ?code|gratis verzending|free shipping|kostenloser versand|nieuwsbrief|newsletter|webinar|unsubscribe|uitschrijven|afmelden voor|abmelden|bekijk (deze (e-?mail|mail) )?in (je|uw) browser|view (it |this email )?in (your )?browser|dagelijkse puzzel|daily puzzle|alleen vandaag|only today|nur heute|laatste kans|last chance|letzte chance)"#
  static let zwakkeReclame = #"(korting|aanbieding|uitverkoop|\bsale\b|\bdeals?\b|\bpromo\b|\bgratis\b|\bfree\b|angebot|rabatt|soldes|rebajas|oferta|(en|and|und) (u|jij|you|sie|du)\s*\?)"#
  static func isAntwoord(_ onderwerp: String) -> Bool {
    onderwerp.lowercased().range(of: #"^\s*(re|antw|aw|sv|fw|fwd|wg|tr|doorst)\s*:"#, options: .regularExpression) != nil
  }

  // MARK: een echt gesprek (15 nov, Robin's test "Archive all newsletters from this month": "LinkedIn Customer Support –
  // Privacy Policy Question [Case: 261115-006488]" ging mee als nieuwsbrief)

  /// Een zaak- of ticketnummer in het onderwerp: "[Case: 261115-006488]", "Ticket #4567", "Request #88123", "Zaaknummer 2026-1234",
  /// "Dossier 778812".
  static let zaakRx = #"(\[\s*(case|ticket|request|incident|zaak|dossier|melding)\b[^\]]*\d)|\b(case|ticket|request|incident|aanvraag|melding)\s*(nr\.?|number|nummer|no\.?|id)?\s*[:#]\s*[a-z0-9-]*\d{3,}|\b(zaak|dossier)\s*(nr\.?|nummer)?\s*[:#]?\s*[a-z0-9-]*\d{3,}|\b(zaaknummer|dossiernummer|ticketnummer|aanvraagnummer|meldingsnummer|case number|ticket number|request number|fallnummer|vorgangsnummer)\b"#
  /// Het onderwerp zegt dat het een gesprek is: een antwoord of doorsturen (Re:, Antw:, Fwd:) of een zaak- of ticketnummer.
  static func gesprekOnderwerp(_ onderwerp: String) -> Bool {
    isAntwoord(onderwerp) || onderwerp.lowercased().range(of: zaakRx, options: .regularExpression) != nil
  }
  /// Een klantenservice (support@, help@, "Customer Support") zonder List-Unsubscribe of List-Id: een antwoord op jouw vraag,
  /// geen nieuwsbrief. Een domein als linkedin.com alleen is niet genoeg voor "nieuwsbrief".
  static func klantenservice(_ afzender: String, koppen: [String: String]) -> Bool {
    guard koppen["list-unsubscribe"] == nil, koppen["list-id"] == nil else { return false }
    let lokaal = adres(afzender)?.lowercased().split(separator: "@").first.map(String.init) ?? ""
    if lokaal.range(of: #"^(support|help|helpdesk|customer-?support|customer-?service|customercare|care|klantenservice|servicedesk|service-?desk|kundenservice)([+._-].*)?$"#, options: .regularExpression) != nil { return true }
    return naam(afzender).lowercased().range(of: #"(customer support|customer service|customer care|support team|klantenservice|helpdesk|help desk|service ?desk|kundenservice|kundendienst)"#, options: .regularExpression) != nil
  }
  /// Een echt gesprek: nooit nieuwsbrief, reclame of opruimen, nooit archiveren of afmelden als "niet belangrijk".
  static func echtGesprek(afzender: String, onderwerp: String, koppen: [String: String] = [:]) -> Bool {
    gesprekOnderwerp(onderwerp) || klantenservice(afzender, koppen: koppen)
  }

  /// Een mail van een verzendlijst of een systeem, geen mens: nooit gemist, nooit belangrijk, nooit "wacht N dagen".
  /// `overig`: de dienst zegt zelf dat het geen persoonlijke mail is (Outlook inferenceClassification "other", Gmail
  /// CATEGORY_PROMOTIONS/SOCIAL/UPDATES/FORUMS). Een gratis mailadres (gmail, hotmail) telt dan niet alleen daarop.
  static func isBulk(afzender: String, onderwerp: String, stukje: String = "", koppen: [String: String] = [:], overig: Bool = false) -> Bool {
    // Een zaaknummer, een antwoord of een klantenservice zonder verzendlijst-kop: een gesprek, geen verzendlijst (15 nov).
    if echtGesprek(afzender: afzender, onderwerp: onderwerp, koppen: koppen) { return false }
    // Zonder adres ("KPN" zonder mailadres) zegt de afzender niets: dan alleen de koppen en de woorden.
    if lijstKop(koppen) || (adres(afzender) != nil && isAutomatisch(afzender)) { return true }
    let a = adres(afzender)?.lowercased() ?? ""
    let lokaal = a.split(separator: "@").first.map(String.init) ?? ""
    let domein = a.split(separator: "@").last.map(String.init) ?? ""
    let persoonlijk = gratisDomeinen.contains(domein)
    if lokaal.range(of: #"(no-?reply|do-?not-?reply|donotreply|notifications?|newsletter|nieuwsbrief|mailer)"#, options: .regularExpression) != nil { return true }
    if !domein.isEmpty && bulkDomein(domein) { return true }
    if overig && !persoonlijk { return true }
    let t = (onderwerp + "\n" + stukje).lowercased()
    if t.range(of: sterkeReclame, options: .regularExpression) != nil && !isAntwoord(onderwerp) { return true }
    if !persoonlijk && !isAntwoord(onderwerp) && t.range(of: zwakkeReclame, options: .regularExpression) != nil { return true }
    return false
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
    guard !isBulk(afzender: afzender, onderwerp: onderwerp, stukje: String(inhoud.prefix(600))) else { return false }
    let tekst = String(zonderCitaat(inhoud).prefix(1500)), klein = (onderwerp + "\n" + tekst).lowercased()
    if klein.range(of: #"(unsubscribe|afmelden|uitschrijven|abmelden|désabonner|darse de baja|view (it )?in (your )?browser|bekijk (deze mail )?in je browser)"#, options: .regularExpression) != nil { return false }
    // Een systeemmelding met een vraagteken (18 nov: "eBay: … → Dat klinkt leuk! Goed zo?" en twee keer Mozilla Monitor
    // "geen datalekken → Dank je! Goed zo?"): de voettekst zegt dat niemand je antwoord leest.
    if automatischeTekst(inhoud) { return false }
    if tekst.contains("?") || onderwerp.contains("?") { return true }
    return klein.range(of: #"(laat (je |jij |u )?(het |me |mij )?(even )?weten|let me know|lass (es )?mich wissen|tiens-moi au courant|dis-moi|avísame|házmelo saber)"#, options: .regularExpression) != nil
  }

  /// Zinnen die alleen een systeem onder een mail zet: "je ontvangt deze e-mail omdat", "niet beantwoorden", "beheer je
  /// meldingen", "alle rechten voorbehouden" (18 nov). Een mens schrijft dat niet; dan geen antwoordvoorstel.
  static let automatischeZinnen = #"(je ontvangt deze (e-?mail|mail|melding|bericht)|u ontvangt deze (e-?mail|mail|melding|bericht)|you('re| are) receiving this|you received this (e-?mail|email|message|alert)|this (e-?mail|email|message) was sent (to|by|automatically)|dit is een automatisch|automatisch (gegenereerd|verzonden|verstuurd)|automatically generated|automated (message|email|notification)|do not reply|don't reply to this|please don't reply|niet beantwoorden|reageer niet op deze|antwoord niet op deze|beantwoord deze (e-?mail|mail|bericht) niet|diese e-?mail wurde automatisch|bitte antworte(n sie)? nicht|manage (your )?(alerts?|notifications|email preferences|preferences|subscriptions?|saved searches)|(e-?mail|mail|melding)voorkeuren|meldingsinstellingen|notification settings|zoekopdracht(en)? (beheren|opslaan)|saved search|alle rechten voorbehouden|all rights reserved|alle rechte vorbehalten|©)"#
  static func automatischeTekst(_ t: String) -> Bool {
    t.lowercased().replacingOccurrences(of: "’", with: "'").range(of: automatischeZinnen, options: .regularExpression) != nil
  }

  /// Wat Melo mag opruimen (archiveren, nooit verwijderen): nieuwsbrieven, reclame en meldingen die al afgehandeld zijn.
  enum Opruim: String, Codable, CaseIterable { case nieuwsbrief, reclame, afgehandeld }
  static func opruimen(afzender: String, onderwerp: String, lijst: Bool) -> Opruim? {
    let o = onderwerp.lowercased(), systeem = lijst || isAutomatisch(afzender)
    guard systeem, !echtGesprek(afzender: afzender, onderwerp: onderwerp, koppen: lijst ? ["list-id": "?"] : [:]) else { return nil }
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
  /// `koppen` (namen in kleine letters) en `tekst` (zoveel van de mail als er is, voor de links) zijn de echte tekens:
  /// SPF/DKIM/DMARC faalde, een domein dat op een merk lijkt, of om inloggen of betalen vragen met een link naar een ander
  /// domein dan de afzender (15 nov). In Ongewenst staan is geen teken: Skool en productmails daar zijn reclame, geen phishing.
  static func verdacht(afzender: String, onderwerp: String, stukje: String = "", koppen: [String: String] = [:], tekst: String = "") -> Bool {
    guard let a = adres(afzender)?.lowercased(), let domein = a.split(separator: "@").last.map(String.init) else { return false }
    if authFaalt(koppen) || lijktOpMerk(domein) != nil { return true }
    if vreemdeLink(afzenderDomein: domein, tekst: onderwerp + "\n" + stukje + "\n" + tekst) { return true }
    let naam = naam(afzender).lowercased()
    // Hele woorden: "Hans" is geen NS, "Ingrid" geen ING.
    for (merk, domeinen) in merken where naam.range(of: "(^|[^\\p{L}])" + NSRegularExpression.escapedPattern(for: merk) + "($|[^\\p{L}])", options: .regularExpression) != nil {
      if !domeinen.contains(where: { domein.contains($0) }) { return true }
    }
    let dreig = #"(geblokkeerd|opgeschort|verifieer|verificatie vereist|bevestig (je|uw) (gegevens|account|identiteit)|ongebruikelijke aanmelding|laatste (kans|waarschuwing|herinnering)|account (is )?(vergrendeld|beperkt)|suspended|verify your (account|identity)|unusual sign-?in|account (locked|limited)|konto (gesperrt|eingeschränkt))"#
    let t = (onderwerp + " " + stukje).lowercased()
    return gratisDomeinen.contains(domein) && t.range(of: dreig, options: .regularExpression) != nil && isAutomatischeNaam(naam)
  }
  // MARK: echte phishing-tekens (15 nov: Skool en productmails in Ongewenst kregen "Verdacht")

  /// De ontvangende server zegt dat SPF, DKIM of DMARC faalde (Authentication-Results, ARC-Authentication-Results,
  /// Received-SPF; Microsoft compauth). Softfail en none tellen niet: dat gebeurt ook bij doorgestuurde, echte mail.
  static func authFaalt(_ koppen: [String: String]) -> Bool {
    let ar = ["authentication-results", "arc-authentication-results"].compactMap { koppen[$0] }.joined(separator: "; ").lowercased()
    if ar.range(of: #"\b(spf|dkim|dmarc|compauth)\s*=\s*(fail|permerror)\b"#, options: .regularExpression) != nil { return true }
    if let r = koppen["received-spf"]?.lowercased().trimmingCharacters(in: .whitespaces), r.hasPrefix("fail") { return true }
    return false
  }

  /// "email.rabobank.nl" → "rabobank.nl"; "shop.example.co.uk" → "example.co.uk".
  static func registreerbaar(_ domein: String) -> String {
    let d = domein.lowercased().split(separator: ".").map(String.init)
    guard d.count > 2 else { return d.joined(separator: ".") }
    let tweede = d[d.count - 2], n = ["co", "com", "org", "net", "ac", "gov", "edu"].contains(tweede) && d[d.count - 1].count == 2 ? 3 : 2
    return d.suffix(n).joined(separator: ".")
  }
  /// De naam van het domein zonder land of .com: "rabobank.nl" → "rabobank", "example.co.uk" → "example".
  static func domeinNaam(_ domein: String) -> String { registreerbaar(domein).split(separator: ".").first.map(String.init) ?? domein }

  /// Merken waar phishing zich voor uitgeeft, met hun echte domeinnaam (zonder .nl/.com).
  static let merkNamen: [String: [String]] = [
    "ing": ["ing"], "rabobank": ["rabobank"], "abnamro": ["abnamro"], "belastingdienst": ["belastingdienst"], "digid": ["digid", "logius"],
    "postnl": ["postnl"], "dhl": ["dhl"], "microsoft": ["microsoft", "outlook", "office", "live", "office365", "microsoftonline"],
    "apple": ["apple", "icloud"], "icloud": ["icloud", "apple"], "netflix": ["netflix"], "bol": ["bol"], "kpn": ["kpn"], "ziggo": ["ziggo"],
    "paypal": ["paypal"], "tikkie": ["tikkie", "abnamro"], "coolblue": ["coolblue"], "snsbank": ["snsbank"], "asnbank": ["asnbank"],
    "google": ["google", "gmail", "youtube"], "amazon": ["amazon"], "marktplaats": ["marktplaats"],
  ]
  /// Lijkt dit domein op een merk zonder het te zijn? "paypa1.com", "rabobank-veilig.nl", "ing-beveiliging.com", "rnicrosoft.com".
  /// Het merk, of nil. Het echte domein en zijn subdomeinen ("email.rabobank.nl") niet.
  static func lijktOpMerk(_ domein: String) -> String? {
    let naam = domeinNaam(domein)
    func gewoon(_ s: String) -> String {
      var t = s.replacingOccurrences(of: "rn", with: "m").replacingOccurrences(of: "vv", with: "w")
      for (a, b) in [("0", "o"), ("1", "l"), ("3", "e"), ("4", "a"), ("5", "s"), ("7", "t"), ("@", "a")] { t = t.replacingOccurrences(of: a, with: b) }
      return t
    }
    if merkNamen.values.contains(where: { $0.contains(naam) }) { return nil }
    let stukken = naam.split(whereSeparator: { $0 == "-" || $0 == "_" }).map(String.init)
    for merk in merkNamen.keys.sorted() {
      // Een stuk dat het merk is (rabobank-veilig) of na het gewoon maken wordt (paypa1); hele naam ook (rnicrosoft).
      if stukken.count > 1 && stukken.contains(merk) { return merk }
      if gewoon(naam) == merk || (stukken.count > 1 && stukken.map(gewoon).contains(merk)) { return merk }
    }
    return nil
  }

  /// Verzendhuizen die links van een ander domein mogen sturen (klik-tracking): die maken een link niet vreemd.
  static let verzendLinks = ["list-manage.com", "mcsv.net", "mailchimp.com", "sendgrid.net", "ct.sendgrid.net", "hubspotlinks.com",
    "hs-sites.com", "klaviyo.com", "klclick.com", "mailjet.com", "sendibt3.com", "brevo.com", "createsend1.com", "cmail19.com", "cmail20.com",
    "mandrillapp.com", "mailgun.org", "sparkpostmail.com", "substack.com", "beehiiv.com", "mlsend.com", "mailerlite.com", "activehosted.com",
    "exacttarget.com", "salesforce.com", "rs6.net", "awstrack.me", "amazonses.com", "google.com", "goo.gl", "youtube.com", "apple.com"]
  static func linkDomeinen(_ t: String) -> [String] {
    t.matches(of: #/https?://([A-Za-z0-9.\-]+\.[A-Za-z]{2,})/#).map { String($0.1).lowercased() }
  }
  /// Vraagt de mail om in te loggen, gegevens te bevestigen of te betalen, met een link naar een ander domein dan de afzender
  /// (en niet naar een bekend verzendhuis)? Zonder links in de tekst: nee (liever te weinig dan te veel).
  static let vraagtGegevens = #"(log (hier |nu |direct )?in\b|inloggen|aanmelden bij|wachtwoord|password|passwort|bevestig (je|uw) (gegevens|account|identiteit|betaling)|gegevens (bijwerken|controleren|bevestigen)|verifieer|verify (your )?(account|identity|payment)|confirm your (account|identity|payment|details)|update (your )?(payment|billing)|betaalgegevens|bankgegevens|betaal (nu|direct|hier|binnen)|pay now|openstaand bedrag|achterstallig|creditcard|pincode|inlogcode|sign in to|konto (bestätigen|verifizieren)|zahlungsdaten)"#
  static func vreemdeLink(afzenderDomein: String, tekst: String) -> Bool {
    let t = tekst.lowercased()
    guard t.range(of: vraagtGegevens, options: .regularExpression) != nil else { return false }
    let eigen = domeinNaam(afzenderDomein), echt = merkNamen.values.first(where: { $0.contains(eigen) }) ?? [eigen]
    return linkDomeinen(tekst).contains { d in
      let r = registreerbaar(d)
      if echt.contains(domeinNaam(d)) { return false }
      return !(verzendLinks + bulkDomeinen).contains(where: { r == $0 || d == $0 || d.hasSuffix("." + $0) })
    }
  }

  /// Een afzendernaam die een bedrijf of dienst lijkt ("Klantenservice", "Security team"), geen mens.
  static func isAutomatischeNaam(_ n: String) -> Bool {
    n.range(of: #"(service|support|team|security|beveiliging|klantenservice|helpdesk|account|admin|noreply|bank|betaling|payment)"#, options: .regularExpression) != nil
  }

  /// Eén label per mail, voor overzichten en om te ordenen: wat er met deze mail is.
  enum Label: String { case verdacht, vraag, belangrijk, gewoon, nieuwsbrief, reclame, afgehandeld }
  static func label(afzender: String, onderwerp: String, stukje: String, belangrijk: Bool, overig: Bool = false, koppen: [String: String] = [:], eigen: [String] = [], tekst: String = "") -> Label {
    if verdacht(afzender: afzender, onderwerp: onderwerp, stukje: stukje, koppen: koppen, tekst: tekst) { return .verdacht }
    // Een gesprek (zaaknummer, antwoord, klantenservice): belangrijk met jouw vlag, anders gewoon; nooit nieuwsbrief (15 nov).
    if echtGesprek(afzender: afzender, onderwerp: onderwerp, koppen: koppen) {
      if belangrijk { return .belangrijk }
      return vraagtAntwoord(afzender: afzender, onderwerp: onderwerp, inhoud: stukje, lijst: false, eigen: eigen) ? .vraag : .gewoon
    }
    // Een verzendlijst of systeem: nooit een vraag of belangrijk. Reclame, nieuwsbrief of afgehandeld; een melding zonder
    // reclame (de Belastingdienst van noreply@) blijft gewoon, niet "kan weg".
    if isBulk(afzender: afzender, onderwerp: onderwerp, stukje: stukje, koppen: koppen, overig: overig) {
      let t = (onderwerp + "\n" + stukje).lowercased()
      // Alleen jouw eigen vlag of ster maakt een systeemmail belangrijk (de aanslag van noreply@ die je markeerde).
      let reclame = t.range(of: sterkeReclame, options: .regularExpression) != nil
      if belangrijk && !reclame { return .belangrijk }
      if let o = opruimen(afzender: afzender, onderwerp: onderwerp, lijst: true), o != .nieuwsbrief || lijstKop(koppen) || overig || t.range(of: #"(nieuwsbrief|newsletter|digest|weekoverzicht|weekly|wekelijks|maandelijks|monthly)"#, options: .regularExpression) != nil {
        switch o { case .nieuwsbrief: return .nieuwsbrief; case .reclame: return .reclame; case .afgehandeld: return .afgehandeld }
      }
      if t.range(of: sterkeReclame, options: .regularExpression) != nil || t.range(of: zwakkeReclame, options: .regularExpression) != nil { return .reclame }
      return overig || lijstKop(koppen) ? .nieuwsbrief : .gewoon
    }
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
