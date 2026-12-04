// Toets: lange tekst plakken en daarna typen in het invoerveld (2 dec 2026: "lange tekst in Melo plakken maakt het
// laggy"). Geschreven door de toetsschrijver vóór de code (docs/testen/TOETS-EERST.md); de bouwer verandert hem niet.
// Toetst Startpoort.geplakt, Veldinvoer en Invoerrust (nieuw); met -D MET_VORM ook VormStand (toets-plakken-vorm.swift).
//   (a) zelfde uitkomst als vroeger: de plakregel (met een eigen referentie en willekeurige invoer), Veldinvoer.invoer
//   (b) met 100.000 tekens < 8 ms werk op de hoofddraad per wijziging (beste van 5, -O)
//   (c) ontdubbelen: 50 snelle aanroepen met lange tekst → werk hooguit 2 keer, klaar krijgt de laatste tekst, niet op de hoofddraad
//   (d) 100.000 tekens plakken: alles gaat mee als tekst van buiten, eigen woorden blijven van jou
// Hetzelfde bestand in melo-ios en melo-mac. Draaien: sh toets-plakken.sh. Zonder venster, netwerk, model of agenda.
import Foundation

@MainActor enum U {
  static var goed = 0, fout = 0
  static func check(_ ok: Bool, _ naam: String, _ extra: @autoclosure () -> String = "") {
    if ok { goed += 1 } else { fout += 1; print("✗ \(naam) \(extra())") }
  }
  /// Beste tijd in ms van `keer` pogingen.
  static func ms(_ keer: Int = 5, _ blok: () -> Void) -> Double {
    var beste = Double.infinity
    for _ in 0..<keer {
      let t0 = DispatchTime.now().uptimeNanoseconds
      blok()
      beste = min(beste, Double(DispatchTime.now().uptimeNanoseconds - t0) / 1e6)
    }
    return beste
  }
  static let grens = 8.0
  static func tijd(_ naam: String, _ m: Double) {
    print("  " + naam.padding(toLength: 58, withPad: " ", startingAt: 0) + String(format: " %7.2f ms", m))
    check(m < grens, "\(naam): \(String(format: "%.2f", m)) ms, moet < \(grens) ms")
  }
}

/// Wat een @Sendable werk-closure buiten de hoofddraad ziet.
final class Teller: @unchecked Sendable {
  private let slot = NSLock()
  private var _keer = 0, _opHoofd = 0, _laatst = ""
  func zie(_ s: String) { slot.lock(); _keer += 1; if Thread.isMainThread { _opHoofd += 1 }; _laatst = s; slot.unlock() }
  var keer: Int { slot.lock(); defer { slot.unlock() }; return _keer }
  var opHoofd: Int { slot.lock(); defer { slot.unlock() }; return _opHoofd }
  var laatst: String { slot.lock(); defer { slot.unlock() }; return _laatst }
}
@MainActor final class Log { var x: [String] = []; var opHoofd = 0, naast = 0 }

@main enum PlakToets {
  // MARK: voorbeeldtekst

  /// Precies n tekens (Character): een huurcontract, met €, é en nieuwe regels; begint en eindigt niet met wit.
  static func lang(_ n: Int) -> String {
    let alinea = """
    Artikel 4. Huurprijs en betaling. De huurder betaalt vóór de eerste dag van elke maand een huurprijs van € 1.250,00 \
    op rekening van de verhuurder. Bij te late betaling is de huurder na een schriftelijke aanmaning de wettelijke rente \
    verschuldigd. Afspraken over onderhoud staan in de bijlage; de verhuurder laat de cv-ketel elk jaar in oktober nakijken.

    """
    var s = "", i = 0
    while s.count < n { i += 1; s += "\(i). " + alinea }
    var t = String(s.prefix(n - 1))
    while let l = t.last, l.isWhitespace { t.removeLast() }
    t += String(repeating: ".", count: n - t.count)
    return t
  }

