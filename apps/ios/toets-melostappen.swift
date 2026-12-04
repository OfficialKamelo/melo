// Toets: wat Melo doet, als stappen (2 dec 2026: "als Melo iets doet, moet het net als bij Claude als die nadenkt
// laten zien wat hij doet"). Opdracht B in opdracht-stappen-namen.md, punten 1 tot 4. Aparte toetsschrijver
// (docs/testen/TOETS-EERST.md), alleen vanuit de opdracht en de openbare namen; geschreven voordat MeloStappen.swift er was.
// Gebouwd met de echte MeloStappen.swift, AltijdKluis.swift, Denkplek.swift, DenkplekMelder.swift, EigenServer.swift en
// Talen.swift; zelfde bestand op de Mac en de iPhone (toets-melostappen.sh kiest App/ of de hoofdmap).
// De verwachte uitkomsten reken ik zelf uit (eigen model van de stappenbron, eigen samenvatting); geen logica uit de app.
// Geen netwerk (nep-pogingen en JSON in het geheugen), geen echte pauzes, geen echte gegevens, zonder venster.
// Exacte Nederlandse zinnen alleen in nl; in en alleen de regels die voor elke taal gelden. Zaad in de uitslag; opnieuw met
// WILLEKEUR_ZAAD=<zaad>.
import Foundation

typealias TaakModel = @Sendable (_ instructies: String, _ bericht: String) async -> String

nonisolated(unsafe) var goed = 0, fout = 0
func kijk(_ ok: Bool, _ naam: String, _ extra: @autoclosure () -> String = "") {
  if ok { goed += 1; print("  ✓ \(naam)") } else { fout += 1; print("  ✗ \(naam) \(extra())") }
}

final class Log: @unchecked Sendable {
  private let slot = NSLock()
  private var _r: [String] = []
  func noteer(_ s: String) { slot.withLock { _r.append(s) } }
  var r: [String] { slot.withLock { _r } }
  var n: Int { slot.withLock { _r.count } }
}

/// Een modelnaam (Kimi, DeepSeek, GPT): mag nooit in een stap.
func noemtModel(_ t: String) -> Bool { let l = t.lowercased(); return ["deepseek", "kimi", "gpt"].contains { l.contains($0) } }
/// Nooit twee gelijke stappen direct na elkaar.
func gelijkeBuren(_ s: [MeloStap]) -> Int? { s.indices.dropFirst().first { s[$0] == s[$0 - 1] } }

/// Een chatantwoord in OpenAI-vorm, zelf gebouwd.
func antwoordJSON(_ content: Any?, reasoningContent: Any? = nil, reasoning: Any? = nil, finish: String = "stop") -> Data {
  var m: [String: Any] = ["role": "assistant"]
  if let content { m["content"] = content }
  if let reasoningContent { m["reasoning_content"] = reasoningContent }
  if let reasoning { m["reasoning"] = reasoning }
  let j: [String: Any] = ["id": "chatcmpl-voorbeeld", "object": "chat.completion", "model": "melo",
                          "choices": [["index": 0, "message": m, "finish_reason": finish]]]
  return try! JSONSerialization.data(withJSONObject: j)
}

/// Eigen samenvatting: "<n> stap(pen) · <tijd>"; tijd onder 1 s is "1 s", vanaf 60 s minuten en seconden, hele minuten zonder s.
func verwachteSamenvatting(_ n: Int, _ duur: Int) -> String {
  let stap = n == 1 ? "1 stap" : "\(n) stappen"
  let s = max(duur, 1)
  let tijd = s < 60 ? "\(s) s" : (s % 60 == 0 ? "\(s / 60) min" : "\(s / 60) min \(s % 60) s")
  return "\(stap) · \(tijd)"
}

/// Eigen regel voor ingekorte tekst: hooguit `max` tekens; langer: een begin van het origineel plus "…".
func ingekortGoed(_ uit: String?, origineel: String, max: Int) -> Bool {
  guard let uit else { return false }
  if origineel.count <= max { return uit == origineel }
  return uit.count <= max && uit.hasSuffix("…") && origineel.hasPrefix(String(uit.dropLast()).trimmingCharacters(in: .whitespaces))
}

