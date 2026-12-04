// Schoolmail (18 nov 2026, dagfuncties stap 3). Een mail van school, opvang of club over een studiedag, vrije dag, uitje,
// schoolreis, ouderavond of sportdag wordt een kaart "Zet erin". "Neem mee: …" gaat in de notitie. Hier alleen de regels,
// zonder model of agenda. Een kaart alleen als alles zeker is:
//   - de mail komt van school, opvang of club (woorden als school, groep 5, juf, ouders, opvang, club, Eltern, parents);
//   - er staat een gebeurtenis in (studiedag, uitje, ouderavond, …), en het is geen reclame of afgelasting;
//   - precies één dag in de toekomst. Twee dagen (studiedagen op 3 en 4 december, kamp van 2 tot 4 juni): geen kaart;
//   - de tijd staat letterlijk bij die dag (BronZin.tijdBij). Geen tijd: de hele dag.
// Nooit een datum of tijd die niet in de mail staat. Alleen Foundation. Toets: sh toets-schoolmail.sh.
import Foundation

enum Schoolmail {
  struct Punt: Equatable, Codable, Sendable {
    /// "Studiedag: Basisschool De Regenboog".
    var titel: String
    /// Begin; zonder tijd het begin van de dag.
    var begin: Date
    var metTijd: Bool
    var minuten: Int
    /// "gymschoenen en een lunchpakket", zoals in de mail.
    var meenemen: String?
    var vooraf: TimeInterval
    var notitie: String
  }

