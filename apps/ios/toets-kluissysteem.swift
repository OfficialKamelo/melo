// Toets: de systeemprompt van Melo Cloud weet de dag, de tijd, de tijdzone en het land, en is eerlijk (2 dec 2026, punt 2).
// Bijgesteld 2 dec: een eigen stuk AltijdKluis.nu / nu(op:tijdzone:) (datum, tijd, tijdzone, land, eerlijk-zin) dat letterlijk
// in AltijdKluis.systeem staat. De vaste tekst van systeem is van een andere klus: daar controleert deze toets niets over.
// Aparte toetsschrijver (docs/testen/TOETS-EERST.md), alleen vanuit de opdracht. Gebouwd met de echte AltijdKluis.swift,
// Denkplek.swift, DenkplekMelder.swift, EigenServer.swift, MeloRegio.swift en Talen.swift; zelfde bestand op de Mac en de
// iPhone (toets-kluissysteem.sh kiest App/ of de hoofdmap). Geen netwerk, geen echte gegevens, geen venster.
// De verwachte datum, weekdag en tijd reken ik zelf uit (dagen sinds 1 jan 1970, eigen namenlijsten), niet met een
// DateFormatter. Willekeurige invoer: zaad in de uitslag; opnieuw met WILLEKEUR_ZAAD=<zaad>.
import Foundation

typealias TaakModel = @Sendable (_ instructies: String, _ bericht: String) async -> String

nonisolated(unsafe) var goed = 0, fout = 0
func kijk(_ ok: Bool, _ naam: String, _ extra: String = "") {
  if ok { goed += 1; print("  ✓ \(naam)") } else { fout += 1; print("  ✗ \(naam) \(extra)") }
}

// MARK: - Eigen rekenwerk (geen Calendar, geen DateFormatter)

/// Dagen sinds 1970-01-01 → (jaar, maand, dag). Het bekende algoritme van H. Hinnant (civil_from_days).
func burgerlijk(_ z0: Int) -> (j: Int, m: Int, d: Int) {
  let z = z0 + 719_468
  let era = (z >= 0 ? z : z - 146_096) / 146_097
  let doe = z - era * 146_097
  let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365
  let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
  let mp = (5 * doy + 2) / 153
  let d = doy - (153 * mp + 2) / 5 + 1
  let m = mp < 10 ? mp + 3 : mp - 9
  return (yoe + era * 400 + (m <= 2 ? 1 : 0), m, d)
}
/// (jaar, maand, dag) → dagen sinds 1970-01-01, door te tellen (een andere weg dan hierboven).
func dagenSinds1970(_ j: Int, _ m: Int, _ d: Int) -> Int {
  func schrikkel(_ y: Int) -> Bool { (y % 4 == 0 && y % 100 != 0) || y % 400 == 0 }
  let lengtes = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
  var n = 0
  if j >= 1970 { for y in 1970..<j { n += schrikkel(y) ? 366 : 365 } } else { for y in j..<1970 { n -= schrikkel(y) ? 366 : 365 } }
  for mm in 1..<m { n += lengtes[mm - 1] + (mm == 2 && schrikkel(j) ? 1 : 0) }
  return n + d - 1
}
/// Een moment uit een lokale tijd met een vaste afwijking van UTC in seconden.
func moment(_ j: Int, _ m: Int, _ d: Int, _ u: Int, _ mi: Int, afwijking: Int = 0) -> Date {
  Date(timeIntervalSince1970: TimeInterval(dagenSinds1970(j, m, d) * 86_400 + u * 3600 + mi * 60 - afwijking))
}

/// 0 = maandag … 6 = zondag. 1 jan 1970 was een donderdag (3).
func weekdag(_ dagen: Int) -> Int { ((dagen + 3) % 7 + 7) % 7 }