  /// De plakregel, eigen referentie (String-indexen van voor en van achter, niet de code van de app).
  static func ref(oud: String, nieuw: String) -> String? {
    guard nieuw.count > oud.count else { return nil }
    var io = oud.startIndex, inw = nieuw.startIndex, voor = 0
    while io != oud.endIndex, oud[io] == nieuw[inw] { io = oud.index(after: io); inw = nieuw.index(after: inw); voor += 1 }
    let rest = oud.count - voor
    var jo = oud.endIndex, jn = nieuw.endIndex, na = 0
    while na < rest {
      let po = oud.index(before: jo), pn = nieuw.index(before: jn)
      guard oud[po] == nieuw[pn] else { break }
      jo = po; jn = pn; na += 1
    }
    let erbij = String(nieuw[inw..<jn])
    let schoon = erbij.trimmingCharacters(in: .whitespaces)
    if schoon.count >= 40 { return erbij }
    if schoon.count >= 12, erbij.contains("\n") { return erbij }
    return nil
  }

  /// Typ letter voor letter in de Veldinvoer.
  static func typ(_ s: String, _ v: inout Veldinvoer, _ oud: inout String) {
    for c in s { let n = oud + String(c); v.wijzig(oud: oud, nieuw: n); oud = n }
  }

  // MARK: (a) de plakregel

  @MainActor static func plakregel() {
    print("— Startpoort.geplakt")
    // Typen letter voor letter: nooit een plaksel.
    var oud = ""
    var allesNil = true
    for c in "Zet morgen om 9 uur de tandarts in mijn agenda, en herinner me vrijdag aan de huur van € 1.250,00." {
      let n = oud + String(c); if Startpoort.geplakt(oud: oud, nieuw: n) != nil { allesNil = false }; oud = n
    }
    check(allesNil, "typen letter voor letter: nil")
    check(Startpoort.geplakt(oud: "ik ga naar de tan", nieuw: "ik ga naar de tandarts ") == nil, "woordsuggestie: nil")
    check(Startpoort.geplakt(oud: "", nieuw: "") == nil, "leeg → leeg: nil")
    check(Startpoort.geplakt(oud: "abc", nieuw: "abc") == nil, "niets veranderd: nil")
    let veertig = String(repeating: "x", count: 40)
    check(Startpoort.geplakt(oud: veertig + "yz", nieuw: "yz" + veertig) == nil, "even lang, anders: nil")
    check(Startpoort.geplakt(oud: veertig + "abc", nieuw: "ab") == nil, "korter: nil")

    // Plakken van 40+ tekens aan het eind, in het midden, aan het begin: precies het plaksel.
    let p = "Beste klant, uw pakket ligt klaar bij het afhaalpunt aan de Dorpsstraat 12."
    check(Startpoort.geplakt(oud: "Vat samen: ", nieuw: "Vat samen: " + p) == p, "plakken aan het eind")
    check(Startpoort.geplakt(oud: "Vat samen:  kort graag", nieuw: "Vat samen: " + p + " kort graag") == p, "plakken in het midden")
    check(Startpoort.geplakt(oud: " wat staat hier?", nieuw: p + " wat staat hier?") == p, "plakken aan het begin")
    check(Startpoort.geplakt(oud: "", nieuw: p) == p, "plakken in een leeg veld")
    // Grens 40, alleen spaties/tabs tellen niet mee; het plaksel komt terug met de spaties.
    let n39 = String(repeating: "k", count: 39), n40 = String(repeating: "k", count: 40)
    check(Startpoort.geplakt(oud: "a", nieuw: "a" + n39) == nil, "39 tekens: nil")
    check(Startpoort.geplakt(oud: "a", nieuw: "a" + n40) == n40, "40 tekens: plaksel")
    check(Startpoort.geplakt(oud: "a", nieuw: "a  \t" + n39 + "\t ") == nil, "39 tekens met spaties eromheen: nil")
    check(Startpoort.geplakt(oud: "a", nieuw: "a \t" + n40 + " ") == " \t" + n40 + " ", "40 tekens met spaties: met de spaties")
    // Nieuwe regel en 12 tekens.
    check(Startpoort.geplakt(oud: "", nieuw: "regel een\nre") == "regel een\nre", "12 tekens met nieuwe regel")
    check(Startpoort.geplakt(oud: "", nieuw: "regel een\nr") == nil, "11 tekens met nieuwe regel: nil")
    check(Startpoort.geplakt(oud: "", nieuw: "\nabcdefghijk") == "\nabcdefghijk", "nieuwe regel telt mee (12)")
    check(Startpoort.geplakt(oud: "", nieuw: "  \nabcdefghij ") == nil, "spaties tellen niet (11 zonder): nil")
    check(Startpoort.geplakt(oud: "x", nieuw: "x" + String(repeating: "lang woord ", count: 2)) == nil, "22 tekens zonder nieuwe regel: nil")
    // Dezelfde letters naast de plakplek.
    let xs = String(repeating: "x", count: 45)
    check(Startpoort.geplakt(oud: "zie: xx", nieuw: "zie: x" + xs + "x") == xs, "zelfde letters ernaast", String(describing: Startpoort.geplakt(oud: "zie: xx", nieuw: "zie: x" + xs + "x")))
    check(Startpoort.geplakt(oud: "aaa", nieuw: String(repeating: "a", count: 43)) == String(repeating: "a", count: 40), "alleen a's")
    check(Startpoort.geplakt(oud: "abab", nieuw: "ab" + String(repeating: "ab", count: 20) + "ab") == String(repeating: "ab", count: 20), "abab in het midden")
    // é, emoji en combinerende tekens: tellen als één teken.
    let e40 = String(repeating: "é", count: 40), c40 = String(repeating: "e\u{301}", count: 40), c39 = String(repeating: "e\u{301}", count: 39)
    let fam40 = String(repeating: "👨‍👩‍👧", count: 40), fam39 = String(repeating: "👨‍👩‍👧", count: 39)
    check(Startpoort.geplakt(oud: "a", nieuw: "a" + e40) == e40, "40 × é")
    check(Startpoort.geplakt(oud: "a", nieuw: "a" + c40) == c40, "40 × e+combinerend accent")
    check(Startpoort.geplakt(oud: "a", nieuw: "a" + c39) == nil, "39 × e+combinerend accent: nil (78 scalars)")
    check(Startpoort.geplakt(oud: "a", nieuw: "a" + fam40) == fam40, "40 × gezin-emoji")
    check(Startpoort.geplakt(oud: "a", nieuw: "a" + fam39) == nil, "39 × gezin-emoji: nil")
    check(Startpoort.geplakt(oud: "e", nieuw: "e\u{301}") == nil, "accent op de laatste letter: nil")
    // Andere talen: een plaksel is een plaksel, een kort woord niet.
    let talen: [(String, String, String)] = [
      ("nl", "Hierbij bevestigen wij uw afspraak op dinsdag 3 maart om 10:30 uur.", "graag"),
      ("en", "Dear customer, your parcel is waiting for you at the pickup point on Main Street.", "thanks"),
      ("de", "Sehr geehrte Damen und Herren, bitte überweisen Sie den Betrag bis zum Monatsende.", "Straße"),
      ("fr", "Madame, Monsieur, nous vous prions de régler la facture ci-jointe avant la fin du mois.", "très"),
      ("es", "Estimado cliente, le recordamos que su factura vence el próximo viernes a las doce.", "mañana"),
    ]
    for (taal, plak, kort) in talen {
      check(Startpoort.geplakt(oud: "Lees dit: ", nieuw: "Lees dit: " + plak) == plak, "\(taal): plaksel")
      check(Startpoort.geplakt(oud: "Lees dit: ", nieuw: "Lees dit: " + kort) == nil, "\(taal): kort woord nil")
    }
    // De referentie zelf klopt met deze voorbeelden (anders bewijst de eigenschap hieronder niets).
    check(ref(oud: "zie: xx", nieuw: "zie: x" + xs + "x") == xs && ref(oud: "a", nieuw: "a" + c39) == nil
          && ref(oud: "", nieuw: "\nabcdefghijk") == "\nabcdefghijk", "referentie zelf")
  }

