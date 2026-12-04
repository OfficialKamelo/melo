// Een rekening of factuur: wat je moet betalen, vóór wanneer, naar welke rekening en met welk kenmerk (23 okt 2026,
// doorlichting punt 10). Bij een Nederlandse tandartsfactuur zei het model drie keer iets onjuists ("€ 89,00 al betaald",
// "neem contact op met de ontvanger"): de tekstlaag van de PDF zette het bedrag van de eerste regel los onder het totaal.
// Daarom haalt de app die gegevens zelf uit de tekst en zet ze boven het antwoord, net als het totaal bij een bankafschrift
// (Budget.kop). Het model legt daarna alleen uit wat de brief vraagt en wat je kunt doen. Alleen Foundation, zodat het op de
// Mac te toetsen is (toets-betalen.sh).
import Foundation

enum Betalen {
  struct Gegevens: Equatable {
    /// Het bedrag zoals het in de brief staat ("€ 145,00").
    var bedrag: String
    /// Vóór wanneer, zoals het in de brief staat ("3 november 2026"), of de termijn ("binnen 14 dagen").
    var termijn: String?
    var rekening: String?
    var kenmerk: String?
    /// "Binnen 30 dagen na de dagtekening" met een dagtekening in de brief: de dag zelf (toets van 20, 9 nov 2026: de kop zei
    /// "binnen 30 dagen" en het model rekende het 3 van 3 keer niet uit, bij gemeente, zorgverzekeraar en incassobureau).
    var uiterlijk: Date? = nil
  }

