// De zin uit de brief naast de kaart (6 nov 2026, review van buitenaf: "Zet in agenda" geeft toestemming maar controleert
// niets; met de zin uit de brief ernaast zou de reviewer het zelf gebruiken). Zet Melo een brief, PDF of foto om in een
// afspraak, herinnering of betaling, dan zoekt de code de zin in de originele tekst waarin precies die datum, tijd of dat
// bedrag staat, en zet die waarde vet. Bevestigen en nakijken gaan zo in één blik.
// Harde regel: de zin komt letterlijk uit de tekst (de code zoekt hem, het model maakt hem niet). Staat de gekozen waarde in
// geen enkele zin, dan geen zin en de kaart vraagt je het na te kijken. Een brief met een oude en een nieuwe afspraak toont
// de zin met de gekozen datum. Hetzelfde bestand staat in melo-ios (Gedeeld/) en melo-mac. Toets: sh toets-bronzin.sh (in beide).
import Foundation

enum BronZin {
  /// Een stuk letterlijk uit de bron, met de stukken die vet moeten (UTF-16-posities in `zin`).
  struct Gevonden: Equatable, Sendable {
    var zin: String
    var nadruk: [Range<Int>]
    /// Wat er vet staat, in volgorde.
    var vet: [String] {
      let u = Array(zin.utf16)
      return nadruk.map { String(decoding: u[$0], as: UTF16.self) }
    }
    /// Voor tekst met opmaak (de kop boven het antwoord): de vette stukken tussen **, de rest ontsnapt.
    var markdown: String {
      let u = Array(zin.utf16)
      var uit = "", i = 0
      func stuk(_ r: Range<Int>) -> String {
        BronZin.opEenRegel(String(decoding: u[r], as: UTF16.self))
          .replacingOccurrences(of: #"([\\*_`\[\]#~])"#, with: #"\\$1"#, options: .regularExpression)
      }
      for r in nadruk.sorted(by: { $0.lowerBound < $1.lowerBound }) where r.lowerBound >= i {
        uit += stuk(i..<r.lowerBound) + "**" + stuk(r) + "**"; i = r.upperBound
      }
      return uit + stuk(i..<u.count)
    }
  }