  static func re(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  static let schoolRx = re(#"\b(school|basisschool|middelbare school|groep \d|klas|klassen|juf|meester|leerkracht\w*|mentor|ouders|ouder\(s\)|verzorgers|leerlingen|kinderopvang|opvang|bso|kdv|peuterspeelzaal|crèche|creche|club|vereniging|team|trainer|teacher|class|pupils|parents|carers|nursery|daycare|schule|klasse|eltern|kita|lehrer\w*|verein|mannschaft)\b"#)
  /// De gebeurtenis, met de titel die op de kaart komt. Volgorde: de eerste die past.
  static let gebeurtenissen: [(NSRegularExpression, String, String, String)] = [
    (re(#"\bstudiedag\w*|\binset day|\bteacher training day|\bp(ä|ae)dagogische[rn]? tag"#), "Studiedag", "Inset day", "Pädagogischer Tag"),
    (re(#"\bschoolreis\w*|\bschool trip|\bklassenfahrt"#), "Schoolreis", "School trip", "Klassenfahrt"),
    (re(#"\bexcursie\b|\bfield trip|\bausflug\b|\bwandertag"#), "Uitje", "Trip", "Ausflug"),
    (re(#"\buitje\b"#), "Uitje", "Trip", "Ausflug"),
    (re(#"\bouderavond|\btienminutengesprek\w*|\bparents'? ?evening|\bparent-teacher\b|\belternabend|\belternsprechtag"#), "Ouderavond", "Parents' evening", "Elternabend"),
    (re(#"\bsportdag|\bsports day|\bsportfest|\bbundesjugendspiele"#), "Sportdag", "Sports day", "Sportfest"),
    (re(#"\bkerstviering|\bkerstdiner|\bnativity|\bweihnachtsfeier"#), "Kerstviering", "Christmas event", "Weihnachtsfeier"),
    (re(#"\bschoolfoto\w*|\bschool photos?\b|\bschulfotos?\b"#), "Schoolfoto", "School photos", "Schulfotos"),
    (re(#"\btoernooi\b|\btournament\b|\bturnier\b"#), "Toernooi", "Tournament", "Turnier"),
    (re(#"\bvrije dag\b|\bvrij (op|vanwege|i\.?v\.?m\.?)\b|\bgesloten op\b|\bday off\b|\bclosed on\b|\bschulfrei\b|\bunterrichtsfrei\b|\bgeschlossen am\b"#), "Vrije dag", "Day off", "Schulfrei"),
  ]
  static let nietRx = re(MailRegels.sterkeReclame + #"|\b(gaat niet door|afgelast|geannuleerd|vervalt|cancel+ed|called off|f(ä|ae)llt aus|abgesagt|findet nicht statt)\b"#)
  /// "Neem mee: gymschoenen", "Meenemen: lunch", "Please bring: a packed lunch", "Bitte mitbringen: Turnschuhe".
  static let meeRx = re(#"(?:\bneem\b(?:\s+\S+){0,3}?\s+mee|\bmeenemen|\b(?:please\s+)?bring|\b(?:bitte\s+)?mitbringen|\bmitnehmen)\s*:\s*([^\n]+)"#)

  static let maxDagenVooruit = 400

  static func lees(_ tekst: String, naam: String, taal: String = MeloTaal.nu.rawValue, nu: Date = Date(),
                   kalender k: Calendar = .current) -> Punt? {
    let alles = NSRange(tekst.startIndex..., in: tekst)
    guard schoolRx.firstMatch(in: tekst, range: alles) != nil, nietRx.firstMatch(in: tekst, range: alles) == nil,
          let g = gebeurtenissen.first(where: { $0.0.firstMatch(in: tekst, range: alles) != nil }) else { return nil }
    let vandaag = k.startOfDay(for: nu)
    let grens = k.date(byAdding: .day, value: maxDagenVooruit, to: vandaag)!
    let alle = BronZin.datums(in: tekst)
    var dagen: [(d: BronZin.Datum, dag: Date)] = []
    for d in alle {
      guard let dag = BronZin.alsDatum(d, nu: nu, k).map({ k.startOfDay(for: $0) }) else { continue }
      if dag < vandaag { continue }
      guard dag <= grens else { continue }
      if !dagen.contains(where: { $0.dag == dag }) { dagen.append((d, dag)) }
    }
    // Precies één dag. Een voorbije datum ernaast ("de vorige ouderavond op 3 oktober") is geen probleem; de toekomst moet één zijn.
    guard dagen.count == 1 else { return nil }
    let (datum, dag) = dagen[0]
    let tijd = BronZin.tijdBij(datum, in: tekst, alle: alle)
    let begin = tijd.flatMap { k.date(bySettingHour: $0.uur, minute: $0.minuut, second: 0, of: dag) } ?? dag
    if tijd != nil, begin < nu { return nil }
    let minuten = tijd.flatMap { BronZin.minuten(vanaf: $0.uur, $0.minuut, in: tekst) } ?? (tijd == nil ? 24 * 60 : 60)

    var meenemen: String? = nil
    let t = tekst as NSString
    if let m = meeRx.firstMatch(in: tekst, range: alles) {
      let s = t.substring(with: m.range(at: 1)).trimmingCharacters(in: .whitespaces)
      let schoon = s.hasSuffix(".") ? String(s.dropLast()) : s
      if !schoon.isEmpty { meenemen = String(schoon.prefix(160)) }
    }
    return MeloTaal.$vraag.withValue(MeloTaal(rawValue: taal) ?? .en) {
      let naamSchoon = naam.trimmingCharacters(in: .whitespacesAndNewlines)
      let titel = L(g.1, g.2, g.3) + (naamSchoon.isEmpty ? "" : ": " + naamSchoon)
      // Melding de avond ervoor om 19:00 (dan kun je de tas nog pakken); met een tijd en niets mee te nemen: een uur ervoor.
      let avondErvoor = begin.timeIntervalSince(dag) + 5 * 3600
      let vooraf: TimeInterval = tijd == nil || meenemen != nil ? avondErvoor : 3600
      let zin = BronZin.voorAfspraak(tekst, begin: begin, metTijd: tijd != nil, kalender: k).map { "“" + BronZin.opEenRegel($0.zin) + "”" }
      let notitie = [meenemen.map { L("Meenemen", "Bring", "Mitbringen") + ": " + $0 }, zin].compactMap { $0 }.joined(separator: "\n")
      return Punt(titel: titel, begin: begin, metTijd: tijd != nil, minuten: minuten, meenemen: meenemen, vooraf: vooraf, notitie: notitie)
    }
  }
}
