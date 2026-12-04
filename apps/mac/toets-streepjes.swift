// Toets: geen gedachtestreepjes in Melo's antwoorden (2 dec 2026). Streepjes.schoon(_:) haalt — en – weg uit tekst van het
// model, behalve in codeblokken, inline code en URL's; de prompts vragen het model ze niet te gebruiken; OpenUI-kaarten komen
// er ook zonder terug. Aparte toetsschrijver (docs/testen/TOETS-EERST.md), alleen vanuit de opdracht en de openbare namen.
// Geschreven voordat de code er was. Alleen Foundation, geen netwerk, geen echte gegevens, zonder venster.
// Eén bestand, drie bouwsels (toets-streepjes.sh):
//   zonder vlag            Streepjes.schoon: twintig vaste zinnen, randgevallen, eigenschappen met willekeurige invoer
//   -D STREEPJES_KLUIS     AltijdKluis.systeem (nl en en) en Antwoordvorm.instructies
//   -D STREEPJES_OPENUI    MeloUIPrompt.openui, MeloUICatalogus.schoon en MeloUIAntwoord.lees
// De verwachte uitkomsten staan met de hand uitgeschreven of komen uit een eigen generator die de uitkomst zelf opbouwt.
// Willekeurige invoer: zaad in de uitslag; opnieuw met WILLEKEUR_ZAAD=<zaad>, langer met WILLEKEUR_AANTAL=<n>.
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func kijk(_ ok: Bool, _ naam: String, _ extra: @autoclosure () -> String = "") {
  if ok { goed += 1; print("  ✓ \(naam)") } else { fout += 1; print("  ✗ \(naam) \(extra())") }
}
func kop(_ t: String) { print("\n== \(t)") }

let LANG = "—", KORT = "–"
func heeftStreepje(_ s: String) -> Bool { s.contains(LANG) || s.contains(KORT) }

/// Staat de regel in deze tekst? Eén regel (tussen twee enters) noemt — en – en het woord voor komma.
func noemtRegel(_ tekst: String, komma: String) -> Bool {
  tekst.split(separator: "\n", omittingEmptySubsequences: false).contains { r in
    r.contains(LANG) && r.contains(KORT) && r.lowercased().contains(komma)
  }
}

#if !STREEPJES_KLUIS && !STREEPJES_OPENUI

func zelfde(_ invoer: String, _ verwacht: String, _ naam: String) {
  let u = Streepjes.schoon(invoer)
  kijk(u == verwacht, naam, "\n      in:  \(invoer.debugDescription)\n      uit: \(u.debugDescription)\n      wil: \(verwacht.debugDescription)")
}

// MARK: - Eigen indeling: wat is code of URL (los van de app)

/// Haalt codeblokken (```…```), inline code (`…`, op één regel) en URL's (http://, https://, www. tot de eerste witruimte)
/// uit de tekst. `buiten` is de rest, met § op de plek van elk stuk; `binnen` zijn de stukken zelf.
func splits(_ s: String) -> (buiten: String, binnen: [String]) {
  let c = Array(s)
  var i = 0, buiten = "", binnen: [String] = []
  func begint(_ p: String, _ op: Int) -> Bool {
    let pc = Array(p)
    return op + pc.count <= c.count && Array(c[op..<(op + pc.count)]) == pc
  }
  while i < c.count {
    if begint("```", i) {
      var j = i + 3
      while j < c.count && !begint("```", j) { j += 1 }
      j = min(c.count, j + 3)
      binnen.append(String(c[i..<j])); buiten += "§"; i = j
    } else if c[i] == "`" {
      var j = i + 1
      while j < c.count && c[j] != "`" && c[j] != "\n" { j += 1 }
      if j < c.count && c[j] == "`" {
        binnen.append(String(c[i...j])); buiten += "§"; i = j + 1
      } else { buiten.append(c[i]); i += 1 }
    } else if begint("http://", i) || begint("https://", i) || begint("www.", i) {
      var j = i
      while j < c.count && !c[j].isWhitespace { j += 1 }
      binnen.append(String(c[i..<j])); buiten += "§"; i = j
    } else { buiten.append(c[i]); i += 1 }
  }
  return (buiten, binnen)
}

