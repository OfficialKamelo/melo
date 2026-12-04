// Betaaldag (18 nov 2026: "foto van een rekening of brief, Melo zet de betaaldatum in de agenda"). Na een foto, scan of
// PDF van een rekening of een brief met een termijn stelt Melo één agendapunt voor: een hele dag op de betaaldag of termijn,
// met een melding de dag ervoor om 09:00. Pas na "Zet erin" komt het erin (Plannen.zetErin, door de Poort).
// Harde regels, allemaal in code, zonder model:
//   1. De datum staat letterlijk in de brief (BronZin.datums), of volgt uit "binnen N dagen na de dagtekening" met een
//      dagtekening in de brief (Betalen.naDagtekening). Anders geen kaart. "Binnen 14 dagen" zonder datum: geen kaart.
//   2. Het bedrag staat letterlijk in de brief (BronZin.voorBetaling). Anders komt er geen bedrag op de kaart.
//   3. Twee of meer datums: Melo kiest niet. De kaart laat jou de dag kiezen (`dagen.count > 1`).
//   4. Geen kaart bij een medische brief, een brief die op oplichting lijkt (nieuw rekeningnummer of Oplichting.ontvangen,
//      de aanroeper geeft `nep`), geld terug (teruggave) of een datum die al voorbij is.
//   5. Melo betaalt nooit en opent geen bank. Rekeningnummer en kenmerk gaan alleen als tekst in de notitie.
// Hetzelfde bestand staat in melo-ios (Gedeeld/) en melo-mac. Alleen Foundation. Toets: sh toets-betaaldag.sh (in beide).
import Foundation

enum Betaaldag {
  struct Voorstel: Equatable, Codable, Sendable {
    /// "Betalen: Tandartspraktijk Smit · € 145,00" of "Te doen: Gemeente Utrecht".
    var titel: String
    /// Begin van de dag, oplopend. Eén dag: de kaart met Zet erin. Meer: jij kiest de dag.
    var dagen: [Date]
    /// Het bedrag zoals het in de brief staat, alleen als het er letterlijk in staat.
    var bedrag: String?
    /// Voor de notitie van het agendapunt: bedrag, rekening, kenmerk en de zin uit de brief.
    var notitie: String
    /// Een rekening (true) of een brief met iets te doen vóór een datum (false).
    var betalen: Bool
  }

  /// De melding: de dag ervoor om 09:00. Een agendapunt van een hele dag begint om 00:00, dus 15 uur ervoor.
  static let meldingVooraf: TimeInterval = 15 * 3600
  /// Meer datums dan dit: de brief is te onduidelijk voor een kaart.
  static let maxDagen = 3

