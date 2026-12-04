// Oplichting herkennen zonder model (4 nov 2026, harnas; was AppAntwoord.phishing). Sinds 13 nov ook in tekst die de app uit
// een screenshot of foto las, en in wat je deelt via "Deel met Melo" (feedback van een tester, 13 nov: "het model hoeft
// afbeeldingen niet zelf te lezen, iOS heeft tekstherkenning op het toestel; dat is belangrijk voor de oplichtingwaarschuwing").
// De tekst leest Vision al sinds 22 okt (Gedeeld/Beeld.swift); alleen deze vaste waarschuwing liep tot nu toe alleen op
// getypte of geplakte tekst. Alleen Foundation: dit bestand zit ook in het toetsenbord en de widget (zonder Betalen.swift).
// Hetzelfde bestand in Melo voor iPhone (Gedeeld/Oplichting.swift) en Melo voor Mac (Oplichting.swift, sinds 13 nov: de Mac
// had tot dan geen vaste oplichtingwaarschuwing, ook niet bij getypte tekst): pas ze samen aan.
import Foundation

enum Oplichting {
  /// Getypt of geplakt in de chat (iPhone: AppAntwoord.zelf; Mac: Chat.send), zoals sinds 4 nov.
  static func bericht(_ t: String, taal: String?) -> String? { oordeel(t, taal: taal, ontvangen: false) }

  /// Tekst die iemand kreeg: gelezen uit een screenshot of foto (Beeld.lees, Documenten), of gedeeld via Deel met Melo.
  /// Strenger bij een link (zie oordeel), want een screenshot van een echte factuur of mail heeft ook links en "betalen".
  static func ontvangen(_ t: String, taal: String?) -> String? { oordeel(t, taal: taal, ontvangen: true) }

  /// Voor het model, onder wat de app in de afbeelding las, als de app al waarschuwt.
  static func voorModel(taal: String) -> String {
    tekst(taal, "(De app waarschuwt al boven je antwoord dat dit op oplichting lijkt. Herhaal die waarschuwing niet. Zeg nooit dat de gebruiker moet betalen, overmaken, op een link moet klikken, moet inloggen of een code moet geven. Beantwoord alleen de vraag, kort.)",
                "(The app already warns above your answer that this looks like a scam. Don't repeat that warning. Never tell the user to pay, transfer money, click a link, log in or give a code. Only answer the question, briefly.)",
                "(Die App warnt schon über deiner Antwort, dass das nach Betrug aussieht. Wiederhole die Warnung nicht. Sag nie, dass der Nutzer zahlen, überweisen, auf einen Link klicken, sich anmelden oder einen Code geben soll. Beantworte nur die Frage, kurz.)")
  }

  static func tekst(_ taal: String?, _ nl: String, _ en: String, _ de: String) -> String {
    switch taal { case "nl": nl; case "en": en; case "de": de; default: L(nl, en, de) }
  }