/// Wat er mis is aan een uitkomst buiten code en URL's; nil als alles klopt.
func vlekken(_ uit: String) -> String? {
  let b = splits(uit).buiten
  if heeftStreepje(b) { return "nog een — of –" }
  if b.contains(", ,") || b.contains(",,") { return "\", ,\" of \",,\"" }
  if b.contains(" ,") { return "spatie vóór een komma" }
  for p in [".", "!", "?", ":", ";"] where b.contains("," + p) { return "komma vóór \(p)" }
  let t = Array(b)
  if t.count >= 3 {
    for k in 0..<(t.count - 2) where !t[k].isWhitespace && t[k + 1] == " " && t[k + 2] == " " { return "dubbele spatie" }
  }
  for r in b.split(separator: "\n") where r.drop(while: { $0 == " " || $0 == "\t" }).first == "," { return "komma aan het begin van een regel" }
  return nil
}

/// Alleen de letters en cijfers, in volgorde. Hoofdletters tellen mee: die mogen niet veranderen.
func letters(_ s: String) -> String { String(s.filter { $0.isLetter || $0.isNumber }) }

// MARK: - De generator voor willekeurige antwoorden

let woordenNL = ["Goed", "idee", "maar", "check", "eerst", "je", "agenda", "de", "trein", "vertrekt", "om", "9:00", "morgen", "Sanne",
                 "Noor", "e-mail", "-5", "graden", "10", "12", "uur", "€", "20", "Klaar", "ja,", "dus", "bakker", "Robin", "kom", "op", "tijd"]
let woordenEN = ["Great", "question", "here's", "what", "I", "found", "the", "museum", "is", "open", "17", "book", "ahead", "pack", "light",
                 "and", "you'll", "be", "fine", "today", "check-in", "18:30", "well,", "Monday", "cheap", "fast", "€", "30", "-2", "OK"]
let speciaal = ["`a — b`", "`x–y`", "https://voorbeeld.nl/a—b", "www.voorbeeld.nl/x–y", "http://kamelo.test/p?q=1–2", "`let n = 1`"]
let codeblokken = ["```\nlet x = 1 — 2\nprint(\"a – b\")\n```", "```swift\n// stap — twee\n```", "```\n— geen lijst\n```"]

/// Een willekeurig antwoord met — en – op willekeurige plekken. `stukken` zijn de code en URL's die byte-gelijk moeten blijven.
func antwoord(_ g: inout Kans) -> (tekst: String, stukken: [String]) {
  var regels: [String] = [], stukken: [String] = []
  for _ in 0..<g.geheel(1...5) {
    if g.ja(0.12) { let b = g.kies(codeblokken); regels.append(b); stukken.append(b); continue }
    let woorden = g.ja() ? woordenNL : woordenEN
    var w: [(t: String, sp: Bool)] = (0..<g.geheel(1...9)).map { _ in (g.kies(woorden), false) }
    if g.ja(0.25) { let s = g.kies(speciaal); w.insert((s, true), at: g.geheel(0...w.count)); stukken.append(s) }
    let d = { (g: inout Kans) in g.kies([LANG, KORT]) }
    var r = ""
    if g.ja(0.2) { r += d(&g) + " " }                      // opsommingsteken
    else if g.ja(0.05) { r += d(&g) }                       // streepje vast aan het eerste woord
    for (k, x) in w.enumerated() {
      r += x.t
      guard k < w.count - 1 else { break }
      if !x.sp && !w[k + 1].sp && g.ja(0.3) {
        r += g.kies([" \(d(&g)) ", d(&g), " \(d(&g))", "\(d(&g)) "])
      } else { r += " " }
    }
    if !(w.last?.sp ?? false) {
      if g.ja(0.2) { r += g.kies([" \(d(&g))", d(&g), " \(d(&g)).", "\(d(&g))?"]) }
      else if g.ja(0.4) { r += g.kies([".", "!", "?"]) }
    }
    regels.append(r)
  }
  return (regels.joined(separator: "\n"), stukken)
}

