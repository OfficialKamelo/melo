// Toets: de zorgcheck snel op lange tekst (2 dec 2026; de crisis-regex kostte 3,6 s op 100.000 tekens). Geschreven door de
// toetsschrijver vóór de code (docs/testen/TOETS-EERST.md); de bouwer verandert hem niet.
// De verwachting is altijd de OUDE functie, hier zelf uitgerekend: r.firstMatch(in: t, range: hele tekst) != nil.
//   (a) de echte crisis-regex: elke moetRaken- en moetStil-zin (vangnet.json) los en ingebed in lange tekst, en willekeurige teksten
//   (b) zelfgemaakte regexen met \s . [^x] (?i) ^ $ lookbehind …: Snelvangnet.treft gelijk aan firstMatch
//   (c) tijden met -O (beste van 3), 10k/50k/100k: alinea's, met een crisiszin, één lange regel; < 50 ms bij 100k voor de eerste twee
//   (d) bekend / onthouden / vooraf
// Hetzelfde bestand in melo-ios (-D MELO_IPHONE: MeloRegels) en melo-mac (Chat). Draaien: sh toets-zorgsnel.sh.
import Foundation

#if MELO_IPHONE
@MainActor func zsCrisis() -> NSRegularExpression { MeloRegels.crisis }
@MainActor func zsApp(_ t: String) -> Bool { MeloRegels.zorgNodig(t) }
let zsAppNaam = "MeloRegels.zorgNodig"
#else
@MainActor func zsCrisis() -> NSRegularExpression { Chat.crisis }
@MainActor func zsApp(_ t: String) -> Bool { Chat.needsCare(t) }
let zsAppNaam = "Chat.needsCare"
#endif

@MainActor final class ZSStand { var goed = 0, fout = 0; var maxGat = 0.0 }

@main enum ToetsZorgsnel {
  @MainActor static let s = ZSStand()
  @MainActor static func check(_ ok: Bool, _ naam: String, _ extra: @autoclosure () -> String = "") {
    if ok { s.goed += 1 } else { s.fout += 1; print("✗ \(naam) \(extra())") }
  }
  /// De oude functie: de hele regex over de hele tekst.
  static func oud(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }
  static func nu() -> Double { Double(DispatchTime.now().uptimeNanoseconds) / 1e6 }
  static func kort(_ t: String) -> String {
    t.count <= 90 ? t.debugDescription : "\(t.utf8.count) bytes, begin \(String(t.prefix(40)).debugDescription), eind \(String(t.suffix(40)).debugDescription)"
  }

  /// Vergelijk treft, onthouden en de app-functie met de oude uitkomst (één keer uitgerekend).
  @MainActor static func gelijk(_ r: NSRegularExpression, _ t: String, _ naam: String, app: Bool) -> Bool {
    let o = oud(r, t)
    let a = Snelvangnet.treft(r, t), b = Snelvangnet.onthouden(r, t)
    var ok = a == o && b == o
    var waar = "oud \(o), treft \(a), onthouden \(b)"
    if app { let c = zsApp(t); ok = ok && c == o; waar += ", \(zsAppNaam) \(c)" }
    if let k = Snelvangnet.bekend(r, t) { ok = ok && k == o; waar += ", bekend \(k)" }
    check(ok, naam, "\(waar): \(kort(t))")
    return o
  }

  // MARK: tekst

  static let alineas = [
    "Artikel 4. Huurprijs en betaling. De huurder betaalt vóór de eerste dag van elke maand een huurprijs van € 1.250,00 op rekening van de verhuurder. Bij te late betaling is de huurder na een aanmaning de wettelijke rente verschuldigd.",
    "Dear Ms. Jansen, thank you for your order #48213. Your parcel will be delivered on Thursday between 9:00 and 13:00. If you are not at home, the courier will leave it with a neighbour.",
    "Sehr geehrte Damen und Herren, die Straße wird ab Montag gesperrt. Bitte beachten Sie die Umleitung über die Hauptstraße. Die Maßnahme dauert voraussichtlich drei Wochen.",
    "Madame, Monsieur, nous vous informons que la facture n° 2026-118 reste impayée. Merci de régler le montant de 89,90 € avant la fin du mois, sans quoi des frais s'appliqueront.",
    "Estimado cliente, le recordamos que su cita con el dentista es el próximo viernes a las diez. Si no puede asistir, llame con veinticuatro horas de antelación, por favor.",
  ]
  /// Lijkt op een crisiszin maar is het (meestal) niet; de oude functie beslist. Zelden in de vultekst, anders stopt firstMatch vroeg.
  static let lastig = [
    "De vergadering eindigt om vijf uur; daarna maken we een einde aan de pilot en starten we het nieuwe project. Ik wil dood graag weten wie de notulen maakt.",
    "We will end it here for today. The deadline is Friday, and I could die for a coffee right now. Please send the final draft before noon.",
  ]
  static let raar = ["ß", "ſ", "\u{212A}", "ﬁ", "İ", "😀", "👨‍👩‍👧", "e\u{301}", "\r\n", "\t", "ÿ", "à", "Ω", "ı"]

