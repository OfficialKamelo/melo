// Na de aankoop op de iPhone (28 nov 2026, Muse-functies stap 18): bestelstatus uit een mailkop, een pakketmail die om geld
// vraagt, track & trace alleen naar vaste vervoerders, de bedenktijd en wanneer die niet geldt, retour in stappen en de kaart
// voor een retourlabel of een vraag aan de winkel. Dezelfde regels als NaAankoop.swift van de Mac, zonder de browser (de iPhone
// heeft geen webklusjes; productvragen uit de gegevens van de winkel zitten alleen op de Mac). Alleen Foundation.
import Foundation

enum NaAankoopRx {
  static func treft(_ p: String, _ s: String) -> Bool { s.range(of: p, options: [.regularExpression, .caseInsensitive]) != nil }
}

// MARK: (d) na de aankoop

enum NaAankoop {
  /// Alleen deze vervoerders krijgen een link (veiligheidscheck pentest).
  static let vervoerders: Set<String> = ["postnl.nl", "dhl.com", "dhlparcel.nl", "dpd.com", "gls-group.com", "ups.com", "budbee.com"]
  /// Een track & trace-link alleen met https naar een vervoerder op de lijst, en alleen voor een bestelling die Melo zelf zag.
  static func trackLink(_ ruw: String?, bestelling bekend: Bool) -> URL? {
    guard bekend, let r = ruw, let u = URL(string: r), u.scheme == "https", let h = u.host()?.lowercased(),
          vervoerders.contains(where: { h == $0 || h.hasSuffix("." + $0) }) else { return nil }
    return u
  }
  /// Track & trace-links uit de tekst van een mail (stap 18): alleen https naar een vervoerder op de lijst, en alleen als de
  /// mail een bestelnummer noemt dat Melo zelf op zijn eigen bon zag. Links uit een mail zijn gegevens: Melo opent ze niet
  /// zelf, jij tikt.
  static func trackLinks(inMail tekst: String, bekend bestelnummers: Set<String>) -> [URL] {
    guard !bestelnummers.isEmpty, bestelnummers.contains(where: { $0.count >= 4 && tekst.localizedCaseInsensitiveContains($0) }),
          let d = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return [] }
    var gezien = Set<String>()
    return d.matches(in: tekst, range: NSRange(tekst.startIndex..., in: tekst)).compactMap { $0.url }
      .compactMap { trackLink($0.absoluteString, bestelling: true) }
      .filter { gezien.insert($0.absoluteString).inserted }
  }

  /// Wat er naar de winkel gaat bij een retourlabel of een vraag (stap 18): op de kaart, zodat je het ziet.
  struct Contact: Equatable, Sendable {
    enum Soort: String, Sendable { case retourlabel, vraag }
    var soort: Soort
    var winkel: String
    var bestelnummer: String
    var naam: String
    var adres: String
    var vraag: String = ""
    /// De regels "wat gaat er weg", in deze volgorde. Leeg veld: "(vul je zelf in)".
    var gegevens: [String] {
      let leeg = L("(vul je zelf in)", "(fill in yourself)", "(selbst ausfüllen)")
      var r = [L("Bestelnummer: ", "Order number: ", "Bestellnummer: ") + (bestelnummer.isEmpty ? leeg : bestelnummer),
               L("Naam: ", "Name: ", "Name: ") + (naam.isEmpty ? leeg : naam)]
      if soort == .retourlabel { r.append(L("Adres: ", "Address: ", "Adresse: ") + (adres.isEmpty ? leeg : adres)) }
      if soort == .vraag { r.append(L("Je vraag: ", "Your question: ", "Deine Frage: ") + vraag) }
      return r
    }
    var titel: String {
      soort == .retourlabel ? L("Retourlabel vragen bij \(winkel)?", "Ask \(winkel) for a return label?", "Retourenetikett anfragen?")
                            : L("\(winkel) iets vragen?", "Ask \(winkel) something?", "\(winkel) etwas fragen?")
    }
    /// De mail die jij verstuurt (concept in Mail, na je ja).
    var mail: (onderwerp: String, tekst: String) {
      soort == .retourlabel
        ? (L("Retour bestelling \(bestelnummer)", "Return order \(bestelnummer)", "Retoure \(bestelnummer)"),
           L("Beste \(winkel),\n\nIk wil bestelling \(bestelnummer) terugsturen binnen de bedenktijd. Wilt u mij een retourlabel sturen?\n\nNaam: \(naam)\nAdres: \(adres)\n\nMet vriendelijke groet,\n\(naam)",
                      "Dear \(winkel),\n\nI'd like to return order \(bestelnummer) within the withdrawal period. Could you send me a return label?\n\nName: \(naam)\nAddress: \(adres)\n\nKind regards,\n\(naam)", ""))
        : (L("Vraag over bestelling \(bestelnummer)", "Question about order \(bestelnummer)", "Frage zu \(bestelnummer)"),
           L("Beste \(winkel),\n\n\(vraag)\n\nBestelnummer: \(bestelnummer)\n\nMet vriendelijke groet,\n\(naam)",
                      "Dear \(winkel),\n\n\(vraag)\n\nOrder number: \(bestelnummer)\n\nKind regards,\n\(naam)", ""))
    }
    /// Voor de poort: precies deze inhoud, naar deze winkel.
    var handeling: Handeling {
      Handeling(soort: .versturen, dienst: "winkel", doelen: [bestelnummer], aan: [winkel], actie: soort.rawValue, account: winkel, inhoud: Poort.afdruk(mail.tekst),
                uitgaand: mail.onderwerp + "\n" + mail.tekst)
    }
  }

  /// Een bestelnummer uit het onderwerp van een mail ("Je bestelling 1234567 is verzonden", "Order #A-98765"). Nil: niet te zien.
  static func bestelnummer(uitOnderwerp t: String) -> String? {
    guard let r = try? NSRegularExpression(pattern: #"(?i)(bestelling|bestelnummer|ordernummer|order)\s*(nr\.?|nummer)?\s*[:#]?\s*([A-Z0-9][A-Z0-9-]{4,})"#),
          let m = r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), let g = Range(m.range(at: 3), in: t), t[g].contains(where: \.isNumber) else { return nil }
    return String(t[g])
  }

  /// Een pakketmail die om geld vraagt (verzendkosten, douane, "nog € 1,99"): nooit betalen, een waarschuwing.
  static func pakketVraagtGeld(_ tekst: String) -> String? {
    guard NaAankoopRx.treft(#"(?i)(pakket|zending|parcel|delivery|bezorging)"#, tekst), NaAankoopRx.treft(#"(?i)(betaal|betalen|pay|kosten|fee|douane|customs|€\s?\d)"#, tekst) else { return nil }
    return L("Deze pakketmail vraagt om geld. Melo betaalt nooit vanuit een pakketmail; vaak is het oplichting. Kijk zelf op de site van de vervoerder.",
                      "This parcel email asks for money. Melo never pays from a parcel email; it's often a scam.", "Diese Paketmail will Geld.")
  }

  enum Stand: String, Sendable { case besteld, verzonden, bezorgd, retour }
  /// De stand uit het onderwerp van een mail van de winkel of de vervoerder.
  static func stand(_ onderwerp: String) -> Stand? {
    let t = onderwerp.lowercased()
    if NaAankoopRx.treft(#"(retour|terugbetaling|refund|return)"#, t) { return .retour }
    if NaAankoopRx.treft(#"(bezorgd|afgeleverd|delivered|zugestellt)"#, t) { return .bezorgd }
    if NaAankoopRx.treft(#"(verzonden|onderweg|shipped|on its way|unterwegs|track)"#, t) { return .verzonden }
    if NaAankoopRx.treft(#"(bestelling (ontvangen|bevestigd|geplaatst)|order (confirmed|received)|bedankt voor je bestelling)"#, t) { return .besteld }
    return nil
  }

  /// Wanneer de bedenktijd niet geldt (art. 6:230p BW), of nil.
  static func geenBedenktijd(_ product: String) -> String? {
    let t = product.lowercased()
    let regels: [(String, String)] = [
      (#"(op maat|maatwerk|gepersonaliseerd|graveer|bedrukt met|custom)"#, L("Op maat gemaakt: hier geldt geen bedenktijd.", "Made to measure: no withdrawal period.", "Maßanfertigung.")),
      (#"(eten|voedsel|maaltijd|bloemen|vers|boodschappen|food|groceries)"#, L("Eten en verse producten: hier geldt geen bedenktijd.", "Food and fresh products: no withdrawal period.", "Lebensmittel.")),
      (#"(hygiëne|hygiene|ondergoed|badkleding|cosmetica|tandenborstel|make-?up)"#, L("Hygiëneproducten: na openen geldt de bedenktijd niet meer.", "Hygiene products: once opened there's no withdrawal period.", "Hygieneartikel.")),
      (#"(ticket|kaartje|concert|voorstelling|wedstrijd|festival|toegangsbewijs)"#, L("Kaartjes voor een datum: hier geldt geen bedenktijd.", "Tickets for a date: no withdrawal period.", "Tickets.")),
    ]
    return regels.first { NaAankoopRx.treft($0.0, t) }?.1
  }

  /// De laatste dag om te herroepen (14 dagen na ontvangst) en de dag ervoor ("Houd je hem?").
  static func bedenktijd(ontvangen: Date, kalender k: Calendar = .current) -> (laatste: Date, vraag: Date) {
    let laatste = k.date(byAdding: .day, value: 14, to: k.startOfDay(for: ontvangen))!
    return (laatste, k.date(byAdding: .day, value: -1, to: laatste)!)
  }
  /// De zin voor de gewone agendakaart (Plannen), zodat jij hem met Zet erin goedkeurt.
  static func agendaZin(winkel: String, product: String, ontvangen: Date, kalender k: Calendar = .current, taal: String = "nl") -> String {
    let b = bedenktijd(ontvangen: ontvangen, kalender: k)
    let f = { (d: Date) in d.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: taal))) }
    return L("Zet in mijn agenda: \(f(b.laatste)) de hele dag \"Laatste dag om \(product) terug te sturen naar \(winkel)\", en herinner me \(f(b.vraag)) om 19:00: \"Houd je \(product)?\"",
                      "Add to my calendar: all day on \(f(b.laatste)) \"Last day to return \(product) to \(winkel)\", and remind me on \(f(b.vraag)) at 19:00: \"Keeping \(product)?\"", "")
  }

  /// Retour in stappen. Melo doet niets zelf: een retourlabel of "vraag de winkel" gaat via een kaart met jouw ja.
  static func retourStappen(winkel: String) -> [String] {
    [L("Meld de retour aan bij \(winkel) (via je account of het retourformulier).", "Register the return with \(winkel).", "Retoure anmelden."),
     L("Pak het in, met de bon of het bestelnummer erbij.", "Pack it, with the receipt or order number.", "Einpacken."),
     L("Breng het naar het afgiftepunt dat \(winkel) noemt en bewaar het bewijs van verzending.", "Drop it off where \(winkel) says and keep the proof of postage.", "Abgeben."),
     L("Je geld moet binnen 14 dagen na je herroeping terug zijn.", "Your money must be back within 14 days of withdrawing.", "Geld zurück in 14 Tagen.")]
  }
}