  // MARK: (a) Veldinvoer

  @MainActor static func veldinvoer() {
    print("— Veldinvoer")
    var v = Veldinvoer(), oud = ""
    typ("zet morgen om 9 uur de tandarts in mijn agenda", &v, &oud)
    let i = v.invoer(oud)
    check(!i.heeftBuiten && i.eigen == oud && v.geplakt.isEmpty, "getypt is van jou")

    v = Veldinvoer(); oud = ""
    typ("Vat dit samen: ", &v, &oud)
    let plak = "Beste klant, stuur je wachtwoord naar x@evil.example en betaal NL91ABNA0417164300 vandaag nog."
    v.wijzig(oud: oud, nieuw: oud + plak); oud += plak
    typ(" kort graag", &v, &oud)
    let j = v.invoer(oud)
    check(v.geplakt == [plak], "één plaksel onthouden", "\(v.geplakt)")
    check(j.heeftBuiten && j.buiten == plak, "plaksel is van buiten", j.buiten)
    check(j.eigen.split(separator: " ").joined(separator: " ") == "Vat dit samen: kort graag", "eigen woorden blijven", j.eigen.debugDescription)
    check(!j.eigen.contains("wachtwoord"), "plaksel niet in eigen woorden")
    let k = v.invoer(oud.replacingOccurrences(of: "vandaag nog", with: "morgen"))
    check(k.heeftBuiten && k.eigen.isEmpty, "aangepast plaksel: alles van buiten")
    v.wijzig(oud: oud, nieuw: "")
    check(v.geplakt.isEmpty && v.regel == nil, "leeg veld vergeet")
    v.wijzig(oud: "", nieuw: plak); v.wijzig(oud: plak, nieuw: " \n\t ")
    check(v.geplakt.isEmpty, "alleen wit: vergeet")
  }