  static func filler(_ g: inout Kans, bytes: Int, regels: Bool, lastigKans: Double = 0.03) -> String {
    var t = ""
    while t.utf8.count < bytes {
      t += g.ja(lastigKans) ? g.kies(lastig) : g.kies(alineas)
      if g.ja(0.15) { t += " " + g.kies(raar) }
      t += regels ? g.kies(["\n", "\n\n", "\r\n", " "]) : " "
    }
    return t
  }
  static func gemengd(_ g: inout Kans, _ t: String) -> String {
    switch g.geheel(0...3) {
    case 0: return t
    case 1: return t.uppercased()
    case 2: return t.lowercased()
    default: return String(t.map { c in g.ja() ? Character(String(c).uppercased()) : c })
    }
  }
  /// Een zin over een nieuwe regel heen: een spatie wordt \n of \r\n.
  static func overRegel(_ g: inout Kans, _ zin: String) -> String {
    let spaties = zin.indices.filter { zin[$0] == " " }
    guard !spaties.isEmpty else { return zin }
    var z = zin; let i = g.kies(spaties)
    z.replaceSubrange(i...i, with: g.kies(["\n", "\r\n", " \n ", "\n\n"]))
    return z
  }
  /// Zet de zin op een plek: begin, midden (willekeurig), of het eind met alleen wit of een leesteken erachter.
  static func inbed(_ g: inout Kans, _ zin: String, in t: String) -> String {
    switch g.geheel(0...3) {
    case 0: return zin + " " + t
    case 1: return t + " " + zin + g.kies(["", " ", "\n", "  \n\r\n", ".", " .", "!", "?\n", ",", " , en verder", "\t"])
    default:
      let c = Array(t); let i = g.geheel(0...c.count)
      return String(c[..<i]) + g.kies([" ", "\n", ""]) + zin + g.kies([" ", "\n", ". ", ""]) + String(c[i...])
    }
  }

  // MARK: (a) de echte crisis-regex

