// Toets voor de typkaart in 15 talen (16 nov 2026): de afspraakzinnen A01–A08 uit de taaltoets
// (harnas/toets20/talen/set-<taal>.json) gaan door Vormen.herken, zonder model en zonder agenda. "Nu" staat vast op
// maandag 16 november 2026, 10:00. Draaien: sh toets-typkaart-talen.sh (of TALEN="fr ja" sh toets-typkaart-talen.sh).
import Foundation

@main struct ToetsTypkaartTalen {
  static let cal = Calendar.current
  static let nu = cal.date(from: DateComponents(year: 2026, month: 11, day: 16, hour: 10))!
  static func dag(_ d: Date, plus n: Int) -> Date { cal.date(byAdding: .day, value: n, to: cal.startOfDay(for: d))! }

  /// De verwachte dag, zoals harnas/keur-talen.mjs hem uitrekent.
  static func verwachteDag(_ w: [String: Any]) -> Date? {
    if let s = w["datum"] as? String {
      let p = s.split(separator: "-").compactMap { Int($0) }
      return cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2]))
    }
    if let n = w["plus"] as? Int { return dag(nu, plus: n) }
    if w["laatsteDagMaand"] as? Bool == true {
      let r = cal.range(of: .day, in: .month, for: nu)!
      return cal.date(from: DateComponents(year: 2026, month: 11, day: r.count))
    }
    if let wd = w["weekdag"] as? String, let doel = ["zo", "ma", "di", "wo", "do", "vr", "za"].firstIndex(of: wd) {
      let vandaag = cal.component(.weekday, from: nu) - 1
      if let weken = w["weken"] as? Int {
        let maandag = dag(nu, plus: -((vandaag + 6) % 7))
        return dag(maandag, plus: 7 * weken + (doel + 6) % 7)
      }
      var d = dag(nu, plus: 1); while cal.component(.weekday, from: d) - 1 != doel { d = dag(d, plus: 1) }
      return d
    }
    return nil
  }

  static func main() async {
    // Eén zin bekijken: ZIN="..." ZINTAAL=fr ./.toets/toets-typkaart-talen
    let env = ProcessInfo.processInfo.environment
    if let zin = env["ZIN"], let mt = MeloTaal(rawValue: env["ZINTAAL"] ?? "en") {
      let e = MeloTaal.$vraag.withValue(mt) { Herkenning.naarEngels(zin) }
      let dt = Vormen.dagEnTijd(e, nu: nu)
      print("engels: \(e)\ndag \(dt.dag.map { "\($0)" } ?? "–") uur \(dt.uur.map { "\($0.0):\($0.1)" } ?? "–") min \(dt.minuten ?? 0) rest \"\(dt.rest)\"")
      let v = await MeloTaal.$vraag.withValue(mt) { Vormen.herken(zin, nu: nu) }
      print(v.map { "\($0.soort) \"\($0.opslagTitel)\" begin \($0.begin.map { "\($0)" } ?? "–") zeker \($0.zeker)" } ?? "geen kaart")
      return
    }
    let map = URL(fileURLWithPath: "harnas/toets20/talen")
    let talen = (ProcessInfo.processInfo.environment["TALEN"] ?? "nl en de fr es it pt da sv nb tr ja ko zh vi").split(separator: " ").map(String.init)
    let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd HH:mm"
    var totaal = 0, totaalGoed = 0
    for taal in talen {
      guard let data = try? Data(contentsOf: map.appendingPathComponent("set-\(taal).json")),
            let set = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]], let mt = MeloTaal(rawValue: taal) else { print("? \(taal)"); continue }
      var goed = 0, n = 0
      for x in set {
        guard let id = x["id"] as? String, ["A01", "A02", "A03", "A04", "A05", "A06", "A07", "A08"].contains(id),
              let vraag = x["vraag"] as? String, let v = x["verwacht"] as? [String: Any], let w = v["wanneer"] as? [String: Any] else { continue }
        n += 1
        let vorm = await MeloTaal.$vraag.withValue(mt) { Vormen.herken(vraag, nu: nu) }
        var fouten: [String] = []
        if let vorm {
          let soort = v["kaart"] as? String == "herinnering" ? VormSoort.herinnering : .afspraak
          if vorm.soort != soort { fouten.append("soort \(vorm.soort)") }
          if let d = verwachteDag(w), vorm.dag.map({ cal.isDate($0, inSameDayAs: d) }) != true { fouten.append("dag \(vorm.dag.map { f.string(from: $0) } ?? "–")") }
          if let tijd = v["tijd"] as? String {
            let t = vorm.begin.map { String(format: "%02d:%02d", cal.component(.hour, from: $0), cal.component(.minute, from: $0)) }
            if t != tijd { fouten.append("tijd \(t ?? "–") moet \(tijd)") }
          }
          if let m = v["minuten"] as? Int, vorm.minuten != m { fouten.append("minuten \(vorm.minuten) moet \(m)") }
          if let p = v["titel"] as? String, vorm.opslagTitel.range(of: p, options: [.regularExpression, .caseInsensitive]) == nil { fouten.append("titel \"\(vorm.opslagTitel)\"") }
          if !vorm.zeker { fouten.append("niet zeker") }
        } else { fouten.append("geen kaart (\"\(MeloTaal.$vraag.withValue(mt) { Herkenning.naarEngels(vraag) })\")") }
        if fouten.isEmpty { goed += 1 } else { print("✗ \(taal) \(id) \(vraag)\n     \(fouten.joined(separator: ", "))") }
      }
      // A09/A10: "Zet dit in mijn agenda" met de foto van een uitnodiging of afsprakenkaart. Zonder kaart van het model maakt
      // Plannen.kaartUitBrief hem uit de brief (17 nov: in de andere talen kwam er geen kaart).
      for x in set {
        guard let id = x["id"] as? String, ["A09", "A10"].contains(id), let vraag = x["vraag"] as? String, let regels = x["regels"] as? [String],
              let v = x["verwacht"] as? [String: Any], let w = v["wanneer"] as? [String: Any] else { continue }
        n += 1
        let p = MeloTaal.$vraag.withValue(mt) { Plannen.kaartUitBrief(regels.joined(separator: "\n"), vraag: vraag, antwoord: "", nu: nu) }
        var fouten: [String] = []
        if let p {
          if let d = verwachteDag(w), !cal.isDate(p.begin, inSameDayAs: d) { fouten.append("dag \(f.string(from: p.begin))") }
          if let tijd = v["tijd"] as? String, String(format: "%02d:%02d", cal.component(.hour, from: p.begin), cal.component(.minute, from: p.begin)) != tijd { fouten.append("tijd") }
          if let m = v["minuten"] as? Int, p.minuten != m { fouten.append("minuten \(p.minuten)") }
          if let t = v["titel"] as? String, p.titel.range(of: t, options: [.regularExpression, .caseInsensitive]) == nil { fouten.append("titel \"\(p.titel)\"") }
          if p.herinnering { fouten.append("herinnering") }
        } else { fouten.append("geen kaart") }
        if fouten.isEmpty { goed += 1 } else { print("✗ \(taal) \(id) \(vraag)\n     \(fouten.joined(separator: ", "))") }
      }
      print("\(taal): \(goed)/\(n)")
      totaal += n; totaalGoed += goed
    }
    // De kop boven een brief in de taal van de vraag (16 nov, taaltoets: "To pay … (binnen 30 dagen of the letter date)",
    // "Uit de brief", "You get … back" boven een Franse vraag). Geen Engelse of Nederlandse vaste woorden in de andere talen.
    let brief = "Gemeente Zwolle\nAan: familie Yilmaz, Assendorperstraat 18, 8012 DH Zwolle\nDagtekening: 4 november 2026\nOnderwerp: Aanslag rioolheffing en afvalstoffenheffing 2026 (tweede aanslag)\nAanslagnummer: 2026-0418823\n\nBeste familie Yilmaz,\n\nU betaalt voor de tweede helft van 2026 in totaal € 212,46:\nrioolheffing € 98,10 en afvalstoffenheffing € 114,36.\nBetaal het totaalbedrag binnen 30 dagen na de dagtekening van deze aanslag\nop rekening NL16 TEST 1234 5670 00 o.v.v. het aanslagnummer.\nHeeft u een laag inkomen? Dan kunt u kwijtschelding aanvragen via zwolle.nl/kwijtschelding.\n\nMet vriendelijke groet,\nTeam Belastingen"   // B02 uit de taaltoets
    let terugBrief = "Polderstroom Energie\nAan: L. Visser, Havenkade 9, 1621 AE Hoorn\nDatum: 2 november 2026\nOnderwerp: Uw jaarafrekening 1 oktober 2025 tot en met 30 september 2026\nKlantnummer: 300 455 912\n\nBeste L. Visser,\n\nU heeft dit jaar minder energie verbruikt dan u met uw termijnbedragen heeft betaald.\nU krijgt € 236,18 van ons terug. Dit bedrag staat binnen 10 werkdagen op uw rekening.\nUw nieuwe termijnbedrag wordt € 142,00 per maand, vanaf 1 december 2026. Dat schrijven wij automatisch af.\nWilt u een ander termijnbedrag? Pas het aan in de Polderstroom-app.\n\nMet vriendelijke groet,\nPolderstroom Energie"   // B06
    let vreemd = ["To pay", "of the letter date", "From the letter", "Uit de brief", "You get", "New instalment", "per month", "Te betalen", "na de dagtekening",
                  "binnen 30 dagen", "no due date", " reference", "Pay to", "Naar ", "Friday", "vrijdag"]
    for taal in talen where !["nl", "en", "de"].contains(taal) {
      guard let g = Betalen.lees(brief), let t = Betalen.teruggave(terugBrief) else { print("✗ kop: brief niet gelezen"); totaal += 1; continue }
      let kop = Betalen.kop(g, taal: taal) + "\n" + BronZin.onderKop(brief, bedrag: g.bedrag, termijn: g.termijn, taal: taal) + "\n" + Betalen.kopTeruggave(t, taal: taal)
      let fout = vreemd.filter { kop.localizedCaseInsensitiveContains($0) }
      totaal += 1
      if fout.isEmpty { totaalGoed += 1 } else { print("✗ kop \(taal): \(fout.joined(separator: ", "))\n     \(kop.replacingOccurrences(of: "\n", with: " ⏎ "))") }
      if env["KOP"] != nil { print("kop \(taal): \(kop.replacingOccurrences(of: "\n", with: " ⏎ "))") }
    }
    print("toets-typkaart-talen: \(totaalGoed)/\(totaal)")
    exit(totaalGoed == totaal ? 0 : 1)
  }
}