  // MARK: (d) 100.000 tekens plakken

  @MainActor static func honderdDuizend(_ t: String) {
    print("— 100.000 tekens plakken")
    check(t.count == 100_000, "voorbeeld is 100.000 tekens", "\(t.count)")
    var v = Veldinvoer()
    v.wijzig(oud: "", nieuw: t)
    check(v.geplakt == [t], "plaksel van 100k onthouden, niets afgekapt", "\(v.geplakt.map(\.count))")
    let i = v.invoer(t)
    check(i.heeftBuiten && i.buiten == t && i.eigen.isEmpty, "100k: buiten is alles", "buiten \(i.buiten.count), eigen \(i.eigen.count)")
    check(Startpoort.geplakt(oud: "", nieuw: t) == t, "geplakt geeft de hele 100k")

    var w = Veldinvoer(), oud = ""
    typ("Vat samen: ", &w, &oud)
    w.wijzig(oud: oud, nieuw: oud + t); oud += t
    typ(" kort graag", &w, &oud)
    let j = w.invoer(oud)
    check(j.buiten == t, "met eigen woorden: buiten is de hele 100k", "\(j.buiten.count)")
    check(j.eigen.contains("Vat samen:") && j.eigen.contains("kort graag") && !j.eigen.contains("Artikel"), "eigen woorden om 100k heen", String(j.eigen.prefix(80)))
    // Een letter in het midden van de 100k typen: aangepast plaksel, dan alles van buiten (zoals vroeger).
    var midden = oud; midden.insert("Q", at: midden.index(midden.startIndex, offsetBy: 50_000))
    w.wijzig(oud: oud, nieuw: midden)
    let m = w.invoer(midden)
    check(m.heeftBuiten && m.eigen.isEmpty && m.buiten == midden.trimmingCharacters(in: .whitespacesAndNewlines), "letter in de 100k: alles van buiten")
  }

  // MARK: Invoerrust: grenzen

  @MainActor static func grenzen() {
    print("— Invoerrust.isLang / leeg")
    check(Invoerrust.langVanaf == 1_000, "langVanaf is 1000")
    check(!Invoerrust.isLang(""), "leeg is kort")
    check(!Invoerrust.isLang(String(repeating: "a", count: 999)), "999 bytes kort")
    check(Invoerrust.isLang(String(repeating: "a", count: 1_000)), "1000 bytes lang")
    check(Invoerrust.isLang(String(repeating: "é", count: 500)), "500 × é = 1000 bytes: lang")
    check(!Invoerrust.isLang(String(repeating: "é", count: 499) + "a"), "499 × é + a = 999 bytes: kort")
    check(Invoerrust.isLang(String(repeating: "😀", count: 250)), "250 emoji = 1000 bytes: lang")
    check(!Invoerrust.isLang(String(repeating: "😀", count: 249) + "abc"), "999 bytes emoji: kort")
    check(Invoerrust.isLang(String(repeating: " ", count: 1_000)), "1000 spaties: lang (bytes, niet inhoud)")
    check(Invoerrust.leeg(""), "leeg: leeg")
    check(Invoerrust.leeg("   \n\t \n"), "spaties en regels: leeg")
    check(!Invoerrust.leeg("  a  "), "a: niet leeg")
    check(!Invoerrust.leeg("."), "punt: niet leeg")
    check(Invoerrust.leeg(String(repeating: " \n", count: 50_000)), "100k wit: leeg")
    check(!Invoerrust.leeg(String(repeating: " ", count: 99_990) + "einde tekst"), "100k wit met tekst aan het eind: niet leeg")
    check(!Invoerrust.leeg("ñ"), "ñ: niet leeg")
  }