  /// Het voorstel, of nil: dan geen kaart.
  /// - Parameters:
  ///   - nep: de brief lijkt op oplichting (Oplichting.ontvangen bij de aanroeper).
  ///   - taal: de taal van de vraag, voor de titel en de notitie.
  static func lees(_ tekst: String, medisch: Bool = false, nep: Bool = false, taal: String = MeloTaal.nu.rawValue,
                   nu: Date = Date(), kalender k: Calendar = .current) -> Voorstel? {
    guard !medisch, !nep, !tekst.isEmpty, Betalen.waarschuwing(tekst, taal: taal) == nil else { return nil }
    let vandaag = k.startOfDay(for: nu)
    let inBrief = BronZin.datums(in: tekst)
    /// Staat deze dag letterlijk in de brief?
    func staatErIn(_ d: Date) -> Bool {
      let c = k.dateComponents([.year, .month, .day], from: d)
      return inBrief.contains { $0.dag == c.day && $0.maand == c.month && ($0.jaar == nil || $0.jaar == c.year) }
    }
    func uniek(_ ds: [Date]) -> [Date] {
      var uit: [Date] = []
      for d in ds.map({ k.startOfDay(for: $0) }) where !uit.contains(d) { uit.append(d) }
      return uit.sorted()
    }
    let afzender = BronZin.titel(tekst)
    return MeloTaal.$vraag.withValue(MeloTaal(rawValue: taal) ?? .en) { () -> Voorstel? in
      if let g = Betalen.lees(tekst) {
        var dagen: [Date] = []
        if let t = g.termijn, BronZin.datums(in: t).count > 0 {
          // "3 november 2026" of "1 december 2026 of 3 november 2026": elke datum moet letterlijk in de brief staan.
          for deel in t.components(separatedBy: " of ") {
            guard let d = Betalen.leesDatum(Betalen.plat(deel).replacingOccurrences(of: ". ", with: " ")), staatErIn(d) else { return nil }
            dagen.append(d)
          }
        } else if let u = g.uiterlijk {
          dagen = [u]   // dagtekening (in de brief) plus de termijn uit de brief
        }
        dagen = uniek(dagen).filter { $0 >= vandaag }
        guard !dagen.isEmpty, dagen.count <= maxDagen else { return nil }
        // Het bedrag alleen als het letterlijk in de brief staat.
        let zinnen = BronZin.voorBetaling(tekst, bedrag: g.bedrag, termijn: g.termijn)
        let bedrag = zinnen.isEmpty ? nil : g.bedrag
        // Het bedrag in de titel: zo zie je het in je agenda zonder de notitie te openen.
        let titel = L("Betalen", "Pay", "Bezahlen") + ": " + (afzender ?? L("rekening", "bill", "Rechnung")) + (bedrag.map { " · " + $0 } ?? "")
        var regels: [String] = []
        if let bedrag { regels.append(bedrag) }
        let naar = [g.rekening.map { L("Naar", "To", "An") + " " + $0 }, g.kenmerk.map { L("o.v.v.", "reference", "Verwendungszweck") + " " + $0 }].compactMap { $0 }
        if !naar.isEmpty { regels.append(naar.joined(separator: " · ")) }
        if let z = zinnen.first { regels.append(L("Uit de brief", "From the letter", "Aus dem Brief") + ": " + BronZin.opEenRegel(z.zin)) }
        return Voorstel(titel: titel, dagen: dagen, bedrag: bedrag, notitie: regels.joined(separator: "\n"), betalen: true)
      }
      // Geen rekening: een brief die zegt wat je vóór een datum moet doen (BronZin.teDoen: "Dien vóór 1 januari 2027 bezwaar in").
      guard Betalen.teruggave(tekst) == nil, let z = BronZin.teDoen(tekst) else { return nil }
      // Elke datum met een termijnwoord ervoor ("vóór 1 december" en "uiterlijk 15 december"): meer dan één, dan kies jij.
      let t = tekst as NSString
      let termijnWoord = try! NSRegularExpression(pattern: #"(?<!\p{L})(?:vóór|voor|uiterlijk|before|by|bis|spätestens|vor)\s+(?:op\s+|de\s+|het\s+|den\s+|dem\s+|zum\s+|am\s+|the\s+)?$"#, options: [.caseInsensitive])
      let termijnen = inBrief.filter { d in
        let van = max(0, d.r.location - 30), voor = t.substring(with: NSRange(location: van, length: d.r.location - van))
        return termijnWoord.firstMatch(in: voor, range: NSRange(location: 0, length: (voor as NSString).length)) != nil
      }
      let dagen = uniek(termijnen.compactMap { dagVan($0, nu: vandaag, k) }).filter { $0 >= vandaag }
      guard !dagen.isEmpty, dagen.count <= maxDagen else { return nil }
      let titel = L("Te doen", "To do", "Zu tun") + ": " + (afzender ?? L("brief", "letter", "Brief"))
      let notitie = L("Uit de brief", "From the letter", "Aus dem Brief") + ": " + BronZin.opEenRegel(z.zin)
      return Voorstel(titel: titel, dagen: dagen, bedrag: nil, notitie: notitie, betalen: false)
    }
  }

  /// Een datum uit de brief als dag. Zonder jaar: de eerste keer vanaf vandaag (binnen een jaar).
  static func dagVan(_ d: BronZin.Datum, nu vandaag: Date, _ k: Calendar) -> Date? {
    let jaar = k.component(.year, from: vandaag)
    func maak(_ j: Int) -> Date? {
      guard let x = k.date(from: DateComponents(year: j, month: d.maand, day: d.dag)), k.component(.day, from: x) == d.dag else { return nil }
      return x
    }
    if let j = d.jaar { return maak(j) }
    guard let dit = maak(jaar) else { return nil }
    return dit >= vandaag ? dit : maak(jaar + 1)
  }

  /// Wat Melo zegt na Zet erin, pas als het erin staat: een gewone zin, met de dag voluit.
  static func gezetZin(_ dag: Date, taal: String) -> String {
    let d = Betalen.dagTekst(dag, taal: taal)
    return MeloTaal.$vraag.withValue(MeloTaal(rawValue: taal) ?? .en) {
      L("Staat in je agenda op \(d). De dag ervoor om 9:00 krijg je een melding.",
        "It’s in your calendar on \(d). You’ll get a reminder the day before at 9:00.",
        "Steht in deinem Kalender am \(d). Am Vortag um 9:00 bekommst du eine Erinnerung.")
    }
  }

  /// "vr 4 dec · hele dag · € 145,00" voor op de kaart, in de taal van Melo.
  static func onderTitel(_ dag: Date, bedrag: String?, locale: Locale) -> String {
    let f = DateFormatter(); f.locale = locale; f.setLocalizedDateFormatFromTemplate("EEEdMMM")
    return ([f.string(from: dag), L("hele dag", "all day", "ganztägig")] + (bedrag.map { [$0] } ?? [])).joined(separator: " · ")
  }
}
