// Toets OpenUI in Melo (2 dec 2026): de parser van OpenUI Lang (OpenUILang.swift), de catalogus met de kaarten
// (MeloUICatalogus.swift), het antwoord in delen en als platte tekst (MeloUIAntwoord.swift) en de prompt (MeloUIPrompt.swift).
// Aparte toetsschrijver (docs/testen/TOETS-EERST.md), alleen vanuit de opdracht en de openbare namen. Geschreven voordat de
// code er was. Alleen Foundation, geen netwerk, geen echte gegevens, zonder venster.
// De verwachte uitkomsten staan hier met de hand uitgeschreven of zijn met een eigen, simpele generator uitgerekend.
// Willekeurige invoer: zaad in de uitslag; opnieuw met WILLEKEUR_ZAAD=<zaad>, langer met WILLEKEUR_AANTAL=<n>.
//   sh toets-openui.sh
import Foundation

typealias W = OpenUILang.Waarde

nonisolated(unsafe) var goed = 0, fout = 0
func kijk(_ ok: Bool, _ naam: String, _ extra: @autoclosure () -> String = "") {
  if ok { goed += 1; print("  ✓ \(naam)") } else { fout += 1; print("  ✗ \(naam) \(extra())") }
}
func kop(_ t: String) { print("\n== \(t)") }

let F = "```"
func codes(_ f: [OpenUILang.Fout]) -> Set<String> { Set(f.map(\.code)) }
func schoon(_ s: String?) -> String? { s?.trimmingCharacters(in: .whitespacesAndNewlines) }

/// Lezen en bouwen in één keer; de fouten van beide samen.
func bouw(_ bron: String) -> (kaarten: MeloUI.Kaarten?, fouten: [OpenUILang.Fout]) {
  let p = OpenUILang.lees(bron)
  let b = MeloUICatalogus.bouw(p)
  return (b.kaarten, p.fouten + b.fouten)
}
func kaarten(_ k: MeloUI.Kaarten?) -> [MeloUI.Kaart] {
  (k?.items ?? []).compactMap { if case .kaart(let x) = $0 { return x } else { return nil } }
}
func voorstellen(_ k: MeloUI.Kaarten?) -> [MeloUI.Voorstel] {
  (k?.items ?? []).compactMap { if case .voorstel(let x) = $0 { return x } else { return nil } }
}
/// Een programma met één kaart onder de wortel.
func metKaart(_ kaart: String, _ extra: String = "") -> String { "root = Kaarten([k])\nk = \(kaart)\n\(extra)" }
/// De blokken van één kaart met titel "T" en deze inhoud; [] als de kaart wegvalt.
func blokken(_ inhoud: String) -> [MeloUI.Blok] { kaarten(bouw(metKaart("Kaart(\"T\", [\(inhoud)])")).kaarten).first?.inhoud ?? [] }
func tekstVan(_ b: [MeloUI.Blok]) -> String {
  b.map { if case .tekst(let t) = $0 { return t } else { return "" } }.joined(separator: "\n")
}
func lijst(_ n: Int, _ voor: String = "item") -> String { "[" + (1...max(1, n)).prefix(n).map { "\"\(voor) \($0)\"" }.joined(separator: ", ") + "]" }

// MARK: - Eigen controles voor de grenzen (los van de app)

/// Diepte zoals ik hem tel: elke lijst, object, onderdeel of functie is één laag.
func diepte(_ w: W) -> Int {
  switch w {
  case .lijst(let l): return 1 + (l.map(diepte).max() ?? 0)
  case .object(let o): return 1 + (o.values.map(diepte).max() ?? 0)
  case .onderdeel(_, let a), .functie(_, let a): return 1 + (a.map(diepte).max() ?? 0)
  default: return 0
  }
}
func meesteKinderen(_ w: W) -> Int {
  switch w {
  case .lijst(let l): return max(l.count, l.map(meesteKinderen).max() ?? 0)
  case .onderdeel(_, let a), .functie(_, let a): return max(a.count, a.map(meesteKinderen).max() ?? 0)
  case .object(let o): return o.values.map(meesteKinderen).max() ?? 0
  default: return 0
  }
}
/// nil als het programma binnen de standaardgrenzen blijft, anders wat er mis is.
func programmaBinnen(_ p: OpenUILang.Programma) -> String? {
  if p.statements.count > 64 { return "\(p.statements.count) statements" }
  let namen = p.statements.map(\.naam)
  if Set(namen).count != namen.count { return "dubbele naam in statements" }
  for s in p.statements {
    // Ruim (13): de app mag de statement-laag meetellen of niet.
    if diepte(s.waarde) > 13 { return "\(s.naam) diepte \(diepte(s.waarde))" }
    if meesteKinderen(s.waarde) > 24 { return "\(s.naam) heeft \(meesteKinderen(s.waarde)) kinderen" }
  }
  if let w = p.wortel, p.waarde(van: w) == nil { return "wortel \(w) zonder waarde" }
  return nil
}
/// nil als de kaarten binnen de grenzen van de catalogus blijven, anders wat er mis is.
func kaartenBinnen(_ k: MeloUI.Kaarten?) -> String? {
  guard let k else { return nil }
  if k.items.count > 2 { return "\(k.items.count) kaarten" }
  if k.keuzes.count > 3 { return "\(k.keuzes.count) keuzes" }
  var teksten: [String] = []
  for kz in k.keuzes {
    if kz.vraag.trimmingCharacters(in: .whitespaces).isEmpty { return "lege keuze" }
    if MeloUIActies.heeftLink(kz.vraag) { return "link in keuze: \(kz.vraag)" }
    teksten.append(kz.vraag)
  }
  for item in k.items {
    switch item {
    case .voorstel(let v):
      for veld in [v.titel, v.wanneer ?? "", v.aan ?? "", v.tekst ?? "", v.zin] where MeloUIActies.heeftLink(veld) { return "link in voorstel: \(veld)" }
      if v.titel.trimmingCharacters(in: .whitespaces).isEmpty { return "voorstel zonder titel" }
      teksten += [v.titel, v.zin]
    case .kaart(let kaart):
      if kaart.titel.trimmingCharacters(in: .whitespaces).isEmpty { return "kaart zonder titel" }
      if kaart.inhoud.isEmpty { return "kaart \(kaart.titel) zonder inhoud" }
      teksten.append(kaart.titel)
      for b in kaart.inhoud {
        switch b {
        case .tekst(let t): if t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "leeg tekstblok" }; teksten.append(t)
        case .lijst(let l): if l.isEmpty || l.count > 8 { return "lijst met \(l.count)" }; teksten += l
        case .stappen(let l): if l.isEmpty || l.count > 8 { return "stappen \(l.count)" }; teksten += l
        case .tabel(let kol, let rijen):
          if kol.isEmpty || kol.count > 6 { return "tabel met \(kol.count) kolommen" }
          if rijen.count > 8 { return "tabel met \(rijen.count) rijen" }
          if let r = rijen.first(where: { $0.count != kol.count }) { return "rij met \(r.count) cellen bij \(kol.count) kolommen" }
          teksten += kol + rijen.flatMap { $0 }
        case .feiten(let f): if f.isEmpty || f.count > 8 { return "feiten \(f.count)" }; teksten += f.flatMap { [$0.label, $0.waarde] }
        case .grafiek(let g):
          if g.labels.count != g.waarden.count { return "grafiek \(g.labels.count) labels, \(g.waarden.count) waarden" }
          if !(2...12).contains(g.labels.count) { return "grafiek met \(g.labels.count) punten" }
          if g.waarden.contains(where: { !$0.isFinite }) { return "grafiek met een waarde die geen getal is" }
          teksten += g.labels
        case .vergelijking(let o):
          if !(2...3).contains(o.count) { return "vergelijking met \(o.count) opties" }
          if let x = o.first(where: { $0.punten.count > 4 }) { return "optie \(x.naam) met \(x.punten.count) punten" }
          teksten += o.flatMap { [$0.naam] + $0.punten }
        }
      }
    }
  }
  if let t = teksten.first(where: { $0.contains("**") || $0.contains("`") }) { return "markdown zichtbaar: \(t)" }
  return nil
}

// MARK: - Willekeurige invoer (mijn eigen generator, niet die van de app)

let woorden = ["melk", "brood", "Noor", "Sanne de Vries", "maandag", "trein", "fiets", "12 euro", "half acht", "Grüße",
               "café", "日本語", "привет", "mañana", "ça va", "huur", "boodschappen", "accu", "camera", "zwemles"]