/// Willekeurige tekst zonder — en –, ook met wat de opruimregels zouden raken: die moet byte-gelijk blijven.
func zonderStreepjes(_ g: inout Kans) -> String {
  let stukjes = ["e-mail", "-5 graden", "- item", "  ", " ,", ",,", ", ,", ",.", "Hallo", "wereld", "\n", "\n, begin", "9:00-10:00",
                 "`a - b`", "https://voorbeeld.nl/a-b", "```\nx  ,y\n```", "Noor", "!", "•", "Ünïcødé", "🎉", "  ", "\t", "-", "--"]
  return (0..<g.geheel(0...20)).map { _ in g.kies(stukjes) }.joined(separator: g.kies(["", " "]))
}

// MARK: - Toets

@main struct ToetsStreepjes {
  static func main() {
    var w = Willekeur()
    print("Toets Streepjes.schoon (zaad \(w.zaad))")

    // MARK: 1. Twintig echte voorbeeldzinnen
    kop("1. twintig voorbeeldzinnen (tien nl, tien en)")
    let twintig: [(String, String)] = [
      // nl
      ("Goed idee — maar check eerst je agenda.", "Goed idee, maar check eerst je agenda."),
      ("De bakker is open van 8–17 uur — kom op tijd.", "De bakker is open van 8-17 uur, kom op tijd."),
      ("Je trein vertrekt om 9:00–10:30? Nee, de rit duurt van 9:00 – 10:30.", "Je trein vertrekt om 9:00-10:30? Nee, de rit duurt van 9:00-10:30."),
      ("Neem mee:\n— paspoort\n— oplader\n– pinpas", "Neem mee:\n• paspoort\n• oplader\n• pinpas"),
      ("Dat was het —", "Dat was het"),
      ("Melo — je eigen AI — helpt je plannen.", "Melo, je eigen AI, helpt je plannen."),
      ("Kort—en goed.", "Kort, en goed."),
      ("Het is laat – ga slapen. Morgen weer een dag —.", "Het is laat, ga slapen. Morgen weer een dag."),
      ("Bel Sanne de Vries — of stuur een e-mail —\nZe is er van 13:00 – 14:00.", "Bel Sanne de Vries, of stuur een e-mail\nZe is er van 13:00-14:00."),
      ("Het wordt -5 graden — trek een jas aan!\n  – handschoenen\n  – muts", "Het wordt -5 graden, trek een jas aan!\n  • handschoenen\n  • muts"),
      // en
      ("The museum is open 10–17 — book ahead.", "The museum is open 10-17, book ahead."),
      ("Great question — here's what I found.", "Great question, here's what I found."),
      ("You have three options:\n— take the train\n— drive\n— stay home", "You have three options:\n• take the train\n• drive\n• stay home"),
      ("The meeting runs 9:00–10:30 — don't be late!", "The meeting runs 9:00-10:30, don't be late!"),
      ("Pack light — really light — and you'll be fine.", "Pack light, really light, and you'll be fine."),
      ("That's all for today —", "That's all for today"),
      ("Fast—and cheap.", "Fast, and cheap."),
      ("Is it worth it —? Yes – if you go before noon.", "Is it worth it? Yes, if you go before noon."),
      ("Prices range from 20 – 30 euros, depending on the day — check the site.", "Prices range from 20-30 euros, depending on the day, check the site."),
      ("Steps:\n  – preheat the oven\n  – bake 20–25 minutes\nEnjoy — and share!", "Steps:\n  • preheat the oven\n  • bake 20-25 minutes\nEnjoy, and share!"),
    ]
    for (k, (i, v)) in twintig.enumerated() { zelfde(i, v, "zin \(k + 1)\(k < 10 ? " (nl)" : " (en)")") }
    for (k, (i, _)) in twintig.enumerated() {
      let u = Streepjes.schoon(i)
      if let m = vlekken(u) { kijk(false, "zin \(k + 1): schoon", "\(m): \(u.debugDescription)") }
    }

    // MARK: 2. Code, inline code en URL's blijven byte-gelijk
    kop("2. code, inline code en URL's")
    let blok = "```\nlet x = a — b\nprint(\"9–5\")\n— geen lijst\n```"
    zelfde(blok, blok, "alleen een codeblok met — en –: byte-gelijk")
    zelfde("Zo doe je het:\n```swift\nlet x = 1 — 2\n```\nKlaar — echt.", "Zo doe je het:\n```swift\nlet x = 1 — 2\n```\nKlaar, echt.",
           "codeblok blijft, de tekst eromheen niet")
    zelfde("`a — b`", "`a — b`", "alleen inline code: byte-gelijk")
    zelfde("Typ `a — b` in je terminal — klaar.", "Typ `a — b` in je terminal, klaar.", "inline code blijft, de rest niet")
    zelfde("https://voorbeeld.nl/a—b", "https://voorbeeld.nl/a—b", "alleen een URL met —: byte-gelijk")
    zelfde("Zie https://voorbeeld.nl/a—b — dat is de pagina.", "Zie https://voorbeeld.nl/a—b, dat is de pagina.", "URL blijft, de rest niet")
    zelfde("Kijk op www.voorbeeld.nl/x–y of http://kamelo.test/a—b", "Kijk op www.voorbeeld.nl/x–y of http://kamelo.test/a—b", "www. en http:// blijven")
    zelfde("Eerst `x–y` en ```z — w``` — dan klaar.", "Eerst `x–y` en ```z — w```, dan klaar.", "inline en ``` op één regel")

    // MARK: 3. Bereik
    kop("3. bereik blijft leesbaar")
    zelfde("10–12", "10-12", "10–12 → 10-12")
    zelfde("9:00 – 10:00", "9:00-10:00", "9:00 – 10:00 → 9:00-10:00")
    zelfde("18:30 — 20:00", "18:30-20:00", "lang streepje tussen tijden")
    zelfde("Open 2026–2027.", "Open 2026-2027.", "jaren")
    zelfde("0–0", "0-0", "nul tot nul")
    zelfde("van 10 –12 en 13– 14", "van 10-12 en 13-14", "spatie aan één kant")
    zelfde("Abre de 9–14 — ven pronto.", "Abre de 9-14, ven pronto.", "es: bereik en zinsdeel")
    zelfde("Pixel 9 — de beste camera", "Pixel 9, de beste camera", "cijfer vóór, letter na: zinsdeel")
    zelfde("Prijs — 20 euro", "Prijs, 20 euro", "letter vóór, cijfer na: zinsdeel")
    zelfde("€ 20—€ 30", "€ 20, € 30", "€ na het streepje: geen bereik")

    // MARK: 4. Byte-gelijk zonder streepjes, koppelteken, opruimen
    kop("4. zonder streepjes, koppelteken en opruimen")
    for s in ["", "Gewoon een zin.", "e-mail, -5 graden en - item", "- item\n- nog een", "Tekst  met  dubbele spaties , en ,, komma's ,.",
              "\n, begint met een komma", "Ünïcødé 🎉 en 日本語", "9:00-10:00 en 10-12", String(repeating: "Lang verhaal. ", count: 3000)] {
      kijk(Streepjes.schoon(s) == s, "byte-gelijk: \(s.prefix(40).debugDescription)", Streepjes.schoon(s).prefix(80).debugDescription)
    }
    zelfde("Ja, — zeker.", "Ja, zeker.", "komma vóór het streepje: geen \", ,\"")
    zelfde("Wacht——ik kom.", "Wacht, ik kom.", "twee streepjes vast aan elkaar")
    zelfde("Kom je ook —?", "Kom je ook?", "streepje vóór een vraagteken")
    zelfde("Echt —!", "Echt!", "streepje vóór een uitroepteken")
    zelfde("Bel 112 —", "Bel 112", "streepje na een getal aan het eind")
    zelfde("Eerste regel —\nTweede regel", "Eerste regel\nTweede regel", "streepje aan het eind van een regel")
    zelfde("Klaar — Nu verder.", "Klaar, Nu verder.", "hoofdletters veranderen niet")
    zelfde("Gaat het — of niet?", "Gaat het, of niet?", "nooit een punt erbij")
    zelfde("Leuk 🎉 — tot zo", "Leuk 🎉, tot zo", "emoji vóór het streepje")
    zelfde("e-mail — of bellen", "e-mail, of bellen", "koppelteken blijft naast een streepje")
    zelfde("- item — met uitleg", "- item, met uitleg", "gewoon koppelteken als opsomming blijft")
    zelfde("Das ist gut — danke.", "Das ist gut, danke.", "de")
    zelfde("C'est fermé — revenez demain.", "C'est fermé, revenez demain.", "fr")
    zelfde("Hoy no — mañana sí.", "Hoy no, mañana sí.", "es")
    zelfde("— eerste\n– tweede", "• eerste\n• tweede", "lijst aan het begin van de tekst")
    zelfde("\t— met tab", "\t• met tab", "inspringing met een tab blijft")
    let lang = Array(repeating: "Goed — ja.", count: 2000).joined(separator: " ")
    zelfde(lang, Array(repeating: "Goed, ja.", count: 2000).joined(separator: " "), "heel lang (2000 keer)")
    for (naam, s) in [("komma-regels", "Ja, — zeker. Wacht——ik kom. Kom je ook —?"), ("twintig samen", twintig.map(\.0).joined(separator: "\n"))] {
      let u = Streepjes.schoon(s)
      kijk(vlekken(u) == nil, "\(naam): geen streepje, dubbele spatie of \", ,\"", "\(vlekken(u) ?? "") \(u.debugDescription)")
    }

    // MARK: 5. Eigenschappen met willekeurige invoer
    kop("5. willekeurige invoer")
    w.eigenschap("willekeurige antwoorden: geen streepje buiten code/URL, geen \"  \" of \", ,\", code en URL's blijven") { g in
      let (x, stukken) = antwoord(&g)
      let u = Streepjes.schoon(x)
      // Een vlek die zonder streepjes al in de invoer stond ("ja,?") is niet van schoon: tekst zonder streepje blijft byte-gelijk (2 dec).
      let alInInvoer = vlekken(x.replacingOccurrences(of: "—", with: "").replacingOccurrences(of: "–", with: ""))
      if let m = vlekken(u), m != alInInvoer { return "\(m)\n      in:  \(x.debugDescription)\n      uit: \(u.debugDescription)" }
      for s in stukken where !u.contains(s) { return "\(s.debugDescription) is weg of veranderd\n      in:  \(x.debugDescription)\n      uit: \(u.debugDescription)" }
      return nil
    }
    w.eigenschap("schoon(schoon(x)) == schoon(x)") { g in
      let x = antwoord(&g).tekst
      let a = Streepjes.schoon(x), b = Streepjes.schoon(a)
      return a == b ? nil : "in: \(x.debugDescription)\n      1×: \(a.debugDescription)\n      2×: \(b.debugDescription)"
    }
    w.eigenschap("letters en cijfers blijven precies gelijk (ook hoofdletters)") { g in
      let x = antwoord(&g).tekst
      let u = Streepjes.schoon(x)
      return letters(u) == letters(x) ? nil : "in: \(x.debugDescription)\n      uit: \(u.debugDescription)"
    }
    w.eigenschap("tekst zonder — en – blijft byte-gelijk") { g in
      let x = zonderStreepjes(&g)
      let u = Streepjes.schoon(x)
      return u == x ? nil : "in: \(x.debugDescription)\n      uit: \(u.debugDescription)"
    }
    w.eigenschap("bereik tussen getallen of tijden wordt een koppelteken zonder spaties") { g in
      func getal(_ g: inout Kans) -> String {
        g.ja() ? String(g.geheel(0...2030)) : "\(g.geheel(0...23)):\(String(format: "%02d", g.geheel(0...59)))"
      }
      let a = getal(&g), b = getal(&g), d = g.kies([LANG, KORT])
      let tussen = g.kies(["\(d)", " \(d) ", " \(d)", "\(d) "])
      let voor = g.kies(["Open van ", "Open ", "Between ", ""]), na = g.kies([" vandaag.", " uur", "", ", oké?"])
      let x = voor + a + tussen + b + na, wil = voor + a + "-" + b + na
      let u = Streepjes.schoon(x)
      return u == wil ? nil : "in: \(x.debugDescription)\n      uit: \(u.debugDescription)\n      wil: \(wil.debugDescription)"
    }
    w.eigenschap("streepje tussen zinsdelen wordt altijd \", \"") { g in
      let woorden = ["laat", "slapen", "Goed", "idee", "maar", "and", "really", "Noor", "fermé", "mañana", "jij", "OK"]
      let a = (0..<g.geheel(1...4)).map { _ in g.kies(woorden) }.joined(separator: " ")
      let b = (0..<g.geheel(1...4)).map { _ in g.kies(woorden) }.joined(separator: " ")
      let d = g.kies([LANG, KORT]), tussen = g.kies(["\(d)", " \(d) ", " \(d)", "\(d) "]), eind = g.kies([".", "!", "?", ""])
      let x = a + tussen + b + eind, wil = a + ", " + b + eind
      let u = Streepjes.schoon(x)
      return u == wil ? nil : "in: \(x.debugDescription)\n      uit: \(u.debugDescription)\n      wil: \(wil.debugDescription)"
    }
    w.eigenschap("opsomming met — of – wordt • en de inspringing blijft") { g in
      var x: [String] = [], wil: [String] = []
      for _ in 0..<g.geheel(1...6) {
        let insp = String(repeating: g.kies([" ", "\t"]), count: g.geheel(0...4))
        let item = (0..<g.geheel(1...3)).map { _ in g.kies(["brood", "melk", "Kaas", "eggs", "2", "e-mail", "Noor"]) }.joined(separator: " ")
        x.append(insp + g.kies([LANG, KORT]) + " " + item); wil.append(insp + "• " + item)
      }
      let i = "Lijst:\n" + x.joined(separator: "\n"), v = "Lijst:\n" + wil.joined(separator: "\n")
      let u = Streepjes.schoon(i)
      return u == v ? nil : "in: \(i.debugDescription)\n      uit: \(u.debugDescription)\n      wil: \(v.debugDescription)"
    }
    w.eigenschap("streepje aan het eind valt weg, zonder spatie ervoor") { g in
      let a = (0..<g.geheel(1...5)).map { _ in g.kies(["Dat", "was", "het", "today", "all", "Sanne", "112", "klaar"]) }.joined(separator: " ")
      let d = g.kies([LANG, KORT]), voor = g.kies([" ", ""]), p = g.kies(["", ".", "!", "?"])
      let x = a + voor + d + p, wil = a + p
      let u = Streepjes.schoon(x)
      return u == wil ? nil : "in: \(x.debugDescription)\n      uit: \(u.debugDescription)\n      wil: \(wil.debugDescription)"
    }

    print("\nVaste gevallen: \(goed) goed, \(fout) fout")
    let e = w.klaar("toets-streepjes (schoon)")
    exit(fout == 0 && e == 0 ? 0 : 1)
  }
}

