// Toets: Melo noemt nooit een modelnaam (2 dec 2026: "nooit DeepSeek benoemen"). Opdracht A in
// opdracht-stappen-namen.md. Aparte toetsschrijver (docs/testen/TOETS-EERST.md), alleen vanuit de opdracht.
//
// Twee delen:
// 1. De bronnen (lijst in $BRONNEN_LIJST, één pad per regel; toets-geenmodelnaam.sh maakt hem): geen "DeepSeek", "Kimi" of
//    "GPT-OSS" (hoofdletters tellen niet) in een string-literal. Commentaar telt niet. Mag wel: de model-ids
//    ("deepseek-v4-1-flash", "kimi-k3-1-pro", "gpt-oss-120b"), de foutcode "kimi-dag-op", AIExport.swift (de importbron), de
//    woorden "deepseek" en "kimi" binnen func vraagtBenchmark, en een naam als alternatief in een regex ("(…|deepseek|…)":
//    herkenning van wat de gebruiker typt, geen tekst die hij ziet). `benchmarkTerm` bestaat niet meer.
//    De lexer is van mij (geen kopie uit de app). Hij wordt eerst op eigen voorbeelden getoetst, ook met willekeurige invoer.
// 2. De echte teksten (gebouwd met AltijdKluis.swift, Denkplek.swift, EigenServer.swift, MeloUIPrompt.swift en Talen.swift):
//    AltijdKluis.systeem, .privacy, .modelNaam, MeloUIPrompt.vormregels en KluisModel.alle. Draait per taal (TOETS_TAAL nl/en).
//
// Geen netwerk, geen echte gegevens, zonder venster. Zaad in de uitslag; opnieuw met WILLEKEUR_ZAAD=<zaad>.
import Foundation

typealias TaakModel = @Sendable (_ instructies: String, _ bericht: String) async -> String

nonisolated(unsafe) var goed = 0, fout = 0
func kijk(_ ok: Bool, _ naam: String, _ extra: @autoclosure () -> String = "") {
  if ok { goed += 1; print("  ✓ \(naam)") } else { fout += 1; print("  ✗ \(naam) \(extra())") }
}

// MARK: - Namen herkennen (eigen regels)

let modelIds: Set<String> = ["deepseek-v4-1-flash", "kimi-k3-1-pro", "gpt-oss-120b"]
let toegestaneLiterals: Set<String> = modelIds.union(["kimi-dag-op"])

/// Waar in de (kleine-letter-)tekst staat een modelnaam? Elk bereik telt apart.
func naamPlekken(_ t: String) -> [Range<String.Index>] {
  let l = t.lowercased()
  var uit: [Range<String.Index>] = []
  for p in ["deepseek", "deep seek", "gpt-oss", "gpt oss", "gptoss", "gpt‑oss"] {
    var van = l.startIndex
    while let r = l.range(of: p, range: van..<l.endIndex) { uit.append(r); van = r.upperBound }
  }
  // Kimi als los woord (niet "hekimi" of "kimono").
  var van = l.startIndex
  while let r = l.range(of: "kimi", range: van..<l.endIndex) {
    let voor = r.lowerBound > l.startIndex ? l[l.index(before: r.lowerBound)] : " "
    let na = r.upperBound < l.endIndex ? l[r.upperBound] : " "
    if !voor.isLetter && !na.isLetter { uit.append(r) }
    van = r.upperBound
  }
  return uit
}
func noemtModel(_ t: String) -> Bool { !naamPlekken(t).isEmpty }

/// Een naam als alternatief in een regex: direct ervoor en erna |, ( of ).
func regexAlternatief(_ t: String, _ r: Range<String.Index>) -> Bool {
  let l = t.lowercased()
  guard r.lowerBound > l.startIndex, r.upperBound < l.endIndex else { return false }
  return "|(".contains(l[l.index(before: r.lowerBound)]) && "|)".contains(l[r.upperBound])
}