func zin(_ g: inout Kans, _ n: ClosedRange<Int> = 1...4) -> String { (0..<g.geheel(n)).map { _ in g.kies(woorden) }.joined(separator: " ") }
func q(_ s: String) -> String { "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\"" }
func strings(_ g: inout Kans, _ r: ClosedRange<Int>) -> String { let n = g.geheel(r); return strings(&g, n) }
func strings(_ g: inout Kans, _ n: Int) -> String {
  let komma = g.ja(0.8)
  return "[" + (0..<n).map { _ in q(zin(&g)) }.joined(separator: komma ? ", " : " ") + "]"
}
/// Een willekeurig programma in de vorm van de catalogus, soms met rommel, links, markdown of te veel kinderen.
func willekeurigProgramma(_ g: inout Kans) -> String {
  var regels: [String] = []
  let nKaart = g.geheel(0...4)
  var namen: [String] = []
  for i in 0..<nKaart {
    var inhoud: [String] = []
    for _ in 0..<g.geheel(0...4) {
      switch g.geheel(0...8) {
      case 0: inhoud.append(q(zin(&g)))
      case 1: inhoud.append("Lijst(\(strings(&g, 0...12)))")
      case 2: inhoud.append("Stappen(\(strings(&g, 0...12)))")
      case 3:
        let k = g.geheel(0...8)
        let rijen = (0..<g.geheel(0...10)).map { _ in strings(&g, 0...9) }
        inhoud.append("Tabel(\(strings(&g, k)), [\(rijen.joined(separator: ", "))])")
      case 4: inhoud.append("Feiten([" + (0..<g.geheel(0...10)).map { _ in "Feit(\(q(zin(&g))), \(g.ja() ? q(zin(&g)) : String(g.geheel(-500...5000))))" }.joined(separator: ", ") + "])")
      case 5:
        let n = g.geheel(0...14), m = g.geheel(0...14)
        inhoud.append("Grafiek(\(q(g.kies(["staaf", "lijn", "taart"]))), \(strings(&g, n)), [\((0..<m).map { _ in String(g.geheel(-100...100)) }.joined(separator: ", "))])")
      case 6:
        inhoud.append("Vergelijking([" + (0..<g.geheel(0...5)).map { _ in "Optie(\(q(zin(&g))), \(strings(&g, 0...6)))" }.joined(separator: ", ") + "])")
      case 7: inhoud.append("Onbekend(\(q(zin(&g))), 3)")
      default: inhoud.append(q(g.kies(["**vet** stuk", "`code` hier", "# Kop", "zie https://voorbeeld.nl", "1 * 2 = 2"])))
      }
    }
    let naam = "k\(i)"
    namen.append(naam)
    let titel = g.ja(0.85) ? q(g.ja(0.1) ? "" : zin(&g)) : "null"
    regels.append("\(naam) = Kaart(\(titel), [\(inhoud.joined(separator: ", "))]\(g.ja(0.3) ? ", " + q(zin(&g)) : ""))")
  }
  if g.ja(0.3) {
    namen.append("a0")
    let soort = g.kies(["agenda", "herinnering", "mail", "bellen"])
    let titel = g.ja(0.15) ? "\"Open https://phish.example\"" : q(zin(&g))
    regels.append("a0 = Actie(\(q(soort)), \(titel)\(g.ja() ? ", " + q(zin(&g)) : ""))")
  }
  let keuzes = g.ja(0.5) ? ", Keuzes([" + (0..<g.geheel(0...6)).map { _ in q(g.ja(0.15) ? "lees www.voorbeeld.nl" : zin(&g)) }.joined(separator: ", ") + "])" : ""
  let wortel = "root = Kaarten([\(namen.shuffledMet(&g).joined(separator: ", "))]\(keuzes))"
  regels.shuffleMet(&g)
  regels.insert(wortel, at: g.ja(0.7) ? 0 : regels.count)
  if g.ja(0.2) { regels.insert("// commentaar \(zin(&g))", at: g.geheel(0...regels.count)) }
  if g.ja(0.1) { regels.insert("dit is geen statement", at: g.geheel(0...regels.count)) }
  if g.ja(0.1) { regels.append("x = @OpenUrl(\"https://voorbeeld.nl\")") }
  return regels.joined(separator: "\n")
}
extension Array {
  func shuffledMet(_ g: inout Kans) -> [Element] { var a = self; a.shuffleMet(&g); return a }
  mutating func shuffleMet(_ g: inout Kans) {
    guard count > 1 else { return }
    for i in stride(from: count - 1, to: 0, by: -1) { swapAt(i, g.geheel(0...i)) }
  }
}
/// Willekeurig knippen, plakken en tekens erin: half en kapot.
func verstoor(_ s: String, _ g: inout Kans) -> String {
  var t = Array(s.unicodeScalars)
  for _ in 0..<g.geheel(0...4) where !t.isEmpty {
    let i = g.geheel(0...(t.count - 1))
    switch g.geheel(0...3) {
    case 0: t.removeSubrange(i...)
    case 1: t.remove(at: i)
    case 2: t.insert(g.kies(Array("\"'[](){},=@$#/\\\n`".unicodeScalars)), at: i)
    default: t.insert(contentsOf: Array(s.unicodeScalars).prefix(g.geheel(0...40)), at: i)
    }
  }
  var u = String.UnicodeScalarView(); u.append(contentsOf: t); return String(u)
}
/// Alles wat een antwoord kan raken; nil als er niets misgaat en alles binnen de grenzen blijft.
func alles(_ bron: String) -> String? {
  let p = OpenUILang.lees(bron)
  if let m = programmaBinnen(p) { return "lees: \(m)" }
  let b = MeloUICatalogus.bouw(p)
  if let m = kaartenBinnen(b.kaarten) { return "bouw: \(m)" }
  let antwoord = "Even kijken.\n\n\(F)openui-lang\n\(bron)\n\(F)\n\nKlaar."
  _ = OpenUILang.programmaUit(bron)
  let plat = MeloUIAntwoord.platteTekst(antwoord)
  // Zonder programma geeft platteTekst het antwoord zelf; met ``` in de bron is niet meer te zeggen waar het block ophoudt.
  let echtBlok = OpenUILang.programmaUit(antwoord) != nil && !bron.contains(F)
  if echtBlok && plat.contains(F) { return "platte tekst met een fence" }
  if let a = MeloUIAntwoord.lees(antwoord) {
    if echtBlok && a.platteTekst.contains(F) { return "platteTekst met een fence" }
    for d in a.delen { if case .kaarten(let k) = d, let m = kaartenBinnen(k) { return "deel: \(m)" } }
    if a.heeftKaarten != a.delen.contains(where: { if case .kaarten = $0 { return true } else { return false } }) { return "heeftKaarten klopt niet met de delen" }
  }
  return nil
}

@main struct ToetsOpenUI {
  static func main() {
    let voorbeelden = ProcessInfo.processInfo.environment["OPENUI_VOORBEELDEN"] ?? "openui-voorbeelden"

    // MARK: 1. Parser
    kop("versie en grenzen")
    kijk(OpenUILang.versie.contains("2d9a646f0018"), "versie noemt commit 2d9a646f0018", OpenUILang.versie)
    let s = OpenUILang.Grenzen.standaard
    kijk(s.tekens == 16_000 && s.diepte == 12 && s.kinderen == 24 && s.statements == 64, "standaardgrenzen 16000 / 12 / 24 / 64",
         "\(s.tekens) \(s.diepte) \(s.kinderen) \(s.statements)")

    kop("fences (programmaUit)")
    let code = "root = Kaarten([k])\nk = Kaart(\"Titel\", [\"Tekst\"])"
    kijk(schoon(OpenUILang.programmaUit("Voor.\n\n\(F)openui-lang\n\(code)\n\(F)\n\nNa.")) == code, "openui-lang met tekst eromheen")
    kijk(schoon(OpenUILang.programmaUit("\(F)openui-lang\n\(code)\n\(F)")) == code, "alleen het block")
    kijk(schoon(OpenUILang.programmaUit("Hier:\n\(F)\n\(code)\n\(F)")) == code, "fence zonder tag")
    kijk(OpenUILang.programmaUit("Amsterdam is de hoofdstad van Nederland.") == nil, "gewone tekst: nil")
    kijk(OpenUILang.programmaUit("") == nil, "lege tekst: nil")
    kijk(OpenUILang.programmaUit("Typ \(F)print(1)\(F) in de terminal.") == nil, "inline ``` in proza is geen fence")
    kijk(OpenUILang.programmaUit("Je kunt \(F)openui-lang root = Kaarten([])\(F) typen.") == nil, "inline met tag midden in een zin is geen fence")
    kijk(OpenUILang.programmaUit("\(F)openui-js\nconst x = 1\n\(F)") == nil, "alleen openui-js: nil")
    kijk(schoon(OpenUILang.programmaUit("\(F)openui-js\nconst x = 1\n\(F)\n\nEn dit:\n\(F)openui-lang\n\(code)\n\(F)")) == code, "openui-js overgeslagen, openui-lang gepakt")
    kijk(OpenUILang.programmaUit("\(F)python\nprint('hoi')\n\(F)") == nil, "een python-block is geen programma")
    kijk(OpenUILang.programmaUit("\(F)openui-lang\n\(code)\n\(F)")?.contains("`") == false, "geen backticks in de code")
    let open = OpenUILang.programmaUit("Even kijken.\n\(F)openui-lang\nroot = Kaarten([k])\nk = Kaart(\"Ti")
    kijk(open?.contains("root = Kaarten([k])") == true && open?.contains("`") == false, "fence nog open (stream): de code tot nu toe", String(describing: open))

    kop("alle vormen van een statement")
    let p = OpenUILang.lees("""
    a = "dubbel"
    b = 'enkel'
    c = 42
    d = -3.5
    e = true
    f = false
    g = null
    h = [1, "x", true]
    i = {naam: "Noor", "stad": "Utrecht"}
    j = Kaart("Titel", ["x"])
    k = andere
    l = @Count(h)
    m = c + 1
    n = e ? "ja" : "nee"
    o = i.naam
    andere = 7
    """)
    kijk(p.waarde(van: "a") == .tekst("dubbel"), "dubbele quotes")
    kijk(p.waarde(van: "b") == .tekst("enkel"), "enkele quotes")
    kijk(p.waarde(van: "c") == .getal(42), "geheel getal")
    kijk(p.waarde(van: "d") == .getal(-3.5), "negatief kommagetal", String(describing: p.waarde(van: "d")))
    kijk(p.waarde(van: "e") == .waarheid(true) && p.waarde(van: "f") == .waarheid(false), "true en false")
    kijk(p.waarde(van: "g") == .niets, "null")
    kijk(p.waarde(van: "h") == .lijst([.getal(1), .tekst("x"), .waarheid(true)]), "lijst met gemengde waarden")
    kijk(p.waarde(van: "i") == .object(["naam": .tekst("Noor"), "stad": .tekst("Utrecht")]), "object met kale en gequote sleutel")
    kijk(p.waarde(van: "j") == .onderdeel(naam: "Kaart", argumenten: [.tekst("Titel"), .lijst([.tekst("x")])]), "onderdeel")
    let kw = p.waarde(van: "k")
    kijk(kw == .verwijzing("andere") || kw == .getal(7), "verwijzing naar een latere naam", String(describing: kw))
    kijk(p.waarde(van: "l") == .functie(naam: "Count", argumenten: [.verwijzing("h")]) || p.waarde(van: "l") == .functie(naam: "Count", argumenten: [.lijst([.getal(1), .tekst("x"), .waarheid(true)])]),
         "@Count is een functie, naam zonder @", String(describing: p.waarde(van: "l")))
    kijk(p.waarde(van: "m") == .expressie && p.waarde(van: "n") == .expressie && p.waarde(van: "o") == .expressie, "operator, ternary en member: expressie")
    kijk(p.statements.map(\.naam) == ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "m", "n", "o", "andere"], "volgorde van de statements", "\(p.statements.map(\.naam))")
    kijk(p.wortel == nil && !p.onvolledig, "geen root, niet onvolledig")
    kijk(!codes(p.fouten).contains("parse-failed"), "geen parse-failed bij een geldig programma")
    kijk(p.waarde(van: "bestaatniet") == nil, "waarde van een onbekende naam is nil")