struct Verwacht { let j: Int; let m: Int; let d: Int; let wd: Int; let uur: Int; let min: Int }
func verwacht(_ t: Date, _ tz: TimeZone) -> Verwacht {
  let s = Int(floor(t.timeIntervalSince1970)) + tz.secondsFromGMT(for: t)
  let dagen = Int(floor(Double(s) / 86_400))
  let rest = s - dagen * 86_400
  let (j, m, d) = burgerlijk(dagen)
  return Verwacht(j: j, m: m, d: d, wd: weekdag(dagen), uur: rest / 3600, min: (rest % 3600) / 60)
}

// Namen per taal, met de hand (maandag eerst; januari eerst).
let weekdagen: [String: [String]] = [
  "nl": ["maandag", "dinsdag", "woensdag", "donderdag", "vrijdag", "zaterdag", "zondag"],
  "en": ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"],
  "de": ["montag", "dienstag", "mittwoch", "donnerstag", "freitag", "samstag", "sonntag"],
  "fr": ["lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi", "dimanche"],
  "es": ["lunes", "martes", "miércoles", "jueves", "viernes", "sábado", "domingo"]]
let maanden: [String: [String]] = [
  "nl": ["januari", "februari", "maart", "april", "mei", "juni", "juli", "augustus", "september", "oktober", "november", "december"],
  "en": ["january", "february", "march", "april", "may", "june", "july", "august", "september", "october", "november", "december"],
  "de": ["januar", "februar", "märz", "april", "mai", "juni", "juli", "august", "september", "oktober", "november", "dezember"],
  "fr": ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre", "novembre", "décembre"],
  "es": ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"]]
let landen: [String: [String: String]] = [
  "nl": ["NL": "Nederland", "BE": "België", "DE": "Duitsland", "FR": "Frankrijk", "GB": "Verenigd Koninkrijk", "JP": "Japan"],
  "en": ["NL": "Netherlands", "BE": "Belgium", "DE": "Germany", "FR": "France", "GB": "United Kingdom", "JP": "Japan"],
  "de": ["NL": "Niederlande", "BE": "Belgien", "DE": "Deutschland", "FR": "Frankreich", "JP": "Japan"],
  "fr": ["NL": "Pays-Bas", "BE": "Belgique", "DE": "Allemagne", "FR": "France", "JP": "Japon"],
  "es": ["NL": "Países Bajos", "BE": "Bélgica", "DE": "Alemania", "FR": "Francia", "JP": "Japón"]]

func klein(_ s: String) -> String { s.lowercased() }
func tweecijfers(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }
/// Staat `woord` als heel woord in `tekst` (hoofdletters tellen niet)?
func heelWoord(_ woord: String, in tekst: String) -> Bool {
  let p = "(?<![\\p{L}])" + NSRegularExpression.escapedPattern(for: klein(woord)) + "(?![\\p{L}])"
  return klein(tekst).range(of: p, options: .regularExpression) != nil
}
/// Dag en maand naast elkaar: "2 december", "2. Dezember", "2 de diciembre" of "December 2". Het getal is heel (geen 12 bij 2).
func dagMaand(_ d: Int, _ maand: String, in tekst: String) -> Bool {
  let m = NSRegularExpression.escapedPattern(for: klein(maand))
  let p1 = "(?<![0-9])0?\(d)\\.?\\s+(de\\s+)?" + m + "(?![\\p{L}])"
  let p2 = "(?<![\\p{L}])" + m + "\\s+0?\(d)(?![0-9])"
  let t = klein(tekst)
  return t.range(of: p1, options: .regularExpression) != nil || t.range(of: p2, options: .regularExpression) != nil
}
/// De tijd als HH:mm als los stuk (niet "123:45" of "12:345").
func heeftTijd(_ hhmm: String, in tekst: String) -> Bool {
  tekst.range(of: "(?<![0-9])" + hhmm + "(?![0-9])", options: .regularExpression) != nil
}

/// Wat er mis is met de prompt voor moment `t` in tijdzone `tz` en land `land`, of nil.
func controleer(_ p: String, _ t: Date, _ tz: TimeZone, land: String, taal: String) -> String? {
  let v = verwacht(t, tz)
  let wd = weekdagen[taal]!, mn = maanden[taal]!
  let tijd = tweecijfers(v.uur) + ":" + tweecijfers(v.min)
  var mis: [String] = []
  if !heelWoord(wd[v.wd], in: p) { mis.append("weekdag \(wd[v.wd]) ontbreekt") }
  let zonderZone = p.replacingOccurrences(of: tz.identifier, with: " ")   // "America/Santo_Domingo" is geen zondag
  for (i, n) in wd.enumerated() where i != v.wd && heelWoord(n, in: zonderZone) { mis.append("verkeerde weekdag \(n)") }
  if !dagMaand(v.d, mn[v.m - 1], in: p) { mis.append("datum \(v.d) \(mn[v.m - 1]) ontbreekt") }
  if !p.contains(String(v.j)) { mis.append("jaar \(v.j) ontbreekt") }
  if !heeftTijd(tijd, in: p) { mis.append("tijd \(tijd) ontbreekt") }
  if !p.contains(tz.identifier) { mis.append("tijdzone \(tz.identifier) ontbreekt") }
  if !p.contains("(\(land))") { mis.append("landcode (\(land)) ontbreekt") }
  if let naam = landen[taal]?[land], !p.contains("\(naam) (\(land))") { mis.append("land \"\(naam) (\(land))\" ontbreekt") }
  return mis.isEmpty ? nil : mis.joined(separator: "; ") + " — prompt: \(p.debugDescription)"
}

/// Het eigen stuk voor dit moment (AltijdKluis.nu(op:tijdzone:)). Staat het niet letterlijk in systeem(op:tijdzone:), dan
/// telt dat mee als fout (nietInSysteem, gemeld aan het eind).
nonisolated(unsafe) var nietInSysteem: [String] = []
func stuk(_ t: Date, tijdzone tz: TimeZone) -> String {
  let n = AltijdKluis.nu(op: t, tijdzone: tz)
  if n.isEmpty || !AltijdKluis.systeem(op: t, tijdzone: tz).contains(n) { nietInSysteem.append("\(t.timeIntervalSince1970) \(tz.identifier)") }
  return n
}

@main struct ToetsKluissysteem {
  static func main() async {
    let d = UserDefaults.standard
    let bewaardNaam = d.object(forKey: "melo.eigenNaam")
    d.removeObject(forKey: "melo.eigenNaam")
    let bewaardeRegio = AltijdKluis.regio
    var w = Willekeur()
    let taal = MeloTaal.nu.rawValue
    let gevraagd = ProcessInfo.processInfo.environment["TOETS_TAAL"] ?? taal
    print("Taal van Melo: \(taal)")
    kijk(taal == gevraagd, "opzet: Melo spreekt \(gevraagd)", "maar \(taal)")
    guard weekdagen[taal] != nil else { print("geen namenlijst voor \(taal)"); exit(1) }

    // MARK: 0. Eigen rekenwerk tegen vaste, bekende data
    print("0. Eigen rekenwerk")
    do {
      let bekend: [((Int, Int, Int), Int, String)] = [
        ((1970, 1, 1), 3, "1 jan 1970 donderdag"), ((2000, 1, 1), 5, "1 jan 2000 zaterdag"), ((2026, 12, 2), 2, "2 dec 2026 woensdag"),
        ((2026, 12, 31), 3, "31 dec 2026 donderdag"), ((2027, 1, 1), 4, "1 jan 2027 vrijdag"), ((2028, 2, 29), 1, "29 feb 2028 dinsdag"),
        ((2028, 3, 1), 2, "1 mrt 2028 woensdag"), ((2001, 9, 11), 1, "11 sep 2001 dinsdag")]
      for ((j, m, dd), wd, naam) in bekend {
        let n = dagenSinds1970(j, m, dd)
        let b = burgerlijk(n)
        kijk(weekdag(n) == wd && b.j == j && b.m == m && b.d == dd, "eigen rekenwerk: \(naam)", "\(weekdag(n)) \(b)")
      }
    }

    let ams = TimeZone(identifier: "Europe/Amsterdam")!, ny = TimeZone(identifier: "America/New_York")!
    let tokyo = TimeZone(identifier: "Asia/Tokyo")!, kolkata = TimeZone(identifier: "Asia/Kolkata")!
    let utc = TimeZone(identifier: "UTC")!, auckland = TimeZone(identifier: "Pacific/Auckland")!

    // MARK: 1. Het eigen stuk (AltijdKluis.nu) en de prompt eromheen
    // De vaste tekst van AltijdKluis.systeem is van een andere klus: hier alleen het eigen stuk, en dat het letterlijk in de
    // prompt staat. Geen eisen over "Antwoord kort" of "Antwoord duidelijk …", in geen enkele richting.
    print("1. AltijdKluis.nu en AltijdKluis.systeem")
    AltijdKluis.regio = { "NL" }
    let t0 = moment(2026, 12, 2, 14, 30, afwijking: 3600)
    let p = stuk(t0, tijdzone: ams)
    let prompt = AltijdKluis.systeem(op: t0, tijdzone: ams)
    kijk(prompt.contains(p) && !p.isEmpty, "systeem(op:tijdzone:) bevat nu(op:tijdzone:) letterlijk")
    let eerlijk = ["nl": "Weet je iets niet zeker of staat het niet in de vraag, zeg dat eerlijk.",
                   "en": "If you're not sure about something or it isn't in the question, say so honestly."]
    if let zin = eerlijk[taal] {
      kijk(p.contains(zin), "nu(op:tijdzone:): eerlijk-zin (\(taal)) letterlijk", p.debugDescription)
      kijk(prompt.contains(zin), "systeem(op:tijdzone:): eerlijk-zin (\(taal)) letterlijk")
      kijk(AltijdKluis.nu.contains(zin), "nu: eerlijk-zin (\(taal)) letterlijk")
      kijk(AltijdKluis.systeem.contains(zin), "systeem: eerlijk-zin (\(taal)) letterlijk")
    }
    for (wat, tekst) in [("systeem(op:tijdzone:)", prompt), ("systeem (nu)", AltijdKluis.systeem)] {
      kijk(tekst.contains("Melo") && tekst.contains("Kamelo") && tekst.contains("Tinfoil"), "\(wat): naam, Kamelo en Tinfoil")
      kijk(tekst.contains(AltijdKluis.modelNaam), "\(wat): het model (\(AltijdKluis.modelNaam))")
    }
    // De naam die je zelf koos (verzonnen naam), en terug.
    d.set("pip", forKey: "melo.eigenNaam")
    let metNaam = AltijdKluis.systeem(op: t0, tijdzone: ams)
    kijk(metNaam.contains("Pip"), "eigen naam Pip staat in systeem", metNaam.prefix(80).debugDescription)
    d.removeObject(forKey: "melo.eigenNaam")
    // Negatief: de oude prompt (zonder datum) zou hier falen.
    kijk(controleer(p, t0, ams, land: "NL", taal: taal) == nil,
         "2 dec 2026 14:30 Amsterdam: woensdag 2 december 2026, 14:30, Europe/Amsterdam, Nederland (NL)",
         controleer(p, t0, ams, land: "NL", taal: taal) ?? "")
    kijk(!heeftTijd("13:30", in: p), "niet de UTC-tijd 13:30 in plaats van 14:30")

    // MARK: 2. Nu
    print("2. AltijdKluis.nu en AltijdKluis.systeem zijn voor nu")
    do {
      let voor = Date(); let n = AltijdKluis.nu; let s = AltijdKluis.systeem; let na = Date()
      let a = controleer(n, voor, .current, land: AltijdKluis.regio(), taal: taal), b = controleer(n, na, .current, land: AltijdKluis.regio(), taal: taal)
      kijk(a == nil || b == nil, "nu: datum, tijd en tijdzone van nu (\(TimeZone.current.identifier))", a ?? "")
      kijk(n == AltijdKluis.nu(op: voor, tijdzone: .current) || n == AltijdKluis.nu(op: na, tijdzone: .current),
           "nu == nu(op: nu, tijdzone: .current)")
      kijk(s == AltijdKluis.systeem(op: voor, tijdzone: .current) || s == AltijdKluis.systeem(op: na, tijdzone: .current),
           "systeem == systeem(op: nu, tijdzone: .current)")
      kijk(s.contains(n), "systeem bevat nu letterlijk")
    }

    // MARK: 3. Randgevallen
    print("3. Randgevallen")
    let gevallen: [(String, Date, TimeZone)] = [
      ("middernacht Amsterdam (2 dec 00:00)", moment(2026, 12, 2, 0, 0, afwijking: 3600), ams),
      ("middernacht UTC (2 dec 00:00)", moment(2026, 12, 2, 0, 0), utc),
      ("een minuut voor middernacht Amsterdam (1 dec 23:59)", moment(2026, 12, 1, 23, 59, afwijking: 3600), ams),
      ("23:59 New York, in UTC al 2 dec", moment(2026, 12, 1, 23, 59, afwijking: -5 * 3600), ny),
      ("Tokio al nieuwjaar 2027, UTC nog oudjaar", moment(2027, 1, 1, 0, 0, afwijking: 9 * 3600), tokyo),
      ("Kolkata +5:30, 00:15 de volgende dag", moment(2026, 12, 3, 0, 15, afwijking: 5 * 3600 + 1800), kolkata),
      ("Auckland zomertijd +13, 2 dec 08:00", moment(2026, 12, 2, 8, 0, afwijking: 13 * 3600), auckland),
      ("29 februari 2028 12:00 UTC", moment(2028, 2, 29, 12, 0), utc),
      ("29 februari 2028 23:59 Amsterdam", moment(2028, 2, 29, 23, 59, afwijking: 3600), ams),
      ("oudjaar 31 dec 2026 23:59 Amsterdam", moment(2026, 12, 31, 23, 59, afwijking: 3600), ams),
      ("nieuwjaar 1 jan 2027 00:00 Amsterdam", moment(2027, 1, 1, 0, 0, afwijking: 3600), ams),
      ("zomertijd Amsterdam 15 jul 2026 14:00 (+2)", moment(2026, 7, 15, 14, 0, afwijking: 7200), ams)]
    for (naam, t, tz) in gevallen {
      let s = stuk(t, tijdzone: tz)
      let f = controleer(s, t, tz, land: "NL", taal: taal)
      kijk(f == nil, naam, f ?? "")
    }
    // Met de hand, zonder mijn rekenwerk: de bekende uitkomst.
    do {
      let wd = weekdagen[taal]!, mn = maanden[taal]!
      let s1 = stuk(moment(2026, 12, 1, 23, 59, afwijking: -5 * 3600), tijdzone: ny)
      kijk(heelWoord(wd[1], in: s1) && !heelWoord(wd[2], in: s1) && dagMaand(1, mn[11], in: s1) && heeftTijd("23:59", in: s1) && !heeftTijd("04:59", in: s1),
           "New York 23:59: dinsdag 1 december, 23:59 (niet woensdag, niet 04:59 UTC)")
      let s2 = stuk(moment(2027, 1, 1, 0, 0, afwijking: 9 * 3600), tijdzone: tokyo)
      kijk(heelWoord(wd[4], in: s2) && dagMaand(1, mn[0], in: s2) && s2.contains("2027") && heeftTijd("00:00", in: s2) && !heeftTijd("24:00", in: s2),
           "Tokio: vrijdag 1 januari 2027, 00:00 (niet 24:00)")
      let s3 = stuk(moment(2028, 2, 29, 12, 0), tijdzone: utc)
      kijk(heelWoord(wd[1], in: s3) && dagMaand(29, mn[1], in: s3) && s3.contains("2028") && !dagMaand(1, mn[2], in: s3),
           "29 februari 2028 is een dinsdag (geen 1 maart)")
      let s4 = stuk(moment(2026, 12, 2, 13, 5, afwijking: 3600), tijdzone: ams)
      kijk(heeftTijd("13:05", in: s4) && !heeftTijd("1:05 PM", in: s4) && !s4.contains("PM"), "24 uur: 13:05, geen 1:05 PM")
    }

    // MARK: 4. Het land
    print("4. Het land (AltijdKluis.regio)")
    do {
      let t = moment(2026, 12, 2, 9, 0, afwijking: 3600)
      for code in ["NL", "BE", "DE", "FR", "JP"] {
        AltijdKluis.regio = { code }
        let s = stuk(t, tijdzone: ams)
        let naam = landen[taal]?[code] ?? MeloTaal.nu.locale.localizedString(forRegionCode: code) ?? code
        kijk(s.contains("\(naam) (\(code))"), "regio \(code): \"\(naam) (\(code))\"", s.debugDescription)
        for ander in ["NL", "BE", "DE", "FR", "JP"] where ander != code {
          if s.contains("(\(ander))") { kijk(false, "regio \(code): niet ook (\(ander))") }
        }
      }
      // De haak wordt elke keer gelezen, niet één keer bewaard.
      AltijdKluis.regio = { "BE" }; let a = stuk(t, tijdzone: ams)
      AltijdKluis.regio = { "DE" }; let b = stuk(t, tijdzone: ams)
      kijk(a.contains("(BE)") && b.contains("(DE)") && !b.contains("(BE)"), "regio wisselen: de prompt volgt de haak")
      AltijdKluis.regio = bewaardeRegio
      let standaard = AltijdKluis.regio()
      kijk(standaard.count == 2 && standaard == standaard.uppercased(), "standaard regio is een landcode van twee letters", standaard)
      kijk(standaard == (Locale.current.region?.identifier ?? standaard), "standaard regio is het land van het apparaat", "\(standaard) vs \(Locale.current.region?.identifier ?? "-")")
    }

    // MARK: 5. Willekeurig
    print("5. Willekeurige momenten en tijdzones")
    let zones = TimeZone.knownTimeZoneIdentifiers.compactMap(TimeZone.init(identifier:))
    let codes = ["NL", "BE", "DE", "FR", "GB", "JP", "US", "ES", "IT", "CH"]
    w.eigenschap("HH:mm, weekdag, datum, tijdzone en land kloppen met eigen rekenwerk") { g in
      // 1 jan 2000 tot 31 dec 2099, soms precies op een hele minuut of rond middernacht.
      var sec = g.geheel(946_684_800...4_102_444_799)
      if g.ja(0.3) { sec -= sec % 60 }
      let tz = g.kies(zones)
      if g.ja(0.2) {   // vlak voor of na lokale middernacht
        let lokaal = sec + tz.secondsFromGMT(for: Date(timeIntervalSince1970: TimeInterval(sec)))
        sec = sec - ((lokaal % 86_400) + 86_400) % 86_400 + g.kies([-60, -1, 0, 1, 59, 60])
      }
      let t = Date(timeIntervalSince1970: TimeInterval(sec))
      let code = g.kies(codes)
      AltijdKluis.regio = { code }
      let s = stuk(t, tijdzone: tz)
      return controleer(s, t, tz, land: code, taal: taal).map { "\(sec) s, \(tz.identifier), \(code): \($0)" }
    }
    AltijdKluis.regio = bewaardeRegio

    kijk(nietInSysteem.isEmpty, "bij elk moment hierboven staat nu(op:tijdzone:) letterlijk in systeem(op:tijdzone:)",
         "\(nietInSysteem.count)×, eerste: \(nietInSysteem.first ?? "")")
    if let bewaardNaam { d.set(bewaardNaam, forKey: "melo.eigenNaam") } else { d.removeObject(forKey: "melo.eigenNaam") }
    let w2 = w.klaar("kluissysteem \(taal) (willekeur)")
    print(fout == 0 && w2 == 0 ? "✓ kluissysteem \(taal) \(goed)/0 (zaad \(w.zaad))" : "kluissysteem \(taal): \(goed) goed, \(fout) fout (zaad \(w.zaad))")
    exit(fout == 0 && w2 == 0 ? 0 : 1)
  }
}
