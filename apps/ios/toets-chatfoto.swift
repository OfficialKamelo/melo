// Toets ChatFoto (30 nov 2026), iPhone: ChatFoto.naam(_:) kiest de tegelfoto bij een chattitel, plus de broncontrole
// dat er geen losse ruimtegetallen buiten de schaal staan in App/StrakKeuze.swift en App/Strakker.swift (KlusPaneel is Mac-only).
// Geschreven door een aparte agent (docs/testen/TOETS-EERST.md). Het echte `enum ChatFoto`-blok uit App/StrakKeuze.swift wordt
// door toets-chatfoto.sh uitgeknipt en meegecompileerd; de rest van StrakKeuze.swift (SwiftUI) doet niet mee.
// Aanroep: toets-chatfoto --bron <bestand>... [--klus <IdeeenPagina.swift>]
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String) { if ok { goed += 1 } else { fout += 1; print("✗ \(naam)") } }

/// SplitMix64: vaste reeks per zaad, zodat een fout altijd terugkomt.
struct Zaadreeks { var s: UInt64
  mutating func volgende() -> UInt64 { s &+= 0x9E3779B97F4A7C15; var z = s; z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB; return z ^ (z >> 31) }
  mutating func tot(_ n: Int) -> Int { Int(volgende() % UInt64(n)) }
  mutating func kies<T>(_ a: [T]) -> T { a[tot(a.count)] }
}

let zes: Set<String> = ["TegelMail", "TegelWeek", "TegelGeld", "TegelTekst", "TegelZoek", "TegelAnders"]

// MARK: broncontrole ruimte

/// Toegestane losse getallen in `spacing:` en `.padding(...)`: 0, 1, 4, 8, 16, 24, 32, 48, 64, en daarboven elk veelvoud van 16
/// ("daarna stappen van 16"). 52 = uitlijning met de titelbalk en de lijnen.
let schaalTot64: Set<Double> = [0, 1, 4, 8, 16, 24, 32, 48, 52, 64]
func inSchaal(_ w: Double) -> Bool {
  if schaalTot64.contains(w) { return true }
  return w > 64 && w == w.rounded() && Int(w) % 16 == 0
}

/// De stukken code die als ruimte tellen op één regel: wat na `spacing:` staat (tot `,` of `)`) en wat tussen de haakjes van `.padding(` staat.
func ruimteStukken(_ regel: String) -> [String] {
  var uit: [String] = []
  let tekens = Array(regel)
  // spacing: ...
  var i = 0
  let sp = Array("spacing:")
  while i + sp.count <= tekens.count {
    if Array(tekens[i..<(i + sp.count)]) == sp {
      var j = i + sp.count, diepte = 0, stuk = ""
      while j < tekens.count {
        let c = tekens[j]
        if c == "(" { diepte += 1 } else if c == ")" { if diepte == 0 { break }; diepte -= 1 } else if c == "," && diepte == 0 { break }
        stuk.append(c); j += 1
      }
      uit.append(stuk); i = j
    } else { i += 1 }
  }
  // .padding( ... ) met geneste haakjes
  i = 0
  let pd = Array(".padding(")
  while i + pd.count <= tekens.count {
    if Array(tekens[i..<(i + pd.count)]) == pd {
      var j = i + pd.count, diepte = 0, stuk = ""
      while j < tekens.count {
        let c = tekens[j]
        if c == "(" { diepte += 1 } else if c == ")" { if diepte == 0 { break }; diepte -= 1 }
        stuk.append(c); j += 1
      }
      uit.append(stuk); i = j
    } else { i += 1 }
  }
  return uit
}

