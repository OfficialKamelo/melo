// Termijnen uit mail en papier (18 nov 2026, dagfuncties stap 2): tot wanneer je iets terug kunt sturen (Retour), tot wanneer
// de garantie loopt (Garantie) en wanneer een document verloopt (Verloopt: paspoort, rijbewijs, ID-kaart, verzekering,
// contract). Hier alleen de regels, zonder model of agenda. Hoofdregel: een datum staat letterlijk in de tekst, of is een
// som van een datum en een termijn die er allebei letterlijk staan (of de wettelijke 14 dagen). Dan zegt de notitie hoe.
// Bij twijfel (twee datums, geen termijn, reclame, annulering, al voorbij) geen kaart.
// Alleen Foundation, gedeeld door iPhone en Mac. Toets: sh toets-termijnvondsten.sh.
import Foundation

enum TermijnLezen {
  static func re(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  static func heeft(_ rx: NSRegularExpression, _ s: String) -> Bool { rx.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) != nil }

  /// De datums die direct (binnen `ruimte` tekens, zonder zinseinde) na een van de woorden in `rx` staan. Uniek, als dag.
  static func datumsNa(_ rx: NSRegularExpression, in tekst: String, ruimte: Int = 40, nu: Date, _ k: Calendar) -> [Date] {
    let t = tekst as NSString
    let alle = BronZin.datums(in: tekst)
    var uit: [Date] = []
    for m in rx.matches(in: tekst, range: NSRange(location: 0, length: t.length)) {
      let eind = m.range.location + m.range.length
      for d in alle where d.r.location >= eind && d.r.location - eind <= ruimte {
        let tussen = t.substring(with: NSRange(location: eind, length: d.r.location - eind))
        // Geen zinseinde ertussen (wel een dubbele punt, een regeleinde na een kop als "Geldig tot" en een schuine streep).
        if tussen.range(of: #"[.!?](\s|$)"#, options: .regularExpression) != nil { continue }
        if tussen.filter({ $0 == "\n" }).count > 1 { continue }
        guard let dag = BronZin.alsDatum(d, nu: nu, k).map({ k.startOfDay(for: $0) }) else { continue }
        if !uit.contains(dag) { uit.append(dag) }
        break   // alleen de eerste datum na dit woord
      }
    }
    return uit
  }

  static func datumTekst(_ d: Date, taal: String) -> String {
    let f = DateFormatter(); f.locale = (MeloTaal(rawValue: taal) ?? .en).locale; f.dateStyle = .long; f.timeStyle = .none
    return f.string(from: d)
  }

  /// Melding zoveel dagen vooraf om 09:00 (een hele dag begint om 00:00).
  static func dagenVooraf(_ n: Int) -> TimeInterval { TimeInterval(n) * 86400 - 9 * 3600 }
}

// MARK: Retour

enum Retouren {
  struct Retour: Equatable, Codable, Sendable {
    /// De winkel ("Coolblue").
    var naam: String
    /// Laatste dag om terug te sturen (begin van de dag).
    var tot: Date
    /// true: de mail noemt geen termijn; Melo rekent met de wettelijke bedenktijd van 14 dagen vanaf de maildatum.
    var wettelijk: Bool
    /// Melding zoveel seconden vooraf (3 dagen, om 09:00).
    var vooraf: TimeInterval
    /// Hoe de dag er komt: de zin uit de mail, of de som.
    var notitie: String
  }

