// Wordt duurder (18 nov 2026: "doe de 6 andere er ook bij", functie 9). Een mail die zegt dat je abonnement of
// contract duurder wordt ("Vanaf 1 januari betaal je € 61,50 per maand") wordt een kaart: "Wordt € 4 duurder" met Zeg op.
// Hier alleen de regels, zonder model: de code leest de datum en de bedragen. Een kaart alleen als:
//   - de mail zegt dat de prijs omhoog gaat of verandert (niet: "je betaalt € 10", niet: een rekening, niet: reclame);
//   - er één ingangsdatum in de toekomst staat, na "per", "vanaf", "met ingang van", "from", "ab";
//   - er een nieuw bedrag staat, of een stijging ("€ 4 duurder", "€ 4 meer"). Een verlaging geeft geen kaart.
// Nooit een bedrag dat niet letterlijk in de mail staat. Alleen Foundation. Toets: sh toets-dagfuncties.sh.
import Foundation

enum Prijswijzigingen {
  struct Wijziging: Equatable, Codable, Sendable {
    /// De naam van de afzender ("Ziggo").
    var naam: String
    /// Vanaf deze dag (begin van de dag).
    var per: Date
    /// Zoals in de mail: "€ 57,50". Nil als de mail het oude bedrag niet noemt.
    var oud: String?
    /// Zoals in de mail: "€ 61,50". Nil als de mail alleen de stijging noemt.
    var nieuw: String?
    /// "€ 4,00", berekend uit oud en nieuw, of zoals in de mail ("€ 4 duurder").
    var meer: String?
    /// "per maand" als de mail het noemt.
    var termijn: String?
    var notitie: String
    /// Het domein van de afzender ("mail.ziggo.nl"), voor Zeg op (koppel). Nil in oudere bewaarde vondsten.
    var domein: String? = nil
  }