#elseif STREEPJES_KLUIS

// MARK: - Prompt van de chat (AltijdKluis.systeem)

/// Staat in de app (Chat.swift); de toets geeft hem zelf, net als toets-kluissysteem.swift.
typealias TaakModel = @Sendable (_ instructies: String, _ bericht: String) async -> String

@main struct ToetsStreepjesKluis {
  static func main() {
    let taal = MeloTaal.nu.rawValue
    let gevraagd = ProcessInfo.processInfo.environment["TOETS_TAAL"] ?? taal
    print("Taal van Melo: \(taal)")
    kijk(taal == gevraagd, "opzet: Melo spreekt \(gevraagd)", "maar \(taal)")

    kop("6. regelNL en regelEN")
    kijk(noemtRegel(Streepjes.regelNL, komma: "komma"), "regelNL noemt — en – en \"komma\"", Streepjes.regelNL.debugDescription)
    kijk(noemtRegel(Streepjes.regelEN, komma: "comma"), "regelEN noemt — en – en \"comma\"", Streepjes.regelEN.debugDescription)
    kijk(Streepjes.regelNL != Streepjes.regelEN, "regelNL en regelEN verschillen")

    kop("6. AltijdKluis.systeem (\(taal))")
    let s = AltijdKluis.systeem
    let (regel, komma) = taal == "nl" ? (Streepjes.regelNL, "komma") : (Streepjes.regelEN, "comma")
    if taal == "nl" || taal == "en" {
      kijk(!regel.isEmpty && s.contains(regel), "systeem bevat \(taal == "nl" ? "regelNL" : "regelEN") letterlijk")
      kijk(noemtRegel(s, komma: komma), "systeem noemt — en – en \"\(komma)\" in één regel")
    }

    kop("6. Antwoordvorm.instructies blijft gelijk")
    let a = Antwoordvorm.instructies
    kijk(!a.contains(Streepjes.regelNL) && !a.contains(Streepjes.regelEN), "instructies noemen de regel niet")
    var fnv: UInt64 = 0xcbf29ce484222325
    for b in a.utf8 { fnv ^= UInt64(b); fnv = fnv &* 0x100000001b3 }
    kijk(fnv == 0x435d7ce4b547cfc3 && a.utf8.count == 2763, "instructies niet veranderd (vingerafdruk van 2 dec)",
         String(format: "%016llx, %d bytes", fnv, a.utf8.count))

    print("\ntoets-streepjes (prompt, \(taal)): \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

#elseif STREEPJES_OPENUI

// MARK: - OpenUI: prompt en kaarten

let F = "```"
func kaarten(_ k: MeloUI.Kaarten) -> [MeloUI.Kaart] {
  k.items.compactMap { if case .kaart(let x) = $0 { return x } else { return nil } }
}

@main struct ToetsStreepjesOpenUI {
  static func main() {
    kop("6. MeloUIPrompt.openui")
    kijk(noemtRegel(MeloUIPrompt.openui, komma: "comma"), "openui noemt — en – en \"comma\" in één regel")

    kop("7. MeloUICatalogus.schoon")
    let t = MeloUICatalogus.schoon("Pixel 9 — de beste camera", max: 80)
    kijk(t == "Pixel 9, de beste camera", "schoon: Pixel 9, de beste camera", t.debugDescription)
    let st = MeloUICatalogus.schoon("Bak 2–3 minuten", max: 80)
    kijk(st == "Bak 2-3 minuten", "schoon: Bak 2-3 minuten", st.debugDescription)

    kop("7. MeloUIAntwoord.lees")
    let bron = """
    Dit is mijn keuze.
    \(F)openui-lang
    root = Kaarten([k])
    k = Kaart("Pixel 9 — de beste camera", [Stappen(["Bak 2–3 minuten", "Laat het – even rusten"]), "Kort — en goed", Tabel(["Dag", "Tijd"], [["Maandag", "9:00–17:00"]])])
    \(F)
    """
    let a = MeloUIAntwoord.lees(bron)
    kijk(a != nil, "lees geeft een antwoord")
    let k = (a?.delen ?? []).flatMap { d -> [MeloUI.Kaart] in if case .kaarten(let kk) = d { return kaarten(kk) } else { return [] } }
    kijk(k.map(\.titel) == ["Pixel 9, de beste camera"], "titel: Pixel 9, de beste camera", String(describing: k.map(\.titel)))
    let inhoud = k.first?.inhoud ?? []
    kijk(inhoud.contains(.stappen(["Bak 2-3 minuten", "Laat het, even rusten"])), "stappen: Bak 2-3 minuten, Laat het, even rusten", String(describing: inhoud))
    kijk(inhoud.contains(.tekst("Kort, en goed")), "tekst: Kort, en goed", String(describing: inhoud))
    let plat = a?.platteTekst ?? ""
    kijk(!plat.isEmpty && !heeftStreepje(plat), "platteTekst zonder — en –", plat.debugDescription)
    kijk(plat.contains("9:00-17:00"), "tabelcel 9:00–17:00 wordt 9:00-17:00", plat.debugDescription)
    let alles = k.map { "\($0.titel) \($0.inhoud)" }.joined()
    kijk(!alles.isEmpty && !heeftStreepje(alles), "geen — of – in de kaarten", alles)

    print("\ntoets-streepjes (OpenUI): \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}

#endif