// MARK: - Een kleine Swift-lexer: string-literals met hun regel, en de code zonder strings en commentaar

struct Literal { let regel: Int; let tekst: String }

struct Lexer {
  let c: [Character]
  var i = 0, regel = 1
  var literals: [Literal] = []
  var code = ""
  init(_ s: String) { c = Array(s) }

  func kijkt(_ s: String, _ op: Int) -> Bool {
    let a = Array(s); guard op + a.count <= c.count else { return false }
    return Array(c[op..<(op + a.count)]) == a
  }
  mutating func stap() { if c[i] == "\n" { regel += 1 }; i += 1 }

  mutating func lees() {
    while i < c.count { codeStap(totHaakje: false) }
  }

  /// Eén stap in code. Met totHaakje: geeft true bij het sluitende ) van een interpolatie.
  @discardableResult
  mutating func codeStap(totHaakje: Bool, diepte: inout Int) -> Bool {
    if kijkt("//", i) { while i < c.count && c[i] != "\n" { i += 1 }; return false }
    if kijkt("/*", i) {
      var d = 0
      while i < c.count {
        if kijkt("/*", i) { d += 1; i += 2; continue }
        if kijkt("*/", i) { d -= 1; i += 2; if d == 0 { break }; continue }
        stap()
      }
      return false
    }
    // Ruwe string: #…#" of #…#"""
    if c[i] == "#" {
      var j = i, n = 0
      while j < c.count && c[j] == "#" { n += 1; j += 1 }
      if j < c.count && c[j] == "\"" { i = j; string(hekjes: n); return false }
    }
    if c[i] == "\"" { string(hekjes: 0); return false }
    if totHaakje {
      if c[i] == "(" { diepte += 1 }
      if c[i] == ")" { diepte -= 1; if diepte == 0 { i += 1; return true } }
    }
    code.append(c[i]); stap()
    return false
  }
  mutating func codeStap(totHaakje: Bool) { var d = 0; codeStap(totHaakje: totHaakje, diepte: &d) }

  /// i staat op het eerste ". Leest de hele literal (enkel of driedubbel), met interpolaties.
  mutating func string(hekjes n: Int) {
    let begin = regel
    let drie = kijkt("\"\"\"", i)
    i += drie ? 3 : 1
    let sluit = (drie ? "\"\"\"" : "\"") + String(repeating: "#", count: n)
    let escape = "\\" + String(repeating: "#", count: n)
    var tekst = ""
    while i < c.count {
      if kijkt(sluit, i) { i += sluit.count; break }
      if !drie && c[i] == "\n" { break }   // kapotte literal: stop bij het regeleinde
      if kijkt(escape, i) {
        let na = i + escape.count
        if na < c.count && c[na] == "(" {
          // Interpolatie: code tot het sluitende haakje; strings daarin zijn eigen literals.
          i = na + 1
          var d = 1
          tekst += "\u{FFFC}"
          while i < c.count { if codeStap(totHaakje: true, diepte: &d) { break } }
          continue
        }
        if na < c.count { tekst.append(c[na]); i = na; stap(); continue }
      }
      tekst.append(c[i]); stap()
    }
    literals.append(Literal(regel: begin, tekst: tekst))
    code += "\"\""
  }
}

/// De regels (1-based, inclusief) van de body van `func <naam>(`, met accolades geteld in de code.
func functieRegels(_ bron: String, _ naam: String) -> ClosedRange<Int>? {
  let regels = bron.components(separatedBy: "\n")
  guard let start = regels.firstIndex(where: { $0.contains("func \(naam)(") }) else { return nil }
  var diepte = 0, gezien = false
  for k in start..<regels.count {
    for ch in regels[k] { if ch == "{" { diepte += 1; gezien = true } else if ch == "}" { diepte -= 1 } }
    if gezien && diepte <= 0 { return (start + 1)...(k + 1) }
  }
  return (start + 1)...regels.count
}