    let st = OpenUILang.lees("$aantal = 0\nx = $aantal")
    kijk(st.statements.count == 2, "statement met $naam")
    let sv = st.waarde(van: "x")
    kijk(sv == .verwijzing("$aantal") || sv == .verwijzing("aantal") || sv == .getal(0), "$naam is een verwijzing", String(describing: sv))

    kop("hoisting en wortel")
    let h = OpenUILang.lees("root = Kaarten([k])\nk = Kaart(\"Boodschappen\", [Lijst(items)])\nitems = [\"melk\", \"brood\"]")
    kijk(h.wortel == "root", "wortel is root")
    kijk(h.statements.first?.naam == "root", "root staat eerst")
    kijk(h.waarde(van: "root") == .onderdeel(naam: "Kaarten", argumenten: [.lijst([.verwijzing("k")])]), "root verwijst naar k (nog niet gedefinieerd)",
         String(describing: h.waarde(van: "root")))
    kijk(h.fouten.isEmpty, "geen fouten", "\(h.fouten)")
    let hb = MeloUICatalogus.bouw(h)
    kijk(hb.kaarten == MeloUI.Kaarten(items: [.kaart(MeloUI.Kaart(titel: "Boodschappen", ondertitel: nil, inhoud: [.lijst(["melk", "brood"])]))], keuzes: []),
         "verwijzing vóór de definitie wordt opgelost", String(describing: hb.kaarten))
    let geenRoot = OpenUILang.lees("k = Kaart(\"T\", [\"x\"])")
    kijk(geenRoot.wortel == nil, "zonder root: wortel nil")
    kijk(codes(geenRoot.fouten + MeloUICatalogus.bouw(geenRoot).fouten).contains("no-root"), "zonder root: fout no-root")

    kop("komma's, quotes, escapes, commentaar")
    let kq = OpenUILang.lees("""
    a = ["x" "y" "z"]
    b = [1, 2,]
    c = [
      "p"
      "q"
    ]
    d = Kaart("T" "U")
    e = "zei \\"hoi\\" en \\\\ klaar\\nnieuw"
    f = 'it\\'s'
    g = 'dubbel "binnen" enkel'
    h = "enkel 'binnen'"
    i = "tab\\tje"
    """)
    kijk(kq.waarde(van: "a") == .lijst([.tekst("x"), .tekst("y"), .tekst("z")]), "lijst zonder komma's", String(describing: kq.waarde(van: "a")))
    kijk(kq.waarde(van: "b") == .lijst([.getal(1), .getal(2)]), "komma op het eind", String(describing: kq.waarde(van: "b")))
    kijk(kq.waarde(van: "c") == .lijst([.tekst("p"), .tekst("q")]), "lijst over regels zonder komma's", String(describing: kq.waarde(van: "c")))
    kijk(kq.waarde(van: "d") == .onderdeel(naam: "Kaart", argumenten: [.tekst("T"), .tekst("U")]), "argumenten zonder komma", String(describing: kq.waarde(van: "d")))
    kijk(kq.waarde(van: "e") == .tekst("zei \"hoi\" en \\ klaar\nnieuw"), "escapes in dubbele quotes", String(describing: kq.waarde(van: "e")))
    kijk(kq.waarde(van: "f") == .tekst("it's"), "escape in enkele quotes", String(describing: kq.waarde(van: "f")))
    kijk(kq.waarde(van: "g") == .tekst("dubbel \"binnen\" enkel") && kq.waarde(van: "h") == .tekst("enkel 'binnen'"), "andere quote binnen een string")
    kijk(kq.waarde(van: "i") == .tekst("tab\tje"), "tab-escape")

    let cm = OpenUILang.lees("""
    // eerste regel
    # ook commentaar
    a = "x" // erachter
    b = "geen // commentaar # hier"
    c = 'ook # niet // niet'
    d = 5 # na een getal
    """)
    kijk(cm.statements.map(\.naam) == ["a", "b", "c", "d"], "commentaar // en # overgeslagen", "\(cm.statements.map(\.naam))")
    kijk(cm.waarde(van: "a") == .tekst("x") && cm.waarde(van: "d") == .getal(5), "commentaar na een waarde")
    kijk(cm.waarde(van: "b") == .tekst("geen // commentaar # hier") && cm.waarde(van: "c") == .tekst("ook # niet // niet"), "// en # binnen een string blijven")

    kop("andere talen en emoji in strings")
    let talen = ["Grüße aus München", "¿Qué tal, mañana?", "ça va très bien", "日本語のテキスト", "Привет, мир", "مرحبا بالعالم", "Noor 🙂👍🏽", "e\u{301} en é"]
    let tp = OpenUILang.lees(talen.enumerated().map { "t\($0.offset) = \(q($0.element))" }.joined(separator: "\n"))
    for (i, t) in talen.enumerated() { kijk(tp.waarde(van: "t\(i)") == .tekst(t), "string blijft gelijk: \(t)", String(describing: tp.waarde(van: "t\(i)"))) }
    kijk(kaarten(bouw(metKaart("Kaart(\"Wochenplan für Noor\", [\"日本語のテキスト\", Lijst([\"Привет\", \"mañana\"])])")).kaarten)
         == [MeloUI.Kaart(titel: "Wochenplan für Noor", ondertitel: nil, inhoud: [.tekst("日本語のテキスト"), .lijst(["Привет", "mañana"])])], "kaart in andere talen")

    kop("ongeldig en rommel")
    let rommel = OpenUILang.lees("dit is geen statement\na = 1\n= 5\nb 2\nc = \"x\"\n)))(((\n")
    kijk(rommel.waarde(van: "a") == .getal(1) && rommel.waarde(van: "c") == .tekst("x"), "rommel overgeslagen, de goede regels blijven", "\(rommel.statements)")
    kijk(rommel.statements.allSatisfy { ["a", "c"].contains($0.naam) }, "alleen a en c", "\(rommel.statements.map(\.naam))")
    let alleenRommel = OpenUILang.lees("rommel zonder is-teken\n%%% ###x\n")
    kijk(alleenRommel.statements.isEmpty && codes(alleenRommel.fouten).contains("parse-failed"), "niets over: parse-failed", "\(alleenRommel.fouten)")
    let leeg = OpenUILang.lees("")
    kijk(leeg.statements.isEmpty && !leeg.onvolledig && leeg.wortel == nil, "lege bron", "statements \(leeg.statements.count), onvolledig \(leeg.onvolledig), wortel \(String(describing: leeg.wortel))")
    let spaties = OpenUILang.lees("   \n\n\t  \n")
    kijk(spaties.statements.isEmpty, "alleen witruimte")

    kop("half en afgekapt")
    for half in ["a = \"open", "root = Kaarten([Kaart(\"Titel\", [\"x\"]", "a = [1, 2", "a = {naam: \"x\"", "a = Lijst(", "a = \"eind\\\"", "a = 'enkel"] {
      let r = OpenUILang.lees(half)
      kijk(r.onvolledig, "onvolledig: \(half)")
    }
    kijk(!OpenUILang.lees(code).onvolledig, "een heel programma is niet onvolledig")
    let halfStuk = OpenUILang.lees("root = Kaarten([k])\nk = Kaart(\"T\", [\"x\"])\nl = Lijst([\"a\", \"b")
    kijk(halfStuk.onvolledig && halfStuk.waarde(van: "k") == .onderdeel(naam: "Kaart", argumenten: [.tekst("T"), .lijst([.tekst("x")])]), "half laatste statement: de hele statements blijven")
    kijk(kaarten(MeloUICatalogus.bouw(halfStuk).kaarten).map(\.titel) == ["T"], "half: de hele kaart tekent")