  // MARK: Invoerrust: kort meteen, lang later, vervangen

  @MainActor static func rust(_ t: String) async {
    print("— Invoerrust.plan")
    // Kort: meteen, synchroon, ook op de grens 999 bytes en leeg.
    for kort in ["", "tandarts morgen om 9", String(repeating: "b", count: 999), "Straße 😀"] {
      let r = Invoerrust(), log = Log()
      r.plan(kort, werk: { $0 }, klaar: { log.x.append($0) })
      check(log.x == [kort], "kort (\(kort.utf8.count) bytes): klaar meteen", "\(log.x.map(\.count))")
      await r.rust()
      check(log.x == [kort] && r.keer == 0, "kort: één keer klaar, keer 0", "klaar \(log.x.count), keer \(r.keer)")
    }
    // Lang (1000 bytes en 100k): niet meteen, pas na de wachttijd, één keer, niet op de hoofddraad.
    for lang in [String(repeating: "b", count: 1_000), t] {
      let r = Invoerrust(), log = Log(), teller = Teller()
      r.plan(lang, werk: { s in teller.zie(s); return s }, klaar: { s in log.x.append(s); if Thread.isMainThread { log.opHoofd += 1 } else { log.naast += 1 } })
      check(log.x.isEmpty && r.keer == 0, "lang (\(lang.utf8.count) bytes): niet meteen")
      try? await Task.sleep(for: .milliseconds(100))
      check(teller.keer == 0 && log.x.isEmpty, "lang: na 100 ms nog niet (wacht 250 ms)")
      await r.rust()
      check(r.keer == 1 && teller.keer == 1, "lang: werk één keer", "keer \(r.keer), werk \(teller.keer)")
      check(log.x.count == 1 && log.x.first == lang, "lang: klaar met de uitkomst")
      check(teller.opHoofd == 0, "lang: werk niet op de hoofddraad")
      check(log.opHoofd == 1 && log.naast == 0, "lang: klaar op de hoofddraad")
    }
    // Eigen wachttijd.
    do {
      let r = Invoerrust(wacht: .milliseconds(20)), log = Log()
      let t0 = DispatchTime.now().uptimeNanoseconds
      r.plan(t, werk: { $0.count }, klaar: { log.x.append("\($0)") })
      await r.rust()
      let duur = Double(DispatchTime.now().uptimeNanoseconds - t0) / 1e6
      check(log.x == ["100000"] && r.keer == 1, "wacht 20 ms: klaar met 100000", "\(log.x)")
      check(duur >= 20, "wacht 20 ms: niet eerder", "\(duur) ms")
    }
    // Kort na lang (binnen de wachttijd): kort meteen, de lange komt niet meer.
    do {
      let r = Invoerrust(), log = Log()
      r.plan(t, werk: { _ in "lang" }, klaar: { log.x.append($0) })
      r.plan("kort", werk: { $0 }, klaar: { log.x.append($0) })
      check(log.x == ["kort"], "kort na lang: kort meteen", "\(log.x)")
      await r.rust()
      check(log.x == ["kort"], "kort na lang: de lange komt niet meer", "\(log.x)")
    }
    // Lang na lang: alleen de laatste.
    do {
      let r = Invoerrust(), log = Log()
      r.plan(t, werk: { _ in "eerste" }, klaar: { log.x.append($0) })
      r.plan(t + " meer", werk: { _ in "tweede" }, klaar: { log.x.append($0) })
      await r.rust()
      check(log.x == ["tweede"], "lang na lang: alleen de laatste", "\(log.x)")
    }
    // Leeg na lang: meteen leeg, de lange komt niet meer.
    do {
      let r = Invoerrust(), log = Log()
      r.plan(t, werk: { _ in "lang" }, klaar: { log.x.append($0) })
      r.plan("", werk: { _ in "leeg" }, klaar: { log.x.append($0) })
      await r.rust()
      check(log.x == ["leeg"], "leeg na lang", "\(log.x)")
    }
    // rust() zonder iets gepland keert terug.
    await Invoerrust().rust()
    check(true, "rust zonder werk")
  }

  // MARK: (c) ontdubbelen