  static let wijzigRx = try! NSRegularExpression(pattern:
    #"\b(prijs\w*|tarie\w*|maandbedrag|kosten|abonnementsgeld|contributie|premie)\b.{0,60}\b(verhoog\w*|wijzig\w*|aangepast|aanpass\w*|stijg\w*|gaat omhoog|omhoog|duurder|verander\w*)\b|\b(wijzig\w*|verhoog\w*|stijg\w*|verander\w*)\b.{0,30}\b(prijs\w*|tarie\w*|premie|contributie)\b|\b(prijsverhoging|tariefswijziging|prijswijziging|tariefaanpassing|prijsaanpassing|indexatie|price (increase|change)|new price|preiserh(ö|oe)hung|preisanpassung|neuer preis)\b|\bduurder\b"#,
    options: [.caseInsensitive, .dotMatchesLineSeparators])
  /// De mail zegt zelf dat het omhoog gaat. Dan mag de volgorde van de bedragen andersom ("wordt € 61,50, nu € 57,50").
  static let omhoogRx = try! NSRegularExpression(pattern: #"\b(verhoog\w*|verhoging|prijsverhoging|duurder|stijg\w*|omhoog|increas\w*|price rise|going up|goes up|\w*erh(ö|oe)h\w*|\w*verhoging|teurer|steig\w*)\b"#, options: [.caseInsensitive])
  static let omlaagRx = try! NSRegularExpression(pattern: #"\b(goedkoper|verlaag\w*|omlaag|lager|cheaper|decrease|reduced|günstiger|senk\w*)\b"#, options: [.caseInsensitive])
  static let reclameRx = try! NSRegularExpression(pattern: #"\b(aanbieding|actie|korting|nu voor|black friday|sale|deal|angebot)\b"#, options: [.caseInsensitive])
  static let perRx = try! NSRegularExpression(pattern: #"\b(per|vanaf|met ingang van|ingaande|from|starting|as of|effective|ab dem|ab)\s*$"#, options: [.caseInsensitive])
  static let bedragRx = try! NSRegularExpression(pattern: #"(?:€|EUR)\s?(\d{1,4}(?:[.,]\d{2})?)|(\d{1,4}[.,]\d{2})\s?(?:euro|EUR|€)"#, options: [.caseInsensitive])
  static let meerRx = try! NSRegularExpression(pattern: #"(?:€|EUR)\s?(\d{1,4}(?:[.,]\d{2})?)\s*(?:per maand\s*)?(duurder|meer|extra|more|mehr|teurer)"#, options: [.caseInsensitive])
  static let termijnRx = try! NSRegularExpression(pattern: #"\b(per (maand|jaar|week|4 weken|kwartaal)|per month|per year|a month|pro monat|im monat|pro jahr)\b"#, options: [.caseInsensitive])

  static func centen(_ s: String) -> Int? {
    let t = s.replacingOccurrences(of: ",", with: ".")
    guard let d = Double(t) else { return nil }
    return Int((d * 100).rounded())
  }
  static func euro(_ c: Int) -> String {
    String(format: "€ %d,%02d", c / 100, c % 100)
  }

  static func lees(_ tekst: String, naam: String, nu: Date = Date(), kalender k: Calendar = .current) -> Wijziging? {
    let alles = NSRange(tekst.startIndex..., in: tekst)
    guard wijzigRx.firstMatch(in: tekst, range: alles) != nil, omlaagRx.firstMatch(in: tekst, range: alles) == nil,
          reclameRx.firstMatch(in: tekst, range: alles) == nil else { return nil }
    let t = tekst as NSString
    let vandaag = k.startOfDay(for: nu)
    // De ingangsdatum: een datum met "per/vanaf/…" vlak ervoor. Precies één, in de toekomst.
    var datums: [Date] = []
    for d in BronZin.datums(in: tekst) {
      let begin = max(0, d.r.location - 24)
      let voor = t.substring(with: NSRange(location: begin, length: d.r.location - begin))
      guard perRx.firstMatch(in: voor, range: NSRange(voor.startIndex..., in: voor)) != nil,
            let dag = BronZin.alsDatum(d, nu: nu, k).map({ k.startOfDay(for: $0) }), dag > vandaag else { continue }
      if !datums.contains(dag) { datums.append(dag) }
    }
    guard datums.count == 1, let per = datums.first else { return nil }

    var bedragen: [String] = []
    for m in bedragRx.matches(in: tekst, range: alles) {
      let r = m.range(at: 1).location != NSNotFound ? m.range(at: 1) : m.range(at: 2)
      bedragen.append(t.substring(with: r))
    }
    var meer: String? = nil
    if let m = meerRx.firstMatch(in: tekst, range: alles), let c = centen(t.substring(with: m.range(at: 1))) { meer = euro(c) }
    var oud: String? = nil, nieuw: String? = nil
    // Zonder "duurder"-bedrag: twee verschillende bedragen, de tweede hoger = oud en nieuw. Eén bedrag = het nieuwe.
    // Andersom (eerst het nieuwe, dan het oude) alleen als de mail zelf zegt dat het omhoog gaat: dan is het hoogste nieuw.
    let uniek = bedragen.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
    if meer == nil {
      if uniek.count == 2, let a = centen(uniek[0]), let b = centen(uniek[1]), a != b {
        if b < a { guard omhoogRx.firstMatch(in: tekst, range: alles) != nil else { return nil } }
        let (laag, hoog) = (min(a, b), max(a, b))
        oud = euro(laag); nieuw = euro(hoog); meer = euro(hoog - laag)
      } else if uniek.count == 1, let b = centen(uniek[0]) {
        nieuw = euro(b)
      } else { return nil }
    } else if let laatste = uniek.last, let b = centen(laatste), euro(b) != meer {
      nieuw = euro(b)
    }
    let termijn = termijnRx.firstMatch(in: tekst, range: alles).map { t.substring(with: $0.range).lowercased() }
    let zin = BronZin.voorAfspraak(tekst, begin: per, metTijd: false, kalender: k).map { BronZin.opEenRegel($0.zin) }
    return Wijziging(naam: naam.trimmingCharacters(in: .whitespacesAndNewlines), per: per, oud: oud, nieuw: nieuw, meer: meer,
                     termijn: termijn, notitie: zin.map { "“" + $0 + "”" } ?? "")
  }

  /// "Wordt € 4,00 duurder" of "Nieuwe prijs € 61,50".
  static func kop(_ w: Wijziging) -> String {
    if let m = w.meer { return L("Wordt \(m) duurder", "Goes up by \(m)", "Wird \(m) teurer") }
    return L("Nieuwe prijs", "New price", "Neuer Preis") + (w.nieuw.map { " " + $0 } ?? "")
  }
}

// MARK: Zeg op (18 nov 2026, dagfuncties stap 5)
// Een prijswijziging hoort bij een abonnement uit je lijst (AbonnementOpslag, App/Abonnementen.swift) als het domein van de
// mail bij dat abonnement hoort (opzeglink of opzegadres), of anders als de naam gelijk is. Dan kan de kaart "Zeg op" tonen
// via Abonnementen.weg. Bij twijfel geen koppeling: twee abonnementen die passen, of een naam die past maar een domein dat
// niet bij dat abonnement hoort (een mail "van Ziggo" uit ziggo-betaal.com).
extension Prijswijzigingen {
  /// "Basic-Fit" en "BASIC FIT" worden "basicfit".
  static func plat(_ s: String) -> String { s.lowercased().filter { $0.isLetter || $0.isNumber } }

  /// Het hoofddomein dat bij een abonnement hoort, als de mail het noemde (opzeglink of opzegadres).
  static func domein(van a: Abonnement) -> String? {
    if let h = a.opzegLink?.host { return Abonnementen.hoofddomein(h.lowercased()) }
    if let m = a.opzegMail, let d = m.split(separator: "@").last { return Abonnementen.hoofddomein(String(d).lowercased()) }
    return nil
  }

  /// Het ene abonnement waar deze prijswijziging bij hoort, of nil.
  /// - Parameter domein: het domein van de afzender van de mail ("mail.ziggo.nl"), of nil.
  static func koppel(_ w: Wijziging, domein: String?, aan lijst: [Abonnement]) -> Abonnement? {
    let maildomein = domein.map { Abonnementen.hoofddomein($0.lowercased()) }
    if let md = maildomein {
      let opDomein = lijst.filter { Self.domein(van: $0) == md }
      if opDomein.count == 1 { return opDomein[0] }
      if opDomein.count > 1 { return nil }
    }
    let naam = plat(w.naam)
    guard naam.count >= 2 else { return nil }
    let opNaam = lijst.filter { a in
      let n = plat(a.naam)
      return n == naam || (min(n.count, naam.count) >= 3 && (n.hasPrefix(naam) || naam.hasPrefix(n)))
    }
    guard opNaam.count == 1, let a = opNaam.first else { return nil }
    // De naam past, maar het domein van de mail hoort niet bij dit abonnement: niet koppelen.
    if let md = maildomein, let eigen = Self.domein(van: a), eigen != md { return nil }
    return a
  }

  /// Het abonnement en hoe je opzegt, alleen als er een weg is (een opzegpagina of een opzegadres).
  static func zegOp(_ w: Wijziging, domein: String?, aan lijst: [Abonnement]) -> (Abonnement, Abonnementen.Opzegweg)? {
    guard let a = koppel(w, domein: domein, aan: lijst) else { return nil }
    let weg = Abonnementen.weg(a)
    return weg == .geen ? nil : (a, weg)
  }
}