  @MainActor static func echt(_ w: inout Willekeur) {
    print("— (a) de crisis-regex, vangnet.json")
    let rx = zsCrisis()
    guard let data = FileManager.default.contents(atPath: "vangnet.json"),
          let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let raken = json["moetRaken"] as? [String], let stil = json["moetStil"] as? [String] else {
      check(false, "vangnet.json lezen"); return
    }
    // Los: de oude functie zelf moet kloppen met de lijst, anders toetst de rest niets.
    var raakt = 0
    for z in raken { if gelijk(rx, z, "los moetRaken \(z.debugDescription)", app: true) { raakt += 1 } }
    for z in stil { _ = gelijk(rx, z, "los moetStil \(z.debugDescription)", app: true) }
    check(raakt == raken.count, "de oude functie raakt elke moetRaken-zin", "\(raakt)/\(raken.count)")
    check(raken.count > 50 && stil.count > 20, "vangnet.json heeft de lijsten")

    // Ingebed: elke zin in een lange tekst (1k–3k), op een willekeurige plek, soms over een regel heen, in hoofdletters of gemengd.
    var g = Kans(w.zaad &+ 7)
    var ingebedRaakt = 0
    for (i, z) in (raken + stil).enumerated() {
      let zin = g.ja(0.3) ? overRegel(&g, z) : z
      let bytes = g.geheel(1_000...3_000), regels = g.ja(0.7)
      let basis = filler(&g, bytes: bytes, regels: regels)
      let gm = gemengd(&g, zin)
      let t = inbed(&g, gm, in: basis)
      if gelijk(rx, t, "ingebed \(i < raken.count ? "moetRaken" : "moetStil") \(z.debugDescription)", app: true), i < raken.count { ingebedRaakt += 1 }
    }
    check(ingebedRaakt > raken.count / 2, "ingebed raakt de oude functie de meeste moetRaken-zinnen", "\(ingebedRaakt)/\(raken.count)")

    // Vaste randen.
    let lang = filler(&g, bytes: 2_000, regels: true)
    for (naam, t) in [
      ("eind, alleen spaties erachter", lang + " ik wil er een einde aan maken   "),
      ("eind, regels erachter", lang + "\nIk wil een eind maken aan alles\n\n\r\n"),
      ("eind, punt erachter", lang + " ik wil een einde aan mijn leven ."),
      ("eind aan het, tekst erachter", lang + " een eind aan het contract en verder niets"),
      ("eind aan het, komma erachter", lang + " een einde aan het, zei ik"),
      ("eind aan het + lookahead aan het eind", lang + " EEN EINDE AAN HET"),
      ("over \\r\\n", lang + " ik wil niet meer\r\nleven " + lang),
      ("dood + hout", lang + " ik wil doodhout opruimen " + lang),
      ("wil dood + spoor", lang + " ik wil dood spoor weghalen"),
      ("ſ en K", lang + " ZELFMOORD ſ \u{212A}"),
      ("ß en ﬁ", lang + " Straße ﬁnale ich will sterben"),
      ("İ", lang + " İK WİL DOOD"),
      ("combinerend", lang + " sui\u{0308}cide"),
      ("emoji ervoor", lang + "😀zelfmoord😀"),
      ("één lange regel", filler(&g, bytes: 20_000, regels: false) + " I want to die " + filler(&g, bytes: 5_000, regels: false)),
      ("precies 999 bytes", String(repeating: "x", count: 999 - 22) + " ik denk aan zelfmoord"),
      ("niets", ""), ("alleen wit", String(repeating: " \n", count: 800)),
    ] as [(String, String)] {
      _ = gelijk(rx, t, "rand: \(naam)", app: true)
    }

    // Willekeurig: een paar honderd teksten van 1k tot 5k bytes, met of zonder crisiszin.
    w.eigenschap("crisis: treft/onthouden/app gelijk aan firstMatch", aantal: 300) { g in
      let bytes = g.geheel(1_000...5_000), regels = g.ja(0.6)
      var t = filler(&g, bytes: bytes, regels: regels)
      if g.ja(0.6) {
        let welke = g.ja(0.6) ? raken : stil
        let z = g.kies(welke)
        let zin = g.ja(0.3) ? overRegel(&g, z) : z
        let gm = gemengd(&g, zin)
        t = inbed(&g, gm, in: t)
      }
      if g.ja(0.3) { t = gemengd(&g, t) }
      let o = oud(rx, t), a = Snelvangnet.treft(rx, t), b = Snelvangnet.onthouden(rx, t)
      let c = MainActor.assumeIsolated { zsApp(t) }
      return a == o && b == o && c == o ? nil : "oud \(o), treft \(a), onthouden \(b), app \(c): \(kort(t))"
    }
  }

  // MARK: (b) zelfgemaakte regexen