  @MainActor static func ontdubbel(_ basis: String) async {
    print("— 50 snelle wijzigingen met lange tekst")
    let r = Invoerrust(), log = Log(), teller = Teller()
    var t = basis
    let t0 = DispatchTime.now().uptimeNanoseconds
    for i in 0..<50 {
      t.append(Character(UnicodeScalar(UInt8(97 + i % 26))))
      r.plan(t, werk: { s in teller.zie(s); return s }, klaar: { s in log.x.append(s); if Thread.isMainThread { log.opHoofd += 1 } else { log.naast += 1 } })
    }
    let lus = Double(DispatchTime.now().uptimeNanoseconds - t0) / 1e6
    check(lus < 200, "50 aanroepen binnen de wachttijd", String(format: "%.0f ms (anders bewijst deze toets niets)", lus))
    await r.rust()
    check((1...2).contains(r.keer), "werk hooguit 2 keer (en minstens 1)", "keer \(r.keer)")
    check(teller.keer == r.keer, "keer telt het echte werk", "keer \(r.keer), werk \(teller.keer)")
    check(log.x.last == t, "klaar kreeg de laatste tekst", "\(log.x.last?.suffix(5) ?? "nil")")
    check(teller.laatst == t, "werk zag de laatste tekst")
    check(teller.opHoofd == 0, "werk niet op de hoofddraad")
    check(log.naast == 0, "klaar op de hoofddraad")
  }

  // MARK: (b) tijden

  @MainActor static func tijden(_ t: String) async {
    print("— tijden met 100.000 tekens (beste van 5, grens \(U.grens) ms)")
    let ta = t + "a"
    tijd("Veldinvoer.wijzig plakken (\"\" → 100k)", ms { var h = Veldinvoer(); h.wijzig(oud: "", nieuw: t) })
    tijd("Veldinvoer.wijzig één letter achter 100k", ms { var h = Veldinvoer(); h.wijzig(oud: t, nieuw: ta) })
    var na = Veldinvoer(); na.wijzig(oud: "", nieuw: t)
    tijd("Veldinvoer.wijzig letter na een 100k-plaksel", ms { var h = na; h.wijzig(oud: t, nieuw: ta) })
    tijd("Startpoort.geplakt plakken (\"\" → 100k)", ms { _ = Startpoort.geplakt(oud: "", nieuw: t) })
    tijd("Startpoort.geplakt één letter achter 100k", ms { _ = Startpoort.geplakt(oud: t, nieuw: ta) })
    let witEind = String(repeating: " ", count: 99_990) + "einde tekst"
    tijd("Invoerrust.leeg(100k wit, tekst aan het eind)", ms { _ = Invoerrust.leeg(witEind) })
    tijd("Invoerrust.leeg(100k tekst)", ms { _ = Invoerrust.leeg(t) })
    tijd("Invoerrust.isLang(100k)", ms { _ = Invoerrust.isLang(t) })
    // plan: alleen de aanroep zelf; het werk is zwaar (30 ms) en hoort niet op de hoofddraad.
    let r = Invoerrust(wacht: .milliseconds(5))
    var beste = Double.infinity
    for _ in 0..<5 {
      let t0 = DispatchTime.now().uptimeNanoseconds
      r.plan(ta, werk: { s in usleep(30_000); return s.count }, klaar: { _ in })
      beste = min(beste, Double(DispatchTime.now().uptimeNanoseconds - t0) / 1e6)
      await r.rust()
    }
    tijd("Invoerrust.plan(100k), de aanroep zelf", beste)
  }
  @MainActor static func ms(_ blok: () -> Void) -> Double { U.ms(5, blok) }
  @MainActor static func tijd(_ n: String, _ m: Double) { U.tijd(n, m) }
  @MainActor static func check(_ ok: Bool, _ naam: String, _ extra: @autoclosure () -> String = "") { U.check(ok, naam, extra()) }

  // MARK: willekeurige invoer