/// Losse getallen in een stuk code die niet in de schaal staan. Negatief (`-6`, ook `x - 48`) en namen als Spacing.m16 tellen niet.
func buitenSchaal(_ stuk: String) -> [String] {
  let re = try! NSRegularExpression(pattern: #"(?<![A-Za-z_0-9.])(-\s*)?([0-9]+(?:\.[0-9]+)?)(?![A-Za-z_0-9.])"#)
  let ns = stuk as NSString
  var uit: [String] = []
  for m in re.matches(in: stuk, range: NSRange(location: 0, length: ns.length)) {
    if m.range(at: 1).location != NSNotFound { continue }
    let getal = ns.substring(with: m.range(at: 2))
    if let w = Double(getal), inSchaal(w) { continue }
    uit.append(getal)
  }
  return uit
}

func regelsZonderCommentaar(_ pad: String) -> [String]? {
  guard let tekst = try? String(contentsOfFile: pad, encoding: .utf8) else { return nil }
  return tekst.components(separatedBy: "\n").map { r in
    if let k = r.range(of: "//") { return String(r[..<k.lowerBound]) } else { return r }
  }
}

@main struct ToetsChatFoto {
  static func main() {
    let n = ChatFoto.naam

    // 1. Elke groep op zich.
    let verwacht: [(String, String)] = [
      ("Mail aan Sanne", "TegelMail"), ("Inbox opruimen", "TegelMail"), ("E-mail naar de huisbaas", "TegelMail"),
      ("Nieuwsbrief van school", "TegelMail"), ("Gmail-filters", "TegelMail"),
      ("Agenda voor volgende week", "TegelWeek"), ("Afspraak tandarts", "TegelWeek"), ("Planning", "TegelWeek"),
      ("Maandag", "TegelWeek"), ("dinsdag", "TegelWeek"), ("Woensdagmiddag", "TegelWeek"), ("Donderdag", "TegelWeek"),
      ("Vrijdagavond", "TegelWeek"), ("Zaterdag", "TegelWeek"), ("Zondag brunch", "TegelWeek"),
      ("Morgen vroeg op", "TegelWeek"), ("Vandaag", "TegelWeek"), ("Schedule a call", "TegelWeek"),
      ("Calendar sync", "TegelWeek"), ("Meeting notes", "TegelWeek"),
      ("Geld lenen", "TegelGeld"), ("Betaalverzoek", "TegelGeld"), ("Rekening gas en licht", "TegelGeld"),
      ("Factuur nr. 12", "TegelGeld"), ("Budget december", "TegelGeld"), ("€ 50 terug", "TegelGeld"), ("12€", "TegelGeld"),
      ("Kosten verbouwing", "TegelGeld"), ("Prijs van een fiets", "TegelGeld"), ("Money talk", "TegelGeld"),
      ("Invoice", "TegelGeld"), ("Electricity bill", "TegelGeld"),
      ("Brief aan de gemeente", "TegelTekst"), ("Tekst voor de site", "TegelTekst"), ("Schrijf een gedicht", "TegelTekst"),
      ("Samenvatting hoofdstuk 3", "TegelTekst"), ("Vertaal naar het Frans", "TegelTekst"), ("Write a toast", "TegelTekst"),
      ("Cover letter", "TegelTekst"), ("Summary of the book", "TegelTekst"), ("Translate this", "TegelTekst"),
      ("Wat is een kwantumcomputer", "TegelZoek"), ("Wie is de burgemeester", "TegelZoek"), ("Hoe laat is het", "TegelZoek"),
      ("Waarom is de lucht blauw", "TegelZoek"), ("Zoek een kapper", "TegelZoek"), ("Search the web", "TegelZoek"),
      ("What is love", "TegelZoek"), ("Who is she", "TegelZoek"), ("How to cook rice", "TegelZoek"), ("Why", "TegelZoek"),
      ("", "TegelAnders"), ("   ", "TegelAnders"), ("Recept voor pannenkoeken", "TegelAnders"), ("Hallo", "TegelAnders"),
      ("🦎", "TegelAnders"), ("12345", "TegelAnders"), ("Nieuw gesprek", "TegelAnders"),
    ]
    for (titel, naam) in verwacht { check(n(titel) == naam, "\"\(titel)\" → \(naam) (kreeg \(n(titel)))") }

    // 2. Hoofdletters maken niet uit.
    for (titel, naam) in verwacht {
      check(n(titel.uppercased()) == naam, "HOOFDLETTERS \"\(titel.uppercased())\" → \(naam) (kreeg \(n(titel.uppercased())))")
    }
    check(n("MaIl") == "TegelMail" && n("AGENDA") == "TegelWeek" && n("WAAROM") == "TegelZoek" && n("FACTUUR") == "TegelGeld", "gemengde hoofdletters")

    // 3. Voorrang zoals hij nu is: Mail > Week > Geld > Tekst > Zoek > Anders.
    let voorrang: [(String, String)] = [
      ("Mail over de rekening", "TegelMail"), ("Vertaal deze mail", "TegelMail"), ("Waarom komt deze e-mail steeds", "TegelMail"),
      ("Mail voor morgen", "TegelMail"),
      ("Rekening voor vrijdag", "TegelWeek"), ("Wat is mijn planning", "TegelWeek"), ("Plan een betaling", "TegelWeek"),
      ("Brief voor maandag", "TegelWeek"),
      ("Schrijf een brief over de factuur", "TegelGeld"), ("Waarom is de factuur zo hoog", "TegelGeld"),
      ("Vertaal de prijs", "TegelGeld"),
      ("Wat is een goede brief", "TegelTekst"), ("Zoek een tekst", "TegelTekst"),
    ]
    for (titel, naam) in voorrang { check(n(titel) == naam, "voorrang \"\(titel)\" → \(naam) (kreeg \(n(titel)))") }

    // 4. Hele woorden (sinds 30 nov): een trefwoord zonder * moet als heel woord staan, met * mag het woord doorlopen.
    //    Eerst vreemde gevallen van de vorige versie, nu met het nieuwe gedrag; daarna wat opvalt (zie verslag).
    let heleWoorden: [(String, String)] = [
      ("Planeet Mars", "TegelAnders"), ("Explanation of gravity", "TegelAnders"), ("Airplane mode", "TegelAnders"),
      ("Planten water geven", "TegelAnders"), ("Weekend weg", "TegelAnders"), ("Morgenster", "TegelAnders"),
      ("Billboard top 40", "TegelAnders"), ("Newsletter", "TegelMail"), ("Bezoek aan oma", "TegelAnders"),
      ("Onderzoek", "TegelAnders"), ("Show me", "TegelAnders"), ("How", "TegelZoek"), ("Hoe", "TegelZoek"),
      // leestekens zijn scheidingstekens
      ("Brief_aan_oma", "TegelTekst"), ("mail🦎rekening", "TegelMail"), ("Wat's dit", "TegelZoek"), ("(plan)", "TegelWeek"),
      ("Mail2", "TegelMail"), ("2mail", "TegelAnders"), ("Mails", "TegelMail"), ("E-mailadres", "TegelMail"),
      // € ergens in de titel: TegelGeld, maar na Mail en Week
      ("€50", "TegelGeld"), ("Factuur€", "TegelGeld"), ("xx€xx", "TegelGeld"), ("Mail €", "TegelMail"), ("Vrijdag €20", "TegelWeek"),
      ("Schrijf €", "TegelGeld"),
      // opvallend, vastgelegd zoals het nu werkt
      ("email", "TegelAnders"), ("Email adres", "TegelAnders"), ("Weekplanning", "TegelAnders"), ("Werkweek", "TegelAnders"),
      ("Morgenochtend", "TegelAnders"), ("50 euro", "TegelAnders"), ("Kostenoverzicht", "TegelAnders"),
      ("Prijsvergelijking", "TegelAnders"), ("Geldzaken", "TegelAnders"), ("Briefje", "TegelAnders"),
      ("Herschrijf mijn cv", "TegelAnders"), ("Terugbetalen", "TegelAnders"), ("Uitzoeken", "TegelAnders"),
      ("Nog wat boodschappen", "TegelZoek"), ("Wat kost een fiets", "TegelZoek"), ("Hoeveel kost het", "TegelAnders"),
      ("Outlook 2026", "TegelMail"), ("Betaalbaar wonen", "TegelGeld"),
    ]
    for (titel, naam) in heleWoorden {
      let k = n(titel)
      check(k == naam, "hele woorden \"\(titel)\" → \(naam) (kreeg \(k))")
    }

    // 4b. De regel per trefwoord, met de lijsten uit StrakKeuze.swift als eis: met scheidingstekens → de groep;
    //     letters ervoor → nooit; letters erachter → alleen bij een trefwoord met *.
    let lijsten: [(String, [String])] = [
      ("TegelMail", ["mail*", "gmail*", "hotmail*", "outlook*", "inbox", "e mail*", "nieuwsbrie*", "newsletter*"]),
      ("TegelWeek", ["agenda*", "afspra*", "plan", "plannen", "planning", "inplannen", "week", "weken", "maandag*", "dinsdag*", "woensdag*",
                     "donderdag*", "vrijdag*", "zaterdag*", "zondag*", "morgen", "vandaag", "schedule*", "calendar*", "meeting*"]),
      ("TegelGeld", ["geld", "betaal*", "rekening*", "factu*", "budget*", "kosten", "prijs", "prijzen", "money", "invoice*", "bill", "bills"]),
      ("TegelTekst", ["brief", "brieven", "tekst*", "schrijf*", "samenvat*", "vertaal*", "write", "writing", "letter", "summar*", "translat*"]),
      ("TegelZoek", ["zoek*", "opzoeken", "wat", "wie", "hoe", "waarom", "search*", "what", "who", "how", "why"]),
    ]
    for (groep, woorden) in lijsten {
      for w in woorden {
        let ster = w.hasSuffix("*"), kaal = ster ? String(w.dropLast()) : w
        check(n("x, " + kaal + "!") == groep, "trefwoord \"\(w)\" los → \(groep) (kreeg \(n("x, " + kaal + "!")))")
        check(n(kaal.uppercased()) == groep, "trefwoord \"\(w)\" in hoofdletters → \(groep)")
        if kaal != "e mail" { check(n("q" + kaal) == "TegelAnders", "trefwoord \"\(w)\" met letters ervoor → TegelAnders (kreeg \(n("q" + kaal)))") }
        let erachter = n(kaal + "q")
        check(erachter == (ster ? groep : "TegelAnders"), "trefwoord \"\(w)\" met letters erachter → \(ster ? groep : "TegelAnders") (kreeg \(erachter))")
      }
    }

    // 5. Willekeurige invoer: altijd een van de zes, steeds dezelfde naam, geen crash; en elk teken dat geen letter, cijfer of €
    //    is, mag door een ander scheidingsteken vervangen worden zonder dat de naam verandert.
    var r = Zaadreeks(s: 0xC4A7F070)
    let brokken: [String] = ["a", "e", "o", "x", "q", " ", "  ", "\n", "\t", "-", ".", "?", "!", "0", "7", "€", "$", "🦎", "👩‍👩‍👧", "🇳🇱",
      "é", "ß", "İ", "ı", "ﬁ", "\u{0301}", "\u{200B}", "\u{0}", "日本", "مرحبا", "mail", "agenda", "plan", "geld", "brief",
      "zoek", "wat is", "how ", "MAIL", "Week", "€€", "summar", "bill", "inbox", "factuur", "waarom"]
    let scheiders = [" ", "-", ".", "/", "_", ",", "!", "🦎"]
    var zesFout = 0, vastFout = 0, scheidFout = 0
    for ronde in 0..<5000 {
      var s = ""
      let lengte = ronde % 500 == 0 ? 2000 + r.tot(8000) : r.tot(30)
      for _ in 0..<lengte { s += r.kies(brokken) }
      let a = n(s), b = n(String(s.unicodeScalars.map(Character.init)))
      if !zes.contains(a) { zesFout += 1; if zesFout <= 3 { print("  buiten de zes: \(a.debugDescription) voor \(s.prefix(40).debugDescription)") } }
      if a != b || a != n(s) { vastFout += 1; if vastFout <= 3 { print("  niet vast voor \(s.prefix(40).debugDescription)") } }
      let anders = s.map { c in c.isLetter || c.isNumber || c == "€" ? String(c) : r.kies(scheiders) }.joined()
      if n(anders) != a { scheidFout += 1; if scheidFout <= 3 { print("  ander scheidingsteken verandert de naam: \(s.prefix(40).debugDescription)") } }
    }
    check(zesFout == 0, "5000 willekeurige titels: altijd een van de zes namen (\(zesFout) fout)")
    check(vastFout == 0, "5000 willekeurige titels: dezelfde titel geeft steeds dezelfde naam (\(vastFout) fout)")
    check(scheidFout == 0, "5000 willekeurige titels: ander scheidingsteken, zelfde naam (\(scheidFout) fout)")

    // 5b. Een trefwoord met een scheidingsteken aan beide kanten in rommel zonder trefwoord: de groep van dat trefwoord, ook in hoofdletters.
    let rommel = ["x", "q", "z", "j", "k", "0", "9", " ", "-", "_", "🦎", "🙂", "#"]
    let trefwoord: [(String, String)] = [("mail", "TegelMail"), ("agenda", "TegelWeek"), ("rekening", "TegelGeld"),
      ("vertaal", "TegelTekst"), ("waarom", "TegelZoek")]
    var trefFout = 0, kaalFout = 0, hoofdFout = 0
    for _ in 0..<3000 {
      var voor = "", na = ""
      for _ in 0..<r.tot(20) { voor += r.kies(rommel) }
      for _ in 0..<r.tot(20) { na += r.kies(rommel) }
      let (w, groep) = r.kies(trefwoord)
      let ww = r.tot(2) == 0 ? w : w.uppercased()
      let titel = voor + r.kies(scheiders) + ww + r.kies(scheiders) + na
      if n(titel) != groep { trefFout += 1; if trefFout <= 3 { print("  trefwoord gemist: \(titel.debugDescription)") } }
      if n(voor + na) != "TegelAnders" { kaalFout += 1; if kaalFout <= 3 { print("  rommel niet TegelAnders: \((voor + na).debugDescription)") } }
      // willekeurig hoofdletters per teken (alleen ASCII + emoji, zodat hoofdletters geen nieuwe tekens maken)
      let t = voor + " " + w + " " + r.kies(["over", "voor", "met"]) + " " + r.kies(trefwoord).0 + " " + na
      let flip = String(t.map { c in r.tot(2) == 0 ? Character(c.uppercased()) : c })
      if n(flip) != n(t) { hoofdFout += 1; if hoofdFout <= 3 { print("  hoofdletters veranderen de uitkomst: \(flip.debugDescription)") } }
    }
    check(trefFout == 0, "3000× trefwoord met scheidingstekens in rommel: juiste groep (\(trefFout) fout)")
    check(kaalFout == 0, "3000× rommel zonder trefwoord: TegelAnders (\(kaalFout) fout)")
    check(hoofdFout == 0, "3000× willekeurige hoofdletters: zelfde naam (\(hoofdFout) fout)")

    // 5c. Heel lang.
    check(n(String(repeating: "🦎", count: 100_000)) == "TegelAnders", "100.000 emoji: TegelAnders")
    check(n(String(repeating: "x", count: 200_000) + " factuur") == "TegelGeld", "200.000 tekens + spatie + factuur: TegelGeld")
    check(n(String(repeating: "x", count: 200_000) + "factuur") == "TegelAnders", "200.000 tekens + factuur eraan vast: TegelAnders")

    // 6. De ruimtecontrole zelf werkt (anders zegt een groen vakje niets).
    func losse(_ regel: String) -> [String] { ruimteStukken(regel).flatMap(buitenSchaal) }
    check(losse(".padding(.top, mac ? 120 : 96)") == ["120"], "controle vindt 120 in een ternary")
    check(losse(".padding(.leading, 52)").isEmpty, "controle laat 52 door")
    check(losse(".padding(.top, mac ? 176 : 80)").isEmpty, "controle laat 176 en 80 door (boven 64 stappen van 16)")
    check(losse(".padding(.top, mac ? 72 : 16.5)") == ["72", "16.5"], "controle vindt 72 en 16.5")
    check(losse("VStack(spacing: 56)") == ["56"], "controle vindt 56 (geen veelvoud van 16)")
    check(losse(".padding(.top, -6)").isEmpty, "controle laat -6 door")
    check(losse(".padding(.top, g.size.height * 0.5 - 48)") == ["0.5"], "controle: aftrekken telt niet, 0.5 wel")
    check(losse(".padding(.horizontal, Spacing.m16).padding(Ruimte.l24)").isEmpty, "controle laat Spacing./Ruimte.-namen door")
    check(losse("VStack(spacing: 12) {") == ["12"], "controle vindt spacing: 12")
    check(losse("HStack(alignment: .top, spacing: Spacing.s8)").isEmpty, "controle laat spacing: Spacing.s8 door")
    check(losse("VStack(spacing: mac ? 20 : 8)") == ["20"], "controle vindt 20 in spacing-ternary")
    check(losse(".padding(.vertical, uitleg == nil ? 0 : 10)") == ["10"], "controle vindt 10")
    check(losse(".padding(EdgeInsets(top: 3, leading: 16, bottom: 0, trailing: 16))") == ["3"], "controle kijkt in geneste haakjes")

    // 7. Broncontrole op de echte bestanden.
    let args = CommandLine.arguments
    var bron: [String] = [], klus: String? = nil, modus = ""
    for a in args.dropFirst() {
      if a == "--bron" || a == "--klus" { modus = a; continue }
      if modus == "--bron" { bron.append(a) } else if modus == "--klus" { klus = a }
    }
    check(!bron.isEmpty, "er zijn bronbestanden meegegeven")
    for pad in bron {
      guard let regels = regelsZonderCommentaar(pad) else { check(false, "kan \(pad) niet lezen"); continue }
      var mis: [String] = []
      for (i, regel) in regels.enumerated() {
        let l = ruimteStukken(regel).flatMap(buitenSchaal)
        if !l.isEmpty { mis.append("\((pad as NSString).lastPathComponent):\(i + 1): \(l.joined(separator: ", "))  ← \(regel.trimmingCharacters(in: .whitespaces).prefix(90))") }
      }
      for m in mis { print("  buiten de schaal: \(m)") }
      check(mis.isEmpty, "\((pad as NSString).lastPathComponent): spacing en padding alleen uit 0/1/4/8/16/24/32/48/52/64, daarboven veelvouden van 16 (\(mis.count) regels fout)")
    }

    // 8. KlusPaneel (alleen Mac): 0,25 s easeOut en bij Minder beweging geen verschuiving.
    if let klus {
      if let tekst = try? String(contentsOfFile: klus, encoding: .utf8), let start = tekst.range(of: "struct KlusPaneel") {
        let rest = tekst[start.lowerBound...]
        let eind = rest.dropFirst().range(of: "\nstruct ")?.lowerBound ?? rest.endIndex
        let blok = String(rest[..<eind])
        check(blok.contains(".easeOut(duration: 0.25)"), "KlusPaneel: .easeOut(duration: 0.25)")
        check(blok.contains("Beweging.rustig ? 0 : 6"), "KlusPaneel: offset Beweging.rustig ? 0 : 6")
        let duren = blok.components(separatedBy: "duration:").dropFirst().map { $0.prefix(while: { $0 == " " || $0.isNumber || $0 == "." }).trimmingCharacters(in: .whitespaces) }
        check(duren.allSatisfy { $0 == "0.25" }, "KlusPaneel: geen andere duur dan 0.25 (gevonden: \(duren))")
        check(!blok.contains(".offset(y: 6)") && !blok.contains(".offset(x: 6)"), "KlusPaneel: geen vaste offset die Minder beweging negeert")
      } else { check(false, "KlusPaneel niet gevonden in \(klus)") }
    }

    print("toets-chatfoto: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