  /// Een bestelling of verzending (niet: een retour die al loopt, een annulering, reclame).
  static let bestelRx = TermijnLezen.re(#"\b(besteld|bestelling\w*|bestelnummer|ordernummer|verzonden|onderweg|wordt bezorgd|je pakket|uw pakket|order(nummer| number| confirmation| #)?|shipped|dispatched|on its way|bestellung\w*|bestellnummer|versandt|versendet|unterwegs)\b"#)
  static let nietRx = TermijnLezen.re(#"\b(geannuleerd|annulering|retour\b.{0,40}\bontvangen|terugbetaling (volgt|is|wordt|staat)|bedrag (wordt|is) teruggestort|cancel+ed|refunded|refund (is |has been )?(issued|processed|on its way)|your refund|return (received|processed)|storniert|erstattung (ist|wurde|erfolgt)|r(ü|ue)cksendung\b.{0,40}\b(erhalten|eingegangen)|niet retourneerbaar|geen retour|kan niet worden geretourneerd|non-?returnable|no returns|final sale|vom umtausch ausgeschlossen|nicht rückgabefähig)\b"#)
  static let reclameRx = TermijnLezen.re(MailRegels.sterkeReclame)
  /// "Retourneren kan tot 18 december 2026", "return by 2 January 2027", "Rückgabe bis zum 3. Januar 2027".
  static let totRx = TermijnLezen.re(#"\b(retourneren kan tot( en met)?|retourneren tot( en met)?|terugsturen (kan )?tot( en met)?|retour(termijn)? (loopt )?tot( en met)?|uiterlijk retourneren op|return(s)? (by|until|before)|returnable until|eligible for return until|r(ü|ue)ckgabe bis( zum)?|zur(ü|ue)cksenden bis( zum)?|r(ü|ue)cksendung bis( zum)?)\b"#)
  /// "30 dagen bedenktijd", "retourtermijn van 30 dagen", "100 dagen retour", "30-day returns", "30 Tage Rückgaberecht".
  static let duurRx = TermijnLezen.re(#"(?:(\d{1,3})[\s-]+(?:dagen|days?|tage)\s+(?:bedenktijd|retour\w*|om (?:te )?retourneren|om terug te sturen|returns?|to return|r(?:ü|ue)ckgabe\w*|zur(?:ü|ue)ck|umtausch\w*)|(?:bedenktijd|retourtermijn|return (?:period|window)|r(?:ü|ue)ckgabefrist)\s+(?:van|of|von)\s+(\d{1,3})\s+(?:dagen|days|tagen?))"#)

  static func lees(_ tekst: String, naam: String, maildatum: Date, taal: String = MeloTaal.nu.rawValue, nu: Date = Date(),
                   kalender k: Calendar = .current) -> Retour? {
    guard TermijnLezen.heeft(bestelRx, tekst), !TermijnLezen.heeft(nietRx, tekst), !TermijnLezen.heeft(reclameRx, tekst) else { return nil }
    let vandaag = k.startOfDay(for: nu), basis = k.startOfDay(for: maildatum)
    let winkel = naam.trimmingCharacters(in: .whitespacesAndNewlines)
    return MeloTaal.$vraag.withValue(MeloTaal(rawValue: taal) ?? .en) { () -> Retour? in
      // 1. Een datum na "retourneren kan tot": die geldt. Twee verschillende: twijfel, geen kaart.
      let genoemd = TermijnLezen.datumsNa(totRx, in: tekst, nu: nu, k)
      if genoemd.count > 1 { return nil }
      if let d = genoemd.first {
        guard d >= vandaag else { return nil }
        let zin = BronZin.voorAfspraak(tekst, begin: d, metTijd: false, kalender: k).map { "“" + BronZin.opEenRegel($0.zin) + "”" } ?? ""
        return Retour(naam: winkel, tot: d, wettelijk: false, vooraf: TermijnLezen.dagenVooraf(3), notitie: zin)
      }
      // 2. Een termijn in dagen ("30 dagen bedenktijd"): vanaf de maildatum. Twee verschillende termijnen: geen kaart.
      let t = tekst as NSString
      var termijnen: [Int] = []
      for m in duurRx.matches(in: tekst, range: NSRange(location: 0, length: t.length)) {
        let r = m.range(at: 1).location != NSNotFound ? m.range(at: 1) : m.range(at: 2)
        if let n = Int(t.substring(with: r)), (1...365).contains(n), !termijnen.contains(n) { termijnen.append(n) }
      }
      if termijnen.count > 1 { return nil }
      let n = termijnen.first ?? 14
      let wettelijk = termijnen.isEmpty
      // De wettelijke bedenktijd begint pas bij ontvangst; vanaf de maildatum rekenen is dus nooit te laat.
      guard let tot = k.date(byAdding: .day, value: n, to: basis), tot >= vandaag else { return nil }
      let vanaf = TermijnLezen.datumTekst(basis, taal: taal)
      let notitie = wettelijk
        ? L("Wettelijke bedenktijd: 14 dagen. Melo rekent vanaf de mail (\(vanaf)); vanaf ontvangst heb je soms iets langer.",
            "Legal cooling-off period: 14 days. Melo counts from the email (\(vanaf)); from delivery you may have a little longer.",
            "Gesetzliche Widerrufsfrist: 14 Tage. Melo rechnet ab der Mail (\(vanaf)); ab Erhalt hast du eventuell etwas länger.")
        : L("Berekend: \(n) dagen vanaf de mail (\(vanaf)).", "Worked out: \(n) days from the email (\(vanaf)).",
            "Berechnet: \(n) Tage ab der Mail (\(vanaf)).")
      return Retour(naam: winkel, tot: tot, wettelijk: wettelijk, vooraf: TermijnLezen.dagenVooraf(3), notitie: notitie)
    }
  }

  static func kop(_ r: Retour) -> String {
    L("Retour", "Return", "Rückgabe") + (r.naam.isEmpty ? "" : ": " + r.naam)
  }
}

// MARK: Garantie

enum Garanties {
  struct Garantie: Equatable, Codable, Sendable {
    var naam: String
    /// Laatste dag van de garantie.
    var tot: Date
    /// De termijn in maanden als de tekst hem noemt (24 bij "2 jaar garantie"), anders nil (dan stond er een einddatum).
    var maanden: Int?
    var vooraf: TimeInterval
    var notitie: String
  }

  /// Een bon of factuur (een aankoop), niet een aanbieding om garantie bij te kopen.
  static let aankoopRx = TermijnLezen.re(#"\b(factuur|bon|kassabon|aankoopbewijs|bestelling\w*|besteld|ordernummer|bedankt voor je aankoop|invoice|receipt|order (confirmation|number)|purchase|rechnung|kassenbon|kaufbeleg|bestellung\w*)\b"#)
  static let garantieRx = TermijnLezen.re(#"\b(garantie\w*|warranty|guarantee|gew(ä|ae)hrleistung|herstellergarantie)\b"#)
  static let reclameRx = TermijnLezen.re(MailRegels.sterkeReclame + #"|\b(koop|sluit) (nu |direct )?(extra |verlengde )?garantie|\b(buy|add) (an )?extended warranty|garantie (bijkopen|verlengen voor)"#)
  static let totRx = TermijnLezen.re(#"\b(garantie (loopt |geldig )?tot( en met)?|garantie verloopt op|garantie eindigt op|warranty (valid )?(until|expires( on)?|ends( on)?)|guaranteed until|garantie (bis|endet am|gültig bis))\b"#)
  static let duurRx = TermijnLezen.re(#"(?:(\d{1,2}|een|één|twee|drie|vier|vijf|one|two|three|four|five|ein|zwei|drei|vier|fünf)[\s-]+(jaar|jaren|maanden|maand|years?|months?|jahre?n?|monate?n?)\s+(?:\w+\s+){0,2}?(?:garantie\w*|warranty|guarantee|gew(?:ä|ae)hrleistung)|(?:garantie\w*|warranty|guarantee|gew(?:ä|ae)hrleistung)\s*(?::|van|of|von|\()?\s*(\d{1,2}|een|één|twee|drie|vier|vijf|one|two|three|four|five|ein|zwei|drei|vier|fünf)[\s-]+(jaar|jaren|maanden|maand|years?|months?|jahre?n?|monate?n?))"#)
  static let aankoopDatumRx = TermijnLezen.re(#"\b(aankoopdatum|factuurdatum|besteldatum|datum aankoop|purchase date|invoice date|order date|kaufdatum|rechnungsdatum|bestelldatum)\b"#)
  static let getal: [String: Int] = ["een": 1, "één": 1, "twee": 2, "drie": 3, "vier": 4, "vijf": 5, "one": 1, "two": 2, "three": 3,
                                     "four": 4, "five": 5, "ein": 1, "zwei": 2, "drei": 3, "fünf": 5]

  static func lees(_ tekst: String, naam: String, maildatum: Date, taal: String = MeloTaal.nu.rawValue, nu: Date = Date(),
                   kalender k: Calendar = .current) -> Garantie? {
    guard TermijnLezen.heeft(aankoopRx, tekst), TermijnLezen.heeft(garantieRx, tekst), !TermijnLezen.heeft(reclameRx, tekst),
          !TermijnLezen.heeft(Retouren.nietRx, tekst) || TermijnLezen.heeft(totRx, tekst) else { return nil }
    let vandaag = k.startOfDay(for: nu)
    let winkel = naam.trimmingCharacters(in: .whitespacesAndNewlines)
    return MeloTaal.$vraag.withValue(MeloTaal(rawValue: taal) ?? .en) { () -> Garantie? in
      let genoemd = TermijnLezen.datumsNa(totRx, in: tekst, nu: nu, k)
      if genoemd.count > 1 { return nil }
      if let d = genoemd.first {
        guard d >= vandaag else { return nil }
        let zin = BronZin.voorAfspraak(tekst, begin: d, metTijd: false, kalender: k).map { "“" + BronZin.opEenRegel($0.zin) + "”" } ?? ""
        return Garantie(naam: winkel, tot: d, maanden: nil, vooraf: TermijnLezen.dagenVooraf(28), notitie: zin)
      }
      let t = tekst as NSString
      var termijnen: [Int] = []
      for m in duurRx.matches(in: tekst, range: NSRange(location: 0, length: t.length)) {
        let (gi, ei) = m.range(at: 1).location != NSNotFound ? (1, 2) : (3, 4)
        let g = t.substring(with: m.range(at: gi)).lowercased(), e = t.substring(with: m.range(at: ei)).lowercased()
        guard let n = Int(g) ?? getal[g] else { continue }
        let maanden = e.hasPrefix("j") || e.hasPrefix("y") ? n * 12 : n
        if (1...120).contains(maanden), !termijnen.contains(maanden) { termijnen.append(maanden) }
      }
      guard termijnen.count == 1, let maanden = termijnen.first else { return nil }
      // Vanaf de aankoopdatum als die er staat (één), anders de datum van de mail.
      let aankoop = TermijnLezen.datumsNa(aankoopDatumRx, in: tekst, nu: nu, k)
      guard aankoop.count <= 1 else { return nil }
      let basis = aankoop.first ?? k.startOfDay(for: maildatum)
      guard let einde = k.date(byAdding: .month, value: maanden, to: basis), let tot = k.date(byAdding: .day, value: -1, to: einde),
            tot >= vandaag else { return nil }
      let vanaf = TermijnLezen.datumTekst(basis, taal: taal)
      let duur = maanden % 12 == 0 ? L("\(maanden / 12) jaar", "\(maanden / 12) year\(maanden == 12 ? "" : "s")", "\(maanden / 12) Jahr\(maanden == 12 ? "" : "e")")
                                   : L("\(maanden) maanden", "\(maanden) months", "\(maanden) Monate")
      let notitie = aankoop.isEmpty
        ? L("Berekend: \(duur) garantie vanaf de mail (\(vanaf)).", "Worked out: \(duur) warranty from the email (\(vanaf)).", "Berechnet: \(duur) Garantie ab der Mail (\(vanaf)).")
        : L("Berekend: \(duur) garantie vanaf de aankoopdatum (\(vanaf)).", "Worked out: \(duur) warranty from the purchase date (\(vanaf)).", "Berechnet: \(duur) Garantie ab dem Kaufdatum (\(vanaf)).")
      return Garantie(naam: winkel, tot: tot, maanden: maanden, vooraf: TermijnLezen.dagenVooraf(28), notitie: notitie)
    }
  }

  static func kop(_ g: Garantie) -> String {
    L("Garantie loopt af", "Warranty ends", "Garantie endet") + (g.naam.isEmpty ? "" : ": " + g.naam)
  }
}

// MARK: Verloopt (document)

enum Verloopt {
  enum Soort: String, Codable, Sendable { case paspoort, idkaart, rijbewijs, verzekering, contract, document }

  struct Verloop: Equatable, Codable, Sendable {
    var soort: Soort
    /// De laatste geldige dag.
    var tot: Date
    /// Melding vooraf: paspoort en ID-kaart 12 weken (een nieuwe aanvragen duurt), de rest 8 weken.
    var vooraf: TimeInterval
    var titel: String
  }

  static let totRx = TermijnLezen.re(#"\b(geldig tot( en met)?|geldigheidsdatum|vervaldatum|verloopt op|vervalt op|einddatum|loopt af op|loopt tot( en met)?|date of expiry|expiry date|expiration date|expires( on)?|valid (until|thru|through|to)|g(ü|ue)ltig bis( zum)?|ablaufdatum|l(ä|ae)uft ab am|endet am|vertragsende|date d'expiration)\b"#)
  static let soorten: [(Soort, NSRegularExpression)] = [
    (.paspoort, TermijnLezen.re(#"\b(paspoort|passport|reisepass|passeport)\b"#)),
    (.idkaart, TermijnLezen.re(#"\b(identiteitskaart|id-kaart|id kaart|identity card|id card|personalausweis|carte d'identit)"#)),
    (.rijbewijs, TermijnLezen.re(#"\b(rijbewijs|driving licen[cs]e|driver'?s licen[cs]e|f(ü|ue)hrerschein)\b"#)),
    (.verzekering, TermijnLezen.re(#"\b(verzekering\w*|polis\w*|insurance|policy|versicherung\w*|police)\b"#)),
    (.contract, TermijnLezen.re(#"\b(contract\w*|overeenkomst|huurcontract|lease|agreement|vertrag\w*|mietvertrag)\b"#)),
  ]

  /// Papier mag ook een paspoort zijn waar maand en jaar dubbel staan: "12 MAA/MAR 2031" wordt "12 MAR 2031".
  static func schoon(_ tekst: String) -> String {
    tekst.replacingOccurrences(of: #"\b([A-Za-zÄÖÜäöü]{3,4})/([A-Za-z]{3,4})\b"#, with: "$2", options: .regularExpression)
  }

  /// De einddatum van een document, of nil: geen of meer dan één einddatum, of al voorbij.
  static func lees(_ tekst: String, nu: Date = Date(), taal: String = MeloTaal.nu.rawValue, kalender k: Calendar = .current) -> Verloop? {
    let s = schoon(tekst)
    let dagen = TermijnLezen.datumsNa(totRx, in: s, ruimte: 50, nu: nu, k)
    guard dagen.count == 1, let tot = dagen.first, tot >= k.startOfDay(for: nu) else { return nil }
    let soort = soorten.first { TermijnLezen.heeft($0.1, s) }?.0 ?? .document
    let weken = soort == .paspoort || soort == .idkaart ? 12 : 8
    return MeloTaal.$vraag.withValue(MeloTaal(rawValue: taal) ?? .en) {
      let wat: String
      switch soort {
      case .paspoort: wat = L("Paspoort", "Passport", "Reisepass")
      case .idkaart: wat = L("ID-kaart", "ID card", "Personalausweis")
      case .rijbewijs: wat = L("Rijbewijs", "Driving licence", "Führerschein")
      case .verzekering: wat = L("Verzekering", "Insurance", "Versicherung")
      case .contract: wat = L("Contract", "Contract", "Vertrag")
      case .document: wat = L("Document", "Document", "Dokument")
      }
      return Verloop(soort: soort, tot: tot, vooraf: TimeInterval(weken * 7) * 86400 - 9 * 3600,
                     titel: wat + " " + L("verloopt", "expires", "läuft ab"))
    }
  }
}