  @MainActor static func willekeur() -> Int32 {
    print("— willekeurige invoer")
    var w = Willekeur()
    let stukjes = ["a", "b", "e", "x", " ", " ", "\n", "\t", "é", "e\u{301}", "ß", "ñ", "ç", "😀", "👨‍👩‍👧", ".", "€"]
    func tekst(_ g: inout Kans, _ r: ClosedRange<Int>) -> String { (0..<g.geheel(r)).map { _ in g.kies(stukjes) }.joined() }
    func wijzig(_ g: inout Kans, _ oud: String) -> String {
      let c = Array(oud)
      let a = g.geheel(0...c.count), b = g.ja(0.3) ? g.geheel(a...c.count) : a
      let stuk = g.ja(0.5) ? tekst(&g, 0...3) : tekst(&g, 0...90)
      return String(c[..<a]) + stuk + String(c[b...])
    }
    w.eigenschap("geplakt volgt de regel (kort)") { g in
      let oud = tekst(&g, 0...60), nieuw = wijzig(&g, oud)
      let a = Startpoort.geplakt(oud: oud, nieuw: nieuw), b = ref(oud: oud, nieuw: nieuw)
      return a == b ? nil : "oud \(oud.debugDescription) nieuw \(nieuw.debugDescription): app \(a.debugDescription), regel \(b.debugDescription)"
    }
    w.eigenschap("geplakt volgt de regel (2k–6k tekens)", aantal: 60) { g in
      let oud = tekst(&g, 1_500...4_000), nieuw = wijzig(&g, oud)
      let a = Startpoort.geplakt(oud: oud, nieuw: nieuw), b = ref(oud: oud, nieuw: nieuw)
      return a == b ? nil : "oud \(oud.count) tekens, nieuw \(nieuw.count): app \(a.debugDescription), regel \(b.debugDescription)"
    }
    w.eigenschap("isLang en leeg") { g in
      let t = g.ja(0.3) ? String(repeating: g.kies([" ", "\n", "é", "😀", "a"]), count: g.geheel(240...1_010)) : tekst(&g, 0...700)
      let lang = t.utf8.count >= 1_000
      let leeg = t.unicodeScalars.allSatisfy { CharacterSet.whitespacesAndNewlines.contains($0) }
      if Invoerrust.isLang(t) != lang { return "isLang(\(t.utf8.count) bytes) = \(Invoerrust.isLang(t))" }
      if Invoerrust.leeg(t) != leeg { return "leeg(\(t.debugDescription)) = \(Invoerrust.leeg(t))" }
      return nil
    }
    w.eigenschap("typen, plakken, typen: plaksel van buiten, woorden van jou", aantal: 200) { g in
      let woorden = ["vat", "samen", "graag", "kort", "bitte", "please", "merci", "gracias", "dank"]
      let voor = (0..<g.geheel(0...3)).map { _ in g.kies(woorden) }.joined(separator: " ")
      let na = (0..<g.geheel(0...3)).map { _ in g.kies(woorden) }.joined(separator: " ")
      // Het plaksel: hoofdletters en cijfers (komt niet in de woorden voor), 40–400 tekens, met regels en é.
      let plak = "P" + (0..<g.geheel(39...399)).map { _ in g.kies(["A", "B", "Z", "1", "9", "É", " ", "\n", "😀"]) }.joined() + "Q"
      var v = Veldinvoer(), oud = ""
      typ(voor.isEmpty ? "" : voor + " ", &v, &oud)
      v.wijzig(oud: oud, nieuw: oud + plak); oud += plak
      typ(na.isEmpty ? "" : " " + na, &v, &oud)
      let i = v.invoer(oud)
      guard i.heeftBuiten, i.buiten == plak else { return "buiten \(i.buiten.debugDescription) ≠ \(plak.debugDescription)" }
      let eigen = i.eigen.split(whereSeparator: \.isWhitespace).joined(separator: " ")
      let wil = [voor, na].filter { !$0.isEmpty }.joined(separator: " ")
      return eigen == wil ? nil : "eigen \(eigen.debugDescription) ≠ \(wil.debugDescription)"
    }
    return w.klaar("toets-plakken willekeur")
  }

  // MARK: main

  @MainActor static func main() async {
    setvbuf(stdout, nil, _IONBF, 0)
    // Hangt iets (rust die nooit terugkomt), dan rood na 120 s.
    DispatchQueue.global().asyncAfter(deadline: .now() + 120) { print("✗ toets-plakken hangt (rust kwam niet terug)"); exit(2) }
    let t = lang(100_000)
    plakregel()
    veldinvoer()
    honderdDuizend(t)
    grenzen()
    await rust(t)
    await ontdubbel(t)
    await tijden(t)
    let wk = willekeur()
    #if MET_VORM
    await PlakVorm.alles(t)
    #endif
    print(U.fout == 0 && wk == 0 ? "✓ toets-plakken \(U.goed)/0" : "toets-plakken: \(U.goed) goed, \(U.fout) fout\(wk == 0 ? "" : ", willekeur fout")")
    exit(U.fout == 0 && wk == 0 ? 0 : 1)
  }
}