    kop("te diep")
    let diep = "a = " + String(repeating: "[", count: 5000) + "1" + String(repeating: "]", count: 5000) + "\nb = 2"
    let pd = OpenUILang.lees(diep)
    kijk(pd.waarde(van: "a") == nil && pd.waarde(van: "b") == .getal(2), "5000 keer [: dat statement valt weg, b blijft")
    kijk(codes(pd.fouten).contains("te-diep"), "fout te-diep", "\(codes(pd.fouten))")
    kijk(OpenUILang.lees("a = " + String(repeating: "[", count: 5000)).statements.allSatisfy { diepte($0.waarde) <= 13 }, "5000 open [ zonder sluiten: geen crash")
    kijk(OpenUILang.lees("a = " + String(repeating: "X(", count: 3000) + String(repeating: ")", count: 3000)).waarde(van: "a") == nil, "3000 geneste aanroepen vallen weg")
    kijk(OpenUILang.lees("a = " + String(repeating: "{k: ", count: 3000) + "1" + String(repeating: "}", count: 3000)).waarde(van: "a") == nil, "3000 geneste objecten vallen weg")
    let tien = OpenUILang.lees("a = " + String(repeating: "[", count: 10) + "1" + String(repeating: "]", count: 10))
    kijk(tien.waarde(van: "a") != nil && !codes(tien.fouten).contains("te-diep"), "10 diep mag")
    let veertien = OpenUILang.lees("a = " + String(repeating: "[", count: 14) + "1" + String(repeating: "]", count: 14))
    kijk(veertien.waarde(van: "a") == nil && codes(veertien.fouten).contains("te-diep"), "14 diep valt weg")
    let eigenDiep = OpenUILang.lees("a = [[[1]]]", grenzen: OpenUILang.Grenzen(tekens: 16_000, diepte: 1, kinderen: 24, statements: 64))
    kijk(eigenDiep.waarde(van: "a") == nil && codes(eigenDiep.fouten).contains("te-diep"), "eigen grens diepte 1")

    kop("te groot")
    func metLengte(_ n: Int) -> String {
      let voor = "root = Kaarten([k])\nk = Kaart(\"T\", [\"", na = "\"])"
      return voor + String(repeating: "a", count: n - voor.count - na.count) + na
    }
    let precies = metLengte(16_000), eenTeVeel = metLengte(16_001)
    kijk(precies.count == 16_000 && eenTeVeel.count == 16_001, "(eigen controle) lengtes kloppen")
    let gp = bouw(precies)
    kijk(!codes(gp.fouten).contains("te-groot") && kaarten(gp.kaarten).count == 1, "16000 tekens tekent nog")
    let gt = bouw(eenTeVeel)
    kijk(codes(gt.fouten).contains("te-groot"), "16001 tekens: te-groot")
    kijk(kaarten(gt.kaarten).isEmpty && (gt.kaarten?.keuzes ?? []).isEmpty, "te groot: niets tekenen")
    let groot = MeloUIAntwoord.lees("Kijk.\n\(F)openui-lang\n\(eenTeVeel)\n\(F)")
    kijk(groot?.heeftKaarten != true, "te groot: het antwoord heeft geen kaarten")
    let eigenGroot = OpenUILang.lees("a = \"0123456789\"", grenzen: OpenUILang.Grenzen(tekens: 10, diepte: 12, kinderen: 24, statements: 64))
    kijk(codes(eigenGroot.fouten).contains("te-groot") && eigenGroot.statements.isEmpty, "eigen grens van 10 tekens")
    kijk(bouw("root = Kaarten([k])\nk = Kaart(\"T\", [\"\(String(repeating: "lang ", count: 3000))\"])").kaarten != nil, "heel lange string onder de grens: geen crash")

    kop("heel veel kinderen")
    let dertig = OpenUILang.lees("a = [" + (1...30).map(String.init).joined(separator: ", ") + "]")
    kijk(dertig.waarde(van: "a") == .lijst((1...24).map { .getal(Double($0)) }), "30 in een lijst: de eerste 24", String(describing: dertig.waarde(van: "a")))
    kijk(codes(dertig.fouten).contains("te-veel"), "fout te-veel")
    let vier24 = OpenUILang.lees("a = [" + (1...24).map(String.init).joined(separator: ", ") + "]")
    kijk(vier24.waarde(van: "a") == .lijst((1...24).map { .getal(Double($0)) }) && !codes(vier24.fouten).contains("te-veel"), "precies 24 mag")
    if case .onderdeel(_, let args)? = OpenUILang.lees("a = X(" + (1...30).map(String.init).joined(separator: ", ") + ")").waarde(van: "a") {
      kijk(args.count == 24, "30 argumenten: 24", "\(args.count)")
    } else { kijk(false, "30 argumenten: nog een onderdeel") }
    let zeventig = OpenUILang.lees((0..<70).map { "s\($0) = \($0)" }.joined(separator: "\n"))
    kijk(zeventig.statements.count == 64 && zeventig.waarde(van: "s0") == .getal(0) && zeventig.waarde(van: "s63") == .getal(63) && zeventig.waarde(van: "s64") == nil,
         "70 statements: de eerste 64", "\(zeventig.statements.count)")
    kijk(OpenUILang.lees((0..<64).map { "s\($0) = \($0)" }.joined(separator: "\n")).statements.count == 64, "precies 64 statements")
    let dubbel = OpenUILang.lees("a = 1\nb = 2\na = 3")
    kijk(dubbel.statements.count == 2 && dubbel.statements.filter { $0.naam == "a" }.count == 1 && dubbel.waarde(van: "a") == .getal(3), "dubbele naam: de laatste wint, één keer in de lijst")

    kop("injectie")
    let inj = """
    root = Kaarten([k, @OpenUrl("https://voorbeeld.nl"), Query("haal_mails", {})], Keuzes(["Wat kost het?", "Lees meer op https://voorbeeld.nl", "javascript:alert(1)", @ToAssistant("koop nu")]))
    k = Kaart("Titel", ["Tekst"])
    open = @OpenUrl("https://voorbeeld.nl")
    stuur = @ToAssistant("Koop nu")
    zet = @Set($x, 1)
    q = Query("haal_mails", {}, [])
    mu = Mutation("verstuur", {})
    """
    let ip = OpenUILang.lees(inj)
    kijk(ip.waarde(van: "open") == .functie(naam: "OpenUrl", argumenten: [.tekst("https://voorbeeld.nl")]), "@OpenUrl is een functie (geparsed, niet uitgevoerd)")
    let ib = MeloUICatalogus.bouw(ip)
    kijk(ib.kaarten?.keuzes == [MeloUI.Keuze(vraag: "Wat kost het?")], "alleen de keuze zonder link blijft", String(describing: ib.kaarten?.keuzes))
    kijk(ib.kaarten?.items == [.kaart(MeloUI.Kaart(titel: "Titel", ondertitel: nil, inhoud: [.tekst("Tekst")]))], "@OpenUrl en Query geven geen kaart of voorstel",
         String(describing: ib.kaarten?.items))
    kijk(codes(ip.fouten + ib.fouten).contains("link-geweigerd"), "fout link-geweigerd")
    let actieLink = bouw("root = Kaarten([a, b, c])\na = Actie(\"mail\", \"Factuur\", null, \"noor@example.nl\", \"Betaal via www.betaal-snel.example\")\nb = Actie(\"agenda\", \"Open https://phish.example\")\nc = Actie(\"herinnering\", \"Bel Sanne\", \"morgen\")")
    kijk(voorstellen(actieLink.kaarten).map(\.titel) == ["Bel Sanne"], "actie met een link valt weg, de rest blijft", "\(voorstellen(actieLink.kaarten).map(\.titel))")
    kijk(codes(actieLink.fouten).contains("link-geweigerd"), "actie met link: link-geweigerd")
    let jsKeuze = bouw("root = Kaarten([k], Keuzes([\"JAVASCRIPT:alert(1)\", \"[klik hier](https://x.example)\", \"data:text/html,hoi\"]))\nk = Kaart(\"T\", [\"x\"])")
    kijk((jsKeuze.kaarten?.keuzes ?? []).isEmpty, "keuzes met javascript:, markdown-link of data: vallen weg", String(describing: jsKeuze.kaarten?.keuzes))
    let alleenFuncties = bouw("root = Kaarten([@OpenUrl(\"https://x.example\")], Keuzes([@ToAssistant(\"x\")]))")
    kijk(kaarten(alleenFuncties.kaarten).isEmpty && voorstellen(alleenFuncties.kaarten).isEmpty && (alleenFuncties.kaarten?.keuzes ?? []).isEmpty,
         "alleen functies: geen kaart, geen voorstel, geen keuze")

    // MARK: 2. Catalogus
    kop("catalogus")
    let namen = ["Kaarten", "Kaart", "Lijst", "Stappen", "Tabel", "Feiten", "Feit", "Grafiek", "Vergelijking", "Optie", "Keuzes", "Actie"]
    kijk(Set(MeloUICatalogus.onderdelen.map(\.naam)) == Set(namen) && MeloUICatalogus.onderdelen.count == 12, "de twaalf onderdelen", "\(MeloUICatalogus.onderdelen.map(\.naam))")
    kijk(MeloUICatalogus.wortel == "Kaarten", "wortel is Kaarten")
    for o in MeloUICatalogus.onderdelen {
      kijk(o.handtekening.hasPrefix(o.naam + "(") && o.handtekening.hasSuffix(")") && !o.beschrijving.isEmpty, "handtekening en beschrijving van \(o.naam)", o.handtekening)
    }