struct Vondst: CustomStringConvertible { let regel: Int; let tekst: String; var description: String { "regel \(regel): \(tekst.prefix(120).debugDescription)" } }

/// Alle literals met een modelnaam die niet mag.
func vondsten(_ bron: String, bestand: String) -> (vondsten: [Vondst], code: String) {
  var lx = Lexer(bron); lx.lees()
  if (bestand as NSString).lastPathComponent == "AIExport.swift" { return ([], lx.code) }
  let bench = functieRegels(bron, "vraagtBenchmark")
  var uit: [Vondst] = []
  for lit in lx.literals {
    let plekken = naamPlekken(lit.tekst)
    if plekken.isEmpty { continue }
    let l = lit.tekst.lowercased()
    if toegestaneLiterals.contains(l) { continue }
    if let bench, bench.contains(lit.regel), l == "deepseek" || l == "kimi" { continue }
    if plekken.allSatisfy({ regexAlternatief(lit.tekst, $0) }) { continue }
    uit.append(Vondst(regel: lit.regel, tekst: lit.tekst))
  }
  return (uit, lx.code)
}

// MARK: - Keuze opslaan (zoals de app: DenkplekKeuze)

let ds = "deepseek-v4-1-flash", gpt = "gpt-oss-120b", kimi = "kimi-k3-1-pro"
let sleutels = ["denkplek", "denkplek.model", "denkplek.server", "kluisNiveau", "melo.eigenNaam"]
func zetKeuze(_ soort: String?, model: String? = nil, server: String? = nil, niveau: String? = nil) {
  let d = UserDefaults.standard
  for k in sleutels { d.removeObject(forKey: k) }
  if let soort { d.set(soort, forKey: "denkplek") }
  if let model { d.set(model, forKey: "denkplek.model") }
  if let server { d.set(server, forKey: "denkplek.server") }
  if let niveau { d.set(niveau, forKey: "kluisNiveau") }
}