  /// Voor op de kaart: regeleinden worden spaties, behalve midden in een tijd ("14⏎:30" wordt "14:30").
  static func opEenRegel(_ s: String) -> String {
    s.replacingOccurrences(of: #"(\d)\n([:.]\d)"#, with: "$1$2", options: .regularExpression)
      .replacingOccurrences(of: #"([:.h])\n(\d)"#, with: "$1$2", options: .regularExpression)
      .replacingOccurrences(of: "\r", with: "").replacingOccurrences(of: "\n", with: " ")
  }

  // MARK: Afspraken en herinneringen

  /// De zin met de dag (en de tijd, als die meetelt) van `begin`. Nil: staat niet letterlijk in de bron.
  static func voorAfspraak(_ bron: String, begin: Date, metTijd: Bool, kalender: Calendar = .current) -> Gevonden? {
    let t = bron as NSString
    guard t.length > 0 else { return nil }
    let c = kalender.dateComponents([.year, .month, .day, .hour, .minute], from: begin)
    let alleDatums = datums(in: bron), alleTijden = klokTijden(in: bron, zonder: alleDatums.map(\.r))
    let dagen = alleDatums.filter { $0.dag == c.day && $0.maand == c.month && ($0.jaar == nil || $0.jaar == c.year) }
    let tijden = metTijd ? alleTijden.filter { $0.uur == c.hour && $0.minuut == c.minute } : []
    var beste: (afstand: Int, zin: NSRange, nadruk: [NSRange])?
    for d in dagen {
      let zin = zinRond(d.r, in: t)
      if !metTijd {
        if beste == nil { beste = (0, zin, [d.r]) }
        continue
      }
      // De tijd in dezelfde zin, of in de zin of regel ervoor of erna ("Datum: 12 november" ⏎ "Tijd: 14.30 uur").
      let ruim = rondom(zin, in: t)
      // De buurzin of -regel telt alleen als de zin met de datum zelf geen tijd heeft en de buur geen andere datum: anders
      // kon de tijd van de oude afspraak bij de datum van de nieuwe komen.
      let tijdInZin = alleTijden.contains { NSLocationInRange($0.r.location, zin) }
      for (venster, extra) in [(zin, 0), (tijdInZin ? zin : NSUnionRange(zin, ruim), 1000)] {
        for tijd in tijden where NSLocationInRange(tijd.r.location, venster) {
          if extra > 0, NSLocationInRange(tijd.r.location, zin) { continue }
          // Ook geen andere datum vlak bij de tijd ("Oude datum" ⏎ "Oude tijd" ⏎ "Nieuwe datum"): dan is niet zeker bij welke hij hoort.
          if extra > 0, alleDatums.contains(where: { $0.r.location != d.r.location && NSLocationInRange($0.r.location, rondom(zinRond(tijd.r, in: t), in: t)) }) { continue }
          let afstand = abs(tijd.r.location - d.r.location) + extra
          if beste == nil || afstand < beste!.afstand {
            let z = extra == 0 ? zin : NSUnionRange(zin, zinRond(tijd.r, in: t))
            beste = (afstand, z, [d.r, tijd.r])
          }
        }
      }
    }
    guard let b = beste else { return nil }
    return knip(t, zin: b.zin, nadruk: b.nadruk)
  }

  /// Een zin met de zin of regel ervoor en erna.
  static func rondom(_ zin: NSRange, in t: NSString) -> NSRange {
    NSUnionRange(NSUnionRange(zin, zinRond(NSRange(location: max(0, zin.location - 2), length: 0), in: t)),
                 zinRond(NSRange(location: min(t.length, NSMaxRange(zin) + 1), length: 0), in: t))
  }

  /// Wat de app als dag uit de brief mag nemen als het model een dag gaf die de app niet kent (6 nov). Eerst nam de app de
  /// eerste datum in de tekst: bij "afspraak gewijzigd" de oude.
  enum Keuze: Equatable {
    /// De brief noemt geen datum met dag en maand (dan mag een andere lezing, zoals "morgen").
    case geenDatum
    /// Meer datums en niet te zeggen welke: vragen, niet gokken.
    case twijfel
    case dag(Date, uur: Int?, minuut: Int?)
  }
  static func dagUitBron(_ bron: String, tijd: String, nu: Date = Date(), kalender k: Calendar = .current) -> Keuze {
    let alle = datums(in: bron)
    guard !alle.isEmpty else { return .geenDatum }
    let uniek = alle.enumerated().filter { i, d in !alle.prefix(i).contains { $0.dag == d.dag && $0.maand == d.maand && $0.jaar == d.jaar } }.map(\.element)
    let t = t0(tijd)
    var kandidaten = uniek
    if uniek.count > 1 {
      // Gaf het model een tijd, dan de datum waar die tijd bij staat in de brief, als dat er precies één is.
      guard let t else { return .twijfel }
      kandidaten = uniek.filter { d in
        guard let dag = alsDatum(d, nu: nu, k), let m = k.date(bySettingHour: t.uur, minute: t.minuut, second: 0, of: dag) else { return false }
        return voorAfspraak(bron, begin: m, metTijd: true, kalender: k) != nil
      }
      guard kandidaten.count == 1 else { return .twijfel }
    }
    guard let d = kandidaten.first, let dag = alsDatum(d, nu: nu, k) else { return .twijfel }
    if let t { return .dag(dag, uur: t.uur, minuut: t.minuut) }
    let bij = tijdBij(d, in: bron, alle: alle)
    return .dag(dag, uur: bij?.uur, minuut: bij?.minuut)
  }

  /// Melo gaf geen kaart maar noemde in zijn antwoord een datum (en tijd) uit de brief (simulator 6 nov: "De nieuwe afspraak
  /// is op donderdag 19 november 2026 om 14:30 uur" zonder kaart). Het antwoord kiest alleen wélke datum uit de brief; de
  /// datum en tijd zelf komen uit de brief. Noemt het antwoord geen of meer datums uit de brief: twijfel.
  static func uitAntwoord(_ brief: String, antwoord: String, nu: Date = Date(), kalender k: Calendar = .current) -> Keuze {
    let inBrief = datums(in: brief)
    guard !inBrief.isEmpty else { return .geenDatum }
    func zelfde(_ a: Datum, _ b: Datum) -> Bool { a.dag == b.dag && a.maand == b.maand && (a.jaar == nil || b.jaar == nil || a.jaar == b.jaar) }
    let genoemd = datums(in: antwoord).compactMap { a in inBrief.first { zelfde($0, a) } }
    guard let d = genoemd.first, genoemd.allSatisfy({ zelfde($0, d) }), let dag = alsDatum(d, nu: nu, k) else { return .twijfel }
    let tijdenInAntwoord = klokTijden(in: antwoord, zonder: datums(in: antwoord).map(\.r))
    var gevonden: [(Int, Int)] = []
    for t in tijdenInAntwoord where !gevonden.contains(where: { $0 == (t.uur, t.minuut) }) {
      guard let m = k.date(bySettingHour: t.uur, minute: t.minuut, second: 0, of: dag), voorAfspraak(brief, begin: m, metTijd: true, kalender: k) != nil else { continue }
      gevonden.append((t.uur, t.minuut))
    }
    if gevonden.count == 1 { return .dag(dag, uur: gevonden[0].0, minuut: gevonden[0].1) }
    if gevonden.count > 1 { return .twijfel }
    let bij = tijdBij(d, in: brief, alle: inBrief)
    return .dag(dag, uur: bij?.uur, minuut: bij?.minuut)
  }

  /// Een datum uit de tekst als dag. Zonder jaar: dit jaar, of volgend jaar als hij al meer dan een week voorbij is.
  static func alsDatum(_ d: Datum, nu: Date, _ k: Calendar) -> Date? {
    if let j = d.jaar { return k.date(from: DateComponents(year: j, month: d.maand, day: d.dag)) }
    guard let dit = k.date(from: DateComponents(year: k.component(.year, from: nu), month: d.maand, day: d.dag)) else { return nil }
    return dit < k.date(byAdding: .day, value: -7, to: k.startOfDay(for: nu))! ? k.date(byAdding: .year, value: 1, to: dit) : dit
  }

  /// De ene tijd die bij een datum staat: in dezelfde zin, of anders in de regel ervoor of erna ("Datum: …" ⏎ "Tijd: …") als er
  /// geen andere datum vlak bij staat. Nil: geen of meer dan één.
  static func tijdBij(_ d: Datum, in bron: String, alle: [Datum]) -> Tijd? {
    let t2 = bron as NSString, zin = zinRond(d.r, in: t2), alleTijden = klokTijden(in: bron, zonder: alle.map(\.r))
    var tijden = alleTijden.filter { NSLocationInRange($0.r.location, zin) }
    if tijden.isEmpty {
      tijden = alleTijden.filter { tt in NSLocationInRange(tt.r.location, rondom(zin, in: t2))
        && !alle.contains { $0.r.location != d.r.location && NSLocationInRange($0.r.location, rondom(zinRond(tt.r, in: t2), in: t2)) } }
    }
    // "Donderdag 17 december 2026" ⏎ "17:30 tot 19:00 uur": een tijdvak is één tijd, het begin (toets van 20 op de Mac, 11 nov:
    // bij de foto van een kerstviering maakte de app 3 van 3 keer geen kaart, omdat er twee tijden bij de datum stonden).
    if tijden.count == 2, tijdvak(tijden[0], tijden[1], in: t2) != nil { return tijden[0] }
    return tijden.count == 1 ? tijden[0] : nil
  }

  /// "17:30 tot 19:00 uur", "10:00 - 11:30", "14.00–15.30": twee tijden met alleen "tot" of een streepje ertussen zijn één
  /// tijdvak. Geeft de minuten ertussen, of nil.
  static func tijdvak(_ a: Tijd, _ b: Tijd, in t: NSString) -> Int? {
    let van = NSMaxRange(a.r)
    guard van <= b.r.location else { return nil }
    let tussen = t.substring(with: NSRange(location: van, length: b.r.location - van))
    guard tussen.range(of: #"^\s*(?:uur\s*)?(?:tot|t/m|-|–|—|until|till|to|bis)\s*$"#, options: [.regularExpression, .caseInsensitive]) != nil else { return nil }
    let m = (b.uur * 60 + b.minuut) - (a.uur * 60 + a.minuut)
    return m > 0 ? m : nil
  }

  /// Hoe lang het duurt als de brief een tijdvak noemt dat op deze tijd begint ("17:30 tot 19:00 uur": 90). Anders nil.
  static func minuten(vanaf uur: Int, _ minuut: Int, in bron: String) -> Int? {
    let t = bron as NSString
    let tijden = klokTijden(in: bron, zonder: datums(in: bron).map(\.r)).sorted { $0.r.location < $1.r.location }
    for (a, b) in zip(tijden, tijden.dropFirst()) where a.uur == uur && a.minuut == minuut {
      if let m = tijdvak(a, b, in: t) { return m }
    }
    return nil
  }

  /// Het model gaf alleen een weekdag ("donderdag") bij een brief of foto. Staat er in de brief precies één datum op die
  /// weekdag ("Donderdag 17 december 2026"), dan is dat de dag, niet de eerstvolgende donderdag (toets van 20 op de Mac,
  /// 11 nov: de kerstviering op de foto kwam op do 12 november in plaats van do 17 december).
  static func datumOpWeekdag(_ brief: String, zoals d: Date, woord: String, nu: Date = Date(), kalender k: Calendar = .current) -> Date? {
    let w = woord.lowercased()
    guard !w.contains(where: \.isNumber),
          w.range(of: #"(maan|dins|woens|donder|vrij|zater|zon)dag|(mon|tues|wednes|thurs|fri|satur|sun)day|montag|dienstag|mittwoch|donnerstag|freitag|samstag|sonntag"#, options: .regularExpression) != nil
    else { return nil }
    let weekdag = k.component(.weekday, from: d)
    var gevonden: [Date] = []
    for x in datums(in: brief) {
      guard let a = alsDatum(x, nu: nu, k), k.component(.weekday, from: a) == weekdag, !gevonden.contains(where: { k.isDate($0, inSameDayAs: a) }) else { continue }
      gevonden.append(a)
    }
    return gevonden.count == 1 ? gevonden[0] : nil
  }

  /// Een titel voor een kaart die de app zelf uit een brief maakt: de eerste korte regel (meestal de afzender), letterlijk.
  static func titel(_ brief: String) -> String? {
    // Een uitnodiging: wat er gevierd wordt staat onder "Uitnodiging", niet de afzender bovenaan (taaltoets 17 nov, A09:
    // "Basisschool De Regenboog" in plaats van "Kerstviering voor alle ouders en kinderen").
    let regels = brief.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    if let i = regels.prefix(5).firstIndex(where: { $0.range(of: #"^(uitnodiging|invitation|einladung|invito|invitación|convite)\W*$"#, options: [.regularExpression, .caseInsensitive]) != nil }),
       i + 1 < regels.count, (3...60).contains(regels[i + 1].count), !regels[i + 1].contains(where: \.isNumber) { return regels[i + 1] }
    for regel in brief.split(whereSeparator: \.isNewline).prefix(4) {
      let r = regel.trimmingCharacters(in: .whitespaces)
      if (3...40).contains(r.count), r.contains(where: \.isLetter), !r.contains(where: \.isNumber), !r.hasSuffix(",") { return r }
    }
    return nil
  }
  private static func t0(_ s: String) -> (uur: Int, minuut: Int)? {
    let t = s.trimmingCharacters(in: .whitespaces)
    guard !t.isEmpty else { return nil }
    if let k = klokTijden(in: t).first { return (k.uur, k.minuut) }
    let delen = t.split(separator: ":").compactMap { Int($0) }
    return delen.count == 2 && (0...23).contains(delen[0]) && (0...59).contains(delen[1]) ? (delen[0], delen[1]) : nil
  }

  // MARK: wat je moet doen, en wanneer (17 nov 2026)

  /// De zin uit de brief die zegt wat je vóór een datum moet doen ("Dien dan vóór 1 januari 2027 schriftelijk bezwaar in bij
  /// ons"), met de datum vet. Taaltoets 17 nov: bij een brief zonder rekening liet het model in es, ja, ko, pt, vi en zh de
  /// stap weg (B04 huurverhoging), of de termijn (B07, B08). Nil: geen rekening of teruggave nodig, en geen termijn in de brief.
  static func teDoen(_ bron: String) -> Gevonden? {
    let t = bron as NSString
    for d in datums(in: bron) {
      let zin = zinRond(d.r, in: t)
      let z = t.substring(with: zin)
      // Een termijnwoord vlak voor de datum, en een opdracht in de zin (geen "Datum: …" of "Dagtekening").
      let voor = t.substring(with: NSRange(location: zin.location, length: max(0, d.r.location - zin.location)))
      // Het termijnwoord staat vlak voor de datum ("vóór 1 januari", "uiterlijk op 31 december"), niet ergens in de zin ("Wij
      // stellen voor uw huur per 1 januari …").
      guard voor.range(of: #"(?<!\p{L})(?:vóór|voor|uiterlijk|before|by|bis|spätestens|vor)\s+(?:op\s+|de\s+|het\s+|den\s+|dem\s+|zum\s+|am\s+|the\s+)?$"#, options: [.regularExpression, .caseInsensitive]) != nil,
            z.range(of: #"^\s*(?:datum|dagtekening|date)\b"#, options: [.regularExpression, .caseInsensitive]) == nil else { continue }
      if let g = knip(t, zin: zin, nadruk: [d.r]) { return g }
    }
    return nil
  }
  /// "Te doen: „Dien dan vóór **1 januari 2027** schriftelijk bezwaar in bij ons.”" in de taal van de vraag (de zin blijft zoals
  /// hij in de brief staat).
  static func teDoenKop(_ bron: String, taal: String) -> String? {
    guard let g = teDoen(bron) else { return nil }
    let (o, s) = taal == "de" ? ("„", "“") : taal == "nl" ? ("„", "”") : ("“", "”")
    return MeloTaal.$vraag.withValue(MeloTaal(rawValue: taal) ?? .en) { L("Te doen", "To do", "Zu tun") + ": " + o + g.markdown + s }
  }

  // MARK: datums in het antwoord (17 nov 2026)

  /// Een datum in een Japans, Chinees of Koreaans antwoord die niet in de brief staat, verbeterd of weg (taaltoets 17 nov:
  /// "8 december 2026" uit een Nederlandse brief werd 8月12日, 11月8日 of 8월 24일; "1 december" werd 12月31日). Het model
  /// draait dag en maand om of verliest er een. De app kent de datums van de brief: een omgedraaide datum wordt de goede,
  /// een datum met precies één kandidaat in de brief (de dag als maand gelezen, dezelfde dag, of dezelfde maand) ook.
  /// Anders gaat de zin eruit. Andere talen raakt dit niet: daar schrijft het model de maand als woord.
  static func datumsNagekeken(_ antwoord: String, bron: String) -> String {
    let inBrief = datums(in: bron)
    guard !inBrief.isEmpty else { return antwoord }
    let rx = try! NSRegularExpression(pattern: #"(\d{1,2})\s*(月|월)\s*(\d{1,2})\s*(日|일)"#)
    var uit = antwoord as NSString
    var weg: [NSRange] = []
    for m in rx.matches(in: antwoord, range: NSRange(location: 0, length: uit.length)).reversed() {
      let ma = Int(uit.substring(with: m.range(at: 1))) ?? 0, d = Int(uit.substring(with: m.range(at: 3))) ?? 0
      if inBrief.contains(where: { $0.maand == ma && $0.dag == d }) { continue }
      func uniek(_ f: (Datum) -> Bool) -> Datum? {
        var gezien: [Datum] = []
        for x in inBrief where f(x) && !gezien.contains(where: { $0.dag == x.dag && $0.maand == x.maand }) { gezien.append(x) }
        return gezien.count == 1 ? gezien[0] : nil
      }
      let goed = uniek { $0.maand == d && $0.dag == ma } ?? uniek { $0.dag == ma } ?? uniek { $0.dag == d } ?? uniek { $0.maand == ma }
      if let g = goed {
        let w = uit.substring(with: m.range(at: 2)) == "월" ? "\(g.maand)월 \(g.dag)일" : "\(g.maand)月\(g.dag)日"
        uit = uit.replacingCharacters(in: m.range, with: w) as NSString
      } else { weg.append(m.range) }
    }
    guard !weg.isEmpty else { return uit as String }
    // Een datum die niet te verbeteren is: de zin eruit (zinnen eindigen op 。 . ! ?).
    let t = uit as String
    let zinnen = t.replacingOccurrences(of: #"(?<=[。．.!?！？])\s*"#, with: "\u{0}", options: .regularExpression).components(separatedBy: "\u{0}")
    let rest = zinnen.filter { z in rx.matches(in: z, range: NSRange(z.startIndex..., in: z)).allSatisfy { m in
      let s = z as NSString; let ma = Int(s.substring(with: m.range(at: 1))) ?? 0, d = Int(s.substring(with: m.range(at: 3))) ?? 0
      return inBrief.contains { $0.maand == ma && $0.dag == d } } }
    return rest.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
  }

  /// Een antwoord dat de brief regel voor regel overtypt (taaltoets 17 nov: Gemma zette in het Turks de hele Nederlandse
  /// brief onder zijn uitleg): regels die letterlijk in de brief staan gaan eruit, als het er drie of meer zijn. Een losse
  /// geciteerde zin in een eigen zin blijft.
  static func zonderOvergetypteBrief(_ antwoord: String, bron: String) -> String {
    func plat(_ s: String) -> String {
      s.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        .trimmingCharacters(in: .whitespaces).lowercased()
    }
    let brief = plat(bron.replacingOccurrences(of: "\n", with: " "))
    let regels = antwoord.components(separatedBy: "\n")
    let over = regels.indices.filter { i in let p = plat(regels[i]); return p.count >= 12 && brief.contains(p) }
    guard over.count >= 3 else { return antwoord }
    let weg = Set(over)
    return regels.indices.filter { !weg.contains($0) }.map { regels[$0] }.joined(separator: "\n")
      .replacingOccurrences(of: #"\n{3,}"#, with: "\n\n", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
  }

  // MARK: Betalen

  /// De zin met het bedrag, en de termijn vet als die in dezelfde zin staat. Staat de termijn ergens anders, dan die zin
  /// erbij. Leeg: het bedrag staat niet letterlijk in de bron.
  static func voorBetaling(_ bron: String, bedrag: String, termijn: String?) -> [Gevonden] {
    let t = bron as NSString
    guard let doel = centen(bedrag) else { return [] }
    let alleDatums = datums(in: bron)
    let termijnDatums = (termijn ?? "").components(separatedBy: " of ").compactMap { datums(in: $0).first }
    func isTermijn(_ d: Datum) -> Bool { termijnDatums.contains { $0.dag == d.dag && $0.maand == d.maand && ($0.jaar == nil || d.jaar == nil || $0.jaar == d.jaar) } }
    let bedragen = bedragRe.matches(in: bron, range: NSRange(location: 0, length: t.length)).filter { centen(t.substring(with: $0.range)) == doel }
    guard !bedragen.isEmpty else { return [] }
    // Het bedrag in de zin met de termijn gaat voor; anders het eerste.
    var keus: (zin: NSRange, nadruk: [NSRange])?
    for m in bedragen {
      let zin = zinRond(m.range, in: t)
      let termijnHier = alleDatums.filter { isTermijn($0) && NSLocationInRange($0.r.location, zin) }.map(\.r)
      if !termijnHier.isEmpty { keus = (zin, [m.range] + termijnHier.prefix(1)); break }
      if keus == nil { keus = (zin, [m.range]) }
    }
    guard let k = keus, let eerste = knip(t, zin: k.zin, nadruk: k.nadruk) else { return [] }
    var uit = [eerste]
    if k.nadruk.count == 1, let d = alleDatums.first(where: isTermijn) {
      if let z = knip(t, zin: zinRond(d.r, in: t), nadruk: [d.r]) { uit.append(z) }
    }
    return uit
  }

  /// De regel onder "Te betalen" boven het antwoord: de zin(nen) uit de brief met het bedrag en de termijn vet. Taal: nl, en, de.
  /// Alle talen van Melo (16 nov, taaltoets: "Uit de brief" boven een Franse vraag): L() met de taal van de vraag.
  static func onderKop(_ bron: String, bedrag: String, termijn: String?, taal: String) -> String {
    let z = voorBetaling(bron, bedrag: bedrag, termijn: termijn)
    let (o, s) = taal == "de" ? ("„", "“") : taal == "nl" ? ("„", "”") : ("“", "”")
    return MeloTaal.$vraag.withValue(MeloTaal(rawValue: taal) ?? .en) {
      guard !z.isEmpty else {
        return L("Dit bedrag staat niet letterlijk in de brief. Kijk het even na.", "This amount isn’t in the letter word for word. Please check it.",
                 "Dieser Betrag steht nicht wörtlich im Brief. Bitte prüf ihn kurz.")
      }
      return L("Uit de brief", "From the letter", "Aus dem Brief") + ": " + z.map { o + $0.markdown + s }.joined(separator: " ")
    }
  }

  /// Een bedrag in centen: "€ 1.234,50", "1,234.50", "89,-", "EUR 89". Nil: geen bedrag.
  static func centen(_ s: String) -> Int? {
    guard let m = getalRe.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)), let r = Range(m.range, in: s) else { return nil }
    var g = String(s[r]).replacingOccurrences(of: ",-", with: "").replacingOccurrences(of: "\u{00a0}", with: "").replacingOccurrences(of: " ", with: "")
    var dec = 0
    if let laatste = g.lastIndex(where: { $0 == "," || $0 == "." }), g.distance(from: laatste, to: g.endIndex) == 3 {
      dec = Int(g[g.index(after: laatste)...]) ?? 0
      g = String(g[..<laatste])
    }
    guard let heel = Int(g.filter(\.isNumber)) else { return nil }
    return heel * 100 + dec
  }

  // MARK: Datums en tijden in tekst

  struct Datum { var r: NSRange; var dag: Int; var maand: Int; var jaar: Int? }
  struct Tijd { var r: NSRange; var uur: Int; var minuut: Int }

  static let maandNummer: [String: Int] = {
    var m: [String: Int] = [:]
    let lijsten = [
      ["januari", "februari", "maart", "april", "mei", "juni", "juli", "augustus", "september", "oktober", "november", "december"],
      ["january", "february", "march", "april", "may", "june", "july", "august", "september", "october", "november", "december"],
      ["januar", "februar", "märz", "april", "mai", "juni", "juli", "august", "september", "oktober", "november", "dezember"],
      ["jan", "feb", "mrt", "apr", "mei", "jun", "jul", "aug", "sep", "okt", "nov", "dec"],
      ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sept", "oct", "nov", "dez"],
      ["jän", "febr", "maerz", "apr", "mai", "juni", "juli", "aug", "sep", "okt", "nov", "dez"],
    ]
    for l in lijsten { for (i, n) in l.enumerated() { m[n] = i + 1 } }
    return m
  }()
  private static var maandAlt: String { maandNummer.keys.sorted { $0.count > $1.count }.joined(separator: "|") }
  private static func re(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  /// 12 november 2026, 12 nov., 12. November, 12th of November
  private static let dagMaand = re("(?<![\\p{L}\\d])(\\d{1,2})(?:e|ste|de|st|nd|rd|th)?\\.?\\s+(?:of\\s+)?(" + maandAlt + ")\\.?(?![\\p{L}])(?:,?\\s+(\\d{4}))?")
  /// November 12, 2026
  private static let maandDag = re("(?<![\\p{L}])(" + maandAlt + ")\\.?\\s+(\\d{1,2})(?:st|nd|rd|th)?(?![\\d])(?:,?\\s+(\\d{4}))?")
  /// 12-11-2026, 12/11/26, 12.11.2026, 12-11, 12/11 (een punt alleen met jaar: "14.30" is een tijd)
  private static let cijfers = re("(?<![\\d.,/-])(\\d{1,2})(?:([-/])(\\d{1,2})(?:\\2(\\d{2}|\\d{4}))?|\\.(\\d{1,2})\\.(\\d{2}|\\d{4}))(?![\\d/-]|[.,]\\d)")
  /// 2026-11-12
  private static let iso = re("(?<!\\d)(\\d{4})-(\\d{2})-(\\d{2})(?!\\d)")

  static func datums(in s: String) -> [Datum] {
    let t = s as NSString, alles = NSRange(location: 0, length: t.length)
    func g(_ m: NSTextCheckingResult, _ i: Int) -> String? { m.range(at: i).location == NSNotFound ? nil : t.substring(with: m.range(at: i)) }
    func jaar(_ j: String?) -> Int? { j.flatMap(Int.init).map { $0 < 100 ? 2000 + $0 : $0 } }
    var uit: [Datum] = []
    func voeg(_ d: Datum) {
      guard (1...12).contains(d.maand), (1...31).contains(d.dag), !uit.contains(where: { NSIntersectionRange($0.r, d.r).length > 0 }) else { return }
      uit.append(d)
    }
    for m in iso.matches(in: s, range: alles) {
      if let j = g(m, 1).flatMap(Int.init), let mm = g(m, 2).flatMap(Int.init), let d = g(m, 3).flatMap(Int.init) { voeg(Datum(r: m.range, dag: d, maand: mm, jaar: j)) }
    }
    for m in dagMaand.matches(in: s, range: alles) {
      if let d = g(m, 1).flatMap(Int.init), let mm = g(m, 2).map({ maandNummer[$0.lowercased()] ?? 0 }) { voeg(Datum(r: m.range, dag: d, maand: mm, jaar: jaar(g(m, 3)))) }
    }
    for m in maandDag.matches(in: s, range: alles) {
      if let mm = g(m, 1).map({ maandNummer[$0.lowercased()] ?? 0 }), let d = g(m, 2).flatMap(Int.init) { voeg(Datum(r: m.range, dag: d, maand: mm, jaar: jaar(g(m, 3)))) }
    }
    for m in cijfers.matches(in: s, range: alles) {
      guard let d = g(m, 1).flatMap(Int.init) else { continue }
      if let mm = g(m, 3).flatMap(Int.init) { voeg(Datum(r: m.range, dag: d, maand: mm, jaar: jaar(g(m, 4)))) }
      else if let mm = g(m, 5).flatMap(Int.init) { voeg(Datum(r: m.range, dag: d, maand: mm, jaar: jaar(g(m, 6)))) }
    }
    return uit.sorted { $0.r.location < $1.r.location }
  }

  /// 14:30, 14.30 uur, 14.30u, 14h30, 9 uur, 14 Uhr, 2:30 pm, 9 am. Niet binnen een datum of een bedrag. Ook over een
  /// regeleinde of spatie rond de dubbele punt ("14⏎:30", "14 :30"): de tekstlaag van een PDF breekt soms midden in
  /// een tijd, en PDFKit maakt er een spatie van (simulator 6 nov).
  private static let tijdRe = re("(?<![\\d.,:€$£])(\\d{1,2})(?:(?:[ \\n]?:[ \\n]?|\\n?[.h]\\n?)(\\d{2})(?!\\d)(?:\\s?(?:uur|u|Uhr|h)(?![\\p{L}]))?|\\s?(uur|Uhr)(?![\\p{L}]))(?:\\s?(am|pm|a\\.m\\.|p\\.m\\.))?(?![.,]\\d)")
  private static let ampmRe = re("(?<![\\d.,:€$£])(\\d{1,2})\\s?(am|pm|a\\.m\\.|p\\.m\\.)(?![\\p{L}])")

  static func klokTijden(in s: String, zonder bezet: [NSRange] = []) -> [Tijd] {
    let t = s as NSString, alles = NSRange(location: 0, length: t.length)
    func g(_ m: NSTextCheckingResult, _ i: Int) -> String? { m.range(at: i).location == NSNotFound ? nil : t.substring(with: m.range(at: i)) }
    var uit: [Tijd] = []
    for m in tijdRe.matches(in: s, range: alles) + ampmRe.matches(in: s, range: alles) {
      guard !bezet.contains(where: { NSIntersectionRange($0, m.range).length > 0 }),
            !uit.contains(where: { NSIntersectionRange($0.r, m.range).length > 0 }),
            var u = g(m, 1).flatMap(Int.init) else { continue }
      let ampm = m.numberOfRanges > 4 ? g(m, 4) : g(m, 2)
      let min = m.numberOfRanges > 4 ? (g(m, 2).flatMap(Int.init) ?? 0) : 0
      if let a = ampm?.lowercased() {
        if a.hasPrefix("p"), u < 12 { u += 12 }
        if a.hasPrefix("a"), u == 12 { u = 0 }
      }
      guard (0...23).contains(u), (0...59).contains(min) else { continue }
      uit.append(Tijd(r: m.range, uur: u, minuut: min))
    }
    return uit.sorted { $0.r.location < $1.r.location }
  }

  // MARK: Zinnen

  /// Afkortingen waar een punt geen einde van een zin is.
  private static let afkortingen: Set<String> = ["o.v.v", "t.a.v", "z.s.m", "m.b.t", "i.v.m", "a.u.b", "s.v.p", "bijv", "bv", "nr", "dhr", "mevr", "mw", "dr", "drs", "ir", "mr", "ing", "str", "tel", "ca", "jl", "e.d", "etc", "evt", "incl", "excl", "vs", "st", "z.o.z", "zgn", "resp", "jan", "feb", "mrt", "apr", "jun", "jul", "aug", "sep", "sept", "okt", "oct", "nov", "dec", "dez", "mo", "di", "wo", "do", "vr", "za", "zo", "ma", "geb", "a.m", "p.m", "z.B", "Hr", "Fr", "bzw", "ggf", "usw"]

  /// De zin om een stuk heen: van het einde van de vorige zin (of regel) tot het einde van deze.
  static func zinRond(_ r: NSRange, in t: NSString) -> NSRange {
    let n = t.length
    func isEinde(_ i: Int) -> Bool {
      // Een einde na positie i: een regeleinde, of . ! ? gevolgd door spatie en een hoofdletter of cijfer.
      let c = t.character(at: i)
      if c == 10 || c == 13 {
        // Een regeleinde midden in een zin (tekstlaag van een PDF: "W⏎ij", "om 14⏎:30", "donderdag⏎19 november") is geen
        // einde: de regel ervoor eindigt op een letter, cijfer of komma en de volgende begint klein, met een cijfer of met : . ,
        var v = i - 1
        while v >= 0, t.character(at: v) == 32 { v -= 1 }
        var j = i + 1
        while j < n, t.character(at: j) == 32 { j += 1 }
        guard v >= 0, j < n, let voor = UnicodeScalar(t.character(at: v)), let na = UnicodeScalar(t.character(at: j)), na != "\n", na != "\r" else { return true }
        let open = CharacterSet.letters.contains(voor) || CharacterSet.decimalDigits.contains(voor) || voor == ","
        let verder = CharacterSet.lowercaseLetters.contains(na) || CharacterSet.decimalDigits.contains(na) || ":.,)".unicodeScalars.contains(na)
        return !(open && verder)
      }
      guard c == 46 || c == 33 || c == 63, i + 2 < n || i + 1 == n else { return false }
      if i + 1 == n { return true }
      guard let sp = UnicodeScalar(t.character(at: i + 1)), CharacterSet.whitespaces.contains(sp) else { return false }
      if c != 46 { return true }
      // Het woord vóór de punt: een afkorting of een getal ("12." in "12. November") is geen einde.
      var b = i
      while b > 0, let u = UnicodeScalar(t.character(at: b - 1)), !CharacterSet.whitespacesAndNewlines.contains(u), u != "(" { b -= 1 }
      let woord = t.substring(with: NSRange(location: b, length: i - b))
      if afkortingen.contains(woord) || afkortingen.contains(woord.lowercased()) || (woord.count <= 2 && woord.allSatisfy(\.isNumber)) { return false }
      if woord.count == 1, woord.first?.isLetter == true { return false }
      var j = i + 1
      while j < n, let u = UnicodeScalar(t.character(at: j)), u == " " || u == "\t" { j += 1 }
      guard j < n, let v = UnicodeScalar(t.character(at: j)) else { return true }
      return CharacterSet.uppercaseLetters.contains(v) || CharacterSet.decimalDigits.contains(v) || v == "\"" || v == "„" || v == "“"
    }
    var a = min(r.location, n)
    while a > 0, !isEinde(a - 1) { a -= 1 }
    var e = min(NSMaxRange(r), n)
    if e > 0, e > r.location, isEinde(e - 1) { /* het stuk eindigt zelf op een einde */ }
    else { while e < n, !isEinde(e) { e += 1 }; if e < n, t.character(at: e) != 10, t.character(at: e) != 13 { e += 1 } }
    return NSRange(location: a, length: max(0, e - a))
  }

  /// Hooguit zo lang op de kaart; langer: rond de vette stukken, met … aan de kant waar iets wegvalt.
  static let maxLengte = 220

  /// Het stuk uit de bron, zonder witruimte aan de randen, met de vette stukken erin. Nil als er niets overblijft.
  static func knip(_ t: NSString, zin: NSRange, nadruk: [NSRange]) -> Gevonden? {
    var z = zin
    // Witruimte en opsommingstekens aan de randen eraf.
    while z.length > 0, let u = UnicodeScalar(t.character(at: z.location)), CharacterSet.whitespacesAndNewlines.contains(u) || u == "-" || u == "•" || u == "*" { z.location += 1; z.length -= 1 }
    while z.length > 0, let u = UnicodeScalar(t.character(at: NSMaxRange(z) - 1)), CharacterSet.whitespacesAndNewlines.contains(u) { z.length -= 1 }
    guard z.length > 0 else { return nil }
    var voor = "", na = ""
    if z.length > maxLengte, let eerste = nadruk.map(\.location).min(), let laatste = nadruk.map(NSMaxRange).max() {
      let ruimte = max(0, maxLengte - (laatste - eerste)) / 2
      var a = max(z.location, eerste - ruimte), e = min(NSMaxRange(z), laatste + ruimte)
      // Op een woordgrens knippen.
      while a > z.location, a < eerste, let u = UnicodeScalar(t.character(at: a - 1)), !CharacterSet.whitespacesAndNewlines.contains(u) { a += 1 }
      while e < NSMaxRange(z), e > laatste, let u = UnicodeScalar(t.character(at: e)), !CharacterSet.whitespacesAndNewlines.contains(u) { e -= 1 }
      if a > z.location { voor = "… " }
      if e < NSMaxRange(z) { na = " …" }
      z = NSRange(location: a, length: e - a)
      while z.length > 0, let u = UnicodeScalar(t.character(at: z.location)), CharacterSet.whitespacesAndNewlines.contains(u) { z.location += 1; z.length -= 1 }
      while z.length > 0, let u = UnicodeScalar(t.character(at: NSMaxRange(z) - 1)), CharacterSet.whitespacesAndNewlines.contains(u) { z.length -= 1 }
    }
    let kern = t.substring(with: z)
    let delta = (voor as NSString).length - z.location
    let vet = nadruk.compactMap { r -> Range<Int>? in
      let i = NSIntersectionRange(r, z)
      return i.length > 0 ? (i.location + delta)..<(NSMaxRange(i) + delta) : nil
    }.sorted { $0.lowerBound < $1.lowerBound }
    return Gevonden(zin: voor + kern + na, nadruk: vet)
  }

  private static let bedragRe = re("(?:€|EUR)\\s?\\d{1,3}(?:[.,\\u00a0 ]?\\d{3})*(?:[.,]\\d{2}|,-)?(?!\\d)|\\d{1,3}(?:[.,]?\\d{3})*[.,]\\d{2}\\s?(?:€|EUR)?(?!\\d)|(?<![\\d.,])\\d{1,3}(?:\\.\\d{3})*,-")
  private static let getalRe = re("\\d{1,3}(?:[.,\\u00a0 ]?\\d{3})*(?:[.,]\\d{2}|,-)?(?!\\d)")
}