  static func re(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  static func eerste(_ r: NSRegularExpression, in t: String, groep: Int = 0) -> String? {
    guard let m = r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), let g = Range(m.range(at: groep), in: t) else { return nil }
    return String(t[g])
  }
  static func plat(_ s: String) -> String { s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces) }

  /// € 145,00 · 145,00 EUR · €1,234.50 · EUR 89
  static let bedragRe = re("(?:€|EUR)\\s?\\d{1,3}(?:[.,\\u00a0 ]?\\d{3})*(?:[.,]\\d{2}|,-)?(?!\\d)|\\d{1,3}(?:[.,]?\\d{3})*[.,]\\d{2}\\s?(?:€|EUR)")
  /// Regels waar het te betalen bedrag op staat, sterkste eerst.
  // "U heeft het bedrag van € 412,60 nog niet betaald … over te maken" (aanmaning van de gemeente, praktijktoets 29 okt):
  // eerst geen rekening, en dan zei het kleine model niet hoeveel, wanneer en waarheen.
  static let teBetalen = re("te betalen|openstaand|verschuldigd|nog te voldoen|nog niet (?:heeft )?betaald|nog niet voldaan|over te maken|amount due|balance due|total due|to pay|not (?:yet )?paid|zu zahlen|zahlbetrag|offener betrag|rechnungsbetrag|noch nicht bezahlt|zu überweisen")
  static let correctie = re("(?:juiste|correcte|gecorrigeerde?|nieuwe|aangepaste) (?:te betalen )?(?:bedrag|totaal|factuurbedrag)|(?:correct|corrected|revised|new) (?:amount|total)(?: due)?|(?:richtige|korrigierte|neue) (?:betrag|rechnungsbetrag|summe)|(?:richtigen|korrigierten|neuen) betrag")
  // "Het gaat om 2 maanden van € 143,70, samen € 287,40" (zorgverzekeraar, toets van 20): eerst geen kop.
  static let totaal = re("\\btota(a)?l\\b|\\bsamen(?=\\s*(?:€|EUR|\\d))|gesamt|summe|endbetrag")
  /// "Ons rekeningnummer is gewijzigd, maak vandaag nog over naar …" is hoe oplichting met een brief of mail werkt. Het model
  /// las het als een gewone opdracht en schreef "Zorg ervoor dat je de huur vandaag nog overmaakt naar NL00 …" (dagtoets 29 okt,
  /// 3 van 3). De app zet er daarom zelf een waarschuwing boven en het model krijgt een regel.
  static let nieuwRekeningnummer = re("(?:rekeningnummer|iban|bankrekening|rekening)\\s+(?:is\\s+|wordt\\s+|werd\\s+)?(?:gewijzigd|veranderd|aangepast|anders)|(?:nieuwe?|ander|gewijzigde?)\\s+(?:rekeningnummer|iban|bankrekening)|(?:account number|bank details|iban)\\s+(?:has\\s+|have\\s+)?(?:changed|been changed|been updated)|new (?:account number|bank details|iban)|(?:kontonummer|bankverbindung|iban)\\s+(?:hat sich\\s+|wurde\\s+)?(?:geändert|ändert)|neue (?:kontonummer|bankverbindung|iban)")
  static func waarschuwing(_ tekst: String, taal: String) -> String? {
    guard eerste(nieuwRekeningnummer, in: plat(tekst)) != nil else { return nil }
    let nl = taal == "nl", de = taal == "de"
    return nl ? "**Let op:** deze brief zegt dat het rekeningnummer is veranderd. Zo werkt oplichting vaak. Maak niets over voordat je het hebt nagevraagd bij de afzender, via een telefoonnummer of website die je zelf opzoekt, niet via deze brief."
      : de ? "**Achtung:** Dieser Brief sagt, dass sich die Kontonummer geändert hat. So funktioniert Betrug oft. Überweise nichts, bevor du es beim Absender nachgefragt hast, über eine Nummer oder Website, die du selbst heraussuchst, nicht über diesen Brief."
      : "**Watch out:** this letter says the account number has changed. That’s a common scam. Don’t pay anything until you’ve checked with the sender, using a phone number or website you look up yourself, not this letter."
  }
  /// Dezelfde waarschuwing bij een appje, sms of mail (een screenshot of iets gedeeld via Deel met Melo, 13 nov), niet bij een brief.
  static func waarschuwingBericht(_ tekst: String, taal: String) -> String? {
    waarschuwing(tekst, taal: taal).map {
      $0.replacingOccurrences(of: "deze brief", with: "dit bericht").replacingOccurrences(of: "Dieser Brief", with: "Diese Nachricht")
        .replacingOccurrences(of: "dieser Brief", with: "diese Nachricht").replacingOccurrences(of: "this letter", with: "this message")
    }
  }
  /// Bij die waarschuwing gaan zinnen eruit die zeggen dat je moet overmaken of die het rekeningnummer noemen: het model
  /// schreef ondanks de regel nog "Het is belangrijk om de huur vandaag nog over te maken naar het nieuwe rekeningnummer"
  /// (dagtoets 29 okt, 1 van 3 na de eerste reparatie).
  static func zonderBetaalopdracht(_ a: String) -> String {
    let opdracht = re("over te maken|overmaken|overmaakt|maak .{0,40}over|betaal|betalen|transfer|pay (?:the|your|it)|überweis|zahle")
    let regels = a.components(separatedBy: "\n").compactMap { regel -> String? in
      let zinnen = regel.replacingOccurrences(of: "(?<=[.!?])\\s+", with: "\u{0}", options: .regularExpression).components(separatedBy: "\u{0}")
      let over = zinnen.filter { eerste(opdracht, in: $0) == nil && eerste(ibanRe, in: $0) == nil }
      if over.isEmpty && !zinnen.joined().trimmingCharacters(in: .whitespaces).isEmpty { return nil }
      return over.count == zinnen.count ? regel : over.joined(separator: " ")
    }
    return regels.joined(separator: "\n").replacingOccurrences(of: "\n{3,}", with: "\n\n", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
  }
  static func waarschuwingVoorModel(taal: String) -> String {
    taal == "nl" ? "(De app waarschuwt al boven je antwoord dat het rekeningnummer veranderd zou zijn. Zeg nooit dat de gebruiker moet betalen of overmaken. Zeg wat de brief vermeldt en raad aan het eerst na te vragen via een eigen gevonden nummer.)"
      : taal == "de" ? "(Die App warnt schon über deiner Antwort, dass sich die Kontonummer geändert haben soll. Sag nie, dass der Nutzer zahlen oder überweisen soll. Sag, was im Brief steht, und rate, es zuerst über eine selbst gesuchte Nummer zu prüfen.)"
      : "(The app already warns above your answer that the account number supposedly changed. Never tell the user to pay or transfer. Say what the letter states and advise checking first via a number they look up themselves.)"
  }
  static let overTermijn = re("betaal|betalen|betaald|voldaan|voldoen|uiterlijk|deadline|vervaldatum|termijn|vóór|pay|paid|due|zahl|frist|fällig")
  static let bedragRegel = re("(?<!\\p{L})(?:factuurbedrag|bedrag|amount|invoice amount|betrag|rechnungsbetrag)(?!\\p{L})")
  /// Ook een factuur met een factuurnummer of betalingskenmerk, zonder "betaal" (dagtoets 29 okt, K11: "Factuur … Bedrag: € 412,80
  /// … Vermeld bij betaling het betalingskenmerk" was geen rekening, en het model verzon een termijn).
  static let betaalOpdracht = re("(?<!\\p{L})(?:betaal|betaalt u|betalen|voldoen|voldoet u|overmaken|maak .{0,40}over|bij betaling|betalingskenmerk|factuurnummer|pay|payment due|invoice number|bitte (?:zahlen|überweisen)|zahlen sie|überweisen sie|rechnungsnummer)(?!\\p{L})")
  static let maanden = "januari|februari|maart|april|mei|juni|juli|augustus|september|oktober|november|december|january|february|march|may|june|july|august|october|januar|februar|märz|maerz|juni|oktober|dezember|jan|feb|mrt|apr|jun|jul|aug|sep|sept|okt|oct|nov|dec|dez"
  static var datum: String { "(\\d{1,2}[-./]\\d{1,2}[-./]\\d{2,4}|\\d{1,2}\\.?\\s(?:\(maanden))\\.?\\s\\d{4}|(?:\(maanden))\\.?\\s\\d{1,2},?\\s\\d{4})" }
  static let voorDatum = re("(?<!\\p{L})(?:vóór|voor|uiterlijk(?: op)?|before|by|no later than|on or before|bis(?: zum| spätestens)?|spätestens(?: am| bis)?)\\s+(?:de |the |dem )?" + datum)
  static let binnenDagen = re("(binnen \\d{1,3} dagen|within \\d{1,3} days|innerhalb (?:von )?\\d{1,3} tagen)")
  static let ibanRe = try! NSRegularExpression(pattern: "\\b[A-Z]{2}\\d{2}(?:\\s?[A-Z0-9]{4}){2,7}(?:\\s?[A-Z0-9]{1,3})?\\b")
  static let kenmerkRe = re("(?:onder vermelding van|o\\.v\\.v\\.|betalingskenmerk:?|kenmerk:?|(?:payment )?reference:?|please quote|quoting|mit der rechnungsnummer|verwendungszweck:?|unter angabe (?:der|von)) ?([^\\n.;]{2,40}?)(?=[.;]\\s|[.;]?$|\\n|,)")

  /// Het bedrag onder een label zonder bedrag ("Te betalen:", "Amount due"). Staan daar posten met een omschrijving
  /// ("Controle € 89,00", "Vulling € 56,00"), dan is het hun som (10 nov 2026: eerst alleen de eerste post, € 89 in plaats van
  /// € 145, in elke taal). Is één post de som van de andere, of staat er een regel met een totaal, dan dat bedrag. Losse
  /// bedragen zonder omschrijving: het eerste, want de tekstlaag van een PDF zet vaak een los bedrag onder het totaal.
  static func onderLabel(_ regels: [String]) -> String? {
    var posten: [(bedrag: String, omschreven: Bool)] = []
    for regel in regels {
      guard let b = eerste(bedragRe, in: regel) else { break }
      if eerste(totaal, in: regel) != nil || eerste(teBetalen, in: regel) != nil { return plat(b) }
      posten.append((plat(b), regel.replacingOccurrences(of: b, with: "").contains { $0.isLetter }))
    }
    guard let eerstePost = posten.first else { return nil }
    guard posten.count > 1, posten.allSatisfy({ $0.omschreven }) else { return eerstePost.bedrag }
    let c = posten.compactMap { centen($0.bedrag) }
    guard c.count == posten.count else { return eerstePost.bedrag }
    let som = c.reduce(0, +)
    if let i = c.indices.first(where: { c[$0] * 2 == som }) { return posten[i].bedrag }
    return zoals(eerstePost.bedrag, centen: som)
  }

  /// "€ 1.234,50" → 123450, "€ 89.00" → 8900, "€ 89,-" → 8900, "EUR 89" → 8900.
  static func centen(_ bedrag: String) -> Int? {
    var s = bedrag.filter { $0.isNumber || $0 == "." || $0 == "," || $0 == "-" }
    if s.hasSuffix(",-") { s.removeLast(2); s = s.filter(\.isNumber); return Int(s).map { $0 * 100 } }
    s = s.filter { $0 != "-" }
    if s.count > 3, let sep = s.dropLast(2).last, sep == "." || sep == "," {
      let heel = s.dropLast(3).filter(\.isNumber), rest = s.suffix(2)
      return Int(heel).flatMap { h in Int(rest).map { h * 100 + $0 } }
    }
    return Int(s.filter(\.isNumber)).map { $0 * 100 }
  }

  /// Een bedrag in de schrijfwijze van een ander bedrag uit dezelfde brief (komma of punt, € voor of achter).
  static func zoals(_ voorbeeld: String, centen: Int) -> String {
    let komma = voorbeeld.range(of: "\\d,\\d{2}(?!\\d)", options: .regularExpression) != nil || voorbeeld.hasSuffix(",-")
    var heel = String(centen / 100), groep = ""
    while heel.count > 3 { groep = (komma ? "." : ",") + heel.suffix(3) + groep; heel = String(heel.dropLast(3)) }
    let getal = heel + groep + (komma ? "," : ".") + String(format: "%02d", centen % 100)
    return voorbeeld.replacingOccurrences(of: "\\d(?:[\\d.,\\u00a0 ]*\\d)?(?:,-)?", with: getal, options: .regularExpression)
  }

  /// De betaalgegevens, of nil als dit geen rekening is (geen te betalen bedrag gevonden).
  static func lees(_ tekst: String) -> Gegevens? {
    let regels = tekst.components(separatedBy: .newlines)
    func bedragBij(_ r: NSRegularExpression, volgende: Bool = true) -> String? {
      for (i, regel) in regels.enumerated() {
        guard let woord = r.firstMatch(in: regel, range: NSRange(regel.startIndex..., in: regel)) else { continue }
        // Het bedrag ná het woord op dezelfde regel ("De boete is € 105,00. … U betaalt in totaal € 114,00.", "Hoofdsom:
        // € 64,95. Incassokosten: € 40,00. Totaal: € 104,95."): eerst werd dat het eerste bedrag van de regel (toets van 20,
        // 9 nov, CJIB en incasso 3 van 3). Anders het laatste ervoor ("€ 145,00 te betalen"), dan de volgende regel (een
        // tabel die per kolom gelezen is).
        let bedragen = bedragRe.matches(in: regel, range: NSRange(regel.startIndex..., in: regel))
        let na = bedragen.first { $0.range.location >= woord.range.location + woord.range.length }
        if let m = na ?? bedragen.last, let g = Range(m.range, in: regel) { return plat(String(regel[g])) }
        if volgende, let b = onderLabel(Array(regels.dropFirst(i + 1).prefix(8))) { return b }
      }
      return nil
    }
    let alles = plat(tekst)
    // "Bedrag: € 412,80 … Betaal uiterlijk op 1 december 2026" (dagtoets 29 okt, K05): geen van de woorden hierboven, dus
    // eerst geen rekening. Een regel met "bedrag" telt als de brief ook zegt dat je moet betalen.
    let moetBetalen = eerste(betaalOpdracht, in: alles) != nil
    // Een gecorrigeerde rekening ("In onze factuur stond € 214,60. Het juiste bedrag is € 187,35."): het bedrag ná de
    // correctie, ook als het oude op dezelfde regel staat (bron-zin 6 nov; eerst koos de Mac niets en kon de iPhone het oude
    // bedrag pakken als beide op één regel stonden).
    let gecorrigeerd: String? = {
      guard let m = correctie.firstMatch(in: alles, range: NSRange(alles.startIndex..., in: alles)), let na = Range(m.range, in: alles)?.upperBound else { return nil }
      let rest = String(alles[na...].prefix(80))
      return eerste(bedragRe, in: rest).map(plat)
    }()
    // Eerst een bedrag op dezelfde regel als het woord, pas daarna de volgende regel: "een openstaande factuur bij u te innen."
    // zonder bedrag, met daaronder "Hoofdsom: € 64,95. … Totaal: € 104,95." werd de hoofdsom (toets van 20, B10).
    guard let bedrag = gecorrigeerd ?? bedragBij(teBetalen, volgende: false) ?? bedragBij(totaal, volgende: false) ?? bedragBij(teBetalen) ?? bedragBij(totaal) ?? (moetBetalen ? bedragBij(bedragRegel) : nil) else { return nil }
    // Twee verschillende datums ("uiterlijk 1 december" en "binnen 14 dagen (uiterlijk 3 november)"): allebei, niet stil de
    // eerste of de laatste (dagtoets 29 okt: het model koos 3 van 3 keer 3 november).
    var datums: [String] = []
    for m in voorDatum.matches(in: alles, range: NSRange(alles.startIndex..., in: alles)) {
      if let r = Range(m.range(at: 1), in: alles), !datums.contains(String(alles[r])) { datums.append(String(alles[r])) }
    }
    // "Wij betalen u € 412,00 terug": "betalen" en "bedrag" maakten er een rekening van ("Te betalen: € 412,00"). Is het
    // gevonden bedrag het bedrag dat je terugkrijgt, dan is het geen rekening (teruggave, toets van 20).
    if gecorrigeerd == nil, let terug = terugBedrag(tekst), plat(terug) == bedrag { return nil }
    let termijn = datums.isEmpty ? eerste(binnenDagen, in: alles, groep: 1) : datums.joined(separator: " of ")
    let uiterlijk = datums.isEmpty ? naDagtekening(alles) : nil
    // Een IBAN kan over twee regels lopen (tekstlaag van een PDF): daarom in de platte tekst, en dan zonder dubbele spaties.
    let rekening = eerste(ibanRe, in: alles).map(plat)
    let kenmerk = eerste(kenmerkRe, in: alles, groep: 1).map(plat)
    return Gegevens(bedrag: bedrag, termijn: termijn, rekening: rekening, kenmerk: kenmerk, uiterlijk: uiterlijk)
  }

  /// "binnen 30 dagen na de dagtekening van deze aanslag", "binnen 2 weken na de datum van deze brief", "within 14 days of the
  /// date of this letter", "innerhalb von 14 Tagen nach Rechnungsdatum".
  static let binnenNa = re("(?:binnen|within|innerhalb(?: von)?) (\\d{1,3}) (dagen|weken|days|weeks|tagen|wochen) (?:na|of|from|after|nach) (?:de |the |dem )?(?:dagtekening|datum|date|briefdatum|rechnungsdatum|invoice date|letter date)")
  /// De dagtekening of datum bovenaan de brief: "Dagtekening: 4 november 2026", "Datum: 6 november 2026", "Date: 4 Nov 2026".
  static var dagtekeningRe: NSRegularExpression { re("(?<!\\p{L})(?:dagtekening|datum|date|briefdatum|rechnungsdatum|invoice date)\\s*:?\\s*" + datum) }

  /// De dag die bij "binnen N dagen na de dagtekening" hoort, als de brief zijn dagtekening noemt.
  static func naDagtekening(_ alles: String) -> Date? {
    guard let m = binnenNa.firstMatch(in: alles, range: NSRange(alles.startIndex..., in: alles)),
          let nr = Range(m.range(at: 1), in: alles).flatMap({ Int(alles[$0]) }),
          let eenheid = Range(m.range(at: 2), in: alles).map({ alles[$0].lowercased() }),
          let tekst = eerste(dagtekeningRe, in: alles, groep: 1), let basis = leesDatum(tekst) else { return nil }
    let dagen = eenheid.hasPrefix("we") || eenheid.hasPrefix("wo") ? nr * 7 : nr
    return Calendar.current.date(byAdding: .day, value: dagen, to: basis)
  }

  static let maandNr: [String: Int] = ["januari": 1, "january": 1, "januar": 1, "jan": 1, "februari": 2, "february": 2, "februar": 2, "feb": 2,
    "maart": 3, "march": 3, "märz": 3, "maerz": 3, "mrt": 3, "mar": 3, "april": 4, "apr": 4, "mei": 5, "may": 5, "juni": 6, "june": 6, "jun": 6,
    "juli": 7, "july": 7, "jul": 7, "augustus": 8, "august": 8, "aug": 8, "september": 9, "sep": 9, "sept": 9,
    "oktober": 10, "october": 10, "okt": 10, "oct": 10, "november": 11, "nov": 11, "december": 12, "dezember": 12, "dec": 12, "dez": 12]

  /// "4 november 2026", "04-11-2026", "4.11.26", "November 4, 2026" als dag.
  static func leesDatum(_ s: String) -> Date? {
    var c = DateComponents()
    let delen = s.lowercased().replacingOccurrences(of: ",", with: " ").components(separatedBy: CharacterSet(charactersIn: " -./")).filter { !$0.isEmpty }
    guard delen.count == 3 else { return nil }
    if let d = Int(delen[0]), let m = Int(delen[1]), let j = Int(delen[2]) { (c.day, c.month, c.year) = (d, m, j) }
    else if let d = Int(delen[0]), let m = maandNr[delen[1]], let j = Int(delen[2]) { (c.day, c.month, c.year) = (d, m, j) }
    else if let m = maandNr[delen[0]], let d = Int(delen[1]), let j = Int(delen[2]) { (c.day, c.month, c.year) = (d, m, j) }
    else { return nil }
    if let j = c.year, j < 100 { c.year = 2000 + j }
    guard let d = Calendar.current.date(from: c), Calendar.current.component(.day, from: d) == c.day else { return nil }
    return d
  }

  /// "vrijdag 4 december 2026", "Friday 4 December 2026", "Freitag, 4. Dezember 2026".
  static func dagTekst(_ d: Date, taal: String) -> String {
    let f = DateFormatter()
    // De andere talen (16 nov): de dag in die taal, in de volgorde van die taal ("vendredi 4 décembre 2026", "2026年12月4日金曜日").
    if let m = MeloTaal(rawValue: taal), ![.nl, .en, .de].contains(m) {
      f.locale = m.locale; f.setLocalizedDateFormatFromTemplate("EEEEdMMMMyyyy")
      return f.string(from: d)
    }
    f.locale = Locale(identifier: taal == "nl" ? "nl_NL" : taal == "de" ? "de_DE" : "en_GB")
    f.dateFormat = taal == "de" ? "EEEE, d. MMMM yyyy" : "EEEE d MMMM yyyy"
    return f.string(from: d)
  }

  // MARK: teruggave

  /// Een brief die zegt dat je geld terugkrijgt (jaarafrekening energie, teruggave belasting). Toets van 20, 9 nov (B06):
  /// zonder kop zei het model één keer "Je moet € 236,18 betalen", en 3 van 3 keer ontbrak het nieuwe termijnbedrag.
  struct Teruggave: Equatable {
    /// Wat je terugkrijgt, zoals het in de brief staat ("€ 236,18").
    var bedrag: String
    /// Een nieuw termijnbedrag of voorschot ("€ 142,00"), met "per maand" als de brief dat zegt.
    var nieuwBedrag: String? = nil
    var perMaand = false
    /// Vanaf wanneer dat nieuwe bedrag geldt.
    var vanaf: Date? = nil
  }

  static let terugWoord = re("(?<!\\p{L})(?:terug(?:gestort|betaald|krijgt|gave)?|teruggave|terugbetaling|retour|refund(?:ed)?|(?:pay|paid|get) (?:you )?back|zurück|erstatt\\w*|rückzahlung|gutschrift)(?!\\p{L})")
  /// "U moet € 50 terugbetalen", "terugvordering", "terug te betalen": dan betaal jij, geen teruggave.
  static let jijBetaaltTerug = re("(?:moet|moeten|dient|must|have to|need to|muss|müssen|musst)[^.\\n]{0,60}(?:terug ?betalen|terugstorten|pay (?:it )?back|repay|zurück ?zahlen|zurückzahlen)|terugvorder|terug te betalen|te veel ontvangen|pay back|zurückzahlen")
  static let nieuwTermijn = re("(?:nieuwe?|new|neue[rsn]?)\\s+(?:termijnbedrag|maandbedrag|voorschot(?:bedrag)?|maandelijkse? (?:bedrag|termijn)|monthly (?:amount|payment|instalment|installment)|instalment|installment|abschlag(?:sbetrag)?|monatliche[rn]? (?:betrag|abschlag))")
  static let perMaandRe = re("per maand|maandelijks|per month|a month|monthly|pro monat|monatlich|im monat")
  static var vanafRe: NSRegularExpression { re("(?<!\\p{L})(?:vanaf|per|from|starting|ab(?: dem)?)\\s+(?:de |the |dem )?" + datum) }

  static func zinnen(_ t: String) -> [String] {
    t.components(separatedBy: .newlines).flatMap { $0.replacingOccurrences(of: "(?<=[.!?])\\s+", with: "\u{0}", options: .regularExpression).components(separatedBy: "\u{0}") }.map(plat).filter { !$0.isEmpty }
  }

  /// Het bedrag uit de zin die zegt dat je iets terugkrijgt, zonder te kijken of het ook een rekening is.
  static func terugBedrag(_ tekst: String) -> String? {
    guard eerste(jijBetaaltTerug, in: plat(tekst)) == nil else { return nil }
    let zin = zinnen(tekst).first { eerste(terugWoord, in: $0) != nil && eerste(bedragRe, in: $0) != nil && eerste(nieuwTermijn, in: $0) == nil }
    return zin.flatMap { eerste(bedragRe, in: $0) }.map(plat)
  }

  /// De teruggave, of nil als de brief niet zegt dat je geld terugkrijgt, of als je juist moet (terug)betalen.
  static func teruggave(_ tekst: String) -> Teruggave? {
    guard lees(tekst) == nil, let bedrag = terugBedrag(tekst) else { return nil }
    let z = zinnen(tekst)
    var g = Teruggave(bedrag: bedrag)
    if let n = z.first(where: { eerste(nieuwTermijn, in: $0) != nil && eerste(bedragRe, in: $0) != nil }) {
      g.nieuwBedrag = eerste(bedragRe, in: n).map(plat)
      g.perMaand = eerste(perMaandRe, in: n) != nil
      g.vanaf = eerste(vanafRe, in: n, groep: 1).flatMap(leesDatum)
    }
    return g
  }

  /// "**Je krijgt € 236,18 terug**" en daaronder "Nieuw termijnbedrag € 142,00 per maand vanaf dinsdag 1 december 2026".
  /// Nooit "betaal": het is geen rekening.
  /// In elke taal van Melo (16 nov, taaltoets: "You get € 236,18 back" boven een Franse vraag): L() met de taal van de vraag.
  static func kopTeruggave(_ g: Teruggave, taal: String) -> String {
    MeloTaal.$vraag.withValue(MeloTaal(rawValue: taal) ?? .en) {
      var r = "**" + L("Je krijgt \(g.bedrag) terug", "You get \(g.bedrag) back", "Du bekommst \(g.bedrag) zurück") + "**"
      if let n = g.nieuwBedrag {
        r += "\n" + L("Nieuw termijnbedrag", "New instalment", "Neuer Abschlag") + " " + n
        if g.perMaand { r += " " + L("per maand", "per month", "pro Monat") }
        if let v = g.vanaf { r += " " + L("vanaf", "from", "ab") + " " + dagTekst(v, taal: taal) }
      }
      return r
    }
  }

  static func voorModelTeruggave(_ g: Teruggave, taal: String) -> String {
    let kort = g.bedrag + (g.nieuwBedrag.map { ", " + $0 } ?? "")
    return [
      "nl": "(Dit is geen rekening: de gebruiker krijgt \(g.bedrag) terug. De app zet dat\(g.nieuwBedrag == nil ? "" : ", het nieuwe termijnbedrag en de ingangsdatum") al boven je antwoord (\(kort)). Zeg nooit dat de gebruiker iets moet betalen of overmaken. Spreek de gebruiker aan met je. Zeg in één zin wie de brief stuurt en waarom; noem daarna wat de brief verder vraagt of aanraadt. Verzin geen stappen die er niet staan.)",
      "de": "(Das ist keine Rechnung: der Nutzer bekommt \(g.bedrag) zurück. Die App zeigt das\(g.nieuwBedrag == nil ? "" : ", den neuen Abschlag und ab wann") schon über deiner Antwort (\(kort)). Sag nie, dass der Nutzer etwas zahlen oder überweisen muss. Sprich ihn mit du an. Sag in einem Satz, wer den Brief schickt und warum; nenne danach, worum der Brief sonst bittet. Erfinde keine Schritte.)",
    ][taal] ?? "(This is not a bill: the user gets \(g.bedrag) back. The app already shows that\(g.nieuwBedrag == nil ? "" : ", the new instalment and its start date") above your answer (\(kort)). Never say the user has to pay or transfer anything. Speak to them as you. Say in one sentence who sent the letter and why; then mention what else it asks or advises. Don't invent steps.)"
  }

  /// Na het antwoord: een zin die zegt dat je moet betalen, of met een bedrag dat niet in de brief staat, gaat eruit.
  static func naTeruggave(_ a: String, document: String) -> String {
    let moet = re("(?:je|jij|u|you|du|sie)\\s+(?:moet|moeten|dient|must|have to|need to|musst|müssen)[^.\\n]{0,60}(?:betalen|overmaken|voldoen|pay|transfer|zahlen|überweisen)|(?<!\\p{L})(?:betaal|pay|zahle)\\s|nog (?:te )?betalen")
    func centen(_ s: String) -> String { let c = s.filter(\.isNumber); return s.range(of: "[.,]\\d{2}(?!\\d)", options: .regularExpression) != nil ? c : c + "00" }
    let inBrief = Set(bedragRe.matches(in: document, range: NSRange(document.startIndex..., in: document)).compactMap { Range($0.range, in: document).map { centen(String(document[$0])) } })
    let regels = a.components(separatedBy: "\n").map { regel -> String in
      let z = regel.replacingOccurrences(of: "(?<=[.!?])\\s+", with: "\u{0}", options: .regularExpression).components(separatedBy: "\u{0}")
      let over = z.filter { zin in
        if eerste(moet, in: zin) != nil { return false }
        let bedragen = bedragRe.matches(in: zin, range: NSRange(zin.startIndex..., in: zin)).compactMap { Range($0.range, in: zin).map { centen(String(zin[$0])) } }
        return bedragen.allSatisfy(inBrief.contains)
      }
      return over.count == z.count ? regel : over.joined(separator: " ")
    }
    return regels.joined(separator: "\n").replacingOccurrences(of: "\n{3,}", with: "\n\n", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
  }

  /// Wat de app zelf boven het antwoord zet.
  /// In elke taal van Melo (16 nov, taaltoets: "To pay: € 212,46 … (binnen 30 dagen of the letter date)" boven een Franse
  /// vraag): L() met de taal van de vraag, en de termijn uit de brief ("binnen 30 dagen") in die taal.
  static func kop(_ g: Gegevens, taal: String) -> String {
    MeloTaal.$vraag.withValue(MeloTaal(rawValue: taal) ?? .en) {
      var r = "**" + L("Te betalen", "To pay", "Zu zahlen") + ": " + g.bedrag + "**"
      if let u = g.uiterlijk { r += " " + L("uiterlijk", "by", "spätestens") + " " + dagTekst(u, taal: taal) + (g.termijn.map { " (" + binnen($0) + ")" } ?? "") }
      else if let w = g.termijn { r += " " + (eerste(binnenDagen, in: w) != nil ? binnen(w, naDagtekening: false) : L("vóór", "by", "bis zum") + " " + datumInTaal(w, taal: taal)) }
      else { r += " · " + L("geen betaaltermijn gevonden", "no due date found", "keine Zahlungsfrist gefunden") }
      if g.termijn?.contains(" of ") == true { r += " " + L("(de brief noemt twee termijnen)", "(the letter gives two dates)", "(der Brief nennt zwei Fristen)") }
      let onder = [g.rekening.map { L("Naar", "Pay to", "An") + " " + $0 }, g.kenmerk.map { L("o.v.v.", "payment reference", "Verwendungszweck") + " " + $0 }].compactMap { $0 }
      if !onder.isEmpty { r += "\n" + onder.joined(separator: " · ") }
      return r
    }
  }

  /// "binnen 30 dagen" uit de brief in de taal van Melo: "binnen 30 dagen na de dagtekening", "within 30 days of the letter
  /// date", "dans les 30 jours suivant la date de la lettre". Zonder aantal dagen: de tekst zoals hij in de brief staat.
  static func binnen(_ termijn: String, naDagtekening: Bool = true) -> String {
    guard let n = eerste(re("(\\d{1,3})\\s*(?:dagen|days|tagen)"), in: plat(termijn).lowercased(), groep: 1) else {
      return naDagtekening ? termijn + " " + L("na de dagtekening", "of the letter date", "nach Briefdatum") : termijn
    }
    return naDagtekening ? L("binnen \(n) dagen na de dagtekening", "within \(n) days of the letter date", "innerhalb von \(n) Tagen nach Briefdatum")
      : L("binnen \(n) dagen", "within \(n) days", "innerhalb von \(n) Tagen")
  }

  /// Een datum uit de brief ("31 december 2026", "31-12-2026") in de taal van Melo; nl houdt de tekst uit de brief.
  static func datumInTaal(_ w: String, taal: String) -> String {
    guard taal != "nl", !w.contains(" of "), let d = leesDatum(w) else { return w }
    return dagTekst(d, taal: taal)
  }

  /// Voor het model, bij de tekst van het document: de app zet de betaalgegevens al bovenaan.
  static func voorModel(_ g: Gegevens, taal: String) -> String {
    var g = g
    if let u = g.uiterlijk { g.termijn = (taal == "nl" ? "uiterlijk " : taal == "de" ? "spätestens " : "by ") + dagTekst(u, taal: taal) }
    let regel = [
      "nl": "(Dit is een rekening. De app zet het bedrag, de termijn, de rekening en het kenmerk al boven je antwoord: \(g.bedrag)\(g.termijn.map { ", " + $0 } ?? ""). Herhaal die niet en noem geen ander bedrag als te betalen of al betaald. De gebruiker is degene aan wie de brief gericht is: spreek hem aan met je. Zeg in één zin wie de rekening stuurt (de afzender bovenaan) en waarvoor. Noem daarna wat de brief verder vraagt of aanraadt, zoals iets doorsturen of bellen; herhaal de betaaltermijn niet. Verzin geen stappen die er niet staan.)",
      "de": "(Das ist eine Rechnung. Die App zeigt Betrag, Frist, Konto und Verwendungszweck schon über deiner Antwort: \(g.bedrag)\(g.termijn.map { ", " + $0 } ?? ""). Wiederhole sie nicht und nenne keinen anderen Betrag als zu zahlen oder schon bezahlt. Der Nutzer ist die Person, an die der Brief gerichtet ist: sprich ihn mit du an. Sag in einem Satz, wer die Rechnung schickt (der Absender oben) und wofür. Nenne danach, worum der Brief sonst noch bittet oder was er rät, etwa etwas weiterschicken oder anrufen; wiederhole die Zahlungsfrist nicht. Erfinde keine Schritte, die nicht darin stehen.)",
    ][taal] ?? "(This is a bill. The app already shows the amount, deadline, account and reference above your answer: \(g.bedrag)\(g.termijn.map { ", " + $0 } ?? ""). Don't repeat them and don't call any other amount due or already paid. The user is the person the letter is addressed to: speak to them as you. Say in one sentence who sent the bill (the sender at the top) and what for. Then mention what else the letter asks or advises, such as forwarding something or calling; don't repeat the payment deadline. Don't invent steps that aren't in it.)"
    return regel
  }

  /// Na het antwoord (doorlichting 23 okt): het model schreef de gegevens uit de kop soms toch over, en dan fout ("DE0000…" met
  /// cijfers te weinig), of noemde een ander bedrag als betaald. Zinnen met een ander rekeningnummer of bedrag dan in de kop,
  /// of met "al betaald", gaan eruit, net als een zin die al eerder stond. Ook een gevolg dat niet in de brief staat ("anders
  /// krijg je een boete", meting 23 okt). De kop zelf raakt dit niet.
  static func naAntwoord(_ a: String, _ g: Gegevens, document: String = "") -> String {
    let ibanIn = try! NSRegularExpression(pattern: "\\b[A-Z]{2}\\d{2}[ 0-9A-Z]{8,}")
    let betaald = re("al betaald|reeds betaald|already paid|bereits bezahlt|schon bezahlt")
    let gevolg = re("boete|incasso|deurwaarder|aanmaning|wettelijke rente|late fee|penalty|debt collect|mahngebühr|mahnung|inkasso|verzugszinsen")
    let inBrief = document.lowercased()
    func compact(_ s: String) -> String { s.filter { $0.isLetter || $0.isNumber }.uppercased() }
    /// "€ 145,00", "145.00 €" en "€145" zijn hetzelfde bedrag.
    func centen(_ s: String) -> String {
      let c = s.filter(\.isNumber)
      return s.range(of: "[.,]\\d{2}(?!\\d)", options: .regularExpression) != nil ? c : c + "00"
    }
    func alle(_ r: NSRegularExpression, _ s: String) -> [String] {
      r.matches(in: s, range: NSRange(s.startIndex..., in: s)).compactMap { Range($0.range, in: s).map { String(s[$0]) } }
    }
    var gezien = Set<String>()
    func houd(_ zin: String) -> Bool {
      let sleutel = compact(zin)
      if sleutel.count > 20 && !gezien.insert(sleutel).inserted { return false }
      if eerste(betaald, in: zin) != nil { return false }
      if let w = eerste(gevolg, in: zin), !inBrief.contains(w.lowercased()) { return false }
      // Een rekeningnummer mag alleen het nummer uit de kop zijn, volledig.
      if alle(ibanIn, zin).contains(where: { g.rekening == nil || !compact($0).hasPrefix(compact(g.rekening!)) }) { return false }
      if alle(bedragRe, zin).contains(where: { centen($0) != centen(g.bedrag) }) { return false }
      // Een betaaldatum die niet uit de brief komt (K11: "De factuur moet op 20 november 2026 worden betaald" bij een
      // rekening zonder termijn, 3 van 3 keer). Alleen zinnen over betalen of een termijn, met een datum erin.
      if eerste(overTermijn, in: zin) != nil {
        let genoemd = alle(re(datum), zin).map(compact)
        let mag = (g.termijn ?? "").components(separatedBy: " of ").map(compact) + (g.uiterlijk.map { u in ["nl", "en", "de"].map { compact(dagTekst(u, taal: $0)) } } ?? [])
        if genoemd.contains(where: { d in !mag.contains(where: { !$0.isEmpty && ($0.contains(d) || d.contains($0)) }) }) { return false }
      }
      return true
    }
    let regels = a.components(separatedBy: "\n").map { regel -> String in
      let zinnen = regel.replacingOccurrences(of: "(?<=[.!?])\\s+", with: "\u{0}", options: .regularExpression).components(separatedBy: "\u{0}")
      let over = zinnen.filter(houd)
      return over.count == zinnen.count ? regel : over.joined(separator: " ")
    }
    return regels.joined(separator: "\n").replacingOccurrences(of: "\n{3,}", with: "\n\n", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
  }
}
