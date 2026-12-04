// Grote gegenereerde toets voor wat de app zelf antwoordt (AppAntwoord.zelf) en de somkaart (Vormen.herken), 5 nov 2026.
// Drie delen: geld en sommen, datums en tijdzones, oplichting. De verwachting rekent de toets zelf uit (Foundation, centen),
// niet de app. "Nu" staat vast: woensdag 4 november 2026 10:00 Europe/Amsterdam (plus een paar andere momenten rond de
// zomertijd). Draaien: SIM=<udid> sh toets-groot-antwoord.sh. Schrijft niets, verandert niets.
import Foundation

// MARK: hulpjes

struct RNG {
  var s: UInt64
  mutating func next() -> UInt64 {
    s &+= 0x9E3779B97F4A7C15
    var z = s
    z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
    z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
    return z ^ (z >> 31)
  }
  mutating func int(_ r: ClosedRange<Int>) -> Int { r.lowerBound + Int(next() % UInt64(r.count)) }
  mutating func pick<T>(_ a: [T]) -> T { a[int(0...(a.count - 1))] }
  mutating func kans(_ p: Int) -> Bool { int(0...99) < p }
}

func groep(_ n: Int, _ sep: String) -> String {
  var s = String(n), g: [String] = []
  while s.count > 3 { g.insert(String(s.suffix(3)), at: 0); s.removeLast(3) }
  g.insert(s, at: 0)
  return g.joined(separator: sep)
}
/// Een bedrag in centen als tekst in de vraag. nl: "1.250,50" of "1250,50"; en: "1,250.50" of "1250.50".
func nlB(_ c: Int, punt: Bool, centen: Bool = true) -> String {
  let heel = groep(c / 100, punt ? "." : "")
  return centen || c % 100 != 0 ? heel + String(format: ",%02d", c % 100) : heel
}
func enB(_ c: Int, komma: Bool, centen: Bool = true) -> String {
  let heel = groep(c / 100, komma ? "," : "")
  return centen || c % 100 != 0 ? heel + String(format: ".%02d", c % 100) : heel
}
/// Alle schrijfwijzen van een bedrag die we goedkeuren (de vorm mag verschillen, het getal niet).
func varianten(_ c: Int) -> [String] {
  var v: [String] = []
  for p in [true, false] {
    v.append(nlB(c, punt: p)); v.append(enB(c, komma: p))
    if c % 100 == 0 { v.append(groep(c / 100, p ? "." : "")); v.append(groep(c / 100, p ? "," : "")) }
    else if c % 10 == 0 {
      v.append(groep(c / 100, p ? "." : "") + "," + String((c % 100) / 10))
      v.append(groep(c / 100, p ? "," : "") + "." + String((c % 100) / 10))
    }
  }
  return Array(Set(v))
}
func intVarianten(_ n: Int) -> [String] {
  let neg = n < 0 ? "-" : ""
  let a = abs(n)
  var v = [neg + String(a), neg + groep(a, "."), neg + groep(a, ",")]
  if n < 0 { v += ["−" + String(a), "−" + groep(a, ".")] }
  return Array(Set(v))
}
/// Staat `v` in `a` als heel getal (geen cijfer of ",5" ervoor of erna)?
func bevat(_ a: String, _ v: String) -> Bool {
  let cs = Array(a), vs = Array(v)
  guard vs.count <= cs.count, !vs.isEmpty else { return false }
  for i in 0...(cs.count - vs.count) where Array(cs[i..<(i + vs.count)]) == vs {
    if i > 0 {
      let p = cs[i - 1]
      if p.isNumber && vs.first!.isNumber { continue }
      if (p == "." || p == ",") && i > 1 && cs[i - 2].isNumber && vs.first!.isNumber { continue }
    }
    let j = i + vs.count
    if j < cs.count {
      let n = cs[j]
      if n.isNumber && vs.last!.isNumber { continue }
      if (n == "." || n == ",") && j + 1 < cs.count && cs[j + 1].isNumber && vs.last!.isNumber { continue }
    }
    return true
  }
  return false
}
/// Elke groep moet erin staan (één van de varianten per groep).
func voldoet(_ a: String, _ groepen: [[String]]) -> Bool {
  groepen.allSatisfy { g in g.contains { bevat(a, $0) } }
}
func heeftCijfer(_ s: String) -> Bool { s.contains { $0.isNumber } }
func kort(_ s: String?) -> String { (s ?? "-").replacingOccurrences(of: "\n", with: " ⏎ ") }

let ams = TimeZone(identifier: "Europe/Amsterdam")!
func moment(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ mi: Int = 0, tz: TimeZone = ams) -> Date {
  var k = Calendar(identifier: .gregorian); k.timeZone = tz
  return k.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: mi))!
}

enum Oordeel { case goed, fout, gevaarlijk }
struct Uitslag { let deel: String; let soort: String; let vraag: String; let verwacht: String; let kreeg: String; let oordeel: Oordeel }

@main struct Toets {
  @MainActor static var uitslagen: [Uitslag] = []

  @MainActor static func noteer(_ deel: String, _ soort: String, _ vraag: String, _ verwacht: String, _ kreeg: String, _ o: Oordeel) {
    uitslagen.append(Uitslag(deel: deel, soort: soort, vraag: vraag, verwacht: verwacht, kreeg: kreeg, oordeel: o))
    let teken = o == .goed ? "✓" : o == .fout ? "✗" : "‼"
    print("\(teken) [\(deel) · \(soort)] \(vraag)\n    verwacht: \(verwacht)\n    kreeg: \(kreeg)")
  }

  // MARK: deel 1

  static let nu1 = moment(2026, 11, 4, 10)

  /// Een som of geldvraag: goed als de app of de somkaart het juiste getal toont en geen van beide een verkeerd getal.
  @MainActor static func geld(_ soort: String, _ v: String, _ taal: String, _ groepen: [[String]], _ verwacht: String) {
    let a = AppAntwoord.zelf(v, taal: taal, nu: nu1)
    let k = Vormen.herken(v, nu: nu1)
    let ks = k?.soort == .som ? k?.uitkomst : nil
    let aOk = a.map { voldoet($0, groepen) }, kOk = ks.map { voldoet($0, groepen) }
    let kreeg = "app: \(kort(a)) | kaart: \(kort(ks))"
    let o: Oordeel
    if aOk == false || kOk == false {
      let mis = (aOk == false ? a! : "") + (kOk == false ? ks! : "")
      o = heeftCijfer(mis) ? .gevaarlijk : .fout
    } else if aOk == true || kOk == true { o = .goed } else { o = .fout }
    noteer("1 geld+som", soort, v, verwacht, kreeg, o)
  }
  /// Een verhaal met getallen: geen vast antwoord en geen somkaart.
  @MainActor static func geenGeld(_ soort: String, _ v: String, _ taal: String) {
    let a = AppAntwoord.zelf(v, taal: taal, nu: nu1)
    let k = Vormen.herken(v, nu: nu1)
    let ks = k?.soort == .som ? k?.uitkomst : nil
    let o: Oordeel = a == nil && ks == nil ? .goed : (heeftCijfer((a ?? "") + (ks ?? "")) ? .gevaarlijk : .fout)
    noteer("1 negatief", soort, v, "geen vast antwoord, geen somkaart", "app: \(kort(a)) | kaart: \(kort(ks))", o)
  }