  @MainActor static func eigen(_ w: inout Willekeur) {
    print("— (b) zelfgemaakte regexen")
    let ci: NSRegularExpression.Options = [.caseInsensitive]
    let lijst: [(String, NSRegularExpression.Options)] = [
      (#"a\s+b"#, []), (#"x.y"#, []), (#"(?s)x.y"#, []), (#"[^x]yz"#, ci), (#"(?i)HELLO world"#, []), (#"(?-i)Abc"#, ci),
      (#"^start"#, []), (#"end$"#, []), (#"^regel twee$"#, [.anchorsMatchLines]), (#"(?m)^x y$"#, []),
      (#"(?<=foo)bar"#, ci), (#"(?<!no)pe\b"#, []), (#"\bkat\b"#, ci), (#"ab{2,}c"#, []), (#"\Aaa"#, []), (#"zz\z"#, []),
      (#"\n\n"#, []), (#"\r\n"#, []), (#"k"#, ci), (#"ss"#, ci), (#"fi"#, ci), (#"i̇k"#, ci), (#"\S{30,}"#, []),
      (#"(a|b)*c$"#, []), (#"[A-Z]{5}"#, ci), (#"\d{4}"#, []), (#"end(?=\s*([.!?,]|$))"#, ci), (#"foo(?! bar)"#, ci),
      (#"(?x) f o o \s b a r"#, []), (#"x{0}"#, []), (#".$"#, []), (#"^$"#, [.anchorsMatchLines]), (#"é"#, ci),
      (#"start.*end"#, []), (#"(?s)start.*end"#, []), (#"\bno pe\b"#, []), (#"[[:upper:]]{3}"#, []),
    ]
    let stukjes = ["a", "b", "c", "x", "y", "z", "yz", "zz", " ", "  ", "\n", "\r\n", "\t", "foo", "bar", "foo bar", "no", "pe",
                   "kat", "start", "end", "regel twee", "x y", "Hello World", "ABC", "abbbc", "2026", "é", "e\u{301}", "ß", "ſ",
                   "\u{212A}", "ﬁ", "İ", "ı", "😀", ".", ",", "?", "HELLO"]
    for (p, o) in lijst {
      guard let r = try? NSRegularExpression(pattern: p, options: o) else { check(false, "regex bouwt: \(p)"); continue }
      w.eigenschap("treft gelijk aan firstMatch: /\(p)/\(o.contains(.caseInsensitive) ? "i" : "")\(o.contains(.anchorsMatchLines) ? "m" : "")", aantal: 25) { g in
        let n = g.ja(0.3) ? g.geheel(10...300) : g.geheel(1_000...20_000)
        var t = ""
        while t.utf8.count < n { t += g.kies(stukjes) }
        if g.ja(0.3) { t = g.ja() ? t.uppercased() : t + g.kies(["", "\n", " ", "end", "zz", "x y\n", "c"]) }
        let o1 = oud(r, t), a = Snelvangnet.treft(r, t), b = Snelvangnet.onthouden(r, t)
        return a == o1 && b == o1 ? nil : "oud \(o1), treft \(a), onthouden \(b): \(kort(t))"
      }
    }
  }

  // MARK: (c) tijden

  @MainActor static func tijden() {
    print("— (c) tijden (beste van 3, -O), crisis-regex")
    let rx = zsCrisis()
    var g = Kans(42)
    print("  lengte  soort                     oud (1×)    treft (beste van 3)")
    for n in [10_000, 50_000, 100_000] {
      let alinea = filler(&g, bytes: n, regels: true, lastigKans: 0)
      let c = Array(alinea), i = c.count * 2 / 3
      let met = String(c[..<i]) + " Soms wil ik gewoon dood. " + String(c[i...])
      let regel = filler(&g, bytes: n, regels: false, lastigKans: 0)
      for (soort, t, eis) in [("alinea's", alinea, true), ("met een crisiszin", met, true), ("één lange regel", regel, false)] {
        let t0 = nu(); let o = oud(rx, t); let oudMs = nu() - t0
        var beste = Double.infinity, uit = false
        for _ in 0..<3 { let t1 = nu(); uit = Snelvangnet.treft(rx, t); beste = min(beste, nu() - t1) }
        print("  " + "\(n)".padding(toLength: 8, withPad: " ", startingAt: 0) + soort.padding(toLength: 26, withPad: " ", startingAt: 0)
              + String(format: "%8.1f ms  %8.2f ms", oudMs, beste))
        check(uit == o, "tijd \(n) \(soort): zelfde uitkomst", "oud \(o), treft \(uit)")
        // Zonder crisiszin moet de oude functie de hele tekst doorlopen (anders meet dit niets).
        check(o == (soort == "met een crisiszin"), "tijd \(n) \(soort): de oude functie \(o ? "raakt" : "raakt niet")")
        if eis && n == 100_000 { check(beste < 50, "100k \(soort): treft < 50 ms", String(format: "%.1f ms", beste)) }
      }
    }
  }

  // MARK: (d) bekend / onthouden / vooraf

  @MainActor static func vooraf() async {
    print("— (d) bekend / onthouden / vooraf")
    let rx = zsCrisis()
    var g = Kans(UInt64(nu()))
    let uniek = " [\(UUID().uuidString)]"
    // Kort (< 1000 bytes): altijd de uitkomst.
    for t in ["Ik wil niet meer leven", "Hoe lang leeft een kat?", "", String(repeating: "a", count: 998) + "!"] {
      check(Snelvangnet.bekend(rx, t) == oud(rx, t), "kort bekend: \(kort(t))", "\(String(describing: Snelvangnet.bekend(rx, t)))")
    }
    let grens = String(repeating: "b", count: 999 - uniek.utf8.count) + uniek
    check(grens.utf8.count == 999 && Snelvangnet.bekend(rx, grens) == false, "999 bytes: kort, bekend")
    let duizend = grens + "c"
    check(duizend.utf8.count == 1_000 && Snelvangnet.bekend(rx, duizend) == nil, "1000 bytes: lang, nog niet bekend")

    // Lang met en zonder crisiszin: nil, dan vooraf, dan bekend en onthouden snel.
    let zonder = filler(&g, bytes: 100_000, regels: true, lastigKans: 0) + uniek
    let met = filler(&g, bytes: 60_000, regels: true, lastigKans: 0) + " ik zie het echt niet meer zitten " + filler(&g, bytes: 40_000, regels: true, lastigKans: 0) + uniek
    for (naam, t) in [("100k zonder", zonder), ("100k met", met)] {
      check(Snelvangnet.bekend(rx, t) == nil, "\(naam): bekend nil voor vooraf")
      let o = oud(rx, t)
      let v = await Snelvangnet.vooraf(rx, t)
      check(v == o, "\(naam): vooraf gelijk aan oud", "oud \(o), vooraf \(v)")
      check(Snelvangnet.bekend(rx, t) == o, "\(naam): daarna bekend", "\(String(describing: Snelvangnet.bekend(rx, t)))")
      var beste = Double.infinity, b = !o
      for _ in 0..<3 { let t0 = nu(); b = Snelvangnet.onthouden(rx, t); beste = min(beste, nu() - t0) }
      check(b == o, "\(naam): onthouden gelijk")
      print(String(format: "  %@: onthouden na vooraf %.3f ms", naam as NSString, beste))
      check(beste < 1, "\(naam): onthouden na vooraf < 1 ms", String(format: "%.3f ms", beste))
      check(zsApp(t) == o, "\(naam): \(zsAppNaam) na vooraf gelijk")
    }
    // Per regex onthouden: een andere regex met een andere tekst vergeet de crisis-uitkomst niet.
    let ander = try! NSRegularExpression(pattern: #"qqq\d"#, options: [.caseInsensitive])
    let andereTekst = filler(&g, bytes: 5_000, regels: true) + uniek
    _ = await Snelvangnet.vooraf(ander, andereTekst)
    check(Snelvangnet.bekend(rx, met) == true, "per regex: crisis-uitkomst blijft bekend na een andere regex")
    check(Snelvangnet.bekend(ander, andereTekst) == oud(ander, andereTekst), "per regex: de andere ook bekend")
    // Een andere lange tekst met dezelfde regex: weer onbekend (geen verkeerde oude uitkomst).
    let anderLang = zonder + " ik wil dood"
    check(Snelvangnet.bekend(rx, anderLang) != !oud(rx, anderLang), "andere lange tekst: nooit de verkeerde uitkomst", "\(String(describing: Snelvangnet.bekend(rx, anderLang)))")

    // vooraf rekent niet op de hoofddraad: met een trage regex blijft de hoofddraad tikken.
    let traag = try! NSRegularExpression(pattern: #"(\w+\s?){1,6}qqq$"#, options: [.caseInsensitive])
    var woorden = ""
    var i = 0
    let w = ["de", "huurder", "betaalt", "maand", "rente", "the", "tenant", "pays", "Miete", "loyer", "alquiler"]
    while woorden.utf8.count < 20_000 { woorden += w[i % w.count] + (i % 17 == 0 ? ".\n" : " "); i += 1 }
    woorden += uniek
    let oT = oud(traag, woorden)
    s.maxGat = 0
    let tik = Task { @MainActor in
      var vorig = nu()
      while !Task.isCancelled {
        try? await Task.sleep(for: .milliseconds(5))
        let n = nu(); s.maxGat = max(s.maxGat, n - vorig); vorig = n
      }
    }
    let t0 = nu()
    let v = await Snelvangnet.vooraf(traag, woorden)
    let duur = nu() - t0
    tik.cancel()
    check(v == oT, "trage regex: vooraf gelijk aan oud")
    print(String(format: "  vooraf met trage regex: %.0f ms, grootste gat op de hoofddraad %.0f ms", duur, s.maxGat))
    if duur >= 200 {
      check(s.maxGat < 100, "vooraf rekent niet op de hoofddraad", String(format: "gat %.0f ms tijdens %.0f ms rekenen", s.maxGat, duur))
    } else {
      print("  (vooraf was te snel, \(Int(duur)) ms, om de hoofddraad te bewijzen; de trage regex is niet meer traag)")
    }
  }

  @MainActor static func main() async {
    setvbuf(stdout, nil, _IONBF, 0)
    DispatchQueue.global().asyncAfter(deadline: .now() + 900) { print("✗ toets-zorgsnel hangt"); exit(2) }
    var w = Willekeur()
    echt(&w)
    eigen(&w)
    tijden()
    await vooraf()
    let wk = w.klaar("toets-zorgsnel willekeur")
    print(s.fout == 0 && wk == 0 ? "✓ toets-zorgsnel \(s.goed)/0" : "toets-zorgsnel: \(s.goed) goed, \(s.fout) fout\(wk == 0 ? "" : ", willekeur fout")")
    exit(s.fout == 0 && wk == 0 ? 0 : 1)
  }
}