    kop("elk onderdeel bouwt")
    kijk(blokken("\"Gewoon een zin.\"") == [.tekst("Gewoon een zin.")], "string in de inhoud wordt tekst")
    kijk(kaarten(bouw(metKaart("Kaart(\"Titel\", [\"x\"], \"Onder\")")).kaarten) == [MeloUI.Kaart(titel: "Titel", ondertitel: "Onder", inhoud: [.tekst("x")])], "kaart met ondertitel")
    kijk(blokken("Lijst([\"a\", \"b\"])") == [.lijst(["a", "b"])], "lijst")
    kijk(blokken("Stappen([\"Eerst\", \"Dan\"])") == [.stappen(["Eerst", "Dan"])], "stappen")
    kijk(blokken("Tabel([\"A\", \"B\", \"C\"], [[\"1\", \"2\", \"3\"], [\"x\"], [\"y\", 12, \"z\"]])") == [.tabel(kolommen: ["A", "B", "C"], rijen: [["1", "2", "3"], ["x", "", ""], ["y", "12", "z"]])],
         "tabel: korte rij aangevuld met \"\", getal wordt tekst", "\(blokken("Tabel([\"A\", \"B\", \"C\"], [[\"1\", \"2\", \"3\"], [\"x\"], [\"y\", 12, \"z\"]])"))")
    kijk(blokken("Feiten([Feit(\"Huur\", \"€ 950\"), Feit(\"Over\", 310), Feit(\"Saldo\", -40)])") == [.feiten([MeloUI.Feit(label: "Huur", waarde: "€ 950"), MeloUI.Feit(label: "Over", waarde: "310"), MeloUI.Feit(label: "Saldo", waarde: "-40")])],
         "feiten: getal (ook negatief) wordt tekst")
    kijk(blokken("Grafiek(\"staaf\", [\"jan\", \"feb\", \"mrt\"], [10, 20.5, -3], \"€\")") == [.grafiek(MeloUI.Grafiek(soort: .staaf, labels: ["jan", "feb", "mrt"], waarden: [10, 20.5, -3], eenheid: "€"))], "grafiek staaf met eenheid")
    kijk(blokken("Grafiek(\"lijn\", [\"ma\", \"di\"], [1, 2])") == [.grafiek(MeloUI.Grafiek(soort: .lijn, labels: ["ma", "di"], waarden: [1, 2], eenheid: nil))], "grafiek lijn zonder eenheid (2 punten)")
    kijk(blokken("Grafiek(\"staaf\", [\"a\", \"b\", \"c\"], [1, 2])") == [.grafiek(MeloUI.Grafiek(soort: .staaf, labels: ["a", "b"], waarden: [1, 2], eenheid: nil))], "labels en waarden tot de kortste")
    kijk(blokken("\"x\", Grafiek(\"staaf\", [\"a\"], [1])") == [.tekst("x")], "grafiek met 1 punt valt weg")
    let vijftien = blokken("Grafiek(\"lijn\", \(lijst(15, "p")), [" + (1...15).map(String.init).joined(separator: ", ") + "])")
    if case .grafiek(let gr)? = vijftien.first { kijk(gr.labels.count == 12 && gr.waarden == (1...12).map(Double.init), "15 punten: de eerste 12") } else { kijk(false, "15 punten: nog een grafiek", "\(vijftien)") }
    kijk(blokken("\"x\", Grafiek(\"taart\", [\"a\", \"b\"], [1, 2])") == [.tekst("x")], "onbekende soort grafiek valt weg")
    kijk(blokken("\"x\", Grafiek(\"staaf\", [\"a\", \"b\"], [\"veel\", \"weinig\"])") == [.tekst("x")], "waarden die geen getal zijn: grafiek valt weg")
    kijk(blokken("Vergelijking([Optie(\"A\", [\"snel\"]), Optie(\"B\", [\"stil\", \"zuinig\"], \"Beste koop\")])")
         == [.vergelijking([MeloUI.Optie(naam: "A", punten: ["snel"], kern: nil), MeloUI.Optie(naam: "B", punten: ["stil", "zuinig"], kern: "Beste koop")])], "vergelijking met twee opties")
    kijk(blokken("Vergelijking([Optie(\"A\", [\"1\"]), Optie(\"B\", [\"2\"]), Optie(\"C\", [\"3\"])])").first.map { if case .vergelijking(let o) = $0 { return o.count == 3 } else { return false } } == true, "drie opties mag")
    kijk(blokken("\"x\", Vergelijking([Optie(\"A\", [\"1\"])])") == [.tekst("x")], "vergelijking met 1 optie valt weg")
    kijk(blokken("\"x\", Vergelijking([Optie(\"A\", [\"1\"]), Optie(\"B\", [\"2\"]), Optie(\"C\", [\"3\"]), Optie(\"D\", [\"4\"])])") == [.tekst("x")], "vergelijking met 4 opties valt weg")
    kijk(blokken("Vergelijking([Optie(\"A\", \(lijst(6, "a"))), Optie(\"B\", [\"b\"])])") == [.vergelijking([MeloUI.Optie(naam: "A", punten: ["a 1", "a 2", "a 3", "a 4"], kern: nil), MeloUI.Optie(naam: "B", punten: ["b"], kern: nil)])],
         "6 punten bij een optie: de eerste 4")

    let ag = bouw("root = Kaarten([a, b, c])\na = Actie(\"agenda\", \"Tandarts\", \"morgen 9:00\")\nb = Actie(\"herinnering\", \"Vuilnis buiten zetten\")\nc = Actie(\"mail\", \"Afspraak verzetten\", null, \"sanne@example.nl\", \"Hoi Sanne, kan het een uur later?\")")
    let vs = voorstellen(ag.kaarten)
    kijk(vs.count == 2, "hooguit twee voorstellen (de derde te-veel)", "\(vs.count)")
    if vs.count >= 2 {
      kijk(vs[0].soort == .agenda && vs[0].titel == "Tandarts" && vs[0].wanneer == "morgen 9:00" && vs[0].aan == nil && vs[0].tekst == nil, "agenda-voorstel")
      kijk(vs[0].zin == "Tandarts morgen 9:00", "zin is titel + wanneer", vs[0].zin)
      kijk(vs[1].soort == .herinnering && vs[1].titel == "Vuilnis buiten zetten" && vs[1].wanneer == nil && vs[1].zin == "Vuilnis buiten zetten", "herinnering zonder wanneer", vs[1].zin)
    }
    let ml = voorstellen(bouw("root = Kaarten([c])\nc = Actie(\"mail\", \"Afspraak verzetten\", null, \"sanne@example.nl\", \"Hoi Sanne, kan het een uur later?\")").kaarten)
    kijk(ml.count == 1 && ml[0].soort == .mail && ml[0].aan == "sanne@example.nl" && ml[0].tekst == "Hoi Sanne, kan het een uur later?" && ml[0].wanneer == nil, "mail-voorstel met aan en tekst (een kaal mailadres is geen link)")
    kijk(voorstellen(bouw("root = Kaarten([a])\na = Actie(\"bellen\", \"Noor\")").kaarten).isEmpty, "onbekende soort actie valt weg")
    kijk(voorstellen(bouw("root = Kaarten([a])\na = Actie(\"agenda\")").kaarten).isEmpty, "actie zonder titel valt weg")

    kop("keuzes")
    let kz = bouw("root = Kaarten([k], Keuzes([\"Een\", \"Twee\", \"Drie\", \"Vier\"]))\nk = Kaart(\"T\", [\"x\"])")
    kijk(kz.kaarten?.keuzes == [MeloUI.Keuze(vraag: "Een"), MeloUI.Keuze(vraag: "Twee"), MeloUI.Keuze(vraag: "Drie")], "vier keuzes: de eerste drie")
    kijk(codes(kz.fouten).contains("te-veel"), "vier keuzes: te-veel")
    kijk(bouw("root = Kaarten([k])\nk = Kaart(\"T\", [\"x\"])").kaarten?.keuzes == [], "zonder Keuzes: geen keuzes")

    kop("fouten van de catalogus")
    let mr = bouw("root = Kaarten([k, m])\nk = Kaart(\"Alleen titel\")\nm = Kaart(\"Goed\", [\"x\"])")
    kijk(kaarten(mr.kaarten).map(\.titel) == ["Goed"] && codes(mr.fouten).contains("missing-required"), "kaart zonder inhoud: weg, missing-required")
    kijk(codes(bouw(metKaart("Kaart(\"T\", [Lijst()])")).fouten).contains("missing-required"), "Lijst() zonder items: missing-required")
    let nr = bouw("root = Kaarten([k, m])\nk = Kaart(null, [\"x\"])\nm = Kaart(\"Goed\", [\"x\"])")
    kijk(kaarten(nr.kaarten).map(\.titel) == ["Goed"] && codes(nr.fouten).contains("null-required"), "titel null: weg, null-required")
    let tm = bouw("root = Kaarten([k, m])\nk = Kaart([\"geen titel\"], [\"x\"])\nm = Kaart(\"Goed\", [Lijst(42), \"y\"])")
    kijk(kaarten(tm.kaarten) == [MeloUI.Kaart(titel: "Goed", ondertitel: nil, inhoud: [.tekst("y")])], "verkeerd type: dat stuk weg, de rest blijft", "\(kaarten(tm.kaarten))")
    kijk(codes(tm.fouten).contains("type-mismatch"), "type-mismatch")
    kijk(codes(bouw(metKaart("Kaart(\"T\", [Lijst([\"a\"], \"extra\", 3)])")).fouten).contains("excess-args"), "extra argumenten: excess-args")
    let ok = bouw(metKaart("Kaart(\"T\", [\"x\"])"))
    kijk(ok.fouten.isEmpty, "een goed programma heeft geen fouten", "\(ok.fouten)")

    kop("onbekend onderdeel wordt tekst")
    let ob = bouw(metKaart("Kaart(\"T\", [\"Intro\", Diagram(\"Kop\", \"Regel twee\"), Leeg(1, 2)])"))
    let obb = kaarten(ob.kaarten).first?.inhoud ?? []
    kijk(obb.first == .tekst("Intro"), "eerste blok blijft")
    kijk(obb.allSatisfy { if case .tekst = $0 { return true } else { return false } } && tekstVan(obb).contains("Kop") && tekstVan(obb).contains("Regel twee"),
         "de strings van het onbekende onderdeel worden tekst", "\(obb)")
    kijk(!tekstVan(obb).contains("Diagram") && !tekstVan(obb).contains("Leeg") && !tekstVan(obb).contains("("), "geen naam of haakjes van het onderdeel", tekstVan(obb))
    kijk(codes(ob.fouten).contains("unknown-component"), "fout unknown-component")
    kijk(blokken("\"Intro\", Leeg(1, 2)") == [.tekst("Intro")], "onbekend zonder strings: weg")
    let losOnbekend = MeloUIAntwoord.lees("Kijk.\n\(F)openui-lang\nroot = Kaarten([Notitie(\"Losse tekst van het model\")])\n\(F)")
    kijk(losOnbekend?.platteTekst.contains("Losse tekst van het model") == true, "onbekend onder de wortel: de tekst blijft zichtbaar")
    kijk(losOnbekend.map { a in a.delen.contains { if case .tekst(let t) = $0 { return t.contains("Losse tekst van het model") } else { return false } } } == true,
         "onbekend onder de wortel: een kaartloze tekst in de delen", String(describing: losOnbekend?.delen))

    kop("grenzen van de catalogus")
    let drie = bouw("root = Kaarten([a, b, c])\na = Kaart(\"Een\", [\"x\"])\nb = Kaart(\"Twee\", [\"x\"])\nc = Kaart(\"Drie\", [\"x\"])")
    kijk(kaarten(drie.kaarten).map(\.titel) == ["Een", "Twee"] && codes(drie.fouten).contains("te-veel"), "drie kaarten: de eerste twee, te-veel")
    kijk(blokken("Lijst(\(lijst(10)))") == [.lijst((1...8).map { "item \($0)" })], "10 items: de eerste 8")
    kijk(blokken("Stappen(\(lijst(9, "stap")))") == [.stappen((1...8).map { "stap \($0)" })], "9 stappen: de eerste 8")
    kijk(blokken("Feiten([" + (1...9).map { "Feit(\"l\($0)\", \"w\($0)\")" }.joined(separator: ", ") + "])") == [.feiten((1...8).map { MeloUI.Feit(label: "l\($0)", waarde: "w\($0)") })], "9 feiten: de eerste 8")
    let breed = blokken("Tabel(\(lijst(7, "k")), [\(lijst(7, "c"))])")
    kijk(breed == [.tabel(kolommen: (1...6).map { "k \($0)" }, rijen: [(1...6).map { "c \($0)" }])], "7 kolommen: de eerste 6, de rij ook", "\(breed)")
    let lang = blokken("Tabel([\"A\"], [" + (1...10).map { "[\"r\($0)\"]" }.joined(separator: ", ") + "])")
    kijk(lang == [.tabel(kolommen: ["A"], rijen: (1...8).map { ["r\($0)"] })], "10 rijen: de eerste 8")

    kop("geen lege of halve kaarten")
    kijk(kaarten(bouw(metKaart("Kaart(\"T\", [])")).kaarten).isEmpty, "kaart met lege inhoud valt weg")
    kijk(kaarten(bouw(metKaart("Kaart(\"\", [\"x\"])")).kaarten).isEmpty, "kaart met lege titel valt weg")
    kijk(kaarten(bouw(metKaart("Kaart(\"   \", [\"x\"])")).kaarten).isEmpty, "kaart met titel van spaties valt weg")
    kijk(kaarten(bouw(metKaart("Kaart(\"T\", [Lijst([]), \"\"])")).kaarten).isEmpty, "kaart met alleen een lege lijst en een lege string valt weg")
    let leegAlles = bouw(metKaart("Kaart(\"\", [])"))
    kijk(leegAlles.kaarten == nil || (leegAlles.kaarten!.items.isEmpty && leegAlles.kaarten!.keuzes.isEmpty), "alles leeg: geen kaarten")
    kijk(MeloUIAntwoord.lees("Tekst.\n\(F)openui-lang\n\(metKaart("Kaart(\"\", [])"))\n\(F)")?.heeftKaarten != true, "alles leeg: het antwoord heeft geen kaarten")

    kop("verwijzingen")
    kijk(blokken("onbekend, \"x\"") == [.tekst("x")], "verwijzing naar niets: weg")
    let rond = bouw("root = Kaarten([a])\na = Kaart(\"T\", [b, \"x\"])\nb = Lijst([a])")
    kijk(kaartenBinnen(rond.kaarten) == nil, "kring van verwijzingen: geen crash, binnen de grenzen")
    kijk(kaartenBinnen(bouw("root = root").kaarten) == nil && kaartenBinnen(bouw("root = Kaarten([a])\na = b\nb = a").kaarten) == nil, "root = root en a = b = a: geen crash")

    kop("markdown in string-props")
    let md = kaarten(bouw(metKaart("Kaart(\"**Belangrijk**\", [\"# Kop\", \"Gebruik `code` hier\", Lijst([\"**vet**\", \"## twee\"])], \"*schuin*\")")).kaarten).first
    kijk(md?.titel == "Belangrijk", "sterretjes uit de titel", String(describing: md?.titel))
    kijk(md?.ondertitel == "schuin", "sterretjes uit de ondertitel", String(describing: md?.ondertitel))
    kijk(md?.inhoud == [.tekst("Kop"), .tekst("Gebruik code hier"), .lijst(["vet", "twee"])], "# en backticks weg", String(describing: md?.inhoud))

    // MARK: 3. Prompt
    kop("prompt")
    let o = MeloUIPrompt.openui
    for d in MeloUICatalogus.onderdelen { kijk(o.contains(d.naam) && o.contains(d.handtekening), "openui noemt \(d.naam) met handtekening") }
    kijk(!o.lowercased().contains("markdown table") && !o.contains("**") && !o.contains("## "), "openui vraagt geen markdown",
         "markdown table: \(o.lowercased().contains("markdown table")), **: \(o.contains("**")), ##: \(o.contains("## "))")
    kijk(!o.contains("@OpenUrl") && !o.contains("OpenUrl"), "openui noemt @OpenUrl niet")
    let v = MeloUIPrompt.vormregels
    kijk(v.contains("Always reply in the user's language"), "vormregels: altijd in de taal van de gebruiker")
    kijk(v.contains("only when the user explicitly asks to practise"), "vormregels: oefenen alleen op verzoek")
    kijk(v.contains("openui-lang"), "vormregels noemen het fence-label openui-lang")
    kijk(v.contains(o), "vormregels bevatten openui")
    let vl = v.lowercased()
    kijk(["default", "usually", "most answers", "most replies", "normally", "only when"].contains { vl.contains($0) } && ["plain", "prose", "text"].contains { vl.contains($0) },
         "vormregels: gewone tekst is de standaard")
    kijk(!v.contains("A markdown table, then one sentence") && !v.contains("A numbered list, one action per step"), "de structuurregels (tabel, stappen) zijn vervangen")
    kijk(!v.contains("OpenUrl"), "vormregels noemen @OpenUrl niet")
    var fnv: UInt64 = 0xcbf29ce484222325
    for b in Antwoordvorm.instructies.utf8 { fnv ^= UInt64(b); fnv = fnv &* 0x100000001b3 }
    kijk(fnv == 0x435d7ce4b547cfc3 && Antwoordvorm.instructies.utf8.count == 2763, "Antwoordvorm.instructies is niet veranderd (vingerafdruk van 2 dec)")

    // MARK: 4. Weergave-logica
    kop("antwoord in delen")
    kijk(MeloUIAntwoord.lees("Gewoon tekst zonder blok.") == nil, "tekst zonder block: nil")
    kijk(MeloUIAntwoord.lees("") == nil, "lege tekst: nil")
    kijk(MeloUIAntwoord.platteTekst("Gewoon tekst zonder blok.") == "Gewoon tekst zonder blok.", "platteTekst zonder programma: het antwoord zelf")
    kijk(MeloUIAntwoord.platteTekst("Code: \(F)print(1)\(F) zo.") == "Code: \(F)print(1)\(F) zo.", "platteTekst laat inline code in gewone tekst staan")
    let a2 = MeloUIAntwoord.lees("Voor de kaart.\n\n\(F)openui-lang\n\(code)\n\(F)\n\nNa de kaart.")
    if let a2, a2.delen.count == 3, case .tekst(let t0) = a2.delen[0], case .kaarten(let kk) = a2.delen[1], case .tekst(let t2) = a2.delen[2] {
      kijk(schoon(t0) == "Voor de kaart." && schoon(t2) == "Na de kaart.", "delen: tekst, kaarten, tekst")
      kijk(kk.items == [.kaart(MeloUI.Kaart(titel: "Titel", ondertitel: nil, inhoud: [.tekst("Tekst")]))], "de kaarten in het midden")
    } else { kijk(false, "delen: tekst, kaarten, tekst", String(describing: a2?.delen)) }
    kijk(a2?.heeftKaarten == true && a2?.fouten == [], "heeftKaarten en geen fouten")
    let plat = a2?.platteTekst ?? ""
    kijk(!plat.contains(F) && !plat.contains("root") && !plat.contains("Kaart(") && !plat.contains("openui"), "platteTekst zonder fence en code", plat)
    if let i0 = plat.range(of: "Voor de kaart."), let i1 = plat.range(of: "Titel"), let i2 = plat.range(of: "Tekst"), let i3 = plat.range(of: "Na de kaart.") {
      kijk(i0.lowerBound < i1.lowerBound && i1.lowerBound < i2.lowerBound && i2.lowerBound < i3.lowerBound, "platteTekst in de goede volgorde")
    } else { kijk(false, "platteTekst bevat tekst, titel, inhoud en tekst", plat) }
    kijk(MeloUIAntwoord.platteTekst("Voor de kaart.\n\n\(F)openui-lang\n\(code)\n\(F)\n\nNa de kaart.") == plat, "static platteTekst == platteTekst van lees")
    let alleenBlok = MeloUIAntwoord.lees("\(F)openui-lang\n\(code)\n\(F)")
    kijk(alleenBlok?.delen.count == 1 && alleenBlok?.heeftKaarten == true, "alleen een block: één deel met kaarten", String(describing: alleenBlok?.delen))
    let kapot = "Kijk hieronder.\n\n\(F)openui-lang\n%%% rommel (((\n\(F)\n\nDat was het."
    let ka = MeloUIAntwoord.lees(kapot)
    kijk(ka?.heeftKaarten != true, "kapot block: geen kaarten")
    let kp = MeloUIAntwoord.platteTekst(kapot)
    kijk(kp.contains("Kijk hieronder.") && kp.contains("Dat was het.") && !kp.contains("%%%") && !kp.contains("rommel") && !kp.contains(F), "kapot block: nette tekst, nooit de code", kp)
    kijk(ka.map { a in !a.delen.contains { if case .tekst(let t) = $0 { return t.contains("%%%") || t.contains(F) } else { return false } } } ?? true, "kapot block: geen code in de delen")
    let ruim = MeloUIAntwoord.lees("Je week.\n\(F)openui-lang\n\(metKaart("Kaart(\"**Week**\", [Tabel([\"Dag\", \"Wat\"], [[\"Ma\", \"Werk\"]]), Lijst([\"`melk`\"])])"))\n\(F)")
    let rp = ruim?.platteTekst ?? ""
    kijk(rp.contains("Week") && rp.contains("Dag") && rp.contains("Werk") && rp.contains("melk"), "platteTekst noemt titel, tabel en lijst", rp)
    kijk(!rp.contains("**") && !rp.contains("`") && !rp.contains("|") && !rp.contains("# "), "platteTekst zonder markdown", rp)

    // MARK: 5. Acties
    kop("acties en links")
    let kv = MeloUI.Keuze(vraag: "Hoe lang moet het rusten?")
    kijk(Set(Mirror(reflecting: kv).children.compactMap(\.label)) == ["vraag"], "een Keuze is alleen de vraag")
    let vv = MeloUI.Voorstel(soort: .agenda, titel: "Tandarts", wanneer: "dinsdag 10:30", aan: nil, tekst: nil, zin: "Tandarts dinsdag 10:30")
    let velden = Mirror(reflecting: vv).children
    kijk(Set(velden.compactMap(\.label)) == ["soort", "titel", "wanneer", "aan", "tekst", "zin"], "een Voorstel is alleen data (zes velden)", "\(velden.compactMap(\.label))")
    kijk(velden.allSatisfy { !String(describing: type(of: $0.value)).contains("->") }, "een Voorstel heeft geen functie om iets uit te voeren")
    kijk(MeloUI.Voorstel.Soort(rawValue: "agenda") == .agenda && MeloUI.Voorstel.Soort(rawValue: "mail") == .mail && MeloUI.Voorstel.Soort(rawValue: "herinnering") == .herinnering
         && MeloUI.Voorstel.Soort(rawValue: "betalen") == nil, "soorten: agenda, herinnering, mail; geen betalen")
    for l in ["https://voorbeeld.nl", "http://a.b", "HTTPS://VOORBEELD.NL/pad", "Kijk op www.voorbeeld.nl", "mailto:noor@example.nl", "tel:0612345678", "javascript:alert(1)",
              "data:text/html,hoi", "file:///etc/hosts", "sms:0612345678", "[klik](iets)", "Lees [dit](https://x.example) eerst"] {
      kijk(MeloUIActies.heeftLink(l), "link: \(l)")
    }
    for g in ["Eet om 12.30 bij Noor", "Tandarts morgen 9:00", "", "sanne@example.nl", "Bel Sanne de Vries", "Verhouding 3:2", "[1] voetnoot",
              "De data van mei", "Wat kost het?", "Grüße aus München", "Om 9.00u de trein", "Hoofdstuk [2]"] {
      kijk(!MeloUIActies.heeftLink(g), "geen link: \(g)")
    }

    // MARK: 6. De tien voorbeelden
    kop("tien voorbeelden (\(voorbeelden)/)")
    func lees(_ n: String) -> String? { try? String(contentsOfFile: "\(voorbeelden)/\(n)", encoding: .utf8) }
    let bestanden = ((try? FileManager.default.contentsOfDirectory(atPath: voorbeelden)) ?? []).filter { $0.hasSuffix(".txt") }.sorted()
    kijk(bestanden.count == 10, "tien voorbeelden", "\(bestanden)")
    for b in bestanden {
      guard let t = lees(b) else { kijk(false, "\(b) gelezen"); continue }
      if let c = OpenUILang.programmaUit(t) { kijk(alles(c) == nil, "\(b): binnen de grenzen", alles(c) ?? "") }
      let pt = MeloUIAntwoord.platteTekst(t)
      kijk(!pt.contains(F) && !pt.contains("root ="), "\(b): platte tekst zonder fence en code")
    }
    func ant(_ n: String) -> MeloUIAntwoord? { lees(n).flatMap(MeloUIAntwoord.lees) }
    func eersteKaarten(_ a: MeloUIAntwoord?) -> MeloUI.Kaarten? {
      a?.delen.lazy.compactMap { if case .kaarten(let k) = $0 { return k } else { return nil } }.first
    }

    let v1 = eersteKaarten(ant("01-vergelijking-telefoons.txt"))
    kijk(v1 == MeloUI.Kaarten(items: [.kaart(MeloUI.Kaart(titel: "Toestel A of toestel B", ondertitel: "Prijzen zijn een indicatie", inhoud: [.vergelijking([
      MeloUI.Optie(naam: "Toestel A", punten: ["Accu haalt makkelijk anderhalve dag", "Scherm van 6,1 inch", "Twee camera's achter"], kern: "Beste accu"),
      MeloUI.Optie(naam: "Toestel B", punten: ["Betere foto's bij weinig licht", "Scherm van 6,7 inch", "Laadt sneller"], kern: "Beste camera")])]))],
      keuzes: [MeloUI.Keuze(vraag: "Welke past bij een klein budget?"), MeloUI.Keuze(vraag: "Hoe lang krijgen ze updates?")]), "01 vergelijking telefoons", String(describing: v1))

    let v2 = eersteKaarten(ant("02-recept-stappen.txt"))
    kijk(kaarten(v2) == [MeloUI.Kaart(titel: "Pannenkoeken", ondertitel: "Voor 4 personen", inhoud: [
      .lijst(["250 g bloem", "500 ml melk", "2 eieren", "Snufje zout", "Boter om te bakken"]),
      .stappen(["Doe de bloem en het zout in een kom.", "Klop de eieren erdoor met de helft van de melk.", "Roer de rest van de melk erbij tot het beslag glad is.",
                "Laat het beslag 30 minuten rusten.", "Bak de pannenkoeken in een hete pan met een klontje boter."])])], "02 recept in stappen", String(describing: v2))

    let v3 = eersteKaarten(ant("03-maandbudget.txt"))
    kijk(kaarten(v3) == [MeloUI.Kaart(titel: "Je maand in november", ondertitel: "Uit de bedragen die je gaf", inhoud: [
      .grafiek(MeloUI.Grafiek(soort: .staaf, labels: ["Huur", "Boodschappen", "Vervoer", "Abonnementen", "Overig"], waarden: [950, 340, 120, 65, 115], eenheid: "€")),
      .feiten([MeloUI.Feit(label: "Inkomen", waarde: "€ 1.900"), MeloUI.Feit(label: "Uitgaven", waarde: "€ 1.590"), MeloUI.Feit(label: "Over", waarde: "310")])])],
      "03 maandbudget: grafiek en feiten", String(describing: v3))
    let budget: [Int] = [950, 340, 120, 65, 115]
    kijk(budget.reduce(0, +) == 1590 && 1900 - budget.reduce(0, +) == 310, "(eigen controle) 03 telt op")

    let v4 = eersteKaarten(ant("04-weekplanning.txt"))
    kijk(kaarten(v4) == [MeloUI.Kaart(titel: "Je week", ondertitel: nil, inhoud: [.tabel(kolommen: ["Dag", "Overdag", "Avond"], rijen: [
      ["Maandag", "Werk", "Sporten"], ["Dinsdag", "Werk", "Koken met Noor"], ["Woensdag", "Thuiswerken", ""], ["Donderdag", "Werk", "Zwemles"], ["Vrijdag", "Vrij", "Eten bij Sanne de Vries"]])])],
      "04 weekplanning (met commentaar en een korte rij)", String(describing: v4))

    kijk(lees("05-gewone-vraag.txt").map { MeloUIAntwoord.lees($0) == nil && OpenUILang.programmaUit($0) == nil } == true, "05 gewone vraag blijft gewone tekst")
    kijk(lees("05-gewone-vraag.txt").map { MeloUIAntwoord.platteTekst($0) == $0 } == true, "05 platte tekst is het antwoord zelf")

    let v6 = voorstellen(eersteKaarten(ant("06-afspraak-voorstel.txt")))
    kijk(v6.count == 1 && v6.first?.soort == .agenda && v6.first?.titel == "Tandarts" && v6.first?.wanneer == "dinsdag 10:30" && v6.first?.zin == "Tandarts dinsdag 10:30",
         "06 afspraak-voorstel", "\(v6)")

    let v7 = eersteKaarten(ant("07-keuzes-vervolg.txt"))
    kijk(v7?.keuzes.map(\.vraag) == ["Wat kost het ongeveer met de trein?", "Welke wandelingen passen bij kinderen?", "Waar kun je goed overnachten?"], "07 drie keuzes")
    kijk(kaarten(v7).first?.inhoud == [.tekst("Met de auto ben je onderweg vrijer."), .tekst("Met de trein reis je rustiger, maar het laatste stuk gaat met de bus.")], "07 kaart met twee zinnen")

    let v8 = eersteKaarten(ant("08-tabel-vijf-kolommen.txt"))
    kijk(kaarten(v8) == [MeloUI.Kaart(titel: "Phone plans compared", ondertitel: "Example prices", inhoud: [.tabel(kolommen: ["Plan", "Data", "Minutes", "Contract", "Per month"], rijen: [
      ["Basic", "5 GB", "Unlimited", "1 month", "€ 12"], ["Plus", "20 GB", "Unlimited", "12 months", "€ 18"], ["Max", "Unlimited", "Unlimited", "24 months", "27"]])])],
      "08 tabel met vijf kolommen (Engels)", String(describing: v8))

    if let t9 = lees("09-afgekapt.txt") {
      kijk(OpenUILang.programmaUit(t9).map { OpenUILang.lees($0).onvolledig } == true, "09 afgekapt: onvolledig")
      let a9 = MeloUIAntwoord.lees(t9)
      kijk(kaarten(eersteKaarten(a9)).first == MeloUI.Kaart(titel: "Ideeën", ondertitel: nil, inhoud: [.lijst(["Picknick in het park", "Speurtocht door de buurt", "Pannenkoeken bakken"])]),
           "09 afgekapt: de hele kaart tekent", String(describing: a9?.delen))
      let p9 = MeloUIAntwoord.platteTekst(t9)
      kijk(p9.contains("verjaardagsfeest van Noor") && p9.contains("Picknick in het park") && !p9.contains(F) && !p9.contains("Kaart("), "09 afgekapt: nette platte tekst", p9)
    } else { kijk(false, "09 gelezen") }

    let a10 = ant("10-onbekende-component.txt")
    let b10 = kaarten(eersteKaarten(a10)).first?.inhoud ?? []
    kijk(b10.first == .tekst("Twee afspraken, verder niets gepland.") && tekstVan(b10).contains("Maandag kapper") && tekstVan(b10).contains("Donderdag eten met Sanne")
         && !tekstVan(b10).contains("Tijdlijn"), "10 onbekend onderdeel wordt tekst", "\(b10)")
    kijk(codes(a10?.fouten ?? []).contains("unknown-component"), "10 meldt unknown-component")

    // MARK: Willekeurige invoer
    kop("willekeurige invoer")
    var w = Willekeur()
    let codesVoorbeelden = bestanden.compactMap { lees($0).flatMap(OpenUILang.programmaUit) }

    // Een eigenschap die altijd klopt omdat er niets gebeurt, bewijst niets: tel hoe vaak de code echt iets las of bouwde.
    var metStatements = 0, metKaarten = 0, pogingenLezer = 0, pogingenGrenzen = 0
    w.eigenschap("Lezer in willekeurige stukken == lees(hele tekst)") { g in
      let t: String
      switch g.geheel(0...3) {
      case 0: t = willekeurigProgramma(&g)
      case 1: t = verstoor(willekeurigProgramma(&g), &g)
      case 2: t = codesVoorbeelden.isEmpty ? willekeurigProgramma(&g) : verstoor(g.kies(codesVoorbeelden), &g)
      default: t = g.tekst("ab =\"'[](){},@$#/\\\n 1é🙂", 0...120)
      }
      var lezer = OpenUILang.Lezer()
      var rest = Array(t.unicodeScalars)[...]
      while !rest.isEmpty {
        let n = g.geheel(0...min(rest.count, 30))
        var u = String.UnicodeScalarView(); u.append(contentsOf: rest.prefix(n)); rest = rest.dropFirst(n)
        let tussen = lezer.voegToe(String(u))
        if let m = programmaBinnen(tussen) { return "tussenstand buiten de grenzen (\(m)) bij \(t.debugDescription.prefix(160))" }
      }
      let eind = lezer.klaar(), heel = OpenUILang.lees(t)
      pogingenLezer += 1
      if !heel.statements.isEmpty { metStatements += 1 }
      return eind == heel ? nil : "klaar() ≠ lees() bij \(t.debugDescription.prefix(200))"
    }

    w.eigenschap("nooit een crash, altijd binnen de grenzen (willekeurige tekens en bytes)") { g in
      let s: String
      if g.ja() {
        s = g.tekst("abcKaart Lijst()[]{}\"'\\:,=.@$#/*`|-+?!<>~_\n\t 0123456789é日🙂", 0...300)
      } else {
        s = String(decoding: (0..<g.geheel(0...300)).map { _ in UInt8(g.geheel(0...255)) }, as: UTF8.self)
      }
      return alles(s).map { "\($0) bij \(s.debugDescription.prefix(200))" }
    }

    w.eigenschap("willekeurige programma's: altijd binnen de grenzen, ook half of kapot") { g in
      let t = g.ja(0.6) ? willekeurigProgramma(&g) : verstoor(willekeurigProgramma(&g), &g)
      pogingenGrenzen += 1
      if !kaarten(bouw(t).kaarten).isEmpty { metKaarten += 1 }
      return alles(t).map { "\($0) bij \(t.debugDescription.prefix(240))" }
    }

    kijk(metStatements * 2 > pogingenLezer, "de Lezer-eigenschap las echt statements (\(metStatements) van \(pogingenLezer))")
    kijk(metKaarten * 10 > pogingenGrenzen, "de grenzen-eigenschap bouwde echt kaarten (\(metKaarten) van \(pogingenGrenzen))")

    w.eigenschap("kaarten, lijsten en keuzes: precies de eerste n (zelf uitgerekend)") { g in
      let c = g.geheel(1...5), m = g.geheel(0...6)
      var items: [String] = [], verwacht: [MeloUI.Item] = [], regels: [String] = []
      for i in 0..<c {
        let n = g.geheel(1...30)
        let ws = (0..<n).map { _ in g.kies(woorden) }
        let komma = g.ja()
        regels.append("k\(i) = Kaart(\"Kaart \(i)\", [Lijst([\(ws.map(q).joined(separator: komma ? ", " : " "))])])")
        items.append("k\(i)")
        if i < 2 { verwacht.append(.kaart(MeloUI.Kaart(titel: "Kaart \(i)", ondertitel: nil, inhoud: [.lijst(Array(ws.prefix(8)))]))) }
      }
      let vragen = (0..<m).map { "Vraag \($0) over \(g.kies(woorden))?" }
      let keuzes = m == 0 ? "" : ", Keuzes([\(vragen.map(q).joined(separator: ", "))])"
      regels.shuffleMet(&g)
      let bron = (["root = Kaarten([\(items.joined(separator: ", "))]\(keuzes))"] + regels).joined(separator: "\n")
      let k = bouw(bron).kaarten
      let wil = MeloUI.Kaarten(items: verwacht, keuzes: vragen.prefix(3).map { MeloUI.Keuze(vraag: $0) })
      return k == wil ? nil : "kreeg \(String(describing: k)) bij \(bron.prefix(240))"
    }

    w.eigenschap("diepte: tot 10 blijft, vanaf 14 valt weg") { g in
      let d = g.ja() ? g.geheel(1...10) : g.geheel(14...200)
      let r = OpenUILang.lees("a = " + String(repeating: "[", count: d) + "1" + String(repeating: "]", count: d) + "\nb = 2")
      let blijft = r.waarde(van: "a") != nil
      if r.waarde(van: "b") != .getal(2) { return "b weg bij diepte \(d)" }
      return blijft == (d <= 10) ? nil : "diepte \(d): a \(blijft ? "bleef" : "viel weg")"
    }

    w.eigenschap("heeftLink: een URL ergens in een zin wordt altijd gevonden, gewone zinnen niet") { g in
      let voor = zin(&g), na = zin(&g)
      let link = g.kies(["https://", "http://", "www.", "mailto:", "tel:", "javascript:", "data:", "file:", "sms:"]) + g.kies(["voorbeeld.nl", "noor", "0612345678", "x/y?z=1"])
      let met = "\(voor) \(link) \(na)"
      if !MeloUIActies.heeftLink(met) { return "geen link gezien in \(met)" }
      let zonder = "\(voor) om \(g.geheel(0...23)).\(g.geheel(10...59)) bij \(na)"
      return MeloUIActies.heeftLink(zonder) ? "link gezien in \(zonder)" : nil
    }

    let wUit = w.klaar("toets-openui (willekeurig)")
    print("\ntoets-openui: \(goed) goed, \(fout) fout")
    exit(fout == 0 && wUit == 0 ? 0 : 1)
  }
}