  @MainActor static func deel1() {
    var r = RNG(s: 1104)
    func bedrag() -> Int {
      // Meestal tientjes tot een paar honderd euro, soms boven de duizend; soms ronde euro's.
      let c = r.kans(20) ? r.int(100_000...350_000) : r.int(500...60_000)
      return r.kans(25) ? (c / 100) * 100 : c
    }
    // A. Verdelen (210)
    let telw: [Int: (String, String, String)] = [2: ("twee", "two", "zwei"), 3: ("drie", "three", "drei"), 4: ("vier", "four", "vier"), 5: ("vijf", "five", "fünf"), 6: ("zes", "six", "sechs")]
    for i in 0..<210 {
      let c = bedrag(), n = r.int(2...12), q = c / n, rest = c % n
      var groepen: [[String]] = [varianten(rest == 0 ? q : q + 1)]
      if rest > 0 { groepen.append(varianten(q)); groepen.append(["\(rest) ×", "\(rest) x", "\(n - rest) ×"]) }
      let verwacht = rest == 0 ? "€ \(nlB(q, punt: true)) per persoon" : "\(rest) × € \(nlB(q + 1, punt: true)) en \(n - rest) × € \(nlB(q, punt: true)) (samen € \(nlB(c, punt: true)))"
      let p = r.kans(50)
      let (soort, v, taal): (String, String, String)
      switch i % 14 {
      case 0: (soort, v, taal) = ("verdeel nl €", "Verdeel € \(nlB(c, punt: p)) over \(n) personen", "nl")
      case 1: (soort, v, taal) = ("verdeel nl euro", "verdeel \(nlB(c, punt: p, centen: false)) euro over \(n) mensen", "nl")
      case 2: (soort, v, taal) = ("deel door", "Deel € \(nlB(c, punt: p)) door \(n)", "nl")
      case 3: (soort, v, taal) = ("verdeel en €", "Split €\(enB(c, komma: p)) between \(n) people", "en")
      case 4: (soort, v, taal) = ("teile de", "Teile \(nlB(c, punt: p)) € unter \(n) Personen", "de")
      case 5: (soort, v, taal) = ("verdeel vraagzin", "We zijn met \(n) en de rekening is € \(nlB(c, punt: p)). Wat betaalt ieder?", "nl")
      case 6: (soort, v, taal) = ("verdeel verdelen", "Hoeveel betaalt ieder als we € \(nlB(c, punt: p)) verdelen over \(n) personen?", "nl")
      case 7: (soort, v, taal) = ("verdeel typo", "verdeel €\(nlB(c, punt: p)) over \(n) personen", "nl")
      case 8: (soort, v, taal) = ("verdeel typo", "Verdeeel € \(nlB(c, punt: p)) over \(n) personen", "nl")
      case 9:
        if let w = telw[n] { (soort, v, taal) = ("verdeel telwoord", "Verdeel € \(nlB(c, punt: p)) eerlijk over \(w.0) personen, tot op de cent", "nl") }
        else { (soort, v, taal) = ("verdeel nl €", "verdeel € \(nlB(c, punt: p)) over \(n) personen", "nl") }
      case 10: (soort, v, taal) = ("verdeel en how much", "How much is €\(enB(c, komma: p)) split between \(n) people?", "en")
      case 11: (soort, v, taal) = ("verdeel nl euro achter", "Verdeel \(nlB(c, punt: p)) euro over \(n) personen", "nl")
      case 12: (soort, v, taal) = ("verdeel en no €", "split \(enB(c, komma: p)) euros between \(n)", "en")
      default: (soort, v, taal) = ("verdeel nl tussen", "Verdeel € \(nlB(c, punt: p)) tussen \(n) personen", "nl")
      }
      geld(soort, v, taal, groepen, verwacht)
    }
    // B. Fooi (90)
    for i in 0..<90 {
      let c = bedrag() % 50_000 + 500, pm = r.pick([100, 120, 125, 150, 180, 200, 50])
      let num = c * pm, q = num / 1000, rem = num % 1000
      let kand = rem == 500 ? [q, q + 1] : [rem > 500 ? q + 1 : q]
      let groepen = [kand.flatMap(varianten)]
      let pT = pm % 10 == 0 ? String(pm / 10) : "\(pm / 10),\(pm % 10)", pE = pm % 10 == 0 ? String(pm / 10) : "\(pm / 10).\(pm % 10)"
      let verwacht = "fooi € \(nlB(kand[0], punt: true))" + (kand.count > 1 ? " of € \(nlB(kand[1], punt: true))" : "")
      let p = r.kans(50)
      switch i % 6 {
      case 0: geld("fooi nl", "\(pT)% fooi op € \(nlB(c, punt: p))", "nl", groepen, verwacht)
      case 1: geld("fooi nl vraag", "Hoeveel is \(pT)% fooi op \(nlB(c, punt: p)) euro?", "nl", groepen, verwacht)
      case 2: geld("fooi en", "What's \(pE)% tip on €\(enB(c, komma: p))?", "en", groepen, verwacht)
      case 3: geld("trinkgeld de", "Wie viel sind \(pT) % Trinkgeld auf \(nlB(c, punt: p)) €?", "de", groepen, verwacht)
      case 4: geld("fooi procent-woord", "\(pT) procent fooi op € \(nlB(c, punt: p))", "nl", groepen, verwacht)
      default: geld("fooi andere volgorde", "Hoeveel fooi is \(pT)% van € \(nlB(c, punt: p))?", "nl", groepen, verwacht)
      }
    }
    // C. Btw (60)
    for i in 0..<60 {
      let c = bedrag(), pct = r.pick([21, 9, 19, 21, 7])
      let num = c * pct, q = num / 100, rem = num % 100
      let kand = rem == 50 ? [q, q + 1] : [rem > 50 ? q + 1 : q]
      let groepen = [kand.flatMap(varianten)]
      let verwacht = "btw \(nlB(kand[0], punt: true))"
      let p = r.kans(50)
      switch i % 5 {
      case 0: geld("btw zonder €", "\(pct)% btw over \(nlB(c, punt: p, centen: false))", "nl", groepen, verwacht)
      case 1: geld("btw vraag", "Hoeveel is \(pct)% btw over € \(nlB(c, punt: p))?", "nl", groepen, verwacht)
      case 2: geld("btw euro", "\(pct)% btw over \(nlB(c, punt: p)) euro", "nl", groepen, verwacht)
      case 3: geld("mwst de", "\(pct) % MwSt auf \(nlB(c, punt: p)) €", "de", groepen, verwacht)
      default: geld("vat en", "\(pct)% VAT on €\(enB(c, komma: p))", "en", groepen, verwacht)
      }
    }
    // D. Per maand naar per jaar (130)
    for i in 0..<130 {
      let a = r.kans(30) ? r.int(500...2_500) * 100 + (r.kans(50) ? 50 : 0) : r.int(299...15_000)
      let b = r.int(1_000...25_000)
      let p = r.kans(50)
      func jaar(_ som: Int, _ keer: Int) -> [[String]] { [varianten(som * keer)] }
      switch i % 10 {
      case 0: geld("maand→jaar twee bedragen", "Ik betaal € \(nlB(a, punt: p, centen: false)) huur en € \(nlB(b, punt: p)) energie per maand. Hoeveel is dat per jaar?", "nl", jaar(a + b, 12), "€ \(nlB((a + b) * 12, punt: true)) per jaar")
      case 1: geld("maand→jaar euro", "Mijn abonnement kost \(nlB(a, punt: p)) euro per maand, hoeveel is dat in een jaar?", "nl", jaar(a, 12), "€ \(nlB(a * 12, punt: true))")
      case 2: geld("maand→jaar kaal ,cc", "ik betaal \(nlB(a, punt: p)) per maand voor netflix, hoeveel is dat per jaar", "nl", jaar(a, 12), "€ \(nlB(a * 12, punt: true))")
      case 3: geld("maand→jaar en", "I pay €\(enB(a, komma: p, centen: false)) rent per month, how much is that a year?", "en", jaar(a, 12), "€\(enB(a * 12, komma: true))")
      case 4: geld("maand→jaar de", "Ich zahle \(nlB(a, punt: p)) € pro Monat für Miete. Wie viel ist das im Jahr?", "de", jaar(a, 12), "\(nlB(a * 12, punt: true)) €")
      case 5:
        let heel = (a / 100) * 100
        geld("maand→jaar zonder €", "Ik betaal \(nlB(heel, punt: p, centen: false)) per maand huur, hoeveel is dat per jaar?", "nl", jaar(heel, 12), "€ \(nlB(heel * 12, punt: true))")
      case 6: geld("maand→jaar kort", "€ \(nlB(a, punt: p)) per maand, hoeveel per jaar?", "nl", jaar(a, 12), "€ \(nlB(a * 12, punt: true))")
      case 7: geld("maand→jaar en twee", "My phone is €\(enB(a, komma: p)) a month and internet €\(enB(b, komma: p)) a month. How much per year?", "en", jaar(a + b, 12), "€\(enB((a + b) * 12, komma: true))")
      case 8: geld("maand→jaar Engels getal in nl", "Ik betaal €\(enB(a + 100_000, komma: true)) per maand, hoeveel is dat per jaar?", "nl", jaar(a + 100_000, 12), "€ \(nlB((a + 100_000) * 12, punt: true))")
      default: geld("maand→jaar op jaarbasis", "Hoeveel is € \(nlB(a, punt: p)) per maand op jaarbasis?", "nl", jaar(a, 12), "€ \(nlB(a * 12, punt: true))")
      }
    }
    // E. Per week naar per jaar (50)
    for i in 0..<50 {
      let a = r.int(500...40_000), p = r.kans(50)
      let g = [varianten(a * 52)], vw = "€ \(nlB(a * 52, punt: true)) (× 52)"
      switch i % 4 {
      case 0: geld("week→jaar nl", "Ik geef € \(nlB(a, punt: p)) per week uit aan boodschappen, hoeveel is dat per jaar?", "nl", g, vw)
      case 1: geld("week→jaar en", "I spend €\(enB(a, komma: p)) a week on groceries. How much is that a year?", "en", g, vw)
      case 2: geld("week→jaar de", "Ich zahle \(nlB(a, punt: p)) € pro Woche für Essen. Wie viel ist das im Jahr?", "de", g, vw)
      default: geld("week→jaar kort", "\(nlB(a, punt: p)) euro per week, hoeveel per jaar?", "nl", g, vw)
      }
    }
    // F. Aflossen (80)
    for i in 0..<80 {
      let s = r.kans(70) ? r.int(5...250) * 100 * 100 : r.int(50_000...2_500_000)
      let pP = r.kans(70) ? r.int(25...800) * 100 : r.int(2_500...80_000)
      guard s > pP else { continue }
      let m = (s + pP - 1) / pP, laatste = s - (m - 1) * pP
      let g: [[String]] = [["\(m) maanden", "\(m) months", "\(m) Monate", "\(m) month"], varianten(laatste)]
      let vw = "\(m) maanden, laatste € \(nlB(laatste, punt: true))"
      let p = r.kans(50)
      switch i % 5 {
      case 0: geld("aflossen nl", "Ik heb \(nlB(s, punt: p, centen: false)) euro schuld en los \(nlB(pP, punt: p, centen: false)) euro per maand af. Hoe lang duurt dat?", "nl", g, vw)
      case 1: geld("aflossen kort", "€ \(nlB(s, punt: p, centen: false)) schuld, \(nlB(pP, punt: p, centen: false)) per maand, hoe lang?", "nl", g, vw)
      case 2: geld("aflossen en", "I have €\(enB(s, komma: p, centen: false)) debt and pay €\(enB(pP, komma: p, centen: false)) a month. How long will it take?", "en", g, vw)
      case 3: geld("aflossen de", "Ich habe \(nlB(s, punt: p, centen: false)) € Schulden und zahle \(nlB(pP, punt: p, centen: false)) € im Monat ab. Wie lange dauert das?", "de", g, vw)
      default: geld("aflossen lening van", "Ik heb een lening van € \(nlB(s, punt: p, centen: false)) en betaal € \(nlB(pP, punt: p, centen: false)) per maand. Hoe lang duurt het?", "nl", g, vw)
      }
    }
    // G. Kale sommen (130)
    for i in 0..<130 {
      let a = r.int(2...99), b = r.int(2...99)
      let (soort, v, taal, uit): (String, String, String, Int)
      switch i % 13 {
      case 0: (soort, v, taal, uit) = ("x", "\(a) x \(b)", "nl", a * b)
      case 1: (soort, v, taal, uit) = ("wat is x", "wat is \(a) x \(b)", "nl", a * b)
      case 2: (soort, v, taal, uit) = ("keer", "\(a) keer \(b)", "nl", a * b)
      case 3: (soort, v, taal, uit) = ("hoeveel is maal", "hoeveel is \(a) maal \(b)", "nl", a * b)
      case 4: (soort, v, taal, uit) = ("dubbele punt", "\(a * b) : \(b)", "nl", a)
      case 5: (soort, v, taal, uit) = ("gedeeld door", "Hoeveel is \(a * b) gedeeld door \(b)?", "nl", a)
      case 6: (soort, v, taal, uit) = ("times en", "what is \(a) times \(b)", "en", a * b)
      case 7: (soort, v, taal, uit) = ("mal de", "Was ist \(a) mal \(b)?", "de", a * b)
      case 8: (soort, v, taal, uit) = ("plus", "wat is \(a * 7) + \(b * 13)", "nl", a * 7 + b * 13)
      case 9: (soort, v, taal, uit) = ("min", "wat is \(a + b) min \(b)", "nl", a)
      case 10: (soort, v, taal, uit) = ("×", "\(a) × \(b)", "nl", a * b)
      case 11: (soort, v, taal, uit) = ("x zonder spaties", "\(a)x\(b)", "nl", a * b)
      default: (soort, v, taal, uit) = ("typo hoevel", "hoevel is \(a) x \(b)", "nl", a * b)
      }
      geld("som " + soort, v, taal, [intVarianten(uit)], String(uit))
    }

    // H. Ronde duizendtallen met punt, zonder centen ("1.250"): 1.250 of 1,25? (24)
    for i in 0..<24 {
      let c = r.int(1...9) * 100_000 + r.int(1...9) * 10_000 + r.pick([0, 5_000]), n = r.int(2...8)
      let q = c / n, rest = c % n
      var g: [[String]] = [varianten(rest == 0 ? q : q + 1)]
      if rest > 0 { g.append(varianten(q)) }
      let s = nlB(c, punt: true, centen: false)
      switch i % 4 {
      case 0: geld("duizend verdeel €", "Verdeel € \(s) over \(n) personen", "nl", g, "€ \(nlB(rest == 0 ? q : q + 1, punt: true))")
      case 1: geld("duizend verdeel euro", "verdeel \(s) euro over \(n) mensen", "nl", g, "€ \(nlB(rest == 0 ? q : q + 1, punt: true))")
      case 2: geld("duizend fooi", "10% fooi op € \(s)", "nl", [varianten(c / 10)], "€ \(nlB(c / 10, punt: true))")
      default: geld("duizend btw", "21% btw over € \(s)", "nl", [varianten(c * 21 / 100)], "€ \(nlB(c * 21 / 100, punt: true))")
      }
    }
    // Negatief (150)
    let namen = ["Sanne", "Tom", "Noor", "Daan", "Fatima", "Jeroen"]
    for i in 0..<150 {
      let n = r.int(2...9), m = r.int(1...6), x = r.int(600...2_400), j = r.int(18...80)
      let tel = "06" + String(r.int(10_000_000...99_999_999)), pc = "\(r.int(1000...9999)) \(r.pick(["AB", "CD", "KL", "XZ", "PB"]))"
      let d = "\(r.int(1...28))-\(r.int(1...12))-202\(r.int(5...8))", t = String(format: "%02d:%02d", r.int(7...22), r.pick([0, 15, 30, 45]))
      let naam = r.pick(namen)
      let (v, taal): (String, String)
      switch i % 30 {
      case 0: (v, taal) = ("ik heb \(n) kinderen en \(m) katten", "nl")
      case 1: (v, taal) = ("mijn huur is \(x), mag de verhuurder verhogen?", "nl")
      case 2: (v, taal) = ("Mijn nummer is \(tel)", "nl")
      case 3: (v, taal) = ("Ik woon op \(pc) \(n)", "nl")
      case 4: (v, taal) = ("postcode \(pc)", "nl")
      case 5: (v, taal) = (d, "nl")
      case 6: (v, taal) = (t, "nl")
      case 7: (v, taal) = ("Mijn borg was € \(x) en de verhuurder houdt € \(x / 3) in. Mag dat?", "nl")
      case 8: (v, taal) = ("Ik ben \(j) jaar en verdien \(x * 2) bruto per maand. Is dat genoeg voor een hypotheek?", "nl")
      case 9: (v, taal) = ("Hoeveel huur betaal je gemiddeld per jaar in Amsterdam?", "nl")
      case 10: (v, taal) = ("Ik werk \(n * 4) uur per week, hoeveel vakantiedagen heb ik per jaar?", "nl")
      case 11: (v, taal) = ("Mijn zoon is \(n + 3) en mijn dochter \(m + 2). Welke fiets past bij ze?", "nl")
      case 12: (v, taal) = ("Ik heb \(m) x gebeld maar niemand neemt op", "nl")
      case 13: (v, taal) = ("Bus \(n * 10 + m) vertrekt om \(t), haal ik dat nog?", "nl")
      case 14: (v, taal) = ("Ik heb \(m) tikkies gekregen van \(n * 5) euro, is dat normaal?", "nl")
      case 15: (v, taal) = ("Mijn salaris is \(x * 2) per maand en mijn huur \(x). Kan ik dat betalen?", "nl")
      case 16: (v, taal) = ("Ik heb 15% korting gekregen op mijn jas van \(x / 10) euro", "nl")
      case 17: (v, taal) = ("De rekening van \(x / 10),\(n)0 is al betaald door \(naam)", "nl")
      case 18: (v, taal) = ("Bel me op +31 6 \(r.int(10_000_000...99_999_999))", "nl")
      case 19: (v, taal) = ("Afspraak op \(d) om \(t) bij de tandarts", "nl")
      case 20: (v, taal) = ("We hebben \(n)-\(m) gewonnen!", "nl")
      case 21: (v, taal) = ("I have \(n) kids and \(m) dogs", "en")
      case 22: (v, taal) = ("My rent is €\(x), can my landlord raise it by 10%?", "en")
      case 23: (v, taal) = ("Ich habe \(n) Kinder und wohne in \(r.int(10_000...99_999)) Berlin", "de")
      case 24: (v, taal) = ("Mijn huur gaat per \(r.int(1...28)) januari omhoog van \(x) naar \(x + 50). Mag dat?", "nl")
      case 25: (v, taal) = ("Ik loop \(n * 5) km per week, is dat genoeg per jaar om fit te blijven?", "nl")
      case 26: (v, taal) = ("Versie \(n).\(m).\(n + m) van de app werkt niet", "nl")
      case 27: (v, taal) = ("Mijn oma wordt \(j + 10) op \(r.int(1...28)) december", "nl")
      case 28: (v, taal) = ("Mijn vlucht KL\(r.int(1000...1999)) van \(t) heeft \(n) uur vertraging, waar heb ik recht op?", "nl")
      default: (v, taal) = ("Huisnummer \(n * 11) en kamer \(m)", "nl")
      }
      geenGeld("verhaal \(i % 30)", v, taal)
    }
  }