@main struct ToetsMeloStappen {
  static func main() async {
    var w = Willekeur()
    let taal = MeloTaal.nu.rawValue
    let gevraagd = ProcessInfo.processInfo.environment["TOETS_TAAL"] ?? taal
    print("Taal van Melo: \(taal)")
    kijk(taal == gevraagd, "opzet: Melo spreekt \(gevraagd)", "maar \(taal)")
    let nl = taal == "nl"
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    var asyncFouten: [(String, String?)] = []

    let zoek = MeloStap(.zoekt, term: "openingstijden bibliotheek Utrecht")
    let agenda = MeloStap(.agenda, dag: "morgen")
    let mail3 = MeloStap(.mail, aantal: 3)

    // MARK: 1. De stappenbron
    print("1. MeloStappen: de bron")
    do {
      let b = MeloStappen()
      kijk(!b.actief && b.stappen.isEmpty && b.nu == nil, "nieuw: niet actief, leeg, geen huidige stap")
      b.meld(zoek)
      kijk(b.stappen.isEmpty && b.nu == nil, "meld vóór begin: niets", "\(b.stappen)")
      kijk(b.klaar(nu: t0) == nil, "klaar vóór begin: nil")
      b.begin(nu: t0)
      kijk(b.actief && b.stappen.isEmpty && b.nu == nil, "begin: actief en leeg")
      b.meld(zoek); b.meld(zoek); b.meld(agenda); b.meld(agenda); b.meld(agenda); b.meld(mail3); b.meld(zoek)
      kijk(b.stappen == [zoek, agenda, mail3, zoek], "volgorde blijft; geen dubbele direct na elkaar; dezelfde later wel", "\(b.stappen.map(\.soort))")
      kijk(b.nu == zoek, "nu: de laatste stap")
      let v = b.klaar(nu: t0.addingTimeInterval(6))
      kijk(v?.stappen == [zoek, agenda, mail3, zoek], "klaar: het verslag heeft de stappen")
      kijk(v?.duur == 6, "klaar: duur 6 s (van begin tot klaar)", "\(v?.duur ?? -1)")
      kijk(v != nil && v?.nagedacht == nil, "klaar: geen nagedacht zonder redeneerveld")
      if nl { kijk(v?.samenvatting == "4 stappen · 6 s", "samenvatting \"4 stappen · 6 s\"", v?.samenvatting ?? "nil") }
      kijk(!b.actief && b.stappen.isEmpty && b.nu == nil, "na klaar: leeg en niet actief")
      b.meld(zoek)
      kijk(b.stappen.isEmpty, "meld na klaar: niets")
      kijk(b.klaar(nu: t0) == nil, "nog eens klaar: nil")

      b.begin(nu: t0); b.meld(zoek); b.meld(agenda); b.begin(nu: t0)
      kijk(b.actief && b.stappen.isEmpty, "begin midden in een vraag: weer leeg")
      b.meld(MeloStap(.zoekt, term: "weer Utrecht")); b.meld(MeloStap(.zoekt, term: "weer Amsterdam"))
      kijk(b.stappen.count == 2, "twee zoektochten met een andere term: twee stappen", "\(b.stappen.count)")
      _ = b.klaar(nu: t0)

      b.begin(nu: t0)
      for i in 0..<30 { b.meld(MeloStap(i % 2 == 0 ? .denkt : .kluis)) }
      kijk(b.stappen.count == 12, "30 stappen: hooguit 12", "\(b.stappen.count)")
      _ = b.klaar(nu: t0)
      b.begin(nu: t0)
      for i in 0..<40 { b.meld(MeloStap(.zoekt, term: "vraag \(i)")) }
      kijk(b.stappen.count == 12 && gelijkeBuren(b.stappen) == nil, "40 verschillende zoektochten: 12", "\(b.stappen.count)")
      _ = b.klaar(nu: t0)
      b.begin(nu: t0)
      for _ in 0..<12 { b.meld(MeloStap(.denkt)) }
      kijk(b.stappen == [MeloStap(.denkt)], "12 keer dezelfde stap: één", "\(b.stappen.count)")
      _ = b.klaar(nu: t0)

      // Nagedacht
      b.begin(nu: t0)
      b.nagedacht("  \n Eerst de agenda van morgen, dan de mail. \n")
      let n = b.klaar(nu: t0.addingTimeInterval(2))
      kijk(n != nil, "alleen nagedacht (geen stappen): wel een verslag")
      kijk(n?.nagedacht == "Eerst de agenda van morgen, dan de mail.", "nagedacht: witruimte eraf", n?.nagedacht?.debugDescription ?? "nil")
      kijk(n?.stappen == [], "alleen nagedacht: geen stappen")
      b.begin(nu: t0); b.nagedacht(""); b.nagedacht("   \n\t ")
      kijk(b.klaar(nu: t0) == nil, "lege of witte nagedacht telt niet: nil")
      for lengte in [599, 600, 601, 5_000] {
        let lang = String((0..<lengte).map { i in Array("abcdefghij")[i % 10] })
        b.begin(nu: t0); b.nagedacht(lang)
        let r = b.klaar(nu: t0)?.nagedacht
        kijk(ingekortGoed(r, origineel: lang, max: 600), "nagedacht van \(lengte) tekens: hooguit 600\(lengte > 600 ? ", ingekort met …" : ", heel")", "\(r?.count ?? -1) tekens, eind \(r?.suffix(3).debugDescription ?? "nil")")
      }
      b.begin(nu: t0); b.meld(agenda); b.nagedacht("Kort plan."); b.meld(mail3)
      let met = b.klaar(nu: t0.addingTimeInterval(3))
      kijk(met?.stappen == [agenda, mail3] && met?.nagedacht == "Kort plan.", "stappen en nagedacht samen")
    }

    // MARK: 1b. Teksten en privacy
    print("1b. MeloStap.tekst en .gedaan (\(taal))")
    do {
      if nl {
        let tabel: [(MeloStap, String, String)] = [
          (MeloStap(.zoekt, term: "weer Utrecht"), "Zoekt op het web: weer Utrecht", "Op het web gezocht: weer Utrecht"),
          (agenda, "Leest je agenda van morgen", "Je agenda van morgen gelezen"),
          (MeloStap(.agenda, dag: "vandaag"), "Leest je agenda van vandaag", "Je agenda van vandaag gelezen"),
          (MeloStap(.agenda, dag: "deze week"), "Leest je agenda van deze week", "Je agenda van deze week gelezen"),
          (MeloStap(.agenda, dag: "12 december"), "Leest je agenda van 12 december", "Je agenda van 12 december gelezen"),
          (mail3, "Leest 3 mails", "3 mails gelezen"),
          (MeloStap(.mappen), "Kijkt in Mijn mappen", "In Mijn mappen gekeken"),
          (MeloStap(.kluis), "Controleert de kluis", "De kluis gecontroleerd"),
          (MeloStap(.denkt), "Denkt na", "Nagedacht"),
          (MeloStap(.afspraak), "Zet een afspraak klaar", "Een afspraak klaargezet"),
          (MeloStap(.herinnering), "Zet een herinnering klaar", "Een herinnering klaargezet"),
          (MeloStap(.opnieuw), "Probeert het opnieuw", "Opnieuw geprobeerd"),
          (MeloStap(.taak), "Werkt aan je taak", "Aan je taak gewerkt")]
        for (s, t, g) in tabel {
          kijk(s.tekst == t, "tekst \(t.debugDescription)", s.tekst.debugDescription)
          kijk(s.gedaan == g, "gedaan \(g.debugDescription)", s.gedaan.debugDescription)
        }
        kijk(MeloStap(.agenda).tekst == "Leest je agenda", "agenda zonder dag: \"Leest je agenda\"", MeloStap(.agenda).tekst)
        kijk(MeloStap(.mail, aantal: 1).tekst == "Leest 1 mail", "1 mail: \"Leest 1 mail\"", MeloStap(.mail, aantal: 1).tekst)
        let g1 = MeloStap(.mail, aantal: 1).gedaan
        kijk(g1.contains("1 mail") && !g1.contains("1 mails"), "1 mail achteraf: enkelvoud", g1)
        kijk(MeloStap(.mail).tekst == "Leest je mail", "mail zonder aantal: \"Leest je mail\"", MeloStap(.mail).tekst)
        kijk(Set(MeloStap.Soort.allCases.map { MeloStap($0).tekst }).count == MeloStap.Soort.allCases.count, "elke soort een eigen regel")
      } else {
        kijk(mail3.tekst != "Leest 3 mails" && mail3.tekst.contains("3"), "\(taal): mail in de eigen taal, met het aantal", mail3.tekst)
        kijk(MeloStap(.denkt).tekst != "Denkt na", "\(taal): denkt in de eigen taal", MeloStap(.denkt).tekst)
      }
      // Privacy: alleen soort, aantal, de zoekterm en de dag. Nooit inhoud.
      let geheim = MeloStap(.mail, aantal: 3, term: "Ontslagbrief van Jansen BV", dag: "Afspraak bij huisarts Pietersen")
      kijk(geheim.tekst == mail3.tekst && geheim.gedaan == mail3.gedaan, "mail met aantal: geen andere tekst dan met alleen het aantal", geheim.tekst)
      let geheimeAgenda = MeloStap(.agenda, term: "Sollicitatie bij Voorbeeld BV", dag: "morgen")
      kijk(geheimeAgenda.tekst == agenda.tekst && !geheimeAgenda.gedaan.contains("Sollicitatie"), "agenda: geen term in de tekst", geheimeAgenda.tekst)
      for soort in MeloStap.Soort.allCases where soort != .zoekt {
        let s = MeloStap(soort, aantal: soort == .mail ? 2 : nil, term: "Geheim7", dag: soort == .agenda ? nil : "Geheim8")
        kijk(!s.tekst.contains("Geheim") && !s.gedaan.contains("Geheim"), ".\(soort): geen term\(soort == .agenda ? "" : " en geen dag") in de tekst", s.tekst)
      }
      // De zoekterm: hooguit 60 tekens.
      for lengte in [1, 59, 60, 61, 200] {
        let term = String((0..<lengte).map { i in Array("Zoekterm")[i % 8] })
        let s = MeloStap(.zoekt, term: term)
        let t = s.term ?? ""
        kijk(ingekortGoed(s.term, origineel: term, max: 60), "zoekterm van \(term.count) tekens: hooguit 60\(term.count > 60 ? ", ingekort met …" : "")", "\(t.count) tekens: \(t.debugDescription)")
        kijk(s.tekst.hasSuffix(t) && !t.isEmpty && s.gedaan.hasSuffix(t), "zoekterm van \(term.count) tekens: de regel eindigt op de (ingekorte) term", s.tekst)
      }
      for term in ["Öffnungszeiten Stadtbibliothek München", "horaires bibliothèque Lyon", "¿horario biblioteca Sevilla?", "weer"] {
        let s = MeloStap(.zoekt, term: term)
        kijk(s.term == term && s.tekst.hasSuffix(term), "zoekterm in een andere taal blijft heel: \(term)", s.tekst)
      }
      for aantal in [0, -1, 1_000] {
        let s = MeloStap(.mail, aantal: aantal)
        kijk(!s.tekst.isEmpty && !noemtModel(s.tekst), "mail met aantal \(aantal): een regel zonder modelnaam", s.tekst)
      }
      kijk(MeloStap.Soort.allCases.allSatisfy { !noemtModel(MeloStap($0).tekst) && !noemtModel(MeloStap($0).gedaan) }, "geen soort noemt een model")

      w.eigenschap("tekst en gedaan: nooit een model, term alleen bij zoeken, dag alleen bij de agenda") { g in
        let soort = g.kies(MeloStap.Soort.allCases)
        let term = "QQ" + g.tekst("0123456789", 1...8)
        let dag = "ZZ" + g.tekst("0123456789", 1...8)
        let aantal: Int? = g.ja() ? g.geheel(0...99) : nil
        let s = MeloStap(soort, aantal: aantal, term: g.ja(0.8) ? term : nil, dag: g.ja(0.8) ? dag : nil)
        for (wat, t) in [("tekst", s.tekst), ("gedaan", s.gedaan)] {
          if t.isEmpty { return ".\(soort) \(wat) leeg" }
          if noemtModel(t) { return ".\(soort) \(wat) \(t.debugDescription)" }
          if soort != .zoekt, t.contains("QQ") { return ".\(soort) \(wat) noemt de term: \(t.debugDescription)" }
          if soort != .agenda, t.contains("ZZ") { return ".\(soort) \(wat) noemt de dag: \(t.debugDescription)" }
          if soort == .mail, s.term != nil || s.dag != nil, t != MeloStap(.mail, aantal: aantal).tekst && wat == "tekst" { return "mail met term/dag: \(t.debugDescription)" }
        }
        return nil
      }
    }

    // MARK: 1c. Eigenschap: willekeurige reeksen tegen een eigen model
    print("1c. Willekeurige reeksen begin/meld/nagedacht/klaar")
    do {
      let pool: [MeloStap] = [MeloStap(.denkt), MeloStap(.kluis), MeloStap(.zoekt, term: "a"), MeloStap(.mail, aantal: 2),
                              MeloStap(.opnieuw), MeloStap(.agenda, dag: "morgen")]
      w.eigenschap("reeksen: nooit gelijke buren, nooit meer dan 12, leeg na klaar, zoals het eigen model") { g in
        let b = MeloStappen()
        var actief = false, lijst: [MeloStap] = [], vol = false, gedacht = false
        var ops: [String] = []
        for _ in 0..<g.geheel(1...60) {
          let r = g.geheel(0...99)
          if r < 8 {
            b.begin(nu: t0); ops.append("begin"); actief = true; lijst = []; vol = false; gedacht = false
          } else if r < 16 {
            let v = b.klaar(nu: t0.addingTimeInterval(1)); ops.append("klaar")
            if b.actief || !b.stappen.isEmpty { return "na klaar niet leeg: \(ops.suffix(6))" }
            if !actief, v != nil { return "klaar zonder begin gaf een verslag: \(ops.suffix(6))" }
            if actief {
              if (v == nil) != (lijst.isEmpty && !gedacht) { return "klaar: verslag \(v == nil ? "nil" : "er") bij \(lijst.count) stappen, nagedacht \(gedacht): \(ops.suffix(6))" }
              if let v, !vol, v.stappen != lijst { return "klaar: \(v.stappen.map(\.soort)) ≠ \(lijst.map(\.soort))" }
            }
            actief = false; lijst = []; gedacht = false
          } else if r < 22 {
            b.nagedacht("plan \(r)"); ops.append("nagedacht")
            if actief { gedacht = true }
          } else {
            let s = g.kies(pool); ops.append("meld .\(s.soort)")
            b.meld(s)
            if actief, lijst.last != s { if lijst.count < 12 { lijst.append(s) } else { vol = true } }
          }
          let st = b.stappen
          if let i = gelijkeBuren(st) { return "gelijke buren op \(i): \(ops.suffix(6))" }
          if st.count > 12 { return "\(st.count) stappen: \(ops.suffix(6))" }
          if b.actief != actief { return "actief \(b.actief), verwacht \(actief): \(ops.suffix(6))" }
          if !vol, st != lijst { return "stappen \(st.map(\.soort)) ≠ \(lijst.map(\.soort)) na \(ops.suffix(6))" }
          if !vol, b.nu != lijst.last { return "nu \(String(describing: b.nu?.soort)) ≠ \(String(describing: lijst.last?.soort))" }
        }
        return nil
      }
    }

    // MARK: 1d. Draadveilig en live
    print("1d. Draadveilig en MeloStappen.live")
    do {
      let b = MeloStappen()
      b.begin(nu: t0)
      await withTaskGroup(of: Void.self) { groep in
        for i in 0..<400 {
          groep.addTask {
            b.meld(i % 3 == 0 ? MeloStap(.denkt) : MeloStap(.zoekt, term: "t\(i % 7)"))
            _ = b.stappen; _ = b.nu; _ = b.actief
            if i % 40 == 0 { b.nagedacht("gedachte \(i)") }
          }
        }
      }
      let st = b.stappen
      kijk(st.count <= 12 && st.count > 0 && gelijkeBuren(st) == nil, "400 meldingen tegelijk: geen crash, hooguit 12, geen gelijke buren", "\(st.count)")
      _ = b.klaar(nu: t0)
      // Alles door elkaar, vanaf veel taken.
      await withTaskGroup(of: Void.self) { groep in
        for i in 0..<300 {
          groep.addTask {
            switch i % 10 {
            case 0: b.begin()
            case 1: _ = b.klaar()
            case 2: b.nagedacht("x")
            default: b.meld(MeloStap(i % 2 == 0 ? .kluis : .mappen))
            }
          }
        }
      }
      kijk(b.stappen.count <= 12 && gelijkeBuren(b.stappen) == nil, "begin, meld en klaar door elkaar vanaf 300 taken: geen crash")
      _ = b.klaar()

      let gehoord = Log()
      MeloStappen.live = { s in gehoord.noteer("\(s.soort)") }
      let g = MeloStappen.gedeeld
      _ = g.klaar()
      g.meld(zoek)
      g.begin(nu: t0)
      g.meld(zoek); g.meld(zoek); g.meld(agenda)
      for _ in 0..<50 where gehoord.n < 2 { try? await Task.sleep(for: .milliseconds(10)) }
      try? await Task.sleep(for: .milliseconds(30))
      kijk(gehoord.r == ["zoekt", "agenda"], "live: het scherm hoort elke nieuwe stap, niet de dubbele en niet vóór begin", "\(gehoord.r)")
      _ = g.klaar(nu: t0)
      g.meld(mail3)
      try? await Task.sleep(for: .milliseconds(30))
      kijk(gehoord.r == ["zoekt", "agenda"], "live: niets na klaar", "\(gehoord.r)")
      MeloStappen.live = nil
    }

    // MARK: 2. Verslag
    print("2. MeloStappenVerslag")
    do {
      func v(_ n: Int, _ duur: TimeInterval, _ nagedacht: String? = nil) -> MeloStappenVerslag {
        MeloStappenVerslag(stappen: Array(repeating: MeloStap(.denkt), count: n), duur: duur, nagedacht: nagedacht)
      }
      if nl {
        for (n, d, s) in [(4, 6.0, "4 stappen · 6 s"), (1, 1, "1 stap · 1 s"), (1, 0.4, "1 stap · 1 s"), (1, 0, "1 stap · 1 s"),
                          (4, 65, "4 stappen · 1 min 5 s"), (4, 120, "4 stappen · 2 min"), (2, 60, "2 stappen · 1 min"),
                          (12, 59, "12 stappen · 59 s"), (3, 125, "3 stappen · 2 min 5 s")] as [(Int, TimeInterval, String)] {
          kijk(v(n, d).samenvatting == s, "samenvatting \(n) stappen, \(d) s: \(s.debugDescription)", v(n, d).samenvatting.debugDescription)
        }
        let nul = v(0, 6, "Even nadenken.").samenvatting
        kijk(nul.contains("6 s") && !nul.contains("1 stap "), "samenvatting zonder stappen (alleen nagedacht): de tijd, geen \"1 stap\"", nul.debugDescription)
        w.eigenschap("samenvatting: stappen en tijd, zelf uitgerekend") { g in
          let n = g.geheel(1...12)
          let heel = g.geheel(0...3599)
          let d: TimeInterval = heel == 0 ? Double(g.geheel(0...99)) / 100 : Double(heel)
          let s = v(n, d).samenvatting
          return s == verwachteSamenvatting(n, heel) ? nil : "\(n) stappen, \(d) s → \(s.debugDescription), verwacht \(verwachteSamenvatting(n, heel).debugDescription)"
        }
      }
      let e = JSONEncoder(), dec = JSONDecoder()
      for x in [v(4, 6), v(1, 0.4, "Eerst de agenda."), v(0, 2, "Alleen gedacht."),
                MeloStappenVerslag(stappen: [zoek, agenda, mail3, MeloStap(.mappen)], duur: 65, nagedacht: nil)] {
        let terug = (try? e.encode(x)).flatMap { try? dec.decode(MeloStappenVerslag.self, from: $0) }
        kijk(terug == x, "Codable heen en terug: \(x.stappen.count) stappen, nagedacht \(x.nagedacht == nil ? "nee" : "ja")")
      }
      let oud = #"{"stappen":[{"soort":"zoekt","term":"weer Utrecht"},{"soort":"mail","aantal":2},{"soort":"agenda","dag":"morgen"}],"duur":4.5}"#
      let o = try? dec.decode(MeloStappenVerslag.self, from: Data(oud.utf8))
      kijk(o?.nagedacht == nil && o?.duur == 4.5 && o?.stappen == [MeloStap(.zoekt, term: "weer Utrecht"), MeloStap(.mail, aantal: 2), agenda],
           "oude JSON zonder nagedacht leest", String(describing: o))
      for s in MeloStap.Soort.allCases {
        let st = MeloStap(s, aantal: s == .mail ? 5 : nil, term: s == .zoekt ? "x" : nil, dag: s == .agenda ? "vandaag" : nil)
        let terug = (try? e.encode(st)).flatMap { try? dec.decode(MeloStap.self, from: $0) }
        kijk(terug == st, "MeloStap .\(s): Codable heen en terug")
      }
    }

    // MARK: 3. Redeneerveld
    print("3. MeloStappenRedenering en KluisAntwoord.lees")
    do {
      typealias R = MeloStappenRedenering
      kijk(R.uit(antwoordJSON("Antwoord", reasoningContent: "Denk A")) == "Denk A", "reasoning_content")
      kijk(R.uit(antwoordJSON("Antwoord", reasoning: "Denk B")) == "Denk B", "reasoning")
      kijk(R.uit(antwoordJSON("Antwoord", reasoningContent: "Denk A", reasoning: "Denk B")) == "Denk A", "allebei: reasoning_content wint")
      kijk(R.uit(antwoordJSON("Antwoord")) == nil, "zonder redeneerveld: nil")
      kijk(R.uit(antwoordJSON("Antwoord", reasoningContent: "")) == nil, "leeg reasoning_content: nil")
      kijk(R.uit(antwoordJSON("Antwoord", reasoning: "")) == nil, "leeg reasoning: nil")
      kijk(R.uit(antwoordJSON("Antwoord", reasoningContent: NSNull())) == nil, "reasoning_content null: nil")
      kijk(R.uit(Data("geen json".utf8)) == nil, "geen JSON: nil")
      kijk(R.uit(Data()) == nil, "leeg: nil")
      kijk(R.uit(Data("[1,2]".utf8)) == nil, "een JSON-lijst: nil")
      kijk(R.uit(Data(#"{"choices":[]}"#.utf8)) == nil, "geen keuzes: nil")

      let g = MeloStappen.gedeeld
      let gedachte = "Eerst de agenda van morgen, dan de mail van Voorbeeld BV."
      for (naam, data, kaal) in [
        ("reasoning_content", antwoordJSON("Het antwoord.", reasoningContent: gedachte), antwoordJSON("Het antwoord.")),
        ("reasoning", antwoordJSON("Het antwoord.", reasoning: gedachte), antwoordJSON("Het antwoord.")),
        ("afgekapt", antwoordJSON("Een lang antwoord", reasoningContent: gedachte, finish: "length"), antwoordJSON("Een lang antwoord", finish: "length"))] {
        g.begin(nu: t0)
        let met = try? KluisAntwoord.lees(data)
        let zonder = try? KluisAntwoord.lees(kaal)
        kijk(met != nil && met == zonder, "KluisAntwoord.lees met \(naam): de tekst verandert niet", "\(met.debugDescription) ≠ \(zonder.debugDescription)")
        kijk(!(met ?? "").contains("agenda van morgen"), "KluisAntwoord.lees met \(naam): de gedachte staat niet in de tekst")
        let v = g.klaar(nu: t0.addingTimeInterval(1))
        kijk(v?.nagedacht == gedachte, "KluisAntwoord.lees met \(naam): MeloStappen.gedeeld heeft het nagedacht-veld", v?.nagedacht?.debugDescription ?? "nil")
      }
      g.begin(nu: t0)
      _ = try? KluisAntwoord.lees(antwoordJSON("Het antwoord."))
      kijk(g.klaar(nu: t0) == nil, "KluisAntwoord.lees zonder redeneerveld: niets")
      g.begin(nu: t0)
      do { _ = try KluisAntwoord.lees(antwoordJSON("", reasoningContent: gedachte)); kijk(false, "leeg antwoord met gedachte: nog steeds .leeg") }
      catch { kijk((error as? KluisWeigering) == .leeg, "leeg antwoord met gedachte: nog steeds .leeg", "\(error)") }
      _ = g.klaar(nu: t0)

      g.begin(nu: t0)
      let k = EigenServer.leesKeuze(antwoordJSON("Van je eigen server.", reasoningContent: "Even denken."))
      kijk(k?.tekst == "Van je eigen server." && k?.afgekapt == false, "EigenServer.leesKeuze met redeneerveld: de tekst verandert niet", String(describing: k))
      kijk(g.klaar(nu: t0)?.nagedacht == "Even denken.", "EigenServer.leesKeuze: nagedacht in MeloStappen.gedeeld")
      _ = try? KluisAntwoord.lees(antwoordJSON("Na klaar.", reasoningContent: "Niet bewaren."))
      g.begin(nu: t0)
      kijk(g.klaar(nu: t0) == nil, "een redeneerveld buiten een vraag blijft niet hangen tot de volgende")

      w.eigenschap("lees: tekst onveranderd, nagedacht getrimd en hooguit 600 tekens") { gk in
        let inhoud = "A" + gk.tekst("abc defg.\n", 0...200)
        let gedachte = gk.tekst("hijk lmn \n", 0...800)
        let veld = gk.ja() ? "reasoning_content" : "reasoning"
        let data = veld == "reasoning" ? antwoordJSON(inhoud, reasoning: gedachte) : antwoordJSON(inhoud, reasoningContent: gedachte)
        g.begin(nu: t0)
        let met = try? KluisAntwoord.lees(data), zonder = try? KluisAntwoord.lees(antwoordJSON(inhoud))
        let v = g.klaar(nu: t0)
        if met != zonder { return "tekst veranderde (\(veld)): \(met.debugDescription) ≠ \(zonder.debugDescription)" }
        let schoon = gedachte.trimmingCharacters(in: .whitespacesAndNewlines)
        if schoon.isEmpty { return v == nil ? nil : "lege gedachte gaf een verslag: \(String(describing: v?.nagedacht))" }
        return ingekortGoed(v?.nagedacht, origineel: schoon, max: 600) ? nil : "\(veld) \(schoon.count) tekens → \(v?.nagedacht?.count ?? -1) tekens"
      }
    }

    // MARK: 4. Herkansing
    print("4. KluisPoging.metHerkansing meldt .opnieuw")
    do {
      let g = MeloStappen.gedeeld
      func draai(_ fouten: [KluisWeigering], begin: Bool) async -> (String?, [MeloStap]) {
        _ = g.klaar()
        if begin { g.begin(nu: t0) }
        let teller = Log()
        let r = try? await KluisPoging.metHerkansing(vernieuwBewijs: nil, weg: {}, wacht: { _ in }) {
          let i = teller.n; teller.noteer("p")
          if i < fouten.count { throw fouten[i] }
          return "ok"
        }
        let st = g.stappen
        _ = g.klaar()
        return (r, st)
      }
      for f in [KluisWeigering.storing, .onbereikbaar, .controleMislukt, .nietGecontroleerd] {
        let (r, st) = await draai([f], begin: true)
        kijk(r == "ok" && st.contains(MeloStap(.opnieuw)), ".\(f) dan ok: uitkomst ok en .opnieuw in de stappen", "\(r ?? "fout") \(st.map(\.soort))")
      }
      var (r, st) = await draai([.storing, .onbereikbaar], begin: true)
      kijk(r == "ok" && st == [MeloStap(.opnieuw)], "twee stille fouten dan ok: één .opnieuw (geen dubbele)", "\(st.map(\.soort))")
      (r, st) = await draai([], begin: true)
      kijk(r == "ok" && st.isEmpty, "lukt meteen: geen .opnieuw", "\(st.map(\.soort))")
      (r, st) = await draai([.tegoedOp], begin: true)
      kijk(r == nil && !st.contains(MeloStap(.opnieuw)), ".tegoedOp: fout, geen .opnieuw", "\(st.map(\.soort))")
      (r, st) = await draai([.storing], begin: false)
      kijk(r == "ok" && st.isEmpty, "zonder begin: herkansing werkt, niets gemeld", "\(st.map(\.soort))")

      // Eigenschap (async): willekeurige rijen fouten; .opnieuw precies als er een stille herkansing was.
      let soorten: [KluisWeigering] = [.storing, .onbereikbaar, .controleMislukt, .nietGecontroleerd, .tegoedOp, .teDruk, .leeg]
      let aantal = max(60, w.aantal / 5)
      var eerste: String? = nil
      for i in 1...aantal {
        let rij = (0..<w.kans.geheel(0...3)).map { _ in w.kans.kies(soorten) }
        let stil: Set<String> = ["storing", "onbereikbaar", "controleMislukt", "nietGecontroleerd"]
        let herkansing = rij.first.map { stil.contains("\($0)") } ?? false
        let (r, st) = await draai(rij, begin: true)
        let n = st.filter { $0 == MeloStap(.opnieuw) }.count
        if herkansing ? n != 1 : n != 0 { eerste = "poging \(i): rij \(rij) → \(r ?? "fout"), \(n) keer .opnieuw"; break }
        if gelijkeBuren(st) != nil { eerste = "poging \(i): gelijke buren \(st.map(\.soort))"; break }
      }
      asyncFouten.append(("herkansing: .opnieuw alleen na een stille fout (\(aantal)×)", eerste))
    }

    for (naam, eerste) in asyncFouten { w.eigenschap(naam, aantal: 1) { _ in eerste } }
    let w2 = w.klaar("melostappen (willekeur, \(taal))")
    print(fout == 0 ? "✓ melostappen \(goed)/0 (\(taal), zaad \(w.zaad))" : "melostappen \(goed) goed, \(fout) fout (\(taal), zaad \(w.zaad))")
    exit(fout == 0 && w2 == 0 ? 0 : 1)
  }
}