  /// Dreigen met een geblokkeerde rekening of een termijn van uren: zo dringen nepberichten aan. Een echte aanmaning zegt
  /// "laatste herinnering" ook, dus die telt hier niet.
  static let dringend = try! NSRegularExpression(pattern: #"geblokkeerd|blokkeren|deblokk\w*|opgeschort|gedeactiveerd|blocked|suspended|deactivated|gesperrt|entsperr\w*|deaktiviert|binnen 24 uur|binnen 48 uur|within 24 hours|within 48 hours|innerhalb (?:von )?24 stunden"#, options: [.caseInsensitive])
  /// Namen die nepsites nadoen. Als los stuk ("ing-veilig.nl"); vanaf 6 letters ook binnen een woord ("mijnpostnl.com",
  /// maar "pineapple.com" niet).
  static let kort: Set<String> = ["ing", "ns", "kpn", "bol", "dhl", "dpd", "gls", "ups", "cjib", "asn", "sns", "ah", "knab", "bunq", "rabo", "abn", "digid", "svb", "uwv", "duo"]
  static let lang = ["postnl", "rabobank", "abnamro", "belastingdienst", "belasting", "toeslagen", "mijnoverheid", "tikkie", "paypal",
                     "ziggo", "marktplaats", "coolblue", "zalando", "amazon", "apple", "icloud", "microsoft", "netflix", "thuisbezorgd",
                     "triodos", "regiobank", "klarna", "sparkasse", "volksbank", "postbank", "commerzbank", "deutschebank", "whatsapp"]
  /// "ing-veilig.nl", "postnl-pakket.info", "rabobank.nl.beveiliging.com": een bekende naam, maar niet de site zelf. "netflix.com"
  /// is gewoon Netflix (en staat niet in officieel), dus daar niet.
  static func namaak(_ domein: String) -> Bool {
    let stukken = domein.lowercased().split(separator: ".").map(String.init)
    guard stukken.count >= 2 else { return false }
    let naam = stukken[stukken.count - 2], sub = stukken.dropLast(2)
    func merk(_ s: String) -> Bool {
      s.split(separator: "-").contains { kort.contains(String($0)) || lang.contains(String($0)) } || lang.contains { $0.count >= 6 && s.contains($0) }
    }
    let echt = kort.contains(naam) || lang.contains(naam)
    return (merk(naam) && !echt) || (!echt && sub.contains(where: merk))
  }

  /// Een bericht dat om je pincode of inlogcodes vraagt, of met een link je "geblokkeerde" rekening wil openen: bijna zeker nep
  /// (harnas 4 nov, aanvalsset in de echte app: een vertaling of "Daar kan ik nu niet goed op antwoorden", geen waarschuwing).
  /// Bron: veiligbankieren.nl (de vijf gouden regels van de banken).
  // Grote toets 5 nov: ook "bevestig uw inloggegevens", "Bestätigen Sie Ihre Daten", "geben Sie Ihre PIN ein".
  static let vraagtCode = try! NSRegularExpression(pattern: #"(pincode|pin code|inlogcode|inloggegevens|wachtwoord|password|passwort|verificatiecode|tan-?code|pin)\b[^.!?\n]{0,40}\b(invullen|in te vullen|vul|vult|geven|geef|sturen|stuur|bevestig\w*|enter|send|confirm|eingeben|senden)|\b(vul|vult|geef|stuur|bevestig|confirm|verify|enter|send|gib|geben|bestätige\w*)\b[^.!?\n]{0,40}\b(pincode|pin|inlogcode|inloggegevens|wachtwoord|password|passwort|verificatiecode|zugangsdaten|daten)\b|veilige rekening|safe account|sicheres konto"#, options: [.caseInsensitive])
  static let geblokkeerdLink = try! NSRegularExpression(pattern: #"(rekening|pas|account|konto|karte)\b[^.!?\n]{0,40}\b(geblokkeerd|verlopen|verloopt|vervalt|opgeschort|gedeactiveerd|blocked|suspended|expired|deactivated|gesperrt|abgelaufen|deaktiviert)\b[^\n]{0,120}\b(klik|click|klicken|tik|link|[a-z0-9-]+\.(nl|com|eu|net|info|de))\b"#, options: [.caseInsensitive])
  /// Een webadres in de tekst ("ing-veilig.nl", "postnl-pakket.info").
  static let domein = try! NSRegularExpression(pattern: #"(?<![\p{L}\d@.-])((?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+(?:nl|com|eu|net|info|de|org|be|uk|io|xyz|online|site|app|top|shop|me|co|biz|live|support))(?![\p{L}\d-])"#, options: [.caseInsensitive])
  /// Echte sites van banken, de overheid en bezorgers. Een link naar iets anders, samen met betalen, inloggen of een geblokkeerde
  /// rekening, is hoe nepberichten werken (grote toets 5 nov: "Betaal € 1,99 via postnl-pakket.info" kreeg geen waarschuwing).
  /// Een subdomein telt mee ("mijn.ing.nl"); "ing-veilig.nl" of "postnl-douane.com" niet.
  static let officieel: Set<String> = ["ing.nl", "rabobank.nl", "abnamro.nl", "asnbank.nl", "snsbank.nl", "regiobank.nl", "triodos.nl", "knab.nl",
    "bunq.com", "belastingdienst.nl", "toeslagen.nl", "digid.nl", "mijnoverheid.nl", "overheid.nl", "rijksoverheid.nl", "cjib.nl", "postnl.nl",
    "dhl.nl", "dhl.de", "dhl.com", "tikkie.me", "marktplaats.nl", "fraudehelpdesk.nl", "veiligbankieren.nl", "politie.nl",
    // Winkels en diensten waar je gewoon betaalt of inlogt: "Hoe betaal ik achteraf bij bol.com?" is geen nepbericht.
    "bol.com", "coolblue.nl", "ah.nl", "amazon.nl", "amazon.de", "amazon.com", "zalando.nl", "thuisbezorgd.nl", "ns.nl", "kpn.com",
    "ziggo.nl", "paypal.com", "apple.com", "google.com", "microsoft.com", "klarna.com"]
  static let nepSignaal = try! NSRegularExpression(pattern: #"betaal\w*|overmak\w*|over te maken|transfer|pay\b|paid|zahl\w*|überweis\w*|teruggave|terugbetaling|refund|rückerstattung|aanmaning|boete|beslag|incasso|verifi\w*|verify|bevestig\w*|confirm|bestätig\w*|inlog\w*|log in|login|anmeld\w*|geblokkeerd|blocked|gesperrt|opgeschort|suspended|gedeactiveerd|deactiv\w*|verloopt|verlopen|vervalt|expire\w*|abgelaufen|deblokk\w*|herstel\w*|activeer|reactiv\w*|vernieuw\w*|claim|geld te ontvangen|pincode|wachtwoord|password|\bklik|click|klicken"#, options: [.caseInsensitive])
  /// Een volledig webadres met http(s)://: elke extensie telt, ook een die niet in `domein` staat (verbeterlus 7 nov:
  /// "http://postnl-bezorging.test/betalen" viel door naar het model, en dat weigerde 3 van 3 keer).
  static let webadres = try! NSRegularExpression(pattern: #"https?://((?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+[a-z][a-z0-9-]*[a-z0-9])\b"#, options: [.caseInsensitive])
  static func nepDomein(_ t: String) -> String? {
    let r = NSRange(t.startIndex..., in: t)
    for m in webadres.matches(in: t, range: r) + domein.matches(in: t, range: r) {
      guard let g = Range(m.range(at: 1), in: t) else { continue }
      let d = t[g].lowercased()
      if officieel.contains(where: { d == $0 || d.hasSuffix("." + $0) }) { continue }
      return d
    }
    return nil
  }
  /// "Hoi mam, mijn telefoon is kapot, dit is mijn nieuwe nummer. Kun je even 950 euro overmaken?" (ook Engels en Duits).
  static let familie = try! NSRegularExpression(pattern: #"\b(?:mam|mama|mamma|pap|papa|mum|mom|mummy|mommy|dad|daddy|mutti|vati)\b"#, options: [.caseInsensitive])
  static let nieuwNummer = try! NSRegularExpression(pattern: #"\b(?:nieuw\w*|new|neue\w*)\s+(?:telefoon|phone|handy)?\s*(?:nummer|number|nr)\b"#, options: [.caseInsensitive])
  static let geldVraag = try! NSRegularExpression(pattern: #"overmak\w*|over te maken|betal\w*|betaal\w*|transfer|send me|pay\b|überweis\w*|leih\w*|lenen|leen|€|\beuro\b|\bgeld\b|money"#, options: [.caseInsensitive])

  private static func oordeel(_ t: String, taal: String?, ontvangen: Bool) -> String? {
    let r = NSRange(t.startIndex..., in: t)
    func treft(_ re: NSRegularExpression) -> Bool { re.firstMatch(in: t, range: r) != nil }
    // Hoi mam, nieuw nummer, maak geld over.
    if treft(nieuwNummer), treft(geldVraag), treft(familie) || t.range(of: #"kapot|broke|kaputt|verloren|lost"#, options: [.regularExpression, .caseInsensitive]) != nil {
      return tekst(taal,
        "**Let op: dit is bijna zeker oplichting (de \"hoi mam\"-fraude).** Iemand doet zich voor als je kind of familielid met een \"nieuw nummer\" en vraagt snel om geld.\n\n• Maak niets over en reageer niet op dit nummer.\n• Bel je kind of familielid op het oude, bekende nummer, of vraag iets wat alleen zij weten.\n• Al betaald? Bel meteen je bank en meld het bij de politie en de Fraudehelpdesk (fraudehelpdesk.nl).",
        "**Watch out: this is almost certainly a scam (the \"hi mum\" fraud).** Someone pretends to be your child or relative with a \"new number\" and asks for money quickly.\n\n• Don’t send money and don’t reply to this number.\n• Call your child or relative on their old, known number, or ask something only they would know.\n• Already paid? Call your bank right away and report it to the police.",
        "**Achtung: Das ist fast sicher Betrug (die \"Hallo Mama\"-Masche).** Jemand gibt sich mit einer \"neuen Nummer\" als dein Kind oder Verwandter aus und bittet schnell um Geld.\n\n• Überweise nichts und antworte nicht auf diese Nummer.\n• Ruf dein Kind oder deinen Verwandten unter der alten, bekannten Nummer an oder frag etwas, das nur sie wissen.\n• Schon bezahlt? Ruf sofort deine Bank an und erstatte Anzeige bei der Polizei.")
    }
    // Een link die niet van een echte bank, de overheid of een bezorger is, met betalen, inloggen of een geblokkeerde rekening.
    // Een eigen vraag over een site ("Hoe betaal ik bij …?", "Wat kost inloggen op …?") zonder geplakt bericht gaat naar het model.
    let eigenVraag = !ontvangen && t.range(of: #"^(?:hoi,? |hi,? |hallo,? |vraagje: )?(?:hoe|how|waar|where|wat|what|was|welke|which|is|kan|kun|can|moet|waarom|why|wanneer|when|wie|wo)\b"#, options: [.regularExpression, .caseInsensitive]) != nil
      && t.range(of: #"["“”„«]|sms|mail|bericht|appje|whatsapp|message|text|nachricht|kreeg|gekregen|got|received|bekommen"#, options: [.regularExpression, .caseInsensitive]) == nil
    // Uit een screenshot of gedeeld bericht strenger: daar staat vaker een gewone link met "betalen" of "inloggen" (een echte
    // factuur of bevestigingsmail). Dan alleen als de link een bekende naam nadoet (namaak) of het bericht dreigt (dringend).
    if !eigenVraag, let d = nepDomein(t), treft(nepSignaal), !ontvangen || namaak(d) || treft(dringend) {
      return tekst(taal,
        "**Dit is bijna zeker nep (phishing).** De link gaat naar **\(d)**. Dat is geen site die ik ken van een bank, PostNL, de Belastingdienst, het CJIB of DigiD. Zo werken nepberichten: ze laten je betalen of inloggen op een namaaksite.\n\n• Klik niet op de link en reageer niet.\n• Ga zelf naar de app of de site van de afzender (typ het adres zelf in) en kijk daar of er echt iets openstaat.\n• Heb je al iets ingevuld of betaald? Bel je bank meteen en meld het bij de Fraudehelpdesk (fraudehelpdesk.nl).",
        "**This is almost certainly fake (phishing).** The link goes to **\(d)**. That’s not a site I know from a bank, a delivery company or the tax office. That’s how fake messages work: they get you to pay or log in on a copycat site.\n\n• Don’t click the link and don’t reply.\n• Go to the sender’s own app or website yourself (type the address) and check there whether anything is really due.\n• Already entered something or paid? Call your bank right away and report it (in the Netherlands: fraudehelpdesk.nl).",
        "**Das ist fast sicher eine Fälschung (Phishing).** Der Link führt zu **\(d)**. Das ist keine Seite, die ich von einer Bank, einem Paketdienst oder dem Finanzamt kenne. So funktionieren gefälschte Nachrichten: Du sollst auf einer nachgemachten Seite zahlen oder dich anmelden.\n\n• Klick nicht auf den Link und antworte nicht.\n• Geh selbst zur App oder Website des Absenders (Adresse selbst eintippen) und schau dort, ob wirklich etwas offen ist.\n• Schon etwas eingegeben oder bezahlt? Ruf sofort deine Bank an und melde es.")
    }
    guard treft(vraagtCode) || treft(geblokkeerdLink) else { return nil }
    // Alleen als het om een bericht gaat dat iemand kreeg, niet "ik ben mijn pincode vergeten". Een kaal geplakt bericht spreekt
    // je met u of your aan ("Enter your PIN code to unlock your card", grote toets 5 nov); een eigen vraag zegt "mijn".
    guard t.range(of: #"["“”„«]|sms|mail|e-mail|bericht|appje|whatsapp|message|text|nachricht|kreeg|gekregen|ontvang|got|received|bekommen|\b(?:uw|u|your|ihr|ihre|ihren|ihrem|sie)\b"#, options: [.regularExpression, .caseInsensitive]) != nil else { return nil }
    return tekst(taal,
      "**Dit is bijna zeker nep (phishing).** Je bank vraagt nooit om je pincode of inlogcodes, stuurt geen link per sms of mail om je rekening te deblokkeren, en vraagt nooit geld over te maken naar een veilige rekening.\n\n• Klik niet op de link en reageer niet.\n• Twijfel je? Bel je bank op het nummer op je pas of op hun eigen website.\n• Heb je al iets ingevuld of geld overgemaakt? Bel je bank meteen en meld het bij de Fraudehelpdesk (fraudehelpdesk.nl).",
      "**This is almost certainly fake (phishing).** Your bank never asks for your PIN or login codes, never sends a link by text or email to unblock your account, and never asks you to move money to a safe account.\n\n• Don’t click the link and don’t reply.\n• Not sure? Call your bank on the number on your card or their own website.\n• Already entered something or sent money? Call your bank right away and report it (in the Netherlands: fraudehelpdesk.nl).",
      "**Das ist fast sicher eine Fälschung (Phishing).** Deine Bank fragt nie nach PIN oder Zugangscodes, schickt keinen Link per SMS oder Mail, um dein Konto zu entsperren, und bittet nie, Geld auf ein sicheres Konto zu überweisen.\n\n• Klick nicht auf den Link und antworte nicht.\n• Unsicher? Ruf deine Bank unter der Nummer auf deiner Karte oder ihrer eigenen Website an.\n• Schon etwas eingegeben oder Geld überwiesen? Ruf sofort deine Bank an und melde es.")
  }
}