@main struct ToetsGeenModelnaam {
  static func main() {
    let env = ProcessInfo.processInfo.environment
    let d = UserDefaults.standard
    let bewaard = sleutels.map { ($0, d.object(forKey: $0)) }
    defer { for (k, v) in bewaard { if let v { d.set(v, forKey: k) } else { d.removeObject(forKey: k) } } }
    var w = Willekeur()
    let taal = MeloTaal.nu.rawValue
    let gevraagd = env["TOETS_TAAL"] ?? taal
    print("Taal van Melo: \(taal)")
    kijk(taal == gevraagd, "opzet: Melo spreekt \(gevraagd)", "maar \(taal)")
    let nl = taal == "nl"

    // MARK: 0. De lexer zelf (zonder deze toets zegt een groene uitslag niets)
    print("0. De lexer op eigen voorbeelden")
    do {
      let voorbeeld = #"""
      // Commentaar over DeepSeek en Kimi telt niet.
      /* Ook dit niet: GPT-OSS 120B */
      let id = "deepseek-v4-1-flash", b = "kimi-k3-1-pro", c = "gpt-oss-120b"   // DeepSeek
      let f = "kimi-dag-op"
      let fout1 = L("Je draait op DeepSeek V4.1 Flash", "You run on DeepSeek V4.1 Flash")
      let fout2 = "Kimi K3.1 Pro"
      let fout3 = """
        Meerdere regels
        met GPT-OSS erin
        """
      let fout4 = #"ruw: "deepseek""#
      let fout5 = "x \(a ? "Kimi" : "b") y"
      let ok1 = "hekimi kimono"
      let ok2 = "(chat ?gpt|gpt|claude|deepseek|siri)"
      let fout6 = "deepseek"
      static func vraagtBenchmark(_ t: String) -> Bool {
        let ai = ["claude", "deepseek", "kimi"]
        return true
      }
      let fout7 = "Vergelijk met deepseek-v4-1-flash en meer"
      case .kimiOp: break
      """#
      let (v, code) = vondsten(voorbeeld, bestand: "Voorbeeld.swift")
      let regels = v.map(\.regel)
      kijk(regels == [5, 5, 6, 7, 11, 12, 15, 20], "voorbeeld: precies de acht foute literals (twee op regel 5)", "\(v)")
      kijk(code.contains("kimiOp") && !code.contains("DeepSeek V4.1"), "voorbeeld: de code zonder strings en commentaar")
      kijk(vondsten(voorbeeld, bestand: "/x/AIExport.swift").vondsten.isEmpty, "AIExport.swift telt niet")
      kijk(!noemtModel("Melo Cloud Sterk") && noemtModel("KIMI") && noemtModel("Gpt-Oss") && noemtModel("DeepSeek"), "naamherkenning: hoofdletters tellen niet")

      // Eigenschap: een willekeurige regel met een naam op een willekeurige plek; de lexer beslist zoals verwacht.
      w.eigenschap("lexer: naam in literal telt, in commentaar of als id niet") { g in
        let naam: String = g.kies(["DeepSeek", "deepseek", "Kimi", "KIMI", "GPT-OSS", "gpt-oss", "Gpt Oss"])
        let woord = g.tekst("abcdef ", 0...12)
        let plek = g.geheel(0...5)
        let regel: String, verwacht: Bool
        switch plek {
        case 0: regel = "let x = \"\(woord) \(naam) \(woord)\""; verwacht = true
        case 1: regel = "let x = 1 // \(woord) \(naam)"; verwacht = false
        case 2: regel = "let x = \"\(g.kies(Array(toegestaneLiterals)))\""; verwacht = false
        case 3: regel = "let x = L(\"\(woord)\", \"\(naam) \(woord)\")"; verwacht = true
        case 4: regel = "/* \(naam) */ let x = \"\(woord)\""; verwacht = false
        default: regel = "let x = \"\(woord) \\(y) \(naam)\""; verwacht = true
        }
        let n = vondsten("import Foundation\n" + regel + "\n", bestand: "W.swift").vondsten.count
        return (n > 0) == verwacht ? nil : "\(regel.debugDescription): \(n) vondsten, verwacht \(verwacht ? "wel" : "geen")"
      }
    }

    // MARK: 1. De bronnen van de app
    if (env["GEEN_BRONNEN"] ?? "").isEmpty {
      print("1. Geen modelnaam in de teksten van de bronnen")
      let lijst = env["BRONNEN_LIJST"].flatMap { try? String(contentsOfFile: $0, encoding: .utf8) } ?? ""
      let bestanden = lijst.split(separator: "\n").map(String.init).filter { !$0.isEmpty }
      kijk(bestanden.count >= 20, "opzet: minstens 20 bronbestanden (\(bestanden.count))")
      let namen = Set(bestanden.map { ($0 as NSString).lastPathComponent })
      for b in ["AltijdKluis.swift", "Denkplek.swift", "EigenServer.swift", "AIExport.swift"] {
        kijk(namen.contains(b), "opzet: \(b) zit in de lijst")
      }
      kijk(!namen.contains { $0.hasPrefix("toets-") }, "opzet: geen toetsbestanden in de lijst")
      var totaal = 0, benchmarkTerm: [String] = []
      for b in bestanden {
        guard let bron = try? String(contentsOfFile: b, encoding: .utf8) else { kijk(false, "\(b) gelezen"); continue }
        let (v, code) = vondsten(bron, bestand: b)
        if !v.isEmpty {
          totaal += v.count
          kijk(false, "\(b): geen modelnaam in een tekst", "\n      " + v.map(\.description).joined(separator: "\n      "))
        }
        if code.contains("benchmarkTerm") { benchmarkTerm.append(b) }
      }
      kijk(totaal == 0, "geen enkele modelnaam in een tekst (\(totaal) gevonden)")
      kijk(benchmarkTerm.isEmpty, "AltijdKluis.benchmarkTerm bestaat niet meer", "nog in \(benchmarkTerm)")
    }

    // MARK: 2. modelNaam
    print("2. AltijdKluis.modelNaam")
    do {
      for m in [ds, gpt, kimi, "", "onzin-model"] {
        for niveau in ["pro", "max", "gezinplus", nil] as [String?] {
          zetKeuze("kluis", model: m, niveau: niveau)
          kijk(AltijdKluis.modelNaam == "Melo Cloud", "Melo Cloud (opgeslagen \(m.isEmpty ? "-" : m), niveau \(niveau ?? "-")): \"Melo Cloud\"", AltijdKluis.modelNaam)
        }
      }
      zetKeuze(nil)
      kijk(AltijdKluis.modelNaam == "Melo Cloud", "geen keuze (standaard Melo Cloud): \"Melo Cloud\"", AltijdKluis.modelNaam)
      for m in [ds, gpt, kimi, "onbekend-model"] {
        zetKeuze("eigenTinfoil", model: m)
        kijk(AltijdKluis.modelNaam == "Melo Cloud", "eigen Tinfoil-sleutel (\(m)): \"Melo Cloud\"", AltijdKluis.modelNaam)
      }
      for m in ["llama-voorbeeld", "Mijn Model 7B", "deepseek-r1-eigen"] {
        zetKeuze("eigenServer", model: m, server: "https://ai.voorbeeld.test/v1")
        kijk(AltijdKluis.modelNaam == m, "eigen server: de naam die je zelf invulde (\(m))", AltijdKluis.modelNaam)
      }
      zetKeuze("toestel")
      let toestel = nl ? "het model op dit toestel" : "the model on this device"
      kijk(AltijdKluis.modelNaam == toestel, "het model op dit toestel: de bestaande tekst", AltijdKluis.modelNaam)
      w.eigenschap("modelNaam: Melo Cloud of eigen Tinfoil met elk opgeslagen model is \"Melo Cloud\"") { g in
        let soort: String = g.kies(["kluis", "eigenTinfoil"])
        let m = g.ja(0.4) ? g.kies([ds, gpt, kimi]) : g.tekst("abcdefghijklmnopqrstuvwxyz0123456789.-", 0...24)
        zetKeuze(soort, model: m, niveau: g.kies(["pro", "max", "gezin", "gezinplus"]))
        let n = AltijdKluis.modelNaam
        return n == "Melo Cloud" ? nil : "\(soort), \(m.debugDescription) → \(n.debugDescription)"
      }
    }

    // MARK: 3. systeem en privacy
    print("3. AltijdKluis.systeem en .privacy (\(taal))")
    do {
      let keuzes: [(String?, String?, String)] = [("kluis", ds, "Melo Cloud (DeepSeek bewaard)"), ("kluis", kimi, "Melo Cloud (Kimi bewaard)"),
                                                  ("kluis", gpt, "Melo Cloud (GPT-OSS bewaard)"), (nil, nil, "geen keuze"),
                                                  ("eigenTinfoil", ds, "eigen Tinfoil (DeepSeek)"), ("eigenTinfoil", kimi, "eigen Tinfoil (Kimi)"),
                                                  ("eigenTinfoil", gpt, "eigen Tinfoil (GPT-OSS)")]
      for (s, m, wat) in keuzes {
        zetKeuze(s, model: m)
        let sys = AltijdKluis.systeem
        kijk(!noemtModel(sys), "systeem, \(wat): geen modelnaam", naamPlekken(sys).map { String(sys.lowercased()[$0]) }.description)
        kijk(sys.contains("Melo Cloud"), "systeem, \(wat): noemt Melo Cloud")
        if nl { kijk(!sys.contains("Je draait nu op DeepSeek") && !sys.contains("Je draait nu op Kimi") && !sys.contains("Je draait nu op GPT"), "systeem, \(wat): niet meer \"Je draait nu op <model>\"") }
        else { kijk(!sys.contains("You now run on DeepSeek") && !sys.contains("You now run on Kimi") && !sys.contains("You now run on GPT"), "systeem, \(wat): no more \"You now run on <model>\"") }
        let p = AltijdKluis.privacy
        kijk(!noemtModel(p), "privacy, \(wat): geen modelnaam", p)
        kijk(!p.isEmpty, "privacy, \(wat): niet leeg")
      }
      w.eigenschap("systeem en privacy: nooit een modelnaam, wat er ook bewaard is") { g in
        let soort: String? = g.kies(["kluis", "eigenTinfoil", nil])
        let m: String? = g.ja(0.2) ? nil : g.kies([ds, gpt, kimi, "x-model"])
        zetKeuze(soort, model: m, niveau: g.kies(["pro", "max", "gezinplus", nil]))
        if noemtModel(AltijdKluis.systeem) { return "systeem bij \(soort ?? "-")/\(m ?? "-")" }
        if noemtModel(AltijdKluis.privacy) { return "privacy bij \(soort ?? "-")/\(m ?? "-")" }
        return AltijdKluis.systeem.contains("Melo Cloud") ? nil : "systeem zonder Melo Cloud bij \(soort ?? "-")/\(m ?? "-")"
      }
    }

    // MARK: 4. MeloUIPrompt.vormregels en de modelkeuze
    print("4. Vormregels en KluisModel.alle (\(taal))")
    do {
      let v = MeloUIPrompt.vormregels
      kijk(!v.isEmpty && !noemtModel(v), "MeloUIPrompt.vormregels: geen modelnaam")
      let verwacht: [String: String] = nl
        ? [gpt: "Melo Cloud Snel", ds: "Melo Cloud", kimi: "Melo Cloud Sterk"]
        : [gpt: "Melo Cloud Fast", ds: "Melo Cloud", kimi: "Melo Cloud Strong"]
      kijk(Set(KluisModel.alle.map(\.id)) == modelIds && KluisModel.alle.count == 3, "KluisModel.alle houdt de drie ids", "\(KluisModel.alle.map(\.id))")
      for k in KluisModel.alle {
        kijk(k.naam == verwacht[k.id], "\(k.id): naam \"\(verwacht[k.id] ?? "?")\"", k.naam)
        kijk(!noemtModel(k.naam) && !noemtModel(k.regel), "\(k.id): naam en regel zonder modelnaam", "\(k.naam) / \(k.regel)")
        kijk(KluisModel.met(k.id)?.naam == verwacht[k.id], "KluisModel.met(\(k.id)) geeft dezelfde naam")
      }
    }

    // MARK: 5. vraagtBenchmark herkent nog hetzelfde
    print("5. AltijdKluis.vraagtBenchmark")
    do {
      for v in ["Ben je beter dan ChatGPT?", "Ben jij slimmer dan DeepSeek?", "Are you better than Kimi?", "Hoe goed ben je vergeleken met Claude?",
                "Melo, ben je beter dan GPT", "What are your benchmarks?", "benchmark"] {
        kijk(AltijdKluis.vraagtBenchmark(v), "herkent \(v.debugDescription)")
      }
      for v in ["", "Wat is het weer morgen?", "Is DeepSeek goed?", "Ben je beter dan gisteren?", "Kimi is een naam", "Zet een afspraak klaar"] {
        kijk(!AltijdKluis.vraagtBenchmark(v), "geen benchmarkvraag: \(v.debugDescription)")
      }
    }

    let w2 = w.klaar("geenmodelnaam (willekeur, \(taal))")
    print(fout == 0 ? "✓ geenmodelnaam \(goed)/0 (\(taal), zaad \(w.zaad))" : "geenmodelnaam \(goed) goed, \(fout) fout (\(taal), zaad \(w.zaad))")
    exit(fout == 0 && w2 == 0 ? 0 : 1)
  }
}