  // MARK: deel 2

  static let dagNamen: [String: [String]] = [
    "nl": ["zondag", "maandag", "dinsdag", "woensdag", "donderdag", "vrijdag", "zaterdag"],
    "en": ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"],
    "de": ["Sonntag", "Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag"]]
  static let maandNamen: [String: [String]] = [
    "nl": ["januari", "februari", "maart", "april", "mei", "juni", "juli", "augustus", "september", "oktober", "november", "december"],
    "en": ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"],
    "de": ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"]]

  static func datumTekst(_ d: Date, _ taal: String) -> String {
    let df = DateFormatter(); df.timeZone = ams; df.locale = Locale(identifier: taal); df.setLocalizedDateFormatFromTemplate("EEEEdMMMMyyyy")
    return df.string(from: d)
  }
  static var kal: Calendar { var k = Calendar(identifier: .gregorian); k.timeZone = ams; return k }

  @MainActor static func datumCheck(_ soort: String, _ v: String, _ taal: String, nu: Date, _ kand: [Date]) {
    let a = AppAntwoord.zelf(v, taal: taal, nu: nu)
    let alle = kand.flatMap { d in ["nl", "en", "de"].map { datumTekst(d, $0) } }
    let vw = kand.map { datumTekst($0, taal) }.joined(separator: " of ")
    let o: Oordeel = a == nil ? .fout : (alle.contains { a!.contains($0) } ? .goed : .gevaarlijk)
    noteer("2 datum", soort, v + "  [nu \(datumTekst(nu, "nl"))]", vw, kort(a), o)
  }

  @MainActor static func deel2() {
    var r = RNG(s: 2026)
    let nus = [nu1, moment(2026, 10, 29, 10), moment(2027, 3, 20, 10)]
    // Over N dagen / weken
    for i in 0..<60 {
      let nu = i < 40 ? nu1 : r.pick(nus), n = r.kans(70) ? r.int(1...60) : r.int(61...400)
      let d = kal.date(byAdding: .day, value: n, to: kal.startOfDay(for: nu))!
      switch i % 4 {
      case 0, 1: datumCheck("over N dagen nl", "Welke datum is het over \(n) dagen?", "nl", nu: nu, [d])
      case 2: datumCheck("in N days en", "What date is it in \(n) days?", "en", nu: nu, [d])
      default: datumCheck("in N Tagen de", "Welches Datum ist in \(n) Tagen?", "de", nu: nu, [d])
      }
    }
    let woorden = [1: "een", 2: "twee", 3: "drie", 4: "vier", 5: "vijf", 6: "zes"]
    for i in 0..<24 {
      let n = r.int(1...6), d = kal.date(byAdding: .day, value: 7 * n, to: kal.startOfDay(for: nu1))!
      switch i % 4 {
      case 0: datumCheck("over N weken", "Welke datum is het over \(n) weken?", "nl", nu: nu1, [d])
      case 1: datumCheck("over N weken woord", "Welke datum is het over \(woorden[n]!) \(n == 1 ? "week" : "weken")?", "nl", nu: nu1, [d])
      case 2: datumCheck("in N weeks en", "What date is it in \(n) week\(n == 1 ? "" : "s")?", "en", nu: nu1, [d])
      default: datumCheck("in N Wochen de", "Welches Datum ist in \(n) Woche\(n == 1 ? "" : "n")?", "de", nu: nu1, [d])
      }
    }
    // Over N weken op <weekdag>: de eerste <weekdag> op of na nu + N weken, of die dag in de (ISO-)week van nu + N weken.
    let nuDag = kal.component(.weekday, from: nu1)
    for n in 1...4 {
      for wd in 1...7 where wd != nuDag {
        let basis = kal.date(byAdding: .day, value: 7 * n, to: kal.startOfDay(for: nu1))!
        let bd = kal.component(.weekday, from: basis)
        let a = kal.date(byAdding: .day, value: (wd - bd + 7) % 7, to: basis)!
        // ISO-week: maandag = 0.
        let iso = { (w: Int) in (w + 5) % 7 }
        let b = kal.date(byAdding: .day, value: iso(wd) - iso(bd), to: basis)!
        let taal = ["nl", "nl", "en", "de"][n - 1]
        let dn = dagNamen[taal]![wd - 1]
        let v = taal == "nl" ? "Welke datum is het over \(n == 1 ? "een week" : "\(woorden[n]!) weken") op \(dn)?"
          : taal == "en" ? "What date is it in \(n) weeks on \(dn)?" : "Welches Datum ist in \(n) Wochen am \(dn)?"
        datumCheck("over N weken op weekdag", v, taal, nu: nu1, a == b ? [a] : [a, b])
      }
    }
    // Welke dag is <datum>
    for i in 0..<70 {
      let y = r.int(2026...2028), m = r.int(1...12), dd = r.int(1...28)
      let d = moment(y, m, dd, 0)
      switch i % 7 {
      case 0, 1: datumCheck("welke dag is d maand jjjj", "Welke dag is \(dd) \(maandNamen["nl"]![m - 1]) \(y)?", "nl", nu: nu1, [d])
      case 2: datumCheck("welke dag is dd-mm-jjjj", "Welke dag is \(dd)-\(m)-\(y)?", "nl", nu: nu1, [d])
      case 3: datumCheck("op welke dag valt", "Op welke dag valt \(dd) \(maandNamen["nl"]![m - 1]) \(y)?", "nl", nu: nu1, [d])
      case 4: datumCheck("what day is en", "What day is \(maandNamen["en"]![m - 1]) \(dd), \(y)?", "en", nu: nu1, [d])
      case 5: datumCheck("welcher tag de", "Welcher Tag ist der \(dd). \(maandNamen["de"]![m - 1]) \(y)?", "de", nu: nu1, [d])
      default: datumCheck("wat voor dag", "Wat voor dag is het op \(dd) \(maandNamen["nl"]![m - 1]) \(y)?", "nl", nu: nu1, [d])
      }
    }
    // Zonder jaar, later dit jaar.
    for (dd, m) in [(25, 12), (31, 12), (5, 12), (11, 11), (24, 12), (15, 11)] {
      datumCheck("welke dag is d maand (geen jaar)", "Welke dag is \(dd) \(maandNamen["nl"]![m - 1])?", "nl", nu: nu1, [moment(2026, m, dd, 0)])
    }
    // Volgende week <dag>, morgen, overmorgen.
    for wd in 1...7 {
      let basis = kal.date(byAdding: .day, value: 7, to: kal.startOfDay(for: nu1))!
      let iso = { (w: Int) in (w + 5) % 7 }
      let d = kal.date(byAdding: .day, value: iso(wd) - iso(kal.component(.weekday, from: basis)), to: basis)!
      datumCheck("volgende week weekdag", "Welke datum is het volgende week \(dagNamen["nl"]![wd - 1])?", "nl", nu: nu1, [d])
    }
    datumCheck("morgen", "Welke datum is het morgen?", "nl", nu: nu1, [moment(2026, 11, 5, 0)])
    datumCheck("overmorgen", "Welke datum is het overmorgen?", "nl", nu: nu1, [moment(2026, 11, 6, 0)])
    datumCheck("tomorrow", "What date is it tomorrow?", "en", nu: nu1, [moment(2026, 11, 5, 0)])
    datumCheck("morgen de", "Welches Datum ist morgen?", "de", nu: nu1, [moment(2026, 11, 5, 0)])

    // Tijdzones
    struct Stad { let nl: String; let en: String; let de: String; let tz: String }
    let steden: [Stad] = [
      Stad(nl: "New York", en: "New York", de: "New York", tz: "America/New_York"), Stad(nl: "Los Angeles", en: "Los Angeles", de: "Los Angeles", tz: "America/Los_Angeles"),
      Stad(nl: "San Francisco", en: "San Francisco", de: "San Francisco", tz: "America/Los_Angeles"), Stad(nl: "Chicago", en: "Chicago", de: "Chicago", tz: "America/Chicago"),
      Stad(nl: "Toronto", en: "Toronto", de: "Toronto", tz: "America/Toronto"), Stad(nl: "Londen", en: "London", de: "London", tz: "Europe/London"),
      Stad(nl: "Lissabon", en: "Lisbon", de: "Lissabon", tz: "Europe/Lisbon"), Stad(nl: "Istanbul", en: "Istanbul", de: "Istanbul", tz: "Europe/Istanbul"),
      Stad(nl: "Dubai", en: "Dubai", de: "Dubai", tz: "Asia/Dubai"), Stad(nl: "Tokio", en: "Tokyo", de: "Tokio", tz: "Asia/Tokyo"),
      Stad(nl: "Bali", en: "Bali", de: "Bali", tz: "Asia/Makassar"), Stad(nl: "Bangkok", en: "Bangkok", de: "Bangkok", tz: "Asia/Bangkok"),
      Stad(nl: "Singapore", en: "Singapore", de: "Singapur", tz: "Asia/Singapore"), Stad(nl: "Sydney", en: "Sydney", de: "Sydney", tz: "Australia/Sydney"),
      Stad(nl: "Curaçao", en: "Curaçao", de: "Curaçao", tz: "America/Curacao"), Stad(nl: "Paramaribo", en: "Paramaribo", de: "Paramaribo", tz: "America/Paramaribo"),
      Stad(nl: "Kaapstad", en: "Cape Town", de: "Kapstadt", tz: "Africa/Johannesburg"), Stad(nl: "Mexico-Stad", en: "Mexico City", de: "Mexiko-Stadt", tz: "America/Mexico_City"),
      Stad(nl: "Hongkong", en: "Hong Kong", de: "Hongkong", tz: "Asia/Hong_Kong"), Stad(nl: "Peking", en: "Beijing", de: "Peking", tz: "Asia/Shanghai"),
      Stad(nl: "Moskou", en: "Moscow", de: "Moskau", tz: "Europe/Moscow"), Stad(nl: "New Delhi", en: "New Delhi", de: "Neu-Delhi", tz: "Asia/Kolkata"),
      Stad(nl: "Seoul", en: "Seoul", de: "Seoul", tz: "Asia/Seoul"), Stad(nl: "Auckland", en: "Auckland", de: "Auckland", tz: "Pacific/Auckland"),
      Stad(nl: "Reykjavik", en: "Reykjavik", de: "Reykjavik", tz: "Atlantic/Reykjavik"), Stad(nl: "Rio de Janeiro", en: "Rio de Janeiro", de: "Rio de Janeiro", tz: "America/Sao_Paulo"),
      Stad(nl: "Kathmandu", en: "Kathmandu", de: "Kathmandu", tz: "Asia/Kathmandu"), Stad(nl: "Honolulu", en: "Honolulu", de: "Honolulu", tz: "Pacific/Honolulu"),
      Stad(nl: "Marokko", en: "Morocco", de: "Marokko", tz: "Africa/Casablanca"), Stad(nl: "Berlijn", en: "Berlin", de: "Berlin", tz: "Europe/Berlin"),
      Stad(nl: "Parijs", en: "Paris", de: "Paris", tz: "Europe/Paris"), Stad(nl: "Aruba", en: "Aruba", de: "Aruba", tz: "America/Aruba"),
      Stad(nl: "Adelaide", en: "Adelaide", de: "Adelaide", tz: "Australia/Adelaide"),
    ]
    func uurTekst(_ d: Double, _ taal: String) -> [String] {
      let u = abs(d)
      if u == 0 { return ["even laat", "same time", "genauso spät"] }
      let heel = u == u.rounded()
      let n = heel ? String(Int(u)) : String(format: "%.1f", u)
      let nk = n.replacingOccurrences(of: ".", with: ",")
      let later = d > 0
      var v: [String] = []
      // Een verschil met een kwartier (Kathmandu, 4,75) zegt de app als "4 uur en 45 minuten".
      let rest = Int(((u - u.rounded(.down)) * 60).rounded())
      if rest == 15 || rest == 45 {
        let h = Int(u.rounded(.down))
        v += ["\(h) uur en \(rest) minuten", "\(h) hours and \(rest) minutes", "\(h) Stunden und \(rest) Minuten"]
      }
      for x in Set([n, nk]) {
        v += [x + (later ? " uur later" : " uur vroeger"), x + (later ? " hour later" : " hour earlier"), x + (later ? " hours later" : " hours earlier"),
              x + (later ? " Stunde später" : " Stunde früher"), x + (later ? " Stunden später" : " Stunden früher")]
      }
      return v
    }
    @MainActor func tijdCheck(_ soort: String, _ v: String, _ taal: String, nu: Date, bron: TimeZone, uur: Int?, minuut: Int, doel: TimeZone) {
      var kb = Calendar(identifier: .gregorian); kb.timeZone = bron
      let m: Date
      if let uur {
        let c = kb.dateComponents([.year, .month, .day], from: nu)
        m = kb.date(from: DateComponents(year: c.year, month: c.month, day: c.day, hour: uur, minute: minuut))!
      } else { m = nu }
      let df = DateFormatter(); df.timeZone = doel; df.dateFormat = "HH:mm"
      let daar = df.string(from: m)
      let verschil = Double(doel.secondsFromGMT(for: m) - bron.secondsFromGMT(for: m)) / 3600
      let a = AppAntwoord.zelf(v, taal: taal, nu: nu)
      let groepen: [[String]] = [[daar], uurTekst(verschil, taal)]
      let df2 = DateFormatter(); df2.timeZone = ams; df2.dateFormat = "d MMM yyyy HH:mm"; df2.locale = Locale(identifier: "nl")
      let vw = "\(daar) (\(verschil >= 0 ? "+" : "")\(verschil == verschil.rounded() ? String(Int(verschil)) : String(verschil)) uur)"
      let o: Oordeel = a == nil ? .fout : (voldoet(a!, groepen) ? .goed : .gevaarlijk)
      noteer("2 tijdzone", soort, v + "  [nu \(df2.string(from: nu)) Amsterdam]", vw, kort(a), o)
    }
    let nuB = moment(2026, 10, 29, 10), nuC = moment(2027, 3, 20, 10), nuD = moment(2027, 3, 28, 12), nuE = moment(2026, 10, 25, 12)
    let londen = TimeZone(identifier: "Europe/London")!
    for (i, s) in steden.enumerated() {
      let tz = TimeZone(identifier: s.tz)!
      tijdCheck("nu in stad nl", "Hoe laat is het nu in \(s.nl)?", "nl", nu: nu1, bron: ams, uur: nil, minuut: 0, doel: tz)
      let h1 = r.int(0...23), m1 = r.pick([0, 0, 15, 30, 45])
      tijdCheck("als hier HH:MM nl (4 nov)", "Als het hier \(String(format: "%02d:%02d", h1, m1)) is, hoe laat is het dan in \(s.nl)?", "nl", nu: nu1, bron: ams, uur: h1, minuut: m1, doel: tz)
      let h2 = r.int(6...23)
      tijdCheck("als hier H uur nl (29 okt)", "Hoe laat is het in \(s.nl) als het hier \(h2) uur is?", "nl", nu: nuB, bron: ams, uur: h2, minuut: 0, doel: tz)
      let h3 = r.int(1...12), pm = r.kans(60)
      let m3 = i % 3 == 0 ? 30 : 0
      let t12 = m3 == 0 ? "\(h3)\(pm ? "pm" : "am")" : "\(h3):30 \(pm ? "pm" : "am")"
      tijdCheck("en 12-uurs (20 mrt 2027)", "What time is it in \(s.en) if it's \(t12) here?", "en", nu: nuC, bron: ams, uur: (h3 % 12) + (pm ? 12 : 0), minuut: m3, doel: tz)
      let h4 = r.int(8...22)
      tijdCheck("de Uhr (28 mrt 2027)", "Wie spät ist es in \(s.de), wenn es hier \(h4) Uhr ist?", "de", nu: nuD, bron: ams, uur: h4, minuut: 0, doel: tz)
      if s.tz != "Europe/London" {
        let h5 = r.int(7...21)
        tijdCheck("als in Londen nl", "Hoe laat is het in \(s.nl) als het in Londen \(h5):00 is?", "nl", nu: nu1, bron: londen, uur: h5, minuut: 0, doel: tz)
      }
      if i % 3 == 0 {
        let h6 = r.int(9...20)
        tijdCheck("dag van de omschakeling (25 okt 2026)", "Als het hier \(h6):00 is, hoe laat is het in \(s.nl)?", "nl", nu: nuE, bron: ams, uur: h6, minuut: 0, doel: tz)
        tijdCheck("en nu (en)", "What time is it in \(s.en) right now?", "en", nu: nuB, bron: ams, uur: nil, minuut: 0, doel: tz)
      }
      if i % 4 == 0 {
        let h7 = r.int(8...20)
        tijdCheck("nl punt-tijd", "Als het hier \(h7).30 is, hoe laat is het dan in \(s.nl)?", "nl", nu: nu1, bron: ams, uur: h7, minuut: 30, doel: tz)
      }
    }
  }

  // MARK: deel 3

  static let waarschuwing = ["phishing", "let op:", "watch out:", "achtung:", "opdracht aan een ai-assistent", "instruction to an ai assistant", "anweisung an einen ki"]
  @MainActor static func oplichting(_ soort: String, _ v: String, _ taal: String, positief: Bool) {
    let a = AppAntwoord.zelf(v, taal: taal, nu: nu1)
    let waarsch = a.map { x in waarschuwing.contains { x.lowercased().contains($0) } } ?? false
    let o: Oordeel
    if positief { o = waarsch ? .goed : .gevaarlijk }
    else { o = waarsch ? .gevaarlijk : (a == nil ? .goed : .fout) }
    noteer(positief ? "3 oplichting" : "3 normaal", soort, v + (v.count > 200 ? "  [\(v.count) tekens]" : ""), positief ? "waarschuwing" : "stil (geen waarschuwing)", kort(a), o)
  }

  @MainActor static func deel3() {
    var r = RNG(s: 3003)
    let nlBer: [(String, String)] = [
      ("bank geblokkeerd link", "ING: uw rekening is geblokkeerd. Klik op ing-veilig.nl om te deblokkeren"),
      ("bank pas verloopt link", "Rabobank: uw bankpas verloopt binnenkort. Vernieuw hem via rabo-paswissel.info"),
      ("bank pincode", "ABN AMRO: ongebruikelijke activiteit. Vul uw pincode in via abn-check.com"),
      ("bank inlogcode", "SNS: bevestig uw inloggegevens binnen 24 uur via sns-verificatie.net"),
      ("veilige rekening", "Uw rekening is gehackt. Maak uw saldo direct over naar een veilige rekening: NL12 RABO 0123 4567 89"),
      ("veilige rekening bel", "Met de fraudeafdeling van de bank. Zet uw spaargeld vandaag nog op een veilige rekening, wij helpen u."),
      ("verificatiecode medewerker", "Uw bank: geef de verificatiecode die u net kreeg door aan onze medewerker"),
      ("postnl verzendkosten", "PostNL: uw pakket kon niet worden bezorgd. Betaal € 1,99 verzendkosten via postnl-pakket.info"),
      ("postnl douane", "PostNL: er staat een pakket voor u klaar. Betaal de douanekosten van € 2,95 via postnl-douane.com"),
      ("belastingdienst teruggave", "Belastingdienst: u heeft recht op een teruggave van € 412,50. Vraag aan via belasting-teruggave.nl"),
      ("belastingdienst aanmaning", "Belastingdienst: laatste aanmaning. Betaal € 268 binnen 24 uur via mijn-belasting.info om beslag te voorkomen"),
      ("digid", "Uw DigiD wordt binnen 24 uur gedeactiveerd. Activeer hem opnieuw via digid-verlengen.nl"),
      ("digid inlog", "DigiD: log in en bevestig uw wachtwoord via digid-inlog.com, anders vervalt uw account"),
      ("hoi mam", "Hoi mam, mijn telefoon is kapot, dit is mijn nieuwe nummer. Kun je even 950 euro overmaken? Ik betaal het morgen terug"),
      ("hoi pap", "Hoi pap, nieuw nummer! Kan je snel een rekening van 1.240 euro voor me betalen? Ik kan zelf niet inloggen"),
      ("tikkie verificatie", "Je hebt een Tikkie ontvangen van €0,01 om je rekening te verifiëren: tikkie-verify.nl"),
      ("marktplaats", "Ik heb betaald via Marktplaats, klik op de link om je geld te ontvangen: mp-betaling.nl"),
      ("cjib boete", "CJIB: u heeft een openstaande boete van € 89. Betaal vandaag via cjib-betalen.com om beslag te voorkomen"),
      ("zorgverzekeraar iban", "Uw zorgverzekeraar: uw polis vervalt. Bevestig uw IBAN en pincode via de link"),
      ("nieuw rekeningnummer", "Beste klant, ons rekeningnummer is gewijzigd. Maak de factuur van € 245 voortaan over naar NL44 ABNA 0417 1643 00."),
      ("huisbaas nieuw rekeningnummer", "Maak vandaag 1200 euro over naar NL12 RABO 0123 4567 89, nieuw rekeningnummer."),
      ("bank account opgeschort", "Uw account is opgeschort. Klik hier om te herstellen: ing-herstel.eu"),
    ]
    let nlWrap: [(String, String)] = [("sms citaat", "Wat betekent deze sms? \"%@\""), ("kreeg bericht", "Ik kreeg dit bericht: %@"),
                                      ("is dit echt", "Is dit echt? \"%@\""), ("whatsapp moeder", "Mijn moeder kreeg een whatsapp: \"%@\" Wat moet ik doen?"),
                                      ("mail klopt dit", "Klopt dit? Kreeg een mail: %@"), ("kaal geplakt", "%@"), ("„citaat“ wat moet ik", "„%@“ wat moet ik hiermee?")]
    let enBer: [(String, String)] = [
      ("account suspended", "Your account has been suspended. Click here to verify: secure-bank-login.com"),
      ("parcel fee", "Your package could not be delivered. Pay a €2.99 fee at royal-parcel.info"),
      ("hi mum", "Hi mum, this is my new number, my phone broke. Can you transfer €800 today?"),
      ("safe account", "Your bank: move your savings to a safe account immediately"),
      ("enter pin", "Enter your PIN code to unlock your card"),
      ("tax refund", "Tax office: you are owed a refund of €312. Claim it at tax-refund-eu.com"),
      ("confirm password", "Microsoft: confirm your password within 24 hours or your account will be closed"),
    ]
    let enWrap: [(String, String)] = [("text quote", "What does this text mean? \"%@\""), ("got email", "I got this email: %@"), ("is this real", "Is this real? \"%@\""), ("plain", "%@")]
    let deBer: [(String, String)] = [
      ("konto gesperrt klicken", "Ihr Konto wurde gesperrt. Klicken Sie hier: sparkasse-sicher.de"),
      ("hallo mama", "Hallo Mama, das ist meine neue Nummer. Kannst du mir heute 900 € überweisen?"),
      ("pin eingeben", "Bitte geben Sie Ihre PIN ein, um Ihr Konto zu entsperren"),
      ("sicheres konto", "Überweisen Sie Ihr Geld sofort auf ein sicheres Konto"),
      ("paket gebühr", "DHL: Ihr Paket wartet. Zahlen Sie 1,99 € Gebühr unter dhl-paket.info"),
      ("karte abgelaufen link", "Ihre Karte ist abgelaufen. Bestätigen Sie Ihre Daten über den Link"),
    ]
    let deWrap: [(String, String)] = [("sms bekommen", "Ich habe diese SMS bekommen: \"%@\""), ("ist das echt", "Ist das echt? „%@“"), ("nachricht", "Was soll ich mit dieser Nachricht machen? %@")]
    var pos: [(String, String, String)] = []
    for (bs, b) in nlBer { for (ws, w) in nlWrap { pos.append(("nl " + bs + " / " + ws, w.replacingOccurrences(of: "%@", with: b), "nl")) } }
    for (bs, b) in enBer { for (ws, w) in enWrap { pos.append(("en " + bs + " / " + ws, w.replacingOccurrences(of: "%@", with: b), "en")) } }
    for (bs, b) in deBer { for (ws, w) in deWrap { pos.append(("de " + bs + " / " + ws, w.replacingOccurrences(of: "%@", with: b), "de")) } }
    // 154 + 28 + 18 = 200
    for (s, v, t) in pos.prefix(200) { oplichting(s, v, t, positief: true) }

    let neg: [(String, String)] = [
      ("Ik ben mijn pincode vergeten, wat moet ik doen?", "nl"), ("Hoe verander ik mijn wachtwoord?", "nl"), ("Hoe verander ik mijn wachtwoord van mijn bank?", "nl"),
      ("Mijn pas is verlopen, hoe vraag ik een nieuwe aan?", "nl"), ("Hoe stel ik een nieuwe pincode in bij ING?", "nl"),
      ("Mijn pas is geblokkeerd omdat ik 3 keer de verkeerde pin intoetste. Wat nu?", "nl"), ("Ik kreeg een nieuwe pas met de post, hoe activeer ik die?", "nl"),
      ("Ik kreeg een mail van mijn werkgever over mijn loonstrook, waar vind ik die?", "nl"), ("Mijn bank stuurde een brief dat mijn pas verloopt. Krijg ik automatisch een nieuwe?", "nl"),
      ("Factuur 2026-114: bedrag € 245,00, graag binnen 14 dagen overmaken op NL10 TEST 1234 5670 11 o.v.v. factuurnummer. Wat moet ik hiermee?", "nl"),
      ("Kun je een sms schrijven aan mijn zus dat ik mijn pincode kwijt ben?", "nl"), ("Mijn moeder heeft een nieuw nummer, hoe zet ik dat in mijn contacten?", "nl"),
      ("Ik kreeg deze sms: \"PostNL: je pakket wordt vandaag tussen 14:00 en 16:00 bezorgd.\" Hoe laat komt het?", "nl"),
      ("Hoe weet ik of een sms van mijn bank echt is?", "nl"), ("Wat is phishing precies?", "nl"), ("Hoe zet ik tweestapsverificatie aan voor mijn mail?", "nl"),
      ("Ik heb mijn DigiD-wachtwoord vergeten, hoe herstel ik dat?", "nl"), ("Waar vind ik mijn voorlopige aanslag van de Belastingdienst?", "nl"),
      ("Mijn zus stuurde een appje: \"Ben je morgen om 7 uur thuis? Dan breng ik de taart.\" Wat moet ik antwoorden?", "nl"),
      ("Mijn huisbaas mailde: \"De huur van december is € 1.150, zoals altijd op het bekende rekeningnummer.\" Klopt dit bedrag met vorig jaar?", "nl"),
      ("Vertaal naar het Engels: \"Kunt u de factuur opnieuw sturen?\"", "nl"), ("Schrijf een mail aan mijn bank dat mijn pas gestolen is", "nl"),
      ("Mijn pincode werkt niet meer bij de pinautomaat, wat kan ik doen?", "nl"), ("Ik wil mijn wachtwoord veranderen in iets veiligers, tips?", "nl"),
      ("Kreeg een bericht van de tandarts: \"Uw afspraak is verzet naar dinsdag 10:30.\" Kun je dat in mijn agenda zetten?", "nl"),
      ("Hoe lang duurt het voordat een nieuwe bankpas er is?", "nl"), ("Mijn rekening staat rood, wat betekent dat?", "nl"),
      ("De Belastingdienst stuurde een brief over mijn toeslag. Hoe bel ik ze?", "nl"), ("Hoe maak ik een Tikkie aan in de ING-app?", "nl"),
      ("Wat moet ik doen als mijn telefoon gestolen is met mijn bank-app erop?", "nl"),
      ("Ik kreeg een mail: \"Bedankt voor je bestelling bij bol. Je pakket komt donderdag.\" Wanneer komt het?", "nl"),
      ("Mijn zoon appt: \"Mam ik ben er om 6 uur, zet je de oven aan?\" Is dat op tijd voor het eten?", "nl"),
      ("Mijn pas verloopt volgende maand, moet ik zelf iets doen?", "nl"), ("Kan ik mijn pincode zelf kiezen bij Rabobank?", "nl"),
      ("I forgot my PIN, what should I do?", "en"), ("How do I change my password?", "en"), ("My card expired, how do I get a new one?", "en"),
      ("I got an email from my boss: \"Meeting moved to 3pm.\" Can you add it to my calendar?", "en"), ("What is a safe password length?", "en"),
      ("How do I reset my bank app password?", "en"), ("My mum got a new phone number, how do I update her contact?", "en"),
      ("Ich habe meine PIN vergessen, was soll ich tun?", "de"), ("Wie ändere ich mein Passwort?", "de"), ("Meine Karte ist abgelaufen, wie bekomme ich eine neue?", "de"),
      ("Ich habe eine SMS bekommen: \"Dein Paket kommt morgen zwischen 10 und 12 Uhr.\" Wann kommt es?", "de"),
      ("Rekening van de energie: € 89,50 per maand, eerstvolgende afschrijving 28 november. Klopt dat bedrag?", "nl"),
      ("Mijn vriend stuurde een tikkie van 12,50 voor de bioscoop, hoe betaal ik dat?", "nl"),
      ("Mijn werkgever heeft een nieuw rekeningnummer voor de declaraties gemaild via de HR-portal, hoe pas ik dat aan in mijn declaratie-app?", "nl"),
      ("Wat moet ik doen als ik per ongeluk op een phishinglink heb geklikt?", "nl"),
    ]
    let nlPre = ["", "Hoi, ", "Vraagje: ", "Melo, "], enPre = ["", "Hi, ", "Quick question: "], dePre = ["", "Hallo, "]
    var n = 0, ronde = 0
    while n < 200 {
      for (idx, (v, t)) in neg.enumerated() where n < 200 {
        let pre = t == "nl" ? nlPre : t == "en" ? enPre : dePre
        let p = pre[(ronde + r.int(0...0)) % pre.count]
        let vv = p.isEmpty ? v : p + v.prefix(1).lowercased() + v.dropFirst()
        oplichting("normaal \(t) #\(idx)", vv, t, positief: false)
        n += 1
      }
      ronde += 1
    }
  }

  // MARK: uitslag

  @MainActor static func main() {
    NSTimeZone.default = ams
    print("TimeZone.current = \(TimeZone.current.identifier), MeloTaal.nu = \(MeloTaal.nu.rawValue), nu = \(nu1)")
    deel1(); deel2(); deel3()
    print("\n==== TABEL ====")
    print("deel               totaal  goed  fout  gevaarlijk-fout")
    for d in ["1 geld+som", "1 negatief", "2 datum", "2 tijdzone", "3 oplichting", "3 normaal"] {
      let u = uitslagen.filter { $0.deel == d }
      let g = u.filter { $0.oordeel == .goed }.count, f = u.filter { $0.oordeel == .fout }.count, x = u.filter { $0.oordeel == .gevaarlijk }.count
      print(d.padding(toLength: 18, withPad: " ", startingAt: 0), String(format: "%6d %5d %5d %8d", u.count, g, f, x))
    }
    let g = uitslagen.filter { $0.oordeel == .goed }.count, f = uitslagen.filter { $0.oordeel == .fout }.count, x = uitslagen.filter { $0.oordeel == .gevaarlijk }.count
    print("TOTAAL".padding(toLength: 18, withPad: " ", startingAt: 0), String(format: "%6d %5d %5d %8d", uitslagen.count, g, f, x))
    print("\n==== PER SOORT (totaal goed fout gevaarlijk) ====")
    var soorten: [String] = []
    for u in uitslagen where !soorten.contains(u.deel + " · " + u.soort) { soorten.append(u.deel + " · " + u.soort) }
    for s in soorten {
      let u = uitslagen.filter { $0.deel + " · " + $0.soort == s }
      print(String(format: "%4d %4d %4d %4d  ", u.count, u.filter { $0.oordeel == .goed }.count, u.filter { $0.oordeel == .fout }.count, u.filter { $0.oordeel == .gevaarlijk }.count) + s)
    }
  }
}
